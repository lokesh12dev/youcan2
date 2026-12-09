import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { test } from 'node:test';
import { openPool } from '../src/db.ts';
import { purgeRetained } from '../src/retention.ts';

test('retention purge is a dry run by default and only deletes expired audit rows when applied',
  { skip: !process.env.DATABASE_URL, timeout: 20000 }, async (t) => {
    const pool = openPool();
    const oldId = randomUUID();
    const freshId = randomUUID();
    t.after(async () => {
      await pool.query('DELETE FROM connect_audit WHERE target_id IN ($1,$2)', [oldId, freshId]);
      await pool.end();
    });
    const insert = (id: string, day: string) => pool.query(
      `INSERT INTO connect_audit (actor_id,action,target_id,created_at) VALUES (NULL,'retention.test',$1,$2)`,
      [id, day]);
    await insert(oldId, '2000-01-01T00:00:00Z');
    await insert(freshId, new Date().toISOString());

    const dry = await purgeRetained(pool, { days: 30, apply: false });
    assert.equal(dry.apply, false);
    assert.ok(dry.counts.connect_audit >= 1);
    assert.equal((await pool.query('SELECT 1 FROM connect_audit WHERE target_id=$1', [oldId])).rowCount, 1);

    const applied = await purgeRetained(pool, { days: 30, apply: true });
    assert.equal(applied.apply, true);
    assert.equal((await pool.query('SELECT 1 FROM connect_audit WHERE target_id=$1', [oldId])).rowCount, 0);
    assert.equal((await pool.query('SELECT 1 FROM connect_audit WHERE target_id=$1', [freshId])).rowCount, 1);
    await assert.rejects(purgeRetained(pool, { days: 1, apply: false }));
  });
