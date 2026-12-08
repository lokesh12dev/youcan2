import { openPool, transaction } from './db.ts';
import { notify } from './native.ts';

const [action, clerkId] = process.argv.slice(2);
if (action !== 'pending' && (!['approve', 'revoke'].includes(action) || !/^user_[a-zA-Z0-9]+$/.test(clerkId ?? ''))) {
  throw new Error('Usage: npm run trainer -- pending | approve|revoke user_<Clerk user ID>');
}
const pool = openPool();
try {
  if (action === 'pending') {
    const { rows } = await pool.query(`SELECT u.clerk_id, u.name, p.qualifications, p.review_requested_at
      FROM trainer_profile p JOIN connect_user u ON u.id=p.user_id
      WHERE p.verified_at IS NULL AND p.revoked_at IS NULL AND p.review_requested_at IS NOT NULL
      ORDER BY p.review_requested_at LIMIT 100`);
    console.log(JSON.stringify(rows, null, 2));
  } else {
    await transaction(pool, async (db) => {
      const { rows: [user] } = await db.query('SELECT id FROM connect_user WHERE clerk_id=$1 FOR UPDATE', [clerkId]);
      if (!user) throw new Error('This Clerk user has not yet opened YouCan Connect');
      if (action === 'approve') {
        await db.query(`INSERT INTO trainer_profile (user_id, verified_at) VALUES ($1, now())
          ON CONFLICT (user_id) DO UPDATE SET verified_at=now(), revoked_at=NULL`, [user.id]);
      } else {
        await db.query('UPDATE trainer_profile SET revoked_at=now() WHERE user_id=$1', [user.id]);
        await db.query('UPDATE coaching_invitation SET revoked_at=now() WHERE trainer_id=$1 AND consumed_by IS NULL AND revoked_at IS NULL', [user.id]);
        const { rows } = await db.query(`UPDATE coaching_relationship SET ended_at=now() WHERE trainer_id=$1 AND ended_at IS NULL
          RETURNING client_id`, [user.id]);
        for (const row of rows) await notify(db, row.client_id);
      }
      await notify(db, user.id);
      await db.query('INSERT INTO connect_audit (action, target_id) VALUES ($1, $2)', [`trainer.${action}`, user.id]);
    });
    console.info(`Trainer access ${action === 'approve' ? 'approved' : 'revoked'}.`);
  }
} finally {
  await pool.end();
}
