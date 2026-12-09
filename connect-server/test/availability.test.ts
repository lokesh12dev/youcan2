import assert from 'node:assert/strict';
import { generateKeyPairSync, randomUUID, sign } from 'node:crypto';
import { once } from 'node:events';
import { mkdtemp, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { test } from 'node:test';
import { createConnectServer } from '../src/app.ts';
import { clerkAuthentication } from '../src/auth.ts';
import { zonedToUtc } from '../src/availability.ts';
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

test('time-zone conversion respects daylight saving',
  { skip: !process.env.DATABASE_URL }, () => {
    const winter = zonedToUtc(2026, 1, 15, 9 * 60, 'America/New_York');
    const summer = zonedToUtc(2026, 7, 15, 9 * 60, 'America/New_York');
    assert.equal(winter.toISOString(), '2026-01-15T14:00:00.000Z');
    assert.equal(summer.toISOString(), '2026-07-15T13:00:00.000Z');
    const india = zonedToUtc(2026, 7, 15, 9 * 60, 'Asia/Kolkata');
    assert.equal(india.toISOString(), '2026-07-15T03:30:00.000Z');
  });

test('structured availability drives bookable slots and server-side booking limits',
  { skip: !process.env.DATABASE_URL, timeout: 30000 }, async (t) => {
    const pool = openPool();
    const directory = await mkdtemp(join(tmpdir(), 'youcan-availability-test-'));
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

    const trainerSubject = `user_${randomUUID()}`;
    const clientSubject = `user_${randomUUID()}`;
    const { rows: [trainer] } = await pool.query(
      'INSERT INTO connect_user (clerk_id,name) VALUES ($1,$2) RETURNING id', [trainerSubject, 'Trainer Fixture']);
    const { rows: [client] } = await pool.query(
      'INSERT INTO connect_user (clerk_id,name) VALUES ($1,$2) RETURNING id', [clientSubject, 'Client Fixture']);
    await pool.query('INSERT INTO trainer_profile (user_id,verified_at) VALUES ($1,now())', [trainer.id]);
    const { rows: [relationship] } = await pool.query(
      'INSERT INTO coaching_relationship (trainer_id,client_id) VALUES ($1,$2) RETURNING id', [trainer.id, client.id]);
    const { rows: [conversation] } = await pool.query(
      'INSERT INTO conversation (relationship_id) VALUES ($1) RETURNING id', [relationship.id]);
    await pool.query('INSERT INTO conversation_member (conversation_id,user_id) VALUES ($1,$2),($1,$3)',
      [conversation.id, trainer.id, client.id]);

    const trainerToken = token(trainerSubject);
    const clientToken = token(clientSubject);
    async function request(jwt: string, method: string, path: string, status: number, body?: unknown) {
      const response = await fetch(`${origin}/v1${path}`, {
        method, headers: { Authorization: `Bearer ${jwt}`, 'Content-Type': 'application/json' },
        body: body === undefined ? undefined : JSON.stringify(body),
      });
      assert.equal(response.status, status, `${method} ${path}: ${await response.clone().text()}`);
      return status === 204 ? null : response.json();
    }

    const nextMonday = new Date();
    nextMonday.setUTCDate(nextMonday.getUTCDate() + ((8 - nextMonday.getUTCDay()) % 7 || 7));
    const monday = nextMonday.toISOString().slice(0, 10);
    const blocked = new Date(`${monday}T00:00:00Z`);
    blocked.setUTCDate(blocked.getUTCDate() + 2);
    const blockedDay = blocked.toISOString().slice(0, 10);

    const weekly = [1, 2, 3, 4, 5].map((weekday) => ({ weekday, start: 540, end: 720 }));
    await request(trainerToken, 'PUT', '/trainer/availability', 204, {
      timezone: 'Asia/Kolkata', appointmentMinutes: 45, appointmentBuffer: 10,
      windows: weekly, exceptions: [{ day: blockedDay }],
    });
    const saved = await request(trainerToken, 'GET', '/trainer/availability', 200);
    assert.equal(saved.timezone, 'Asia/Kolkata');
    assert.equal(saved.windows.length, 5);
    assert.equal(saved.exceptions[0].day, blockedDay);

    await request(trainerToken, 'PUT', '/trainer/availability', 400, {
      timezone: 'Asia/Kolkata', appointmentMinutes: 45, appointmentBuffer: 10,
      windows: [{ weekday: 1, start: 540, end: 720 }, { weekday: 1, start: 600, end: 780 }], exceptions: [],
    });
    await request(trainerToken, 'PUT', '/trainer/availability', 400, {
      timezone: 'Mars/Olympus', appointmentMinutes: 45, appointmentBuffer: 10, windows: [], exceptions: [],
    });

    const slots = await request(clientToken, 'GET', `/conversations/${conversation.id}/availability?from=${monday}&days=7`, 200);
    assert.equal(slots.minutes, 45);
    assert(slots.slots.length > 0);
    assert(slots.slots.every((slot: { start: string }) => !slot.start.startsWith(blockedDay)));
    const first = slots.slots[0];

    const created = await request(clientToken, 'POST', '/appointments', 201, {
      conversation: conversation.id, start: first.start, minutes: 45,
    });
    assert(created.id);

    const outside = new Date(first.start);
    outside.setUTCHours(outside.getUTCHours() + 4, 0, 0, 0);
    await request(clientToken, 'POST', '/appointments', 409, {
      conversation: conversation.id, start: outside.toISOString(), minutes: 45,
    });
    await request(clientToken, 'POST', '/appointments', 400, {
      conversation: conversation.id, start: first.start, minutes: 30,
    });
    await request(trainerToken, 'POST', `/appointments/${created.id}/confirm`, 204, { version: 1 });
    const rescheduled = new Date(first.start);
    rescheduled.setUTCDate(rescheduled.getUTCDate() + 1);
    rescheduled.setUTCHours(1, 0, 0, 0);
    await request(clientToken, 'POST', `/appointments/${created.id}/reschedule`, 409,
      { version: 2, start: rescheduled.toISOString(), minutes: 45 });
  });
