import { Router } from 'express';
import { GoogleAuth } from 'google-auth-library';
import type { Pool, PoolClient } from 'pg';
import { z } from 'zod';
import { RequestError, uuid } from './contracts.ts';
import { transaction } from './db.ts';
import { membership } from './native.ts';

export async function queuePush(db: PoolClient, conversation: string, recipient: string) {
  await db.query(`INSERT INTO push_delivery (conversation_id,user_id)
    SELECT $1,$2 FROM conversation_member m WHERE m.conversation_id=$1 AND m.user_id=$2
      AND NOT m.muted AND EXISTS (SELECT 1 FROM connect_device d WHERE d.user_id=$2)
    ON CONFLICT (conversation_id,user_id) DO UPDATE
    SET generation=gen_random_uuid(),due_at=GREATEST(push_delivery.due_at,now()),attempts=0`, [conversation, recipient]);
}

export function pushNotifications(pool: Pool, project?: string) {
  const routes = Router();
  const auth = project && new GoogleAuth({ scopes: ['https://www.googleapis.com/auth/firebase.messaging'] });
  routes.get('/push', (_req, res) => res.json({ available: !!auth }));
  routes.put('/push/:id', async (req, res) => {
    if (!auth) throw new RequestError(503, 'Push notifications are unavailable.');
    const installation = uuid.parse(req.params.id);
    const token = z.string().min(20).max(2048).regex(/^[a-zA-Z0-9:_-]+$/).parse(req.body?.token);
    await transaction(pool, async (db) => {
      const actor = res.locals.actor;
      await db.query('SELECT id FROM connect_user WHERE id=$1 FOR UPDATE', [actor]);
      const { rowCount } = await db.query(`SELECT 1 FROM connect_device WHERE user_id=$1 AND installation<>$2
        AND updated_at>now()-interval '60 days' OFFSET 9 LIMIT 1`, [actor, installation]);
      if (rowCount) throw new RequestError(429, 'Too many devices are registered for this account.');
      await db.query('DELETE FROM connect_device WHERE installation=$1 OR token=$2', [installation, token]);
      await db.query(`INSERT INTO connect_device (token,user_id,installation) VALUES ($1,$2,$3)
        ON CONFLICT (token) DO UPDATE SET user_id=EXCLUDED.user_id,installation=EXCLUDED.installation,updated_at=now()`,
      [token, actor, installation]);
    });
    res.sendStatus(204);
  });
  routes.delete('/push/:id', async (req, res) => {
    await pool.query('DELETE FROM connect_device WHERE installation=$1 AND user_id=$2', [uuid.parse(req.params.id), res.locals.actor]);
    res.sendStatus(204);
  });

  let running = false;
  const worker = auth && setInterval(async () => {
    if (running) return;
    running = true;
    try {
      const { rows } = await transaction(pool, (db) => db.query<{
        conversation_id: string; user_id: string; generation: string; attempts: number;
      }>(`WITH due AS (
        SELECT conversation_id,user_id FROM push_delivery WHERE due_at<=now() ORDER BY due_at
        LIMIT 10 FOR UPDATE SKIP LOCKED
      ) UPDATE push_delivery p SET due_at=now()+interval '1 minute', attempts=p.attempts+1
        FROM due WHERE (p.conversation_id,p.user_id)=(due.conversation_id,due.user_id) RETURNING p.*`));
      await Promise.all(rows.map(async ({ conversation_id: conversation, user_id: user, generation, attempts }) => {
        const { rows: targets } = await pool.query(`SELECT d.token FROM conversation c ${membership}
          JOIN connect_device d ON d.user_id=$2 AND d.updated_at>now()-interval '60 days'
          WHERE c.id=$1 AND NOT member.muted AND EXISTS (
            SELECT 1 FROM message m WHERE m.conversation_id=c.id AND m.sender_id<>$2
              AND m.sequence>member.read_through AND m.deleted_at IS NULL
              AND NOT EXISTS(SELECT 1 FROM hidden_message h WHERE h.message_id=m.id AND h.user_id=$2))`, [conversation, user]);
        const outcomes = await Promise.all(targets.map(async ({ token }) => {
          try {
            await auth.request({
              method: 'POST',
              url: `https://fcm.googleapis.com/v1/projects/${encodeURIComponent(project!)}/messages:send`,
              timeout: 8000,
              retry: false,
              data: { message: {
                token,
                data: { type: 'youcan_connect' },
                notification: { title: 'YouCan Connect', body: 'Open YouCan to check your coaching messages.' },
                android: { collapse_key: 'youcan_connect', ttl: '300s' },
                apns: { headers: { 'apns-collapse-id': 'youcan-connect', 'apns-expiration': String(Math.floor(Date.now() / 1000) + 300) } },
              } },
            });
            return true;
          } catch (error) {
            const details = (error as { response?: { data?: { error?: { details?: Array<{ errorCode?: string }> } } } })
              .response?.data?.error?.details;
            if (!details?.some((detail) => detail.errorCode === 'UNREGISTERED')) return false;
            await pool.query('DELETE FROM connect_device WHERE token=$1 AND user_id=$2', [token, user]);
            return true;
          }
        }));
        if (attempts >= 3 || outcomes.every(Boolean)) {
          await pool.query('DELETE FROM push_delivery WHERE conversation_id=$1 AND user_id=$2 AND generation=$3',
            [conversation, user, generation]);
        }
      }));
    } catch {
      console.warn('Connect push delivery will retry.');
    } finally {
      running = false;
    }
  }, 2000);
  return { routes, enabled: !!auth, close: () => { if (worker) clearInterval(worker); } };
}
