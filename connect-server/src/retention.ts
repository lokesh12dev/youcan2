import type { Pool } from 'pg';

/** Tables whose operational rows expire under the approved retention policy. */
const targets = [
  ['connect_audit', 'created_at'],
  ['push_delivery', 'due_at'],
  ['external_event', 'received_at'],
  ['appointment', 'ends_at'],
  ['connect_call', 'expires_at'],
] as const;

/**
 * Deletes expired operational metadata. It is a dry run unless [apply] is
 * true, because the retention periods still require owner approval.
 */
export async function purgeRetained(pool: Pool, options: { days: number; apply: boolean }) {
  const { days, apply } = options;
  if (!Number.isInteger(days) || days < 30) throw new Error('Retention must be a whole number of at least 30 days.');
  const cutoff = new Date(Date.now() - days * 86_400_000);
  const counts: Record<string, number> = {};
  const client = await pool.connect();
  try {
    await client.query('BEGIN');
    for (const [table, column] of targets) {
      const { rows: [row] } = await client.query(
        `SELECT count(*)::int AS total FROM ${table} WHERE ${column} < $1`, [cutoff]);
      counts[table] = row.total;
      if (apply && row.total > 0) await client.query(`DELETE FROM ${table} WHERE ${column} < $1`, [cutoff]);
    }
    await client.query(apply ? 'COMMIT' : 'ROLLBACK');
  } catch (error) {
    await client.query('ROLLBACK').catch(() => {});
    throw error;
  } finally {
    client.release();
  }
  return { apply, cutoff: cutoff.toISOString(), counts };
}
