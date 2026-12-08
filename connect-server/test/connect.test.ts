import assert from 'node:assert/strict';
import { createHash, createHmac, generateKeyPairSync, randomUUID, sign } from 'node:crypto';
import { once } from 'node:events';
import { mkdtemp, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { test } from 'node:test';
import { clerkAuthentication } from '../src/auth.ts';
import { RoomServiceClient, TokenVerifier } from 'livekit-server-sdk';
import sharp from 'sharp';
import { WebSocket } from 'ws';
import { createConnectServer } from '../src/app.ts';
import { openPool } from '../src/db.ts';

const issuer = 'https://youcan-fixture.clerk.accounts.dev';
const { publicKey, privateKey } = generateKeyPairSync('rsa', { modulusLength: 2048 });
const jwtKey = publicKey.export({ format: 'pem', type: 'spki' }).toString();
const encode = (value: unknown) => Buffer.from(JSON.stringify(value)).toString('base64url');
const token = (subject: string, expires = Math.floor(Date.now() / 1000) + 900) => {
  const body = `${encode({ alg: 'RS256', typ: 'JWT', cat: 'cl_B7d4PD111AAA' })}.${encode({
    iss: issuer, sub: subject, sid: `sess_${subject}`, sts: 'active',
    iat: Math.floor(Date.now() / 1000) - 1, nbf: Math.floor(Date.now() / 1000) - 1, exp: expires,
  })}`;
  return `${body}.${sign('RSA-SHA256', Buffer.from(body), privateKey).toString('base64url')}`;
};

test('three signed identities: native realtime, durable history, idempotency, receipts, media, coaching, and revocation',
  { skip: !process.env.DATABASE_URL, timeout: 30000 }, async (t) => {
    const pool = openPool();
    const directory = await mkdtemp(join(tmpdir(), 'youcan-connect-test-'));
    const session = 'openwa-fixture';
    const whatsappChat = '10001@c.us';
    const secret = randomUUID();
    const ws = new Set<WebSocket>();
    const { LIVEKIT_URL: url, LIVEKIT_API_KEY: key, LIVEKIT_API_SECRET: apiSecret } = process.env;
    const livekit = url && key && apiSecret ? { url, key, secret: apiSecret } : undefined;
    const app = createConnectServer({
      pool, origins: ['https://youcan.example'], attachments: directory,
      authenticate: clerkAuthentication(issuer, { jwtKey }, ['https://youcan.example']),
      livekit,
      webhook: { secret, session, chats: new Set([whatsappChat]) },
    });
    app.server.listen(0, '127.0.0.1');
    t.after(async () => {
      for (const socket of ws) socket.terminate();
      app.closeRealtime();
      await new Promise<void>((resolve) => app.server.close(() => resolve()));
      await pool.end();
      await rm(directory, { force: true, recursive: true });
    });
    await once(app.server, 'listening');
    const address = app.server.address();
    assert(address && typeof address !== 'string');
    const origin = `http://127.0.0.1:${address.port}`;
    const clientId = `user_${randomUUID()}`;
    const trainerId = `user_${randomUUID()}`;
    const outsiderId = `user_${randomUUID()}`;
    const client = token(clientId);
    const trainer = token(trainerId);
    const outsider = token(outsiderId);
    const webWithNativeToken = await fetch(`${origin}/v1/me`, {
      headers: { Origin: 'https://youcan.example', Authorization: `Bearer ${client}` },
    });
    assert.equal(webWithNativeToken.status, 401);
    async function request(jwt: string, method: string, path: string, status: number, body?: unknown) {
      const response = await fetch(`${origin}/v1${path}`, {
        method, headers: { Authorization: `Bearer ${jwt}`, 'Content-Type': 'application/json' },
        body: body === undefined ? undefined : JSON.stringify(body),
      });
      assert.equal(response.status, status, `${method} ${path}: ${response.status !== status ? await response.text() : ''}`);
      return status === 204 ? null : response.json();
    }
    async function connection(jwt: string) {
      const socket = new WebSocket(`${origin.replace('http', 'ws')}/v1/realtime`);
      ws.add(socket);
      await once(socket, 'open');
      const ready = once(socket, 'message', { signal: AbortSignal.timeout(2500) });
      socket.send(jwt);
      assert.equal(String((await ready)[0]), 'ready');
      return socket;
    }
    await request(token(clientId, Math.floor(Date.now() / 1000) - 60), 'GET', '/me', 401);
    await request(client, 'PUT', '/me', 204, { name: 'Client A', preference: 'trainer' });
    const identity = await request(client, 'GET', '/me', 200);
    assert.equal(identity.trainer, false);
    await request(client, 'POST', '/invitations', 403);
    await request(client, 'POST', '/trainer/application', 204, { qualifications: 'Test qualification' });
    assert.equal((await request(client, 'GET', '/me', 200)).trainer_review, 'pending');
    await request(client, 'POST', '/trainer/application', 409, { qualifications: 'Duplicate review' });
    await request(client, 'POST', '/invitations', 403);
    await request(trainer, 'PUT', '/me', 204, { name: 'Trainer B', preference: 'trainer' });
    const coach = await request(trainer, 'GET', '/me', 200);
    await pool.query('INSERT INTO trainer_profile (user_id,verified_at) VALUES ($1,now())', [coach.id]);
    const invitation = await request(trainer, 'POST', '/invitations', 201);
    const joined = await request(client, 'POST', '/invitations/accept', 200, { code: invitation.code });
    const room = joined.conversation_id;
    const history = `/conversations/${room}/messages`;
    const events = `/conversations/${room}/events`;
    const relationship = (await request(trainer, 'GET', '/relationships', 200))[0].id;
    await request(outsider, 'POST', '/invitations/accept', 404, { code: invitation.code });
    await request(outsider, 'GET', history, 404);
    await request(outsider, 'GET', `${events}?after=0`, 404);
    const trainerSocket = await connection(trainer);
    const outsiderSocket = await connection(outsider);
    const clientSocket = await connection(client);
    let outsiderEvents = 0;
    outsiderSocket.on('message', () => outsiderEvents++);
    const start = performance.now();
    const wake = once(trainerSocket, 'message', { signal: AbortSignal.timeout(2500) });
    const body = { clientId: randomUUID(), kind: 'text', body: 'வணக்கம் 💪\nTwo-account test' };
    const message = await request(client, 'POST', history, 201, body);
    assert.equal(String((await wake)[0]), 'changed');
    const recovered = await request(trainer, 'GET', `${events}?after=0`, 200);
    t.diagnostic(`Local send → WebSocket notice → authorized catch-up: ${(performance.now() - start).toFixed(1)} ms`);
    assert.equal(message.status, 'sent');
    assert.equal(recovered.messages[0].body, body.body);
    const typing = once(trainerSocket, 'message', { signal: AbortSignal.timeout(2500) });
    outsiderSocket.send(JSON.stringify({ room, state: 'viewing' }));
    clientSocket.send(JSON.stringify({ room, state: 'typing' }));
    assert.deepEqual(JSON.parse(String((await typing)[0])), { room, state: 'typing' });
    const repeat = await Promise.all(Array.from({ length: 5 }, () => request(client, 'POST', history, 200, body)));
    assert(repeat.every((row) => row.id === message.id));
    assert.equal((await request(client, 'GET', history, 200)).messages.length, 1);
    await request(trainer, 'POST', `/conversations/${room}/receipts`, 204, { kind: 'delivered', through: message.sequence });
    assert.equal((await request(client, 'GET', history, 200)).messages[0].status, 'delivered');
    await request(trainer, 'POST', `/conversations/${room}/receipts`, 204, { kind: 'read', through: message.sequence });
    assert.equal((await request(client, 'GET', history, 200)).messages[0].status, 'read');
    const reply = await request(trainer, 'POST', history, 201, { clientId: randomUUID(), kind: 'text', body: 'Reply', replyTo: message.id });
    await request(client, 'POST', `${history}/${reply.id}/edit`, 403, { body: 'Invalid edit' });
    const missed = await request(client, 'GET', `${events}?after=${recovered.cursor}`, 200);
    assert(missed.messages.some((row: { id: string }) => row.id === reply.id));
    await request(client, 'POST', `${history}/${reply.id}/react`, 204, { emoji: '👍' });
    assert.equal((await request(trainer, 'GET', history, 200)).messages[0].reactions[0].emoji, '👍');
    await request(outsider, 'POST', `${history}/${reply.id}/pin`, 404);
    await request(client, 'POST', `${history}/${reply.id}/pin`, 204);
    assert.equal((await request(trainer, 'GET', `${events}?after=${missed.cursor}`, 200)).pinned_message_id, reply.id);
    await request(client, 'POST', `${history}/${reply.id}/hide`, 204);
    assert.equal((await request(client, 'GET', history, 200)).messages.length, 1);
    assert.equal((await request(trainer, 'GET', history, 200)).messages.length, 2);
    assert.equal((await request(client, 'GET', history, 200)).pinned_message_id, null);
    await request(client, 'POST', `${history}/${reply.id}/pin`, 404);
    await request(trainer, 'POST', `${history}/${reply.id}/unpin`, 204);
    assert.equal((await request(trainer, 'GET', history, 200)).pinned_message_id, null);

    const workout = { clientId: randomUUID(), kind: 'workout', payload: {
      version: 1, title: 'Strength', exercises: [{ name: 'Push-up', exercise: 'I4hDWkc',
        reps: 10, repsMax: 12, sets: 3, restSeconds: 60, cue: 'Lower under control' }],
    } };
    await request(client, 'POST', history, 403, workout);
    const assignment = await request(trainer, 'POST', history, 201, workout);
    const coaching = `/conversations/${room}/coaching`;
    await request(outsider, 'GET', coaching, 404);
    await request(client, 'PATCH', coaching, 204, { field: 'client_goals', value: 'Practice consistently' });
    await request(trainer, 'PATCH', coaching, 204, { field: 'trainer_notes', value: 'Private coaching note' });
    await request(client, 'PATCH', coaching, 403, { field: 'trainer_notes', value: 'Unauthorized' });
    const clientCoaching = await request(client, 'GET', coaching, 200);
    assert.equal(clientCoaching.trainer_notes, null);
    assert.deepEqual(clientCoaching.history.map((row: { id: string }) => row.id), [assignment.id]);
    assert.equal((await request(trainer, 'GET', coaching, 200)).client_goals, 'Practice consistently');
    assert.equal((await request(trainer, 'GET', '/trainer/work', 200)).work[0].message_id, assignment.id);
    await request(client, 'POST', `${history}/${assignment.id}/decision`, 204, { decision: 'accepted' });
    assert.equal((await request(trainer, 'GET', history, 200)).messages[0].decision, 'accepted');

    const photo = await sharp({
      create: { width: 640, height: 480, channels: 3, background: '#ffcaa9' },
    }).png().withMetadata().toBuffer();
    const ownPhoto = `${origin}/v1/me/photo`;
    const peerPhoto = `${origin}/v1/conversations/${room}/peer-photo`;
    assert.equal((await fetch(ownPhoto, { method: 'PUT', body: photo, headers: {
      Authorization: `Bearer ${client}`, 'Content-Type': 'application/octet-stream',
    } })).status, 204);
    const avatar = await fetch(peerPhoto, { headers: { Authorization: `Bearer ${trainer}` } });
    assert.equal(avatar.status, 200);
    assert.equal(avatar.headers.get('cache-control'), 'no-store');
    assert.equal((await sharp(Buffer.from(await avatar.arrayBuffer())).metadata()).width, 256);
    assert.equal((await fetch(peerPhoto, { headers: { Authorization: `Bearer ${outsider}` } })).status, 404);
    const attachment = randomUUID();
    const media = `${origin}/v1/conversations/${room}/attachments/${attachment}`;
    const uploadPhoto = (jwt: string, filename: string) => fetch(`${media}?filename=${filename}`, {
      method: 'PUT', body: photo, headers: { Authorization: `Bearer ${jwt}`, 'Content-Type': 'application/octet-stream' },
    });
    const upload = await uploadPhoto(client, 'photo.png');
    assert.equal(upload.status, 201, upload.status !== 201 ? await upload.text() : '');
    const retry = await uploadPhoto(client, 'renamed.png');
    assert.equal(retry.status, 200);
    assert.equal((await retry.json()).filename, 'photo.png');
    assert.equal((await uploadPhoto(trainer, 'photo.png')).status, 409);
    await request(client, 'POST', history, 201, { clientId: randomUUID(), kind: 'attachment', attachmentId: attachment });
    const bytes = await fetch(media, { headers: { Authorization: `Bearer ${trainer}`, Range: 'bytes=0-7' } });
    assert.equal(bytes.status, 206);
    assert.deepEqual(Buffer.from(await bytes.arrayBuffer()), photo.subarray(0, 8));
    const thumbnail = await fetch(`${media}/thumbnail`, { headers: { Authorization: `Bearer ${trainer}` } });
    assert.equal(thumbnail.status, 200);
    assert.equal((await sharp(Buffer.from(await thumbnail.arrayBuffer())).metadata()).width, 480);
    assert.equal((await fetch(media, { headers: { Authorization: `Bearer ${outsider}` } })).status, 404);
    const invalid = await fetch(`${origin}/v1/conversations/${room}/attachments/${randomUUID()}?filename=invalid.pdf`, {
      method: 'PUT', body: 'invalid media', headers: { Authorization: `Bearer ${client}`, 'Content-Type': 'application/octet-stream' },
    });
    assert.equal(invalid.status, 415);
    assert.equal(outsiderEvents, 0);

    const nutrition = await request(trainer, 'POST', history, 201, { clientId: randomUUID(), kind: 'nutrition_plan',
      payload: { version: 1, title: 'Meal idea', items: [{ food: 'rice', amount: 120, meal: 'lunch' }] } });
    await request(client, 'POST', `${history}/${nutrition.id}/decision`, 204, { decision: 'accepted' });
    await request(client, 'POST', history, 201, { clientId: randomUUID(), kind: 'skin_resource',
      payload: { version: 1, lesson: 'routine_basics', revision: 1 } });
    const starts = new Date(Date.now() + 3600_000).toISOString();
    const time = await request(client, 'POST', '/appointments', 201, { conversation: room, start: starts, minutes: 30 });
    await request(client, 'POST', history, 404, { clientId: randomUUID(), kind: 'appointment_share',
      payload: { version: 1, appointment: randomUUID() } });
    await request(client, 'POST', history, 201, { clientId: randomUUID(), kind: 'appointment_share',
      payload: { version: 1, appointment: time.id } });
    await request(client, 'POST', `/appointments/${time.id}/confirm`, 403, { version: 1 });
    await request(outsider, 'POST', `/appointments/${time.id}/confirm`, 404, { version: 1 });
    await request(trainer, 'POST', `/appointments/${time.id}/confirm`, 204, { version: 1 });
    await request(client, 'POST', '/appointments', 409, {
      conversation: room, start: new Date(Date.parse(starts) + 60_000).toISOString(), minutes: 30,
    });
    assert.equal((await request(trainer, 'GET', '/appointments', 200))[0].status, 'confirmed');

    const callPath = `/conversations/${room}/call`;
    assert.equal((await request(client, 'GET', callPath, 200)).available, !!livekit);
    if (livekit) {
      const caller = await request(client, 'GET', '/me', 200);
      await request(client, 'POST', callPath, 409, { video: false, appointment: time.id });
      await request(client, 'POST', callPath, 204, { video: false });
      const incoming = async (jwt: string) => (await request(jwt, 'GET', '/conversations', 200))
        .find((conversation: { id: string }) => conversation.id === room)?.incoming_call;
      assert.equal(await incoming(trainer), true);
      assert.equal(await incoming(client), false);
      assert.equal(await incoming(outsider), undefined);
      await request(outsider, 'GET', callPath, 404);
      const { call } = await request(trainer, 'GET', callPath, 200);
      const action = `${callPath}/${call.id}`;
      await request(client, 'POST', `${action}/join`, 409);
      await request(client, 'POST', `${action}/accept`, 403);
      await request(trainer, 'POST', `${action}/accept`, 204);
      assert.equal(await incoming(trainer), false);
      await request(outsider, 'POST', `${action}/join`, 404);
      const first = await request(client, 'POST', `${action}/join`, 200);
      const second = await request(trainer, 'POST', `${action}/join`, 200);
      const verifier = new TokenVerifier(livekit.key, livekit.secret);
      const clientGrant = await verifier.verify(first.token);
      const trainerGrant = await verifier.verify(second.token);
      assert.equal(clientGrant.sub, caller.id);
      assert.equal(trainerGrant.sub, coach.id);
      assert.deepEqual(clientGrant.video?.canPublishSources, ['microphone']);
      assert.equal(clientGrant.video?.canPublishData, false);
      assert.equal(clientGrant.video?.room, trainerGrant.video?.room);
      const provider = new RoomServiceClient(livekit.url.replace(/^ws/, 'http'), livekit.key, livekit.secret);
      const [createdRoom] = await provider.listRooms([clientGrant.video!.room!]);
      assert.equal(createdRoom.maxParticipants, 2);
      await request(client, 'POST', `${action}/end`, 204);
      await request(trainer, 'POST', `${action}/join`, 404);
      assert.equal((await request(trainer, 'GET', `${callPath}/history`, 200))[0].outgoing, false);
      await request(outsider, 'GET', `${callPath}/history`, 404);
      t.diagnostic('LiveKit room created, two scoped grants verified, outsider denied, and call ended.');
    }

    await request(trainer, 'POST', `/relationships/${relationship}/end`, 204);
    await request(client, 'GET', history, 404);
    await request(client, 'GET', `${events}?after=0`, 404);
    assert.equal((await fetch(media, { headers: { Authorization: `Bearer ${trainer}` } })).status, 404);
    const webhook = `${origin}/internal/openwa/webhook`;
    const delivery = {
      sessionId: session, event: 'message.received', timestamp: new Date().toISOString(),
      idempotencyKey: randomUUID(), data: { id: 'provider-message-id', chatId: whatsappChat },
    };
    const json = JSON.stringify(delivery);
    const webhookRequest = (body: string, signature: string) => fetch(webhook, {
      method: 'POST', body, headers: { 'Content-Type': 'application/json', 'X-OpenWA-Signature': signature },
    });
    const signature = (raw: string) => `sha256=${createHmac('sha256', secret).update(raw).digest('hex')}`;
    assert.equal((await webhookRequest(json, signature(`${json} `))).status, 401);
    assert.equal((await webhookRequest(json, signature(json))).status, 204);
    const replay = JSON.stringify({ ...delivery, deliveryId: 'different-attempt' });
    assert.equal((await webhookRequest(replay, signature(replay))).status, 204);
    const unapprovedKey = randomUUID();
    const unapproved = JSON.stringify({
      ...delivery, idempotencyKey: unapprovedKey, data: { ...delivery.data, chatId: 'unapproved-chat' },
    });
    assert.equal((await webhookRequest(unapproved, signature(unapproved))).status, 204);
    const result = await pool.query('SELECT count(*)::int AS count FROM external_event WHERE digest=$1',
      [createHash('sha256').update(delivery.idempotencyKey).digest('hex')]);
    assert.equal(result.rows[0].count, 1);
    assert.equal((await pool.query('SELECT 1 FROM external_event WHERE digest=$1',
      [createHash('sha256').update(unapprovedKey).digest('hex')])).rowCount, 0);
  });
