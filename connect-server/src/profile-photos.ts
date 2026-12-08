import express, { Router } from 'express';
import type { Pool } from 'pg';
import sharp from 'sharp';
import { RequestError, uuid } from './contracts.ts';
import { membership } from './native.ts';

export function profilePhotos(pool: Pool) {
  const routes = Router();
  const processing = new Set<string>();
  routes.put('/me/photo', express.raw({ type: 'application/octet-stream', limit: '2mb' }), async (req, res) => {
    const actor: string = res.locals.actor;
    if (!Buffer.isBuffer(req.body) || !req.body.length) throw new RequestError(400, 'Choose a supported image.');
    if (processing.has(actor) || processing.size >= 4) throw new RequestError(429, 'Try again shortly.');
    processing.add(actor);
    try {
      let bytes: Buffer;
      try {
        const image = sharp(req.body, { limitInputPixels: 16_000_000, failOn: 'error' });
        const { format } = await image.metadata();
        if (!format || !['jpeg', 'png', 'webp'].includes(format)) throw new Error('Unsupported format');
        bytes = await image.autoOrient().resize(256, 256, { fit: 'cover' }).webp({ quality: 80 }).toBuffer();
      } catch {
        throw new RequestError(415, 'Choose a JPEG, PNG or WebP profile photo.');
      }
      await pool.query(`INSERT INTO profile_photo (user_id,image) VALUES ($1,$2)
        ON CONFLICT (user_id) DO UPDATE SET image=EXCLUDED.image, revision=EXCLUDED.revision`, [actor, bytes]);
      res.sendStatus(204);
    } finally {
      processing.delete(actor);
    }
  });
  routes.delete('/me/photo', async (_req, res) => {
    await pool.query('DELETE FROM profile_photo WHERE user_id=$1', [res.locals.actor]);
    res.sendStatus(204);
  });
  routes.get(['/me/photo', '/conversations/:id/peer-photo'], async (req, res) => {
    const id = req.params.id === undefined ? null : uuid.parse(req.params.id);
    const actor = res.locals.actor;
    const { rows: [photo] } = id == null
      ? await pool.query('SELECT image FROM profile_photo WHERE user_id=$1', [actor])
      : await pool.query(`SELECT p.image FROM conversation c ${membership}
        JOIN profile_photo p ON p.user_id=CASE WHEN rel.trainer_id=$2 THEN rel.client_id ELSE rel.trainer_id END
        WHERE c.id=$1`, [id, actor]);
    if (!photo) throw new RequestError(404, 'Profile photo unavailable.');
    res.type('image/webp').send(photo.image);
  });
  return routes;
}
