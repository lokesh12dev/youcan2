import { rm } from 'node:fs/promises';
import { join } from 'node:path';
import { Router } from 'express';
import type { Pool } from 'pg';
import { z } from 'zod';
import { RequestError } from './contracts.ts';
import { transaction } from './db.ts';

const deletion = z.object({ confirm: z.literal('DELETE') });

/**
 * Self-service account deletion.
 *
 * Personal content is erased or anonymized; conversation structure, the other
 * participant's messages and the audit trail are retained so a coach's records
 * do not disappear. The policy is documented in docs/youcan-account-deletion.md.
 */
export function accountRoutes(pool: Pool, attachments: string) {
  const routes = Router();

  routes.delete('/me', async (req, res) => {
    const actor: string = res.locals.actor;
    deletion.parse(req.body);

    const files = await transaction(pool, async (db) => {
      const { rows: [user] } = await db.query(
        'SELECT id, deleted_at FROM connect_user WHERE id=$1 FOR UPDATE', [actor],
      );
      if (!user) throw new RequestError(404, 'Account not found.');
      if (user.deleted_at) return [];

      await db.query(`UPDATE coaching_relationship SET ended_at=now()
        WHERE ended_at IS NULL AND (trainer_id=$1 OR client_id=$1)`, [actor]);
      await db.query(`UPDATE coaching_invitation SET revoked_at=now()
        WHERE trainer_id=$1 AND consumed_by IS NULL AND revoked_at IS NULL`, [actor]);
      await db.query('DELETE FROM connect_device WHERE user_id=$1', [actor]);
      await db.query('DELETE FROM push_delivery WHERE user_id=$1', [actor]);
      await db.query('DELETE FROM profile_photo WHERE user_id=$1', [actor]);
      await db.query('DELETE FROM message_reaction WHERE user_id=$1', [actor]);
      await db.query('DELETE FROM hidden_message WHERE user_id=$1', [actor]);
      await db.query('DELETE FROM coaching_response WHERE user_id=$1', [actor]);
      await db.query('DELETE FROM coaching_block WHERE user_id=$1 OR blocked_id=$1', [actor]);

      const { rows: owned } = await db.query('SELECT id FROM attachment WHERE owner_id=$1', [actor]);
      await db.query('UPDATE message SET attachment_id=NULL WHERE attachment_id IN (SELECT id FROM attachment WHERE owner_id=$1)', [actor]);
      await db.query('DELETE FROM attachment WHERE owner_id=$1', [actor]);

      await db.query(`UPDATE message SET deleted_at=COALESCE(deleted_at, now()), body='', payload='{}'
        WHERE sender_id=$1`, [actor]);
      await db.query(`UPDATE trainer_profile SET bio='', qualifications='', specialties='', languages='',
        availability='', revoked_at=now() WHERE user_id=$1`, [actor]);
      await db.query(`INSERT INTO connect_audit (actor_id, action, target_id) VALUES ($1, 'account.deleted', $1)`, [actor]);
      await db.query(`UPDATE connect_user SET name='Deleted account', deleted_at=now() WHERE id=$1`, [actor]);
      return owned.map((row) => row.id as string);
    });

    for (const id of files) {
      await Promise.all([
        rm(join(attachments, id), { force: true }),
        rm(join(attachments, `${id}.thumbnail`), { force: true }),
      ]).catch(() => {});
    }
    res.sendStatus(204);
  });

  return routes;
}
