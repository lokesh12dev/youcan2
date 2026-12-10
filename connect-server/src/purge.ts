import { openPool } from './db.ts';
import { purgeRetained } from './retention.ts';

const apply = process.argv.includes('--apply');
const days = Number(process.env.YOUCAN_RETENTION_DAYS ?? 730);
const pool = openPool();
try {
  const result = await purgeRetained(pool, { days, apply });
  console.info(JSON.stringify(result));
  if (!apply) console.info('Dry run. Re-run with --apply after the retention policy is approved.');
} finally {
  await pool.end();
}
