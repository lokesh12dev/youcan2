import assert from 'node:assert/strict';
import { generateKeyPairSync, randomUUID, sign } from 'node:crypto';
import { once } from 'node:events';
import { mkdtemp, rm, stat, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { test } from 'node:test';
import { createConnectServer } from '../src/app.ts';
import { clerkAuthentication } from '../src/auth.ts';
import { openPool } from '../src/db.ts';

const issuer = 'https://youcan-fixture.clerk.accounts.dev';
const { publicKey, privateKey } = generateKeyPairSync('rsa', { modulusLength: 2048 });
const jwtKey = publicKey.export({ format: 'pem', type: 'spki' }).toString();
const encode = (value: unknown) => Buffer.from(JSON.stringify(value)).toString('base64url');
const token = (subject: string) => {
  const body = `${encode({ alg: 'RS256', typ: 'JWT', cat: 'cl_B7d4PD111AAA' })}.${encode({
    iss: issuer, sub: subject, sid: `sess_${subject}`, sts: 'active',
    iat: Math.floor(Date.now() / 1000) - 1, nbf: Math.floor(Date.now() / 1000) - 1,
    exp: Math.floor(Date.now() / 1000) + 900,
  })}`;
  return `${body}.${sign('RSA-SHA256', Buffer.from(body), privateKey).toString('base64url')}`;
};

test('self-deletion erases personal content, keeps the counterpart records and revokes the account',
  { skip: !process.env.DATABASE_URL, timeout: 30000 }, async (t) => {
    const pool = openPool();
    const directory = await mkdtemp(join(tmpdir(), 'youcan-deletion-test-'));
    const app = createConnectServer({
      pool, origins: ['https://youcan.example'], attachments: directory,
      authenticate: clerkAuthentication(issuer, { jwtKey }, ['https://youcan.example']),
    });
    app.server.listen(0, '127.0.0.1');
    t.after(async () => {
      app.closeRealtime();
      await new Promise<void>((resolve) => app.server.close(() => resolve()));
      await pool.end();
      await rm(directory, { force: true, recursive: true });
    });
    await once(app.server, 'listening');
    const address = app.server.address();
    assert(address && typeof address !== 'string');
    const origin = `http://127.0.0.1:${address.port}`;

    const clientSubject = `user_${randomUUID()}`;
    const trainerSubject = `user_${randomUUID()}`;
    const { rows: [client] } = await pool.query(
      'INSERT INTO connect_user (clerk_id,name) VALUES ($1,$2) RETURNING id', [clientSubject, 'Client Fixture']);
    const { rows: [trainer] } = await pool.query(
      'INSERT INTO connect_user (clerk_id,name) VALUES ($1,$2) RETURNING id', [trainerSubject, 'Trainer Fixture']);
    await pool.query('INSERT INTO trainer_profile (user_id,bio) VALUES ($1,$2)', [trainer.id, 'Coach']);
    const { rows: [relationship] } = await pool.query(
      'INSERT INTO coaching_relationship (trainer_id,client_id) VALUES ($1,$2) RETURNING id', [trainer.id, client.id]);
    const { rows: [conversation] } = await pool.query(
      'INSERT INTO conversation (relationship_id) VALUES ($1) RETURNING id', [relationship.id]);
    await pool.query('INSERT INTO conversation_member (conversation_id,user_id) VALUES ($1,$2),($1,$3)',
      [conversation.id, trainer.id, client.id]);
    const { rows: [trainerMessage] } = await pool.query(
      `INSERT INTO message (conversation_id,sender_id,client_id,sequence,kind,body)
       VALUES ($1,$2,$3,1,'text',$4) RETURNING id`,
      [conversation.id, trainer.id, randomUUID(), 'Keep this message']);
    const { rows: [clientMessage] } = await pool.query(
      `INSERT INTO message (conversation_id,sender_id,client_id,sequence,kind,body)
       VALUES ($1,$2,$3,2,'text',$4) RETURNING id`,
      [conversation.id, client.id, randomUUID(), 'Erase this message']);
    const attachment = randomUUID();
    await pool.query(
      `INSERT INTO attachment (id,conversation_id,owner_id,filename,mime,size_bytes)
       VALUES ($1,$2,$3,'note.txt','text/plain',4)`, [attachment, conversation.id, client.id]);
    await pool.query(
      `INSERT INTO message (conversation_id,sender_id,client_id,sequence,kind,body,attachment_id)
       VALUES ($1,$2,$3,3,'attachment','',$4)`,
      [conversation.id, client.id, randomUUID(), attachment]);
    await writeFile(join(directory, attachment), 'data');
    await pool.query(`INSERT INTO connect_device (token,user_id,installation) VALUES ('fixture-token',$1,$2)`,
      [client.id, randomUUID()]);
    await pool.query('INSERT INTO profile_photo (user_id,image) VALUES ($1,$2)', [client.id, Buffer.from('photo')]);
    await pool.query(`INSERT INTO message_reaction (message_id,user_id,emoji) VALUES ($1,$2,'ok')`,
      [trainerMessage.id, client.id]);
    await pool.query('INSERT INTO hidden_message (message_id,user_id) VALUES ($1,$2)', [trainerMessage.id, client.id]);

    const clientToken = token(clientSubject);
    const trainerToken = token(trainerSubject);
    const remove = (body: unknown) => fetch(`${origin}/v1/me`, {
      method: 'DELETE',
      headers: { Authorization: `Bearer ${clientToken}`, 'Content-Type': 'application/json' },
      body: JSON.stringify(body),
    });

    assert.equal((await remove({ confirm: 'delete' })).status, 400);
    assert.equal((await pool.query('SELECT deleted_at FROM connect_user WHERE id=$1', [client.id])).rows[0].deleted_at, null);

    assert.equal((await remove({ confirm: 'DELETE' })).status, 204);

    const { rows: [tombstone] } = await pool.query('SELECT name,deleted_at FROM connect_user WHERE id=$1', [client.id]);
    assert.equal(tombstone.name, 'Deleted account');
    assert(tombstone.deleted_at);

    const { rows: [savedRelationship] } = await pool.query(
      'SELECT ended_at FROM coaching_relationship WHERE id=$1', [relationship.id]);
    assert(savedRelationship.ended_at);
    assert.equal((await pool.query('SELECT 1 FROM attachment WHERE owner_id=$1', [client.id])).rowCount, 0);
    await assert.rejects(stat(join(directory, attachment)));

    const { rows: [erased] } = await pool.query('SELECT body,payload,deleted_at FROM message WHERE id=$1', [clientMessage.id]);
    assert.equal(erased.body, '');
    assert.deepEqual(erased.payload, {});
    assert(erased.deleted_at);
    const { rows: [kept] } = await pool.query('SELECT body,deleted_at FROM message WHERE id=$1', [trainerMessage.id]);
    assert.equal(kept.body, 'Keep this message');
    assert.equal(kept.deleted_at, null);

    for (const table of ['connect_device', 'profile_photo', 'message_reaction', 'hidden_message']) {
      assert.equal((await pool.query(`SELECT 1 FROM ${table} WHERE user_id=$1`, [client.id])).rowCount, 0, table);
    }

    const revoked = await fetch(`${origin}/v1/me`, { headers: { Authorization: `Bearer ${clientToken}` } });
    assert.equal(revoked.status, 401);
    const trainerStillWorks = await fetch(`${origin}/v1/conversations`, { headers: { Authorization: `Bearer ${trainerToken}` } });
    assert.equal(trainerStillWorks.status, 200);
    // The relationship ended, so it is no longer an active conversation, but
    // its database history and the trainer's own message remain.
    assert.ok(Array.isArray(await trainerStillWorks.json()));
  });
