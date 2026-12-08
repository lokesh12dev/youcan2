import { createHash, randomBytes } from 'node:crypto';
import { Router } from 'express';
import type { Pool, PoolClient } from 'pg';
import { z } from 'zod';
import { label, RequestError, uuid } from './contracts.ts';
import { transaction } from './db.ts';
import { access, membership, messageView, notify, serializeMessage } from './native.ts';

const digest = (code: string) => createHash('sha256').update(code).digest('hex');
const profile = z.object({
  bio: z.string().trim().max(1000), qualifications: z.string().trim().max(500),
  specialties: z.string().trim().max(500), languages: z.string().trim().max(250),
  availability: z.string().trim().max(500),
  certifications: z.string().trim().max(500).optional(),
  experience: z.string().trim().max(500).optional(),
  working_hours: z.string().trim().max(500).optional(),
});
const professionalDetails = 'bio, qualifications, specialties, languages, availability, certifications, experience, working_hours, verified_at';
const visibleCoaching = `m.deleted_at IS NULL
  AND NOT EXISTS(SELECT 1 FROM hidden_message h WHERE h.message_id=m.id AND h.user_id=$2)
  AND (m.kind NOT IN ('text','attachment') OR m.payload->>'purpose'='form_review')`;

async function requireTrainer(db: PoolClient, actor: string) {
  const result = await db.query(`SELECT 1 FROM trainer_profile WHERE user_id=$1
    AND verified_at IS NOT NULL AND revoked_at IS NULL FOR SHARE`, [actor]);
  if (!result.rowCount) throw new RequestError(403, 'Approved trainer access is required.');
}

export function coachingRoutes(pool: Pool) {
  const routes = Router();
  routes.get('/me', async (_req, res) => {
    const { rows: [user] } = await pool.query(`SELECT u.id, u.name, u.onboarding_preference, photo.revision AS photo_revision,
      (p.verified_at IS NOT NULL AND p.revoked_at IS NULL) AS trainer,
      CASE WHEN p.revoked_at IS NOT NULL THEN 'revoked' WHEN p.verified_at IS NOT NULL THEN 'approved'
        WHEN p.review_requested_at IS NOT NULL THEN 'pending' ELSE 'none' END AS trainer_review
      FROM connect_user u LEFT JOIN trainer_profile p ON p.user_id=u.id
      LEFT JOIN profile_photo photo ON photo.user_id=u.id WHERE u.id=$1`, [res.locals.actor]);
    res.json(user);
  });
  routes.post('/trainer/application', async (req, res) => {
    const { qualifications } = z.object({
      qualifications: z.string().trim().min(1).max(500),
    }).parse(req.body);
    await transaction(pool, async (db) => {
      const actor = res.locals.actor;
      await db.query('SELECT id FROM connect_user WHERE id=$1 FOR UPDATE', [actor]);
      const application = await db.query(`INSERT INTO trainer_profile (user_id,qualifications,review_requested_at)
        VALUES ($1,$2,now()) ON CONFLICT (user_id) DO UPDATE SET qualifications=EXCLUDED.qualifications,
        review_requested_at=now() WHERE trainer_profile.verified_at IS NULL AND trainer_profile.revoked_at IS NULL
        AND trainer_profile.review_requested_at IS NULL RETURNING user_id`, [actor, qualifications]);
      if (!application.rowCount) throw new RequestError(409, 'Trainer review is already recorded.');
      await db.query("INSERT INTO connect_audit (actor_id,action,target_id) VALUES ($1,'trainer.apply',$1)", [actor]);
    });
    res.sendStatus(204);
  });
  routes.put('/me', async (req, res) => {
    const { name, preference } = z.object({ name: label, preference: z.enum(['trainer', 'client']) }).parse(req.body);
    await pool.query('UPDATE connect_user SET name=$2,onboarding_preference=$3 WHERE id=$1', [res.locals.actor, name, preference]);
    res.sendStatus(204);
  });
  routes.get('/trainer', async (_req, res) => {
    res.json(await transaction(pool, async (db) => {
      const actor = res.locals.actor;
      await requireTrainer(db, actor);
      const { rows: [result] } = await db.query(`SELECT ${professionalDetails},
        (SELECT count(*)::int FROM coaching_relationship WHERE trainer_id=$1 AND ended_at IS NULL) AS active_clients,
        (SELECT count(*)::int FROM coaching_invitation WHERE trainer_id=$1 AND revoked_at IS NULL
          AND consumed_by IS NULL AND expires_at>now()) AS pending_invitations
        FROM trainer_profile WHERE user_id=$1`, [actor]);
      return result;
    }));
  });
  routes.put('/trainer', async (req, res) => {
    const { bio, qualifications, specialties, languages, availability,
      certifications, experience, working_hours: workingHours } = profile.parse(req.body);
    await transaction(pool, async (db) => {
      await requireTrainer(db, res.locals.actor);
      await db.query(`UPDATE trainer_profile SET bio=$2,qualifications=$3,specialties=$4,languages=$5,availability=$6,
        certifications=COALESCE($7,certifications),experience=COALESCE($8,experience),working_hours=COALESCE($9,working_hours)
        WHERE user_id=$1`, [res.locals.actor, bio, qualifications, specialties, languages, availability,
          certifications, experience, workingHours]);
    });
    res.sendStatus(204);
  });
  routes.get('/conversations/:id/coaching', async (req, res) => {
    const conversation = uuid.parse(req.params.id);
    const actor = res.locals.actor;
    const category = z.enum(['training', 'nutrition', 'check_ins', 'form']).optional().parse(req.query.category);
    res.json(await transaction(pool, async (db) => {
      await db.query('SET TRANSACTION ISOLATION LEVEL REPEATABLE READ, READ ONLY');
      const room = await access(db, conversation, actor);
      const trainer = room.trainer_id === actor;
      const { rows: [relationship] } = await db.query(`SELECT started_at,client_goals,
        CASE WHEN $2::boolean THEN trainer_notes END AS trainer_notes FROM coaching_relationship WHERE id=$1`,
      [room.id, trainer]);
      const { rows: [professional] } = trainer ? { rows: [] } :
        await db.query(`SELECT ${professionalDetails} FROM trainer_profile WHERE user_id=$1`, [room.trainer_id]);
      const { rows: history } = await db.query(`${messageView} WHERE m.conversation_id=$1 AND ${visibleCoaching}
        AND ($3::text IS NULL OR CASE $3
          WHEN 'training' THEN m.kind='workout'
          WHEN 'nutrition' THEN m.kind IN ('nutrition_plan','library_recipe','skin_resource','nutrition_request')
          WHEN 'check_ins' THEN m.kind IN ('check_in','check_in_response')
          WHEN 'form' THEN m.kind='form_review' OR m.payload->>'purpose'='form_review'
        END) ORDER BY m.sequence DESC LIMIT 50`, [conversation, actor, category]);
      return { ...relationship, professional, history: history.map(serializeMessage) };
    }));
  });
  routes.patch('/conversations/:id/coaching', async (req, res) => {
    const conversation = uuid.parse(req.params.id);
    const actor = res.locals.actor;
    const details = z.discriminatedUnion('field', [
      z.object({ field: z.literal('client_goals'), value: z.string().trim().max(2000) }),
      z.object({ field: z.literal('trainer_notes'), value: z.string().trim().max(4000) }),
    ]).parse(req.body);
    await transaction(pool, async (db) => {
      const room = await access(db, conversation, actor, true);
      if (actor !== (details.field === 'trainer_notes' ? room.trainer_id : room.client_id)) {
        throw new RequestError(403, 'You cannot edit this coaching information.');
      }
      if (details.field === 'trainer_notes') {
        await db.query('UPDATE coaching_relationship SET trainer_notes=$2 WHERE id=$1', [room.id, details.value]);
      } else {
        await db.query('UPDATE coaching_relationship SET client_goals=$2 WHERE id=$1', [room.id, details.value]);
        await notify(db, room.trainer_id);
      }
    });
    res.sendStatus(204);
  });
  routes.get('/trainer/work', async (_req, res) => {
    const actor = res.locals.actor;
    res.json(await transaction(pool, async (db) => {
      await db.query('SET TRANSACTION ISOLATION LEVEL REPEATABLE READ');
      await requireTrainer(db, actor);
      const { rows } = await db.query(`WITH work AS (
        SELECT c.id AS conversation_id,m.id AS message_id,u.name AS peer_name,m.created_at,
          CASE
            WHEN m.kind='workout' THEN 'workouts'
            WHEN m.kind='check_in' THEN 'check_ins'
            WHEN m.kind='nutrition_request' THEN 'nutrition'
            ELSE 'form'
          END AS category,
          COALESCE(NULLIF(m.payload->>'title',''),NULLIF(a.filename,''), 'Nutrition guidance request') AS title
        FROM conversation c ${membership}
        JOIN connect_user u ON u.id=rel.client_id
        JOIN message m ON m.conversation_id=c.id
        LEFT JOIN attachment a ON a.id=m.attachment_id
        WHERE rel.trainer_id=$1 AND ${visibleCoaching}
          AND (m.kind IN ('workout','check_in','nutrition_request') OR m.payload->>'purpose'='form_review')
          AND NOT EXISTS (
            SELECT 1 FROM message response WHERE response.reply_to=m.id AND response.deleted_at IS NULL
              AND ((m.kind='check_in' AND response.kind='check_in_response')
                OR (m.kind='nutrition_request' AND response.kind='nutrition_plan')
                OR (m.payload->>'purpose'='form_review' AND response.kind='form_review'))
          )
      ), ranked AS (
        SELECT *, count(*) OVER(PARTITION BY category)::int AS total,
          row_number() OVER(PARTITION BY category ORDER BY created_at DESC,message_id) AS position FROM work
      ) SELECT * FROM ranked WHERE position<=50 ORDER BY created_at DESC`, [actor, actor]);
      const { rows: [appointments] } = await db.query(`SELECT count(*)::int AS upcoming,
          count(*) FILTER(WHERE a.status='requested' AND a.requested_by<>$2)::int AS to_confirm
        FROM conversation c ${membership} JOIN appointment a ON a.conversation_id=c.id
        WHERE rel.trainer_id=$1 AND a.starts_at>now() AND a.status IN ('requested','confirmed')`, [actor, actor]);
      return { work: rows, ...appointments };
    }));
  });
  routes.get('/invitations', async (_req, res) => {
    res.json(await transaction(pool, async (db) => {
      await requireTrainer(db, res.locals.actor);
      return (await db.query(`SELECT id,expires_at FROM coaching_invitation WHERE trainer_id=$1
        AND revoked_at IS NULL AND consumed_by IS NULL AND expires_at>now() ORDER BY created_at DESC LIMIT 100`,
      [res.locals.actor])).rows;
    }));
  });
  routes.post('/invitations', async (_req, res) => {
    const actor = res.locals.actor;
    const code = randomBytes(16).toString('base64url');
    const invitation = await transaction(pool, async (db) => {
      // Serialize the daily quota and creation for this trainer.
      await db.query('SELECT id FROM connect_user WHERE id=$1 FOR UPDATE', [actor]);
      await requireTrainer(db, actor);
      const { rows: [quota] } = await db.query(`SELECT count(*)::int AS total FROM coaching_invitation
        WHERE trainer_id=$1 AND created_at>now()-interval '1 day'`, [actor]);
      if (quota.total >= 30) throw new RequestError(429, 'Daily invitation limit reached.');
      const { rows: [row] } = await db.query(`INSERT INTO coaching_invitation (trainer_id,digest,expires_at)
        VALUES ($1,$2,now()+interval '48 hours') RETURNING id,expires_at`, [actor, digest(code)]);
      return row;
    });
    res.status(201).json({ ...invitation, code });
  });
  routes.delete('/invitations/:id', async (req, res) => {
    const id = uuid.parse(req.params.id);
    await transaction(pool, async (db) => {
      await requireTrainer(db, res.locals.actor);
      await db.query(`UPDATE coaching_invitation SET revoked_at=now() WHERE id=$1 AND trainer_id=$2
        AND consumed_by IS NULL AND revoked_at IS NULL`, [id, res.locals.actor]);
    });
    res.sendStatus(204);
  });
  routes.post('/invitations/accept', async (req, res) => {
    const code = z.string().trim().regex(/^[A-Za-z0-9_-]{22}$/).parse(req.body?.code);
    const actor: string = res.locals.actor;
    const conversation = await transaction(pool, async (db) => {
      const hashed = digest(code);
      const { rows: [owner] } = await db.query('SELECT trainer_id FROM coaching_invitation WHERE digest=$1', [hashed]);
      if (!owner || owner.trainer_id === actor) throw new RequestError(404, 'Invitation unavailable or expired.');
      const trainer = owner.trainer_id as string;
      await requireTrainer(db, trainer);
      const { rows: [invitation] } = await db.query(`SELECT id, consumed_by FROM coaching_invitation WHERE digest=$1
        AND revoked_at IS NULL AND expires_at>now() FOR UPDATE`, [hashed]);
      if (!invitation || (invitation.consumed_by && invitation.consumed_by !== actor)) {
        throw new RequestError(404, 'Invitation unavailable or expired.');
      }
      await db.query("SELECT pg_advisory_xact_lock(hashtextextended($1,0))", [[trainer, actor].sort().join(':')]);
      const block = await db.query(`SELECT 1 FROM coaching_block WHERE (user_id=$1 AND blocked_id=$2)
        OR (user_id=$2 AND blocked_id=$1)`, [trainer, actor]);
      if (block.rowCount) throw new RequestError(404, 'Invitation unavailable or expired.');
      const { rows: [existing] } = await db.query(`SELECT c.id FROM coaching_relationship r
        JOIN conversation c ON c.relationship_id=r.id WHERE r.trainer_id=$1 AND r.client_id=$2 AND r.ended_at IS NULL`,
        [trainer, actor]);
      if (invitation.consumed_by) {
        if (existing) return existing.id;
        throw new RequestError(404, 'Invitation has already been used.');
      }
      await db.query('UPDATE coaching_invitation SET consumed_by=$2 WHERE id=$1', [invitation.id, actor]);
      if (existing) return existing.id;
      const { rows: [relationship] } = await db.query(`INSERT INTO coaching_relationship (trainer_id,client_id)
        VALUES ($1,$2) RETURNING id`, [trainer, actor]);
      const { rows: [created] } = await db.query('INSERT INTO conversation (relationship_id) VALUES ($1) RETURNING id', [relationship.id]);
      await db.query('INSERT INTO conversation_member (conversation_id,user_id) VALUES ($1,$2),($1,$3)', [created.id, trainer, actor]);
      await db.query("INSERT INTO connect_audit (actor_id,action,target_id) VALUES ($1,'relationship.accept',$2)", [actor, relationship.id]);
      await notify(db, trainer, actor);
      return created.id;
    });
    res.json({ conversation_id: conversation });
  });
  routes.get('/relationships', async (_req, res) => {
    const { rows } = await pool.query(`SELECT r.id,r.started_at,r.ended_at,c.id AS conversation_id,
        NULLIF(u.name,'') AS peer_name, (r.trainer_id<>$1) AS peer_trainer, photo.revision AS peer_photo_revision
      FROM coaching_relationship r JOIN conversation c ON c.relationship_id=r.id
      JOIN connect_user u ON u.id=CASE WHEN r.trainer_id=$1 THEN r.client_id ELSE r.trainer_id END
      LEFT JOIN profile_photo photo ON photo.user_id=u.id AND r.ended_at IS NULL
      WHERE r.trainer_id=$1 OR r.client_id=$1
      ORDER BY (r.ended_at IS NOT NULL),r.started_at DESC LIMIT 200`, [res.locals.actor]);
    res.json(rows);
  });
  routes.post('/relationships/:id/:action', async (req, res) => {
    const id = uuid.parse(req.params.id);
    const action = z.enum(['end', 'block', 'report']).parse(req.params.action);
    const actor: string = res.locals.actor;
    await transaction(pool, async (db) => {
      const { rows: [row] } = await db.query(`SELECT trainer_id,client_id FROM coaching_relationship
        WHERE id=$1 AND (trainer_id=$2 OR client_id=$2)`, [id, actor]);
      if (!row) throw new RequestError(404, 'Coaching relationship unavailable.');
      const peer = row.trainer_id === actor ? row.client_id : row.trainer_id;
      await db.query("SELECT pg_advisory_xact_lock(hashtextextended($1,0))", [[actor, peer].sort().join(':')]);
      if (action === 'block') {
        await db.query('INSERT INTO coaching_block (user_id,blocked_id) VALUES ($1,$2) ON CONFLICT DO NOTHING', [actor, peer]);
        await db.query(`UPDATE coaching_relationship SET ended_at=now() WHERE ended_at IS NULL AND
          ((trainer_id=$1 AND client_id=$2) OR (trainer_id=$2 AND client_id=$1))`, [actor, peer]);
      }
      if (action === 'end') await db.query('UPDATE coaching_relationship SET ended_at=now() WHERE id=$1 AND ended_at IS NULL', [id]);
      await db.query('INSERT INTO connect_audit (actor_id,action,target_id) VALUES ($1,$2,$3)', [actor, `relationship.${action}`, id]);
      if (action !== 'report') await notify(db, actor, peer);
    });
    res.sendStatus(204);
  });
  return routes;
}
