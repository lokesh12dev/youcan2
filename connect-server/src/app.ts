import { createServer } from 'node:http';
import express, { type ErrorRequestHandler } from 'express';
import type { Pool } from 'pg';
import { ZodError } from 'zod';
import type { Authenticate } from './auth.ts';
import { userFor } from './auth.ts';
import { accountRoutes } from './account.ts';
import { appointments } from './appointments.ts';
import { availabilityRoutes } from './availability.ts';
import { attachmentRoutes } from './attachment-routes.ts';
import { coachingCalls } from './calls.ts';
import { coachingRoutes } from './coaching-routes.ts';
import { RequestError } from './contracts.ts';
import { messageRoutes } from './message-routes.ts';
import { receiveOpenWA } from './openwa.ts';
import { profilePhotos } from './profile-photos.ts';
import { pushNotifications } from './push.ts';
import { realtime } from './realtime.ts';

type WebhookPolicy = NonNullable<Parameters<typeof receiveOpenWA>[3]>;

export function createConnectServer(options: {
  pool: Pool; authenticate: Authenticate; origins: string[]; attachments: string; webhook?: WebhookPolicy;
  livekit?: { url: string; key: string; secret: string };
  firebaseProject?: string;
}) {
  const { pool, authenticate, attachments, webhook } = options;
  const origins = new Set(options.origins);
  const app = express();
  app.disable('x-powered-by');
  const quota = new Map<string, { limit: number; reset: number }>();
  const cleanup = setInterval(() => {
    for (const [key, entry] of quota) if (entry.reset <= Date.now()) quota.delete(key);
  }, 60_000);
  function rate(key: string, limit: number) {
    let entry = quota.get(key);
    if (!entry || entry.reset <= Date.now()) {
      entry = { limit, reset: Date.now() + 60_000 };
      quota.set(key, entry);
    }
    if (--entry.limit < 0) throw new RequestError(429, 'Too many requests. Try again shortly.');
  }
  app.use((req, res, next) => {
    res.set({ 'Cache-Control': 'no-store', 'X-Content-Type-Options': 'nosniff', 'Referrer-Policy': 'no-referrer' });
    const origin = req.get('origin');
    if (origin) {
      if (!origins.has(origin)) throw new RequestError(403, 'Origin unavailable.');
      res.vary('Origin');
      res.set({
        'Access-Control-Allow-Origin': origin, 'Access-Control-Allow-Headers': 'Authorization, Content-Type, Range',
        'Access-Control-Allow-Methods': 'GET,HEAD,POST,PUT,PATCH,DELETE,OPTIONS',
      });
      if (req.method === 'OPTIONS') { res.sendStatus(204); return; }
    }
    next();
  });
  app.get('/health/ready', async (_req, res) => {
    try {
      await pool.query('SELECT 1 FROM conversation LIMIT 1');
      res.json({ status: 'ok' });
    } catch {
      res.status(503).json({ status: 'unavailable' });
    }
  });
  if (webhook) app.post('/internal/openwa/webhook', express.raw({ type: 'application/json', limit: '256kb' }), async (req, res) => {
    rate(`webhook:${req.ip}`, 240);
    if (!Buffer.isBuffer(req.body)) throw new RequestError(400, 'Invalid gateway event.');
    await receiveOpenWA(pool, req.body, req.get('X-OpenWA-Signature'), webhook);
    res.sendStatus(204);
  });
  app.use('/v1', async (req, res, next) => {
    rate(`ip:${req.ip}`, 600);
    const token = req.get('authorization')?.match(/^Bearer ([^\s]{1,8192})$/i)?.[1];
    if (!token) throw new RequestError(401, 'Sign in to YouCan Connect.');
    const identity = await authenticate(token, req.headers.origin).catch(() => null);
    if (!identity || identity.expires <= Date.now()) throw new RequestError(401, 'Your session expired. Sign in again.');
    rate(`user:${identity.subject}`, 240);
    if (req.path === '/invitations/accept') rate(`accept:${identity.subject}`, 8);
    if (req.method === 'PUT' && req.path === '/me/photo') rate(`photo:${identity.subject}`, 6);
    res.locals.actor = await userFor(pool, identity);
    next();
  });
  app.use('/v1', attachmentRoutes(pool, attachments), profilePhotos(pool));
  const calls = coachingCalls(pool, options.livekit);
  const push = pushNotifications(pool, options.firebaseProject);
  app.use('/v1', express.json({ limit: '48kb' }), coachingRoutes(pool),
    messageRoutes(pool, { push: push.enabled, calls: !!options.livekit }),
    appointments(pool), calls.routes, push.routes, accountRoutes(pool, attachments), availabilityRoutes(pool));
  app.use((_req, _res) => { throw new RequestError(404, 'This feature is unavailable.'); });
  const handleError: ErrorRequestHandler = (error, _req, res, next) => {
    if (res.headersSent) { next(error); return; }
    if (error instanceof RequestError) { res.status(error.status).json({ error: error.message }); return; }
    if (error instanceof ZodError) { res.status(400).json({ error: 'Check the request details and try again.' }); return; }
    if (error.status === 400 || error.status === 413) { res.status(error.status).json({ error: 'Invalid request body.' }); return; }
    console.error('Connect request failed', { name: error.name, code: error.code });
    res.status(500).json({ error: 'YouCan Connect could not complete this request.' });
  };
  app.use(handleError);
  const server = createServer({ requestTimeout: 120000, headersTimeout: 10000 }, app);
  const closeRealtime = realtime(server, pool, authenticate, origins);
  server.once('close', () => {
    clearInterval(cleanup);
    closeRealtime();
    calls.close();
    push.close();
  });
  return { server, closeRealtime };
}
