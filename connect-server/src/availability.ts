import { Router } from 'express';
import type { Pool, PoolClient } from 'pg';
import { z } from 'zod';
import { RequestError, uuid } from './contracts.ts';
import { transaction } from './db.ts';
import { access } from './native.ts';

export type Window = { weekday: number; start: number; end: number };
export type Exception = { day: string; start: number | null; end: number | null };

const window = z.object({
  weekday: z.int().min(1).max(7), start: z.int().min(0).max(1439), end: z.int().min(1).max(1440),
}).refine((value) => value.end > value.start);

const exception = z.object({
  day: z.iso.date(),
  start: z.int().min(0).max(1439).optional(),
  end: z.int().min(1).max(1440).optional(),
}).refine((value) => (value.start === undefined) === (value.end === undefined)
  && (value.start === undefined || value.end! > value.start));

const settings = z.object({
  timezone: z.string().trim().min(1).max(64),
  appointmentMinutes: z.int().min(15).max(90),
  appointmentBuffer: z.int().min(0).max(60),
  windows: z.array(window).max(50),
  exceptions: z.array(exception).max(60),
});

export function validTimezone(value: string) {
  try {
    new Intl.DateTimeFormat('en-US', { timeZone: value });
    return true;
  } catch {
    return false;
  }
}

type Parts = { year: number; month: number; day: number; hour: number; minute: number };

function partsOf(date: Date, timeZone: string): Parts {
  const parts = new Intl.DateTimeFormat('en-US', {
    timeZone, year: 'numeric', month: '2-digit', day: '2-digit', hour: '2-digit', minute: '2-digit', hour12: false,
  }).formatToParts(date);
  const get = (type: Intl.DateTimeFormatPartTypes) => Number(parts.find((part) => part.type === type)?.value);
  return { year: get('year'), month: get('month'), day: get('day'), hour: get('hour') % 24, minute: get('minute') };
}

/** Converts a wall-clock time in [timeZone] to the corresponding UTC instant. */
export function zonedToUtc(year: number, month: number, day: number, minutes: number, timeZone: string) {
  const hour = Math.floor(minutes / 60);
  const minute = minutes % 60;
  let guess = Date.UTC(year, month - 1, day, hour, minute);
  for (let i = 0; i < 3; i++) {
    const actual = partsOf(new Date(guess), timeZone);
    const represented = Date.UTC(actual.year, actual.month - 1, actual.day, actual.hour, actual.minute);
    guess += Date.UTC(year, month - 1, day, hour, minute) - represented;
  }
  return new Date(guess);
}

export function slotsFor(input: {
  windows: Window[]; exceptions: Exception[]; timezone: string; minutes: number; buffer: number;
  from: string; days: number; busy: { start: Date; end: Date }[]; now: number;
}) {
  const { windows, exceptions, timezone, minutes, buffer, from, days, busy, now } = input;
  const result: { start: string; minutes: number }[] = [];
  const first = new Date(`${from}T00:00:00Z`);
  for (let offset = 0; offset < days; offset++) {
    const day = new Date(first.getTime() + offset * 86400_000);
    const key = day.toISOString().slice(0, 10);
    const weekday = ((day.getUTCDay() + 6) % 7) + 1;
    const override = exceptions.find((item) => item.day === key);
    let ranges = windows.filter((item) => item.weekday === weekday).map(({ start, end }) => ({ start, end }));
    if (override) ranges = override.start == null ? [] : [{ start: override.start, end: override.end! }];
    for (const range of ranges) {
      for (let minute = range.start; minute + minutes <= range.end; minute += minutes + buffer) {
        const start = zonedToUtc(day.getUTCFullYear(), day.getUTCMonth() + 1, day.getUTCDate(), minute, timezone);
        const end = new Date(start.getTime() + minutes * 60_000);
        if (start.getTime() < now + 60_000) continue;
        const overlap = busy.some((item) => start.getTime() < item.end.getTime() + buffer * 60_000
          && end.getTime() + buffer * 60_000 > item.start.getTime());
        if (!overlap) result.push({ start: start.toISOString(), minutes });
      }
    }
  }
  return result;
}

/** Rejects a consultation outside the trainer's structured availability. */
export async function assertBookable(db: PoolClient, trainerId: string, start: Date, end: Date) {
  const { rows: [profile] } = await db.query(
    'SELECT timezone, appointment_minutes FROM trainer_profile WHERE user_id=$1', [trainerId]);
  if (!profile) throw new RequestError(404, 'Trainer unavailable.');
  const { rows: windows } = await db.query(
    'SELECT weekday,start_minute AS start,end_minute AS end FROM trainer_availability WHERE trainer_id=$1', [trainerId]);
  if (!windows.length) return; // No structured availability configured yet.
  if (end.getTime() - start.getTime() !== profile.appointment_minutes * 60_000) {
    throw new RequestError(400, `Consultations last ${profile.appointment_minutes} minutes.`);
  }
  const local = partsOf(start, profile.timezone);
  const key = `${local.year}-${String(local.month).padStart(2, '0')}-${String(local.day).padStart(2, '0')}`;
  const minute = local.hour * 60 + local.minute;
  const { rows: [override] } = await db.query(
    'SELECT start_minute,end_minute FROM trainer_availability_exception WHERE trainer_id=$1 AND day=$2', [trainerId, key]);
  if (override) {
    if (override.start_minute == null) throw new RequestError(409, 'The trainer is unavailable on that day.');
    if (minute < override.start_minute || minute + profile.appointment_minutes > override.end_minute) {
      throw new RequestError(409, 'That time is outside the trainer’s availability.');
    }
    return;
  }
  const weekday = ((new Date(Date.UTC(local.year, local.month - 1, local.day)).getUTCDay() + 6) % 7) + 1;
  const fits = windows.some((item) => item.weekday === weekday
    && minute >= item.start && minute + profile.appointment_minutes <= item.end);
  if (!fits) throw new RequestError(409, 'That time is outside the trainer’s availability.');
}

async function trainerId(db: PoolClient, actor: string) {
  const { rows: [row] } = await db.query(
    'SELECT user_id FROM trainer_profile WHERE user_id=$1 AND verified_at IS NOT NULL AND revoked_at IS NULL', [actor]);
  if (!row) throw new RequestError(403, 'Approved trainer access is required.');
  return row.user_id as string;
}

export function availabilityRoutes(pool: Pool) {
  const routes = Router();

  routes.get('/trainer/availability', async (_req, res) => {
    res.json(await transaction(pool, async (db) => {
      const id = await trainerId(db, res.locals.actor);
      const { rows: [profile] } = await db.query(
        'SELECT timezone,appointment_minutes,appointment_buffer FROM trainer_profile WHERE user_id=$1', [id]);
      const { rows: windows } = await db.query(
        'SELECT weekday,start_minute AS start,end_minute AS end FROM trainer_availability WHERE trainer_id=$1 ORDER BY weekday,start_minute', [id]);
      const { rows: exceptions } = await db.query(
        `SELECT to_char(day,'YYYY-MM-DD') AS day,start_minute AS start,end_minute AS end
         FROM trainer_availability_exception WHERE trainer_id=$1 AND day>=current_date ORDER BY day`, [id]);
      return { ...profile, windows, exceptions };
    }));
  });

  routes.put('/trainer/availability', async (req, res) => {
    const input = settings.parse(req.body);
    if (!validTimezone(input.timezone)) throw new RequestError(400, 'Choose a valid time zone.');
    const ordered = [...input.windows].sort((a, b) => a.weekday - b.weekday || a.start - b.start);
    for (let i = 1; i < ordered.length; i++) {
      if (ordered[i].weekday === ordered[i - 1].weekday && ordered[i].start < ordered[i - 1].end) {
        throw new RequestError(400, 'Availability windows for a day cannot overlap.');
      }
    }
    await transaction(pool, async (db) => {
      const id = await trainerId(db, res.locals.actor);
      await db.query(`UPDATE trainer_profile SET timezone=$2,appointment_minutes=$3,appointment_buffer=$4
        WHERE user_id=$1`, [id, input.timezone, input.appointmentMinutes, input.appointmentBuffer]);
      await db.query('DELETE FROM trainer_availability WHERE trainer_id=$1', [id]);
      for (const item of ordered) {
        await db.query('INSERT INTO trainer_availability (trainer_id,weekday,start_minute,end_minute) VALUES ($1,$2,$3,$4)',
          [id, item.weekday, item.start, item.end]);
      }
      await db.query('DELETE FROM trainer_availability_exception WHERE trainer_id=$1 AND day>=current_date', [id]);
      for (const item of input.exceptions) {
        await db.query(`INSERT INTO trainer_availability_exception (trainer_id,day,start_minute,end_minute)
          VALUES ($1,$2,$3,$4)`, [id, item.day, item.start ?? null, item.end ?? null]);
      }
    });
    res.sendStatus(204);
  });

  routes.get('/conversations/:id/availability', async (req, res) => {
    const conversation = uuid.parse(req.params.id);
    const from = z.iso.date().optional().parse(req.query.from);
    const days = z.coerce.number().int().min(1).max(31).default(14).parse(req.query.days);
    res.json(await transaction(pool, async (db) => {
      const room = await access(db, conversation, res.locals.actor);
      const { rows: [profile] } = await db.query(
        'SELECT timezone,appointment_minutes,appointment_buffer FROM trainer_profile WHERE user_id=$1', [room.trainer_id]);
      const { rows: windows } = await db.query(
        'SELECT weekday,start_minute AS start,end_minute AS end FROM trainer_availability WHERE trainer_id=$1', [room.trainer_id]);
      const { rows: exceptions } = await db.query(
        `SELECT to_char(day,'YYYY-MM-DD') AS day,start_minute AS start,end_minute AS end
         FROM trainer_availability_exception WHERE trainer_id=$1 AND day>=current_date`, [room.trainer_id]);
      const { rows: busy } = await db.query(`SELECT starts_at,ends_at FROM appointment
        WHERE conversation_id=$1 AND status<>'canceled' AND ends_at>now()`, [conversation]);
      const now = partsOf(new Date(), profile.timezone);
      const today = from ??
        `${now.year}-${String(now.month).padStart(2, '0')}-${String(now.day).padStart(2, '0')}`;
      const slots = slotsFor({
        windows, exceptions, timezone: profile.timezone, minutes: profile.appointment_minutes,
        buffer: profile.appointment_buffer, from: today, days,
        busy: busy.map((row) => ({ start: row.starts_at, end: row.ends_at })), now: Date.now(),
      });
      return { timezone: profile.timezone, minutes: profile.appointment_minutes, structured: windows.length > 0, slots };
    }));
  });

  return routes;
}
