import { randomUUID } from 'node:crypto';
import { createWriteStream } from 'node:fs';
import { chmod, mkdir, rename, rm, stat } from 'node:fs/promises';
import { join, resolve } from 'node:path';
import { Transform } from 'node:stream';
import { pipeline } from 'node:stream/promises';
import { Router } from 'express';
import { fileTypeFromFile } from 'file-type';
import type { Pool } from 'pg';
import sharp from 'sharp';
import { z } from 'zod';
import { RequestError, uuid } from './contracts.ts';
import { transaction } from './db.ts';
import { access } from './native.ts';

const MAX_BYTES = 32 * 1024 * 1024;
const types = new Set([
  'image/jpeg', 'image/png', 'image/webp', 'video/mp4', 'video/quicktime',
  'audio/mp4', 'audio/x-m4a', 'audio/mpeg', 'audio/aac', 'audio/wav', 'audio/ogg', 'application/pdf',
]);

export function attachmentRoutes(pool: Pool, root: string) {
  const routes = Router();
  const directory = resolve(root);
  const uploading = new Set<string>();

  routes.put('/conversations/:id/attachments/:attachment', async (req, res) => {
    const id = uuid.parse(req.params.id);
    const attachment = uuid.parse(req.params.attachment);
    const actor = res.locals.actor;
    const filename = z.string().trim().min(1).max(160).regex(/^[^\p{Cc}\p{Cf}/\\]+$/u).parse(req.query.filename);
    const contentLength = Number(req.get('content-length'));
    if (!Number.isInteger(contentLength) || contentLength < 1 || contentLength > MAX_BYTES) {
      throw new RequestError(413, 'Choose a file between 1 byte and 32 MB.');
    }
    await transaction(pool, (db) => access(db, id, actor));
    const { rows: [previous] } = await pool.query(`SELECT id, filename,mime,size_bytes AS size FROM attachment
      WHERE id=$1 AND conversation_id=$2 AND owner_id=$3`, [attachment, id, actor]);
    if (previous) {
      res.json(previous);
      return;
    }
    await mkdir(directory, { recursive: true, mode: 0o700 });
    const finalName = join(directory, attachment);
    const diskName = join(directory, `${attachment}.${randomUUID()}.upload`);
    const cleanName = `${diskName}.clean`;
    const thumbnail = `${diskName}.thumbnail`;
    let ownsFile = false;
    if (uploading.has(actor) || uploading.size >= 8) throw new RequestError(429, 'Upload capacity reached. Try again shortly.');
    uploading.add(actor);
    try {
      let length = 0;
      const output = createWriteStream(diskName, { flags: 'wx', mode: 0o600 });
      output.once('open', () => { ownsFile = true; });
      // Pipeline includes a pass-through so a storage/validation error does not destroy the HTTP socket.
      const counter = new Transform({
        transform(chunk: Buffer, _encoding, callback) {
          length += chunk.length;
          if (length > contentLength) callback(new RequestError(413, 'Attachment exceeds the declared size.'));
          else callback(null, chunk);
        },
      });
      req.on('aborted', () => counter.destroy(new Error('Upload interrupted')));
      req.pipe(counter);
      await pipeline(counter, output);
      if (length !== contentLength) throw new RequestError(400, 'Incomplete upload.');
      const type = await fileTypeFromFile(diskName).catch(() => undefined);
      if (!type || !types.has(type.mime)) throw new RequestError(415, 'This file type is unsupported.');
      if (type.mime.startsWith('image/')) {
        try {
          const image = sharp(diskName, { limitInputPixels: 36_000_000, failOn: 'error' }).autoOrient();
          const imageFormat = type.mime === 'image/jpeg' ? 'jpeg' : type.mime === 'image/png' ? 'png' : 'webp';
          const cleaned = await image.clone().toFormat(imageFormat).toFile(cleanName);
          if (cleaned.size > MAX_BYTES) throw new Error('Cleaned image too large');
          await image.resize({ width: 480, height: 480, fit: 'inside', withoutEnlargement: true })
            .webp({ quality: 78 }).toFile(thumbnail);
          await Promise.all([chmod(cleanName, 0o600), chmod(thumbnail, 0o600)]);
          await rename(cleanName, diskName);
          length = cleaned.size;
        } catch {
          throw new RequestError(415, 'This image could not be safely processed.');
        }
      }
      const stored = await transaction(pool, async (db) => {
        await access(db, id, actor, true);
        // Use the same lock even when retries reach different server processes.
        await db.query('SELECT pg_advisory_xact_lock(hashtextextended($1,11))', [attachment]);
        const { rows: [existing] } = await db.query(`SELECT id,conversation_id,owner_id,filename,mime,size_bytes AS size
          FROM attachment WHERE id=$1`, [attachment]);
        if (existing) {
          if (existing.conversation_id !== id || existing.owner_id !== actor) {
            throw new RequestError(409, 'This attachment identifier is unavailable.');
          }
          const { filename, mime, size } = existing;
          return { created: false, row: { id: attachment, filename, mime, size } };
        }
        const quota = await db.query(`SELECT 1 FROM attachment WHERE owner_id=$1 AND created_at>now()-interval '1 hour' OFFSET 19 LIMIT 1`, [actor]);
        if (quota.rowCount) throw new RequestError(429, 'Attachment upload limit reached.');
        const { rows: [row] } = await db.query(`INSERT INTO attachment (id,conversation_id,owner_id,filename,mime,size_bytes)
          VALUES ($1,$2,$3,$4,$5,$6) RETURNING id,filename,mime,size_bytes AS size`,
        [attachment, id, actor, filename, type.mime, length]);
        if (type.mime.startsWith('image/')) await rename(thumbnail, `${finalName}.thumbnail`);
        await rename(diskName, finalName);
        return { created: true, row };
      });
      res.status(stored.created ? 201 : 200).json(stored.row);
    } finally {
      uploading.delete(actor);
      if (ownsFile) {
        await Promise.all([diskName, cleanName, thumbnail].map((path) => rm(path, { force: true })));
      }
    }
  });

  routes.get(['/conversations/:id/attachments/:attachment', '/conversations/:id/attachments/:attachment/thumbnail'], async (req, res) => {
    const id = uuid.parse(req.params.id);
    const attachment = uuid.parse(req.params.attachment);
    const actor = res.locals.actor;
    const record = await transaction(pool, async (db) => {
      await access(db, id, actor);
      const { rows: [row] } = await db.query(`SELECT a.filename,a.mime FROM attachment a
        JOIN message m ON m.attachment_id=a.id AND m.deleted_at IS NULL
        WHERE a.id=$1 AND a.conversation_id=$2 AND NOT EXISTS(
          SELECT 1 FROM hidden_message h WHERE h.message_id=m.id AND h.user_id=$3)`, [attachment, id, actor]);
      return row;
    });
    const preview = req.path.endsWith('/thumbnail');
    const filename = preview ? `${attachment}.thumbnail` : attachment;
    if (!record || (preview && !record.mime.startsWith('image/')) || !await stat(join(directory, filename)).catch(() => null)) {
      throw new RequestError(404, 'Attachment unavailable.');
    }
    res.type(preview ? 'image/webp' : record.mime);
    if (!preview) {
      res.set('Content-Disposition', `${record.mime === 'application/pdf' ? 'attachment' : 'inline'}; filename*=UTF-8''${
        encodeURIComponent(record.filename).replace(/['()]/g, (character) => `%${character.charCodeAt(0).toString(16)}`)}`);
    }
    res.sendFile(filename, { root: directory, cacheControl: false, acceptRanges: true });
  });
  return routes;
}
