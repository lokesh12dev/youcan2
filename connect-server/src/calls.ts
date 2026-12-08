import { Router } from 'express';
import { AccessToken, RoomServiceClient, TrackSource } from 'livekit-server-sdk';
import type { Pool } from 'pg';
import { z } from 'zod';
import { RequestError, uuid } from './contracts.ts';
import { transaction } from './db.ts';
import { access, notify } from './native.ts';

export function coachingCalls(pool: Pool, config?: { url: string; key: string; secret: string }) {
  const routes = Router();
  const livekit = config && new RoomServiceClient(config.url.replace(/^ws/, 'http'), config.key, config.secret,
    { requestTimeout: 5 });
  const base = '/conversations/:id/call';
  const roomName = (id: string) => `youcan-${id}`;

  routes.get(`${base}/history`, async (req, res) => {
    const id = uuid.parse(req.params.id);
    const actor: string = res.locals.actor;
    res.json(await transaction(pool, async (db) => {
      await db.query('SET TRANSACTION ISOLATION LEVEL REPEATABLE READ, READ ONLY');
      await access(db, id, actor);
      const { rows } = await db.query(`SELECT video,created_at,accepted_at,closed_at,(caller_id=$2) AS outgoing
        FROM connect_call WHERE conversation_id=$1 AND (closed_at IS NOT NULL OR expires_at<=now())
        ORDER BY created_at DESC LIMIT 30`, [id, actor]);
      return rows;
    }));
  });

  routes.get(base, async (req, res) => {
    if (!config) { res.json({ available: false, call: null }); return; }
    const id = uuid.parse(req.params.id);
    const actor: string = res.locals.actor;
    const call = await transaction(pool, async (db) => {
      await access(db, id, actor);
      const { rows: [row] } = await db.query(`SELECT id,video,accepted_at,expires_at,appointment_id,(caller_id=$2) AS outgoing
        FROM connect_call WHERE conversation_id=$1 AND closed_at IS NULL AND expires_at>now()`, [id, actor]);
      return row ?? null;
    });
    res.json({ available: true, call });
  });
  routes.post(base, async (req, res) => {
    if (!config) throw new RequestError(503, 'Calling is unavailable.');
    const id = uuid.parse(req.params.id);
    const actor: string = res.locals.actor;
    const { video, appointment } = z.object({ video: z.boolean(), appointment: uuid.optional() }).parse(req.body);
    await transaction(pool, async (db) => {
      const room = await access(db, id, actor, true);
      if (appointment) {
        const slot = await db.query(`SELECT 1 FROM appointment WHERE id=$1 AND conversation_id=$2
          AND status='confirmed' AND starts_at<=now()+interval '10 minutes' AND ends_at>now()`, [appointment, id]);
        if (!slot.rowCount) throw new RequestError(409, 'This confirmed consultation is outside its call window.');
      }
      await db.query(`UPDATE connect_call SET closed_at=now() WHERE conversation_id=$1 AND closed_at IS NULL
        AND expires_at<=now()`, [id]);
      const { rowCount } = await db.query(`INSERT INTO connect_call (conversation_id,caller_id,video,appointment_id)
        VALUES ($1,$2,$3,$4) ON CONFLICT (conversation_id) WHERE closed_at IS NULL DO NOTHING`,
      [id, actor, video, appointment]);
      if (!rowCount) throw new RequestError(409, 'A call is already open.');
      await notify(db, room.trainer_id, room.client_id);
    });
    res.sendStatus(204);
  });
  routes.post(`${base}/:call/:action`, async (req, res) => {
    if (!config || !livekit) throw new RequestError(503, 'Calling is unavailable.');
    const id = uuid.parse(req.params.id);
    const callId = uuid.parse(req.params.call);
    const action = z.enum(['accept', 'end', 'join']).parse(req.params.action);
    const actor: string = res.locals.actor;
    const result = await transaction(pool, async (db) => {
      const room = await access(db, id, actor, true);
      const { rows: [call] } = await db.query(`SELECT caller_id,video,accepted_at,grant_until,appointment_id
        FROM connect_call WHERE id=$1 AND conversation_id=$2 AND closed_at IS NULL AND expires_at>now() FOR UPDATE`,
      [callId, id]);
      if (!call) throw new RequestError(404, 'This call has ended.');
      if (call.appointment_id && action !== 'end') {
        const slot = await db.query(`SELECT 1 FROM appointment WHERE id=$1
          AND status='confirmed' AND starts_at<=now()+interval '10 minutes' AND ends_at>now()`, [call.appointment_id]);
        if (!slot.rowCount) throw new RequestError(409, 'This confirmed consultation is outside its call window.');
      }
      if (action === 'join') {
        if (!call.accepted_at) throw new RequestError(409, 'Wait for the other participant to accept.');
        const name = roomName(callId);
        if (!call.grant_until) {
          await livekit.createRoom({ name, maxParticipants: 2, emptyTimeout: 90, departureTimeout: 10 });
        }
        const token = new AccessToken(config.key, config.secret, { identity: actor, ttl: 30 });
        token.addGrant({
          room: name, roomJoin: true, canSubscribe: true, canPublish: true, canPublishData: false,
          canPublishSources: call.video ? [TrackSource.MICROPHONE, TrackSource.CAMERA] : [TrackSource.MICROPHONE],
        });
        await db.query("UPDATE connect_call SET grant_until=now()+interval '35 seconds' WHERE id=$1", [callId]);
        return { token: await token.toJwt(), url: config.url, video: call.video };
      }
      if (action === 'accept') {
        if (call.caller_id === actor) throw new RequestError(403, 'The other person must accept the call.');
        if (!call.accepted_at) await db.query(`UPDATE connect_call SET accepted_at=now(),
          expires_at=now()+interval '90 minutes' WHERE id=$1`, [callId]);
      } else {
        await db.query('UPDATE connect_call SET closed_at=now() WHERE id=$1', [callId]);
      }
      await notify(db, room.trainer_id, room.client_id);
      return null;
    });
    if (result) { res.json(result); return; }
    res.sendStatus(204);
  });

  let sweeping = false;
  const cleanup = livekit && setInterval(async () => {
    if (sweeping) return;
    sweeping = true;
    try {
      const { rows } = await pool.query(`UPDATE connect_call cc SET closed_at=COALESCE(cc.closed_at,now())
        FROM conversation c JOIN coaching_relationship rel ON c.relationship_id=rel.id
        LEFT JOIN trainer_profile t ON t.user_id=rel.trainer_id
        WHERE cc.conversation_id=c.id AND cc.cleaned_at IS NULL AND
          (cc.closed_at IS NOT NULL OR cc.expires_at<=now() OR rel.ended_at IS NOT NULL
            OR t.verified_at IS NULL OR t.revoked_at IS NOT NULL)
        RETURNING cc.id,cc.grant_until`);
      await Promise.all(rows.map(async ({ id, grant_until }) => {
        if (grant_until) {
          try {
            await livekit.deleteRoom(roomName(id));
          } catch (error) {
            if ((error as { status?: number }).status !== 404) return;
          }
          // Repeat while a previously issued join token could still recreate the room.
          if (new Date(grant_until).getTime() > Date.now()) return;
        }
        await pool.query('UPDATE connect_call SET cleaned_at=now() WHERE id=$1', [id]);
      }));
    } catch {
      console.warn('Connect call cleanup will retry.');
    } finally {
      sweeping = false;
    }
  }, 3000);
  return { routes, close: () => clearInterval(cleanup) };
}
