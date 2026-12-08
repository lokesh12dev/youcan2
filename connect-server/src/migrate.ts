import { readdir, readFile } from 'node:fs/promises';
import { openPool, transaction } from './db.ts';

const pool = openPool();
try {
  await transaction(pool, async (db) => {
    await db.query("SELECT pg_advisory_xact_lock(hashtext('youcan-connect-migrations'))");
    await db.query('CREATE TABLE IF NOT EXISTS connect_migration (name text PRIMARY KEY, applied_at timestamptz NOT NULL DEFAULT now())');
    const directory = new URL('../sql/', import.meta.url);
    for (const name of (await readdir(directory)).filter((file) => /^\d+_.+\.sql$/.test(file)).sort()) {
      if ((await db.query('SELECT 1 FROM connect_migration WHERE name=$1', [name])).rowCount) continue;
      await db.query(await readFile(new URL(name, directory), 'utf8'));
      await db.query('INSERT INTO connect_migration (name) VALUES ($1)', [name]);
      console.info(`Applied ${name}`);
    }
  });
} finally {
  await pool.end();
}
