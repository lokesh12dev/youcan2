import { Router } from 'express';
import type { Pool, PoolClient } from 'pg';
import { z } from 'zod';
import { RequestError, uuid } from './contracts.ts';
import { transaction } from './db.ts';
import { access, notify } from './native.ts';
import { assertBookable } from './availability.ts';

const slot = z.object({ start: z.iso.datetime({ offset: true }), minutes: z.int().min(15).max(90) });

function parseSlot(input: z.infer<typeof slot>) {
  const start = new Date(input.start);
  const ends = new Date(start.getTime() + input.minutes * 60_000);
  const now = Date.now();
  if (start.getTime() < now + 60_000 || start.getTime() > now + 90 * 86400_000) {
    throw new RequestError(400, 'Choose a future time in the next 90 days.');
  }
  return { start, ends };
}

async function noConflict(db: PoolClient, participants: string[], start: string | Date, end: string | Date, exclude?: string) {
  const conflict = await db.query(`SELECT 1 FROM appointment a JOIN conversation c ON c.id=a.conversation_id
    JOIN coaching_relationship r ON r.id=c.relationship_id AND r.ended_at IS NULL
    WHERE a.status='confirmed' AND a.starts_at<$2 AND a.ends_at>$1
      AND (r.trainer_id=ANY($3::uuid[]) OR r.client_id=ANY($3::uuid[]))
      AND ($4::uuid IS NULL OR a.id<>$4) LIMIT 1`, [start, end, participants, exclude]);
  if (conflict.rowCount) throw new RequestError(409, 'A participant already has a confirmed consultation at that time.');
}

export function appointments(pool: Pool) {
  const routes = Router();
  routes.get('/appointments', async (_req, res) => {
    const conversation = uuid.optional().parse(_req.query.conversation);
    const { rows } = await pool.query(`SELECT a.id,a.conversation_id,a.starts_at,a.ends_at,a.status,a.version,
      (a.requested_by=$1) AS mine, NULLIF(peer.name,'') AS peer_name
      FROM appointment a JOIN conversation c ON c.id=a.conversation_id
      JOIN coaching_relationship r ON r.id=c.relationship_id AND r.ended_at IS NULL
      JOIN connect_user peer ON peer.id=CASE WHEN r.trainer_id=$1 THEN r.client_id ELSE r.trainer_id END
      JOIN trainer_profile t ON t.user_id=r.trainer_id AND t.verified_at IS NOT NULL AND t.revoked_at IS NULL
      WHERE (r.trainer_id=$1 OR r.client_id=$1) AND a.starts_at>now()-interval '90 days'
        AND ($2::uuid IS NULL OR c.id=$2)
      ORDER BY (a.starts_at<now()),abs(extract(epoch FROM a.starts_at-now())) LIMIT 100`, [res.locals.actor, conversation]);
    res.json(rows);
  });
  routes.post('/appointments', async (req, res) => {
    const input = slot.extend({ conversation: uuid }).parse(req.body);
    const { start, ends } = parseSlot(input);
    const actor: string = res.locals.actor;
    const result = await transaction(pool, async (db) => {
      const room = await access(db, input.conversation, actor, true);
      await assertBookable(db, room.trainer_id, start, ends);
      await noConflict(db, [room.trainer_id, room.client_id], start, ends);
      const quota = await db.query(`SELECT 1 FROM appointment WHERE conversation_id=$1 AND status='requested'
        AND starts_at>now() OFFSET 4 LIMIT 1`, [input.conversation]);
      if (quota.rowCount) throw new RequestError(429, 'Resolve your existing requests before creating another.');
      const { rows: [created] } = await db.query(`INSERT INTO appointment
        (conversation_id,requested_by,starts_at,ends_at) VALUES ($1,$2,$3,$4)
        ON CONFLICT (conversation_id,starts_at) WHERE status<>'canceled' DO NOTHING RETURNING id`,
      [input.conversation, actor, start, ends]);
      if (!created) throw new RequestError(409, 'This time already has a request.');
      await notify(db, room.trainer_id, room.client_id);
      return created;
    });
    res.status(201).json(result);
  });
  routes.post('/appointments/:id/:action', async (req, res) => {
    const id = uuid.parse(req.params.id);
    const action = z.enum(['confirm', 'cancel', 'reschedule']).parse(req.params.action);
    const version = z.int().positive().parse(req.body?.version);
    const actor: string = res.locals.actor;
    await transaction(pool, async (db) => {
      const { rows: [target] } = await db.query('SELECT conversation_id FROM appointment WHERE id=$1', [id]);
      if (!target) throw new RequestError(404, 'Consultation unavailable.');
      const room = await access(db, target.conversation_id, actor, true);
      const { rows: [appointment] } = await db.query('SELECT * FROM appointment WHERE id=$1 FOR UPDATE', [id]);
      if (appointment.version !== version) throw new RequestError(409, 'This consultation changed. Refresh and try again.');
      if (appointment.status === 'canceled' || new Date(appointment.starts_at).getTime() <= Date.now()) {
        throw new RequestError(409, 'This consultation is no longer editable.');
      }
      if (action === 'confirm') {
        if (appointment.status !== 'requested' || appointment.requested_by === actor) {
          throw new RequestError(403, 'The other participant must confirm this request.');
        }
        const participants = [room.trainer_id, room.client_id].sort();
        for (const user of participants) await db.query("SELECT pg_advisory_xact_lock(hashtextextended($1,7))", [user]);
        await noConflict(db, participants, appointment.starts_at, appointment.ends_at, id);
        await db.query("UPDATE appointment SET status='confirmed',version=version+1,updated_at=now() WHERE id=$1", [id]);
      } else if (action === 'cancel') {
        await db.query("UPDATE appointment SET status='canceled',version=version+1,updated_at=now() WHERE id=$1", [id]);
      } else {
        const { start, ends } = parseSlot(slot.parse(req.body));
        await assertBookable(db, room.trainer_id, start, ends);
        await noConflict(db, [room.trainer_id, room.client_id], start, ends, id);
        const duplicate = await db.query(`SELECT 1 FROM appointment WHERE conversation_id=$1
          AND starts_at=$2 AND id<>$3 AND status<>'canceled'`, [target.conversation_id, start, id]);
        if (duplicate.rowCount) throw new RequestError(409, 'This time already has a request.');
        await db.query(`UPDATE appointment SET status='requested',requested_by=$2,starts_at=$3,ends_at=$4,
          version=version+1,updated_at=now() WHERE id=$1`, [id, actor, start, ends]);
      }
      await notify(db, room.trainer_id, room.client_id);
    });
    res.sendStatus(204);
  });
  return routes;
}
