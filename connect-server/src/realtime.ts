import type { Server } from 'node:http';
import type { Pool } from 'pg';
import { WebSocket, WebSocketServer } from 'ws';
import { z } from 'zod';
import type { Authenticate } from './auth.ts';
import { userFor } from './auth.ts';
import { uuid } from './contracts.ts';
import { membership } from './native.ts';

const activity = z.object({ room: uuid, state: z.enum(['viewing', 'typing']) });

export function realtime(server: Server, pool: Pool, authenticate: Authenticate, origins: ReadonlySet<string>) {
  const subscribers = new Map<string, Set<WebSocket>>();
  const sockets = new WebSocketServer({ noServer: true, maxPayload: 8192 });
  const active = new Map<WebSocket, { expires: number; alive: boolean }>();
  let closed = false;
  let listenerCleanup: (() => void) | undefined;
  let retry: NodeJS.Timeout | undefined;

  async function listen() {
    if (closed) return;
    try {
      const db = await pool.connect();
      if (closed) { db.release(); return; }
      const lost = () => {
        cleanup(true);
        if (!closed) retry = setTimeout(() => void listen(), 1500);
      };
      const wake = (notification: { channel: string; payload?: string }) => {
        const payload = JSON.parse(notification.payload ?? '[]');
        const ephemeral = notification.channel === 'youcan_activity';
        const users: string[] = ephemeral ? [payload.target] : payload;
        const message = ephemeral ? JSON.stringify(payload.activity) : 'changed';
        for (const user of users) {
          for (const socket of subscribers.get(user) ?? []) {
            if (socket.readyState === WebSocket.OPEN) socket.send(message);
          }
        }
      };
      let released = false;
      function cleanup(discard = false) {
        if (released) return;
        released = true;
        db.off('notification', wake);
        db.off('error', lost);
        db.release(discard);
      }
      listenerCleanup = () => cleanup(true);
      db.on('error', lost);
      db.on('notification', wake);
      try {
        await db.query('LISTEN youcan_connect');
        await db.query('LISTEN youcan_activity');
        for (const socket of active.keys()) if (socket.readyState === WebSocket.OPEN) socket.send('changed');
      } catch {
        cleanup(true);
        throw new Error('Notifications unavailable');
      }
    } catch {
      if (!closed) retry = setTimeout(() => void listen(), 1500);
    }
  }
  void listen();

  server.on('upgrade', (req, socket, head) => {
    const origin = req.headers.origin;
    if (req.url !== '/v1/realtime' || (origin && !origins.has(origin)) || sockets.clients.size >= 500) {
      socket.end('HTTP/1.1 403 Forbidden\r\nConnection: close\r\n\r\n');
      return;
    }
    sockets.handleUpgrade(req, socket, head, (connection) => sockets.emit('connection', connection, req));
  });
  sockets.on('connection', (socket, req) => {
    let user: string | undefined;
    const deadline = setTimeout(() => socket.close(4401, 'Authentication required'), 5000);
    socket.on('error', () => socket.terminate());
    socket.on('close', () => {
      clearTimeout(deadline);
      active.delete(socket);
      if (!user) return;
      const group = subscribers.get(user);
      group?.delete(socket);
      if (!group?.size) subscribers.delete(user);
    });
    socket.once('message', async (raw, binary) => {
      try {
        if (binary) throw new Error('Invalid credentials');
        const token = raw.toString();
        const identity = await authenticate(token, req.headers.origin);
        const actor = await userFor(pool, identity);
        if (socket.readyState !== WebSocket.OPEN || identity.expires <= Date.now()) return;
        const group = subscribers.get(actor) ?? new Set<WebSocket>();
        if (group.size >= 8) { socket.close(4429, 'Connection limit'); return; }
        clearTimeout(deadline);
        user = actor;
        group.add(socket);
        subscribers.set(actor, group);
        active.set(socket, { expires: identity.expires, alive: true });
        socket.on('pong', () => {
          const connection = active.get(socket);
          if (connection) connection.alive = true;
        });
        const expiry = setTimeout(() => socket.close(4401, 'Refresh session'), Math.min(identity.expires - Date.now(), 86400000));
        socket.once('close', () => clearTimeout(expiry));
        let lastActivity = 0;
        socket.on('message', async (data, isBinary) => {
          const now = Date.now();
          if (isBinary || data.toString().length > 256 || now >= identity.expires || now - lastActivity < 800) return;
          lastActivity = now;
          try {
            const input = activity.parse(JSON.parse(data.toString()));
            await pool.query(`SELECT pg_notify('youcan_activity', json_build_object(
              'target', CASE WHEN rel.trainer_id=$2 THEN rel.client_id ELSE rel.trainer_id END,
              'activity', json_build_object('room',c.id,'state',$3::text))::text)
              FROM conversation c ${membership} WHERE c.id=$1`, [input.room, actor, input.state]);
          } catch {
            // Activity is ephemeral; durable messages use the HTTP endpoint.
          }
        });
        socket.send('ready');
      } catch {
        socket.close(4401, 'Invalid session');
      }
    });
  });
  const heartbeat = setInterval(() => {
    for (const [socket, state] of active) {
      if (!state.alive || state.expires <= Date.now()) { socket.terminate(); continue; }
      state.alive = false;
      socket.ping();
    }
  }, 20000);
  return () => {
    closed = true;
    clearInterval(heartbeat);
    clearTimeout(retry);
    listenerCleanup?.();
    for (const socket of sockets.clients) socket.terminate();
    sockets.close();
  };
}
