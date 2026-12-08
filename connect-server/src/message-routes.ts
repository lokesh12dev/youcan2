import { Router } from 'express';
import type { Pool } from 'pg';
import { z } from 'zod';
import { cursor, messageInput, RequestError, uuid } from './contracts.ts';
import { transaction } from './db.ts';
import { access, event, membership, messageView, notify, serializeMessage } from './native.ts';
import { queuePush } from './push.ts';

export function messageRoutes(pool: Pool, { push = false, calls = false } = {}) {
  const routes = Router();
  routes.get('/conversations', async (_req, res) => {
    const actor = res.locals.actor;
    const { rows } = await pool.query(`SELECT c.id,c.channel,c.activity_at,c.last_sequence,c.relationship_id,
      member.pinned,member.muted,member.archived,member.read_through,
      NULLIF(u.name,'') AS peer_name, u.id AS peer_id, (u.id=rel.trainer_id) AS peer_trainer,
      photo.revision AS peer_photo_revision,
      EXISTS(SELECT 1 FROM connect_call cc WHERE $3 AND cc.conversation_id=c.id AND cc.caller_id<>$2
        AND cc.closed_at IS NULL AND cc.accepted_at IS NULL AND cc.expires_at>now()) AS incoming_call,
      latest.body AS preview, latest.kind AS preview_kind,
      (SELECT count(*)::int FROM message m WHERE m.conversation_id=c.id AND m.sender_id<>$2
        AND m.sequence>member.read_through AND m.deleted_at IS NULL AND NOT EXISTS
        (SELECT 1 FROM hidden_message h WHERE h.message_id=m.id AND h.user_id=$2)) AS unread
      FROM conversation c ${membership}
      JOIN connect_user u ON u.id=CASE WHEN rel.trainer_id=$2 THEN rel.client_id ELSE rel.trainer_id END
      LEFT JOIN profile_photo photo ON photo.user_id=u.id
      LEFT JOIN LATERAL (
        SELECT m.body,m.kind FROM message m WHERE m.conversation_id=c.id AND m.deleted_at IS NULL
        AND NOT EXISTS(SELECT 1 FROM hidden_message h WHERE h.message_id=m.id AND h.user_id=$2)
        ORDER BY m.sequence DESC LIMIT 1
      ) latest ON true WHERE c.last_sequence >= $1 ORDER BY member.pinned DESC,incoming_call DESC,c.activity_at DESC,c.id LIMIT 200`,
    [0, actor, calls]);
    res.json(rows);
  });

  routes.patch('/conversations/:id', async (req, res) => {
    const id = uuid.parse(req.params.id);
    const preferences = z.object({ pinned: z.boolean().optional(), muted: z.boolean().optional(), archived: z.boolean().optional() }).parse(req.body);
    await transaction(pool, async (db) => {
      await access(db, id, res.locals.actor, true);
      await db.query(`UPDATE conversation_member SET pinned=COALESCE($3,pinned),muted=COALESCE($4,muted),archived=COALESCE($5,archived)
        WHERE conversation_id=$1 AND user_id=$2`, [id, res.locals.actor, preferences.pinned, preferences.muted, preferences.archived]);
      await notify(db, res.locals.actor);
    });
    res.sendStatus(204);
  });

  routes.get('/conversations/:id/messages', async (req, res) => {
    const id = uuid.parse(req.params.id);
    const before = cursor.optional().parse(req.query.before);
    const search = z.string().trim().min(2).max(100).optional().parse(req.query.search);
    const actor = res.locals.actor;
    res.json(await transaction(pool, async (db) => {
      await db.query('SET TRANSACTION ISOLATION LEVEL REPEATABLE READ, READ ONLY');
      const state = await access(db, id, actor);
      const { rows } = await db.query(`${messageView} WHERE m.conversation_id=$1
        AND ($3::bigint IS NULL OR m.sequence<$3)
        AND ($4::text IS NULL OR (m.deleted_at IS NULL AND strpos(lower(m.body),lower($4))>0))
        AND NOT EXISTS(SELECT 1 FROM hidden_message h WHERE h.message_id=m.id AND h.user_id=$2)
        ORDER BY m.sequence DESC LIMIT 51`, [id, actor, before, search]);
      const hasOlder = rows.length > 50;
      if (hasOlder) rows.pop();
      return {
        messages: rows.map(serializeMessage), cursor: state.last_sequence,
        older: hasOlder ? rows.at(-1)?.sequence : null, read_through: state.read_through,
        pinned_message_id: state.pinned_message_id,
      };
    }));
  });

  routes.get('/conversations/:id/events', async (req, res) => {
    const id = uuid.parse(req.params.id);
    const after = cursor.parse(req.query.after);
    const actor = res.locals.actor;
    res.json(await transaction(pool, async (db) => {
      await db.query('SET TRANSACTION ISOLATION LEVEL REPEATABLE READ, READ ONLY');
      const state = await access(db, id, actor);
      const { rows } = await db.query(`SELECT sequence,kind,message_id FROM conversation_event WHERE conversation_id=$1
        AND sequence>$2 ORDER BY sequence LIMIT 101`, [id, after]);
      const more = rows.length > 100;
      if (more) rows.pop();
      const ids = [...new Set(rows.map((row) => row.message_id).filter(Boolean))];
      const changed = ids.length ? await db.query(`${messageView} WHERE m.conversation_id=$1 AND m.id=ANY($3::uuid[])`,
        [id, actor, ids]) : { rows: [] };
      const { rows: [peer] } = await db.query(`SELECT delivered_through,read_through FROM conversation_member
        WHERE conversation_id=$1 AND user_id<>$2`, [id, actor]);
      return { cursor: rows.at(-1)?.sequence ?? after, more, peer,
        read_through: state.read_through, pinned_message_id: state.pinned_message_id,
        messages: changed.rows.map(serializeMessage) };
    }));
  });

  routes.get('/conversations/:id/messages/:message', async (req, res) => {
    const id = uuid.parse(req.params.id);
    const message = uuid.parse(req.params.message);
    const actor = res.locals.actor;
    res.json(await transaction(pool, async (db) => {
      await db.query('SET TRANSACTION ISOLATION LEVEL REPEATABLE READ, READ ONLY');
      await access(db, id, actor);
      const { rows: [row] } = await db.query(`${messageView} WHERE m.conversation_id=$1 AND m.id=$3
        AND m.deleted_at IS NULL AND NOT EXISTS (
          SELECT 1 FROM hidden_message h WHERE h.message_id=m.id AND h.user_id=$2
        )`, [id, actor, message]);
      if (!row) throw new RequestError(404, 'Message unavailable.');
      return serializeMessage(row);
    }));
  });

  routes.post('/conversations/:id/messages', async (req, res) => {
    const id = uuid.parse(req.params.id);
    const input = messageInput.parse(req.body);
    const actor = res.locals.actor;
    const result = await transaction(pool, async (db) => {
      const state = await access(db, id, actor, true);
      const { rows: [existing] } = await db.query(`${messageView} WHERE m.conversation_id=$1 AND m.sender_id=$2 AND m.client_id=$3`,
        [id, actor, input.clientId]);
      if (existing) return { message: serializeMessage(existing), created: false };
      const quota = await db.query(`SELECT 1 FROM message WHERE conversation_id=$1 AND sender_id=$2
        AND created_at>now()-interval '1 minute' ORDER BY sequence DESC OFFSET 29 LIMIT 1`, [id, actor]);
      if (quota.rowCount) throw new RequestError(429, 'You are sending messages too quickly.');
      const asTrainer = state.trainer_id === actor;
      if (['workout', 'check_in', 'form_review', 'nutrition_plan'].includes(input.kind) && !asTrainer) {
        throw new RequestError(403, 'Trainer action required.');
      }
      let parent;
      if (input.replyTo) {
        const { rows: [row] } = await db.query(`SELECT m.kind,m.sender_id,m.payload,a.mime FROM message m
          LEFT JOIN attachment a ON a.id=m.attachment_id WHERE m.conversation_id=$1 AND m.id=$2 AND m.deleted_at IS NULL
          AND NOT EXISTS (SELECT 1 FROM hidden_message h WHERE h.message_id=m.id AND h.user_id=$3)`, [id, input.replyTo, actor]);
        parent = row;
        if (!parent) throw new RequestError(404, 'The message being replied to is unavailable.');
      }
      if (input.kind === 'check_in_response' && (asTrainer || parent?.kind !== 'check_in' ||
          input.payload.answers.length !== parent.payload.questions.length)) {
        throw new RequestError(400, 'Reply to a check-in with the matching answers.');
      }
      if (input.kind === 'form_review' && (parent?.sender_id !== state.client_id || !parent?.mime?.startsWith('video/'))) {
        throw new RequestError(400, 'Reply to a client exercise video to add feedback.');
      }
      const attachment = input.kind === 'attachment' ? input.attachmentId : null;
      if (attachment) {
        const { rows: [owned] } = await db.query(`SELECT a.mime FROM attachment a WHERE a.id=$1 AND a.conversation_id=$2 AND a.owner_id=$3
          AND NOT EXISTS(SELECT 1 FROM message m WHERE m.attachment_id=a.id)`, [attachment, id, actor]);
        if (!owned) throw new RequestError(404, 'Attachment unavailable.');
        if (input.kind === 'attachment' && input.payload?.purpose === 'form_review' &&
            (asTrainer || !owned.mime.startsWith('video/'))) {
          throw new RequestError(400, 'A form review request needs a client exercise video.');
        }
        if (input.kind === 'attachment' && input.payload?.purpose === 'voice_note' && !owned.mime.startsWith('audio/')) {
          throw new RequestError(400, 'A voice note needs an audio recording.');
        }
      }
      if (input.kind === 'nutrition_request' && asTrainer) {
        throw new RequestError(403, 'Only a client can request nutrition guidance.');
      }
      if (input.kind === 'appointment_share') {
        const appointment = await db.query('SELECT 1 FROM appointment WHERE id=$1 AND conversation_id=$2',
          [input.payload.appointment, id]);
        if (!appointment.rowCount) throw new RequestError(404, 'Consultation unavailable.');
      }
      const { rows: [created] } = await db.query(`INSERT INTO message
        (conversation_id,sender_id,client_id,sequence,kind,body,payload,attachment_id,reply_to)
        VALUES ($1,$2,$3,$4::bigint+1,$5,$6,$7,$8,$9) RETURNING id`,
      [id, actor, input.clientId, state.last_sequence, input.kind, 'body' in input ? input.body : '',
        'payload' in input ? JSON.stringify(input.payload) : '{}', attachment, input.replyTo]);
      await event(db, id, 'message.created', created.id);
      if (push) await queuePush(db, id, actor === state.trainer_id ? state.client_id : state.trainer_id);
      await notify(db, state.trainer_id, state.client_id);
      const { rows: [message] } = await db.query(`${messageView} WHERE m.conversation_id=$1 AND m.id=$3`, [id, actor, created.id]);
      return { message: serializeMessage(message), created: true };
    });
    res.status(result.created ? 201 : 200).json(result.message);
  });

  routes.post('/conversations/:id/receipts', async (req, res) => {
    const id = uuid.parse(req.params.id);
    const { through, kind } = z.object({ through: cursor, kind: z.enum(['delivered', 'read']) }).parse(req.body);
    const actor = res.locals.actor;
    await transaction(pool, async (db) => {
      const state = await access(db, id, actor, true);
      const { rows: [latest] } = await db.query(`SELECT COALESCE(max(sequence),0) AS sequence FROM message
        WHERE conversation_id=$1 AND sender_id<>$2 AND sequence<=$3`, [id, actor, through]);
      const result = await db.query(`UPDATE conversation_member SET delivered_through=GREATEST(delivered_through,$3),
        read_through=CASE WHEN $4='read' THEN GREATEST(read_through,$3) ELSE read_through END
        WHERE conversation_id=$1 AND user_id=$2 AND (delivered_through<$3 OR ($4='read' AND read_through<$3))`,
      [id, actor, latest.sequence, kind]);
      if (result.rowCount) {
        await event(db, id, 'receipt.updated');
        await notify(db, state.trainer_id, state.client_id);
      }
    });
    res.sendStatus(204);
  });

  routes.post('/conversations/:id/messages/:message/:action', async (req, res) => {
    const id = uuid.parse(req.params.id);
    const message = uuid.parse(req.params.message);
    const action = z.enum(['edit', 'delete', 'hide', 'react', 'decision', 'pin', 'unpin']).parse(req.params.action);
    const actor = res.locals.actor;
    await transaction(pool, async (db) => {
      const state = await access(db, id, actor, true);
      const { rows: [row] } = await db.query('SELECT sender_id,kind,deleted_at FROM message WHERE conversation_id=$1 AND id=$2', [id, message]);
      if (!row) throw new RequestError(404, 'Message unavailable.');
      if (action === 'hide') {
        await db.query('INSERT INTO hidden_message (message_id,user_id) VALUES ($1,$2) ON CONFLICT DO NOTHING', [message, actor]);
      } else {
        if (row.deleted_at) throw new RequestError(404, 'Message unavailable.');
        if ((action === 'edit' || action === 'delete') && row.sender_id !== actor) throw new RequestError(403, 'Sender access required.');
        if (action === 'edit') {
          if (row.kind !== 'text') throw new RequestError(400, 'Only text messages can be edited.');
          const body = z.string().trim().min(1).max(6000).parse(req.body?.body);
          await db.query('UPDATE message SET body=$2,edited_at=clock_timestamp() WHERE id=$1', [message, body]);
        }
        if (action === 'delete') {
          await db.query("UPDATE message SET deleted_at=clock_timestamp(),body='',payload='{}' WHERE id=$1", [message]);
          await db.query('DELETE FROM message_reaction WHERE message_id=$1', [message]);
          await db.query('DELETE FROM coaching_response WHERE message_id=$1', [message]);
        }
        if (action === 'pin') {
          const result = await db.query(`UPDATE conversation SET pinned_message_id=$2 WHERE id=$1
            AND NOT EXISTS (SELECT 1 FROM hidden_message WHERE message_id=$2 AND user_id=$3)`, [id, message, actor]);
          if (!result.rowCount) throw new RequestError(404, 'Message unavailable.');
        }
        if (action === 'unpin' || action === 'delete') {
          await db.query('UPDATE conversation SET pinned_message_id=NULL WHERE id=$1 AND pinned_message_id=$2', [id, message]);
        }
        if (action === 'react') {
          const emoji = z.enum(['👍', '❤️', '💪', '🙏', '🔥', '🙌']).nullable().parse(req.body?.emoji);
          if (emoji) await db.query(`INSERT INTO message_reaction (message_id,user_id,emoji) VALUES ($1,$2,$3)
            ON CONFLICT (message_id,user_id) DO UPDATE SET emoji=EXCLUDED.emoji`, [message, actor, emoji]);
          else await db.query('DELETE FROM message_reaction WHERE message_id=$1 AND user_id=$2', [message, actor]);
        }
        if (action === 'decision') {
          if (!['workout', 'nutrition_plan'].includes(row.kind) || actor !== state.client_id) {
            throw new RequestError(403, 'Assignment recipient access required.');
          }
          const decision = z.enum(['accepted', 'declined', 'changes_requested']).parse(req.body?.decision);
          await db.query(`INSERT INTO coaching_response (message_id,user_id,decision) VALUES ($1,$2,$3)
            ON CONFLICT (message_id) DO UPDATE SET decision=EXCLUDED.decision,updated_at=now()`, [message, actor, decision]);
        }
      }
      await event(db, id, `message.${action}`, message);
      await notify(db, state.trainer_id, state.client_id);
    });
    res.sendStatus(204);
  });
  return routes;
}
