import { createHash } from 'node:crypto';
import { OpenWAClient, verifyWebhookSignature } from '@rmyndharis/openwa';
import type { Pool } from 'pg';
import { RequestError } from './contracts.ts';

export function openWATransport(url: string, apiKey: string) {
  const client = new OpenWAClient({ baseUrl: url, apiKey, timeoutMs: 5000 });
  return {
    channel: 'whatsapp' as const,
    health: () => client.health.ready(),
    validateCredentials: () => client.auth(),
    listSessions: () => client.sessions.list({ limit: 100 }),
    createSession: (name: string) => client.sessions.create({ name }),
    sessionStatus: (session: string) => client.sessions.get(session),
    startSession: (session: string) => client.sessions.start(session),
    stopSession: (session: string) => client.sessions.stop(session),
    unlinkSession: (session: string) => client.sessions.logout(session),
    sessionQr: (session: string) => client.sessions.getQrCode(session),
    // The operator/consent workflow must supply both IDs. Never accept them from a native conversation.
    sendText: (session: string, chatId: string, text: string, idempotencyKey: string) =>
      client.messages.sendText(session, { chatId, text }, idempotencyKey),
  };
}

export async function receiveOpenWA(
  pool: Pool, raw: Buffer, signature: string | undefined,
  policy: { secret: string; session: string; chats: ReadonlySet<string> },
) {
  if (!await verifyWebhookSignature(raw, signature, policy.secret)) throw new RequestError(401, 'Invalid gateway signature.');
  let envelope;
  try { envelope = JSON.parse(raw.toString('utf8')); } catch { throw new RequestError(400, 'Invalid gateway event.'); }
  if (!envelope || typeof envelope !== 'object') throw new RequestError(400, 'Invalid gateway event.');
  if (envelope.sessionId !== policy.session || !['message.received', 'message.ack', 'message.sent', 'message.receipt'].includes(envelope.event)) return;
  const message = envelope.data;
  const providerMessageId = message?.id ?? message?.messageId;
  if (typeof providerMessageId !== 'string' || providerMessageId.length > 500 || !policy.chats.has(message?.chatId)
      || typeof envelope.idempotencyKey !== 'string' || envelope.idempotencyKey.length > 500) return;
  const digest = createHash('sha256').update(envelope.idempotencyKey).digest('hex');
  // No raw payload or private external text is retained. This ingress never triggers native or outbound messages.
  await pool.query(`INSERT INTO external_event (session_id,digest,provider_message_id,event_type)
    VALUES ($1,$2,$3,$4) ON CONFLICT DO NOTHING`, [policy.session, digest, providerMessageId, envelope.event]);
}
