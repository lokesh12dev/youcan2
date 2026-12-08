import type { PoolClient } from 'pg';
import { RequestError } from './contracts.ts';

export const membership = `JOIN coaching_relationship rel ON rel.id=c.relationship_id AND rel.ended_at IS NULL
  JOIN trainer_profile trainer ON trainer.user_id=rel.trainer_id AND trainer.verified_at IS NOT NULL AND trainer.revoked_at IS NULL
  JOIN conversation_member member ON member.conversation_id=c.id AND member.user_id=$2`;

export async function access(db: PoolClient, conversation: string, actor: string, write = false) {
  const { rows: [row] } = await db.query(`SELECT rel.id, rel.trainer_id, rel.client_id, c.last_sequence,
      member.delivered_through, member.read_through,
      CASE WHEN NOT EXISTS (
        SELECT 1 FROM hidden_message h WHERE h.message_id=c.pinned_message_id AND h.user_id=$2
      ) THEN c.pinned_message_id END AS pinned_message_id
    FROM conversation c ${membership} WHERE c.id=$1
    ${write ? 'FOR UPDATE OF c FOR SHARE OF rel, trainer' : ''}`, [conversation, actor]);
  if (!row) throw new RequestError(404, 'Conversation unavailable.');
  return row;
}

export async function notify(db: PoolClient, ...ids: string[]) {
  await db.query("SELECT pg_notify('youcan_connect', $1)", [JSON.stringify(ids)]);
}

export async function event(db: PoolClient, conversation: string, kind: string, messageId?: string) {
  const { rows: [{ last_sequence }] } = await db.query(`UPDATE conversation SET last_sequence=last_sequence+1,
    activity_at=CASE WHEN $2='message.created' THEN clock_timestamp() ELSE activity_at END
    WHERE id=$1 RETURNING last_sequence`, [conversation, kind]);
  await db.query('INSERT INTO conversation_event (conversation_id, sequence, kind, message_id) VALUES ($1,$2,$3,$4)',
    [conversation, last_sequence, kind, messageId ?? null]);
  return last_sequence as string;
}

export const messageView = `SELECT m.id, m.client_id, m.sender_id, m.sequence, m.kind, m.body, m.payload,
  m.created_at, m.edited_at, m.deleted_at, m.reply_to,
  CASE WHEN a.id IS NOT NULL THEN jsonb_build_object('id',a.id,'filename',a.filename,'mime',a.mime,'size',a.size_bytes) END AS attachment,
  CASE WHEN parent.id IS NOT NULL THEN LEFT(parent.body, 160) END AS reply_preview,
  CASE WHEN source.id IS NOT NULL THEN jsonb_build_object(
    'id',source.id,'filename',source.filename,'mime',source.mime,'size',source.size_bytes) END AS reply_attachment,
  COALESCE((SELECT jsonb_agg(jsonb_build_object('user_id',r.user_id,'emoji',r.emoji)) FROM message_reaction r WHERE r.message_id=m.id), '[]') AS reactions,
  decision.decision AS decision,
  EXISTS(SELECT 1 FROM hidden_message h WHERE h.message_id=m.id AND h.user_id=$2) AS hidden,
  CASE WHEN m.deleted_at IS NOT NULL THEN 'deleted'
    WHEN peer.read_through>=m.sequence THEN 'read'
    WHEN peer.delivered_through>=m.sequence THEN 'delivered' ELSE 'sent' END AS status
  FROM message m
  JOIN conversation_member peer ON peer.conversation_id=m.conversation_id AND peer.user_id<>m.sender_id
  LEFT JOIN attachment a ON a.id=m.attachment_id AND m.deleted_at IS NULL
  LEFT JOIN message parent ON parent.id=m.reply_to AND parent.deleted_at IS NULL
    AND NOT EXISTS (SELECT 1 FROM hidden_message h WHERE h.message_id=parent.id AND h.user_id=$2)
  LEFT JOIN attachment source ON source.id=parent.attachment_id AND m.kind='form_review'
  LEFT JOIN coaching_response decision ON decision.message_id=m.id`;

export function serializeMessage(row: Record<string, unknown>) {
  if (row.hidden) return { id: row.id, sequence: row.sequence, hidden: true };
  return row;
}
