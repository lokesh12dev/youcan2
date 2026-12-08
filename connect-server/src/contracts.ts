import { z } from 'zod';

export const uuid = z.uuid();
export const cursor = z.string().regex(/^(0|[1-9]\d{0,18})$/).refine((value) => BigInt(value) <= 9223372036854775807n);
export const label = z.string().trim().min(1).max(120);
const version = z.literal(1);
const optionalNotes = z.string().trim().max(2000).default('');
const catalogId = z.string().regex(/^[a-z0-9][a-z0-9_-]{0,99}$/);
const exerciseId = z.string().regex(/^[A-Za-z0-9][A-Za-z0-9_-]{0,99}$/);
const base = z.object({ clientId: uuid, replyTo: uuid.optional() });
export const messageInput = z.discriminatedUnion('kind', [
  base.extend({ kind: z.literal('text'), body: z.string().trim().min(1).max(6000) }),
  base.extend({ kind: z.literal('attachment'), body: optionalNotes, attachmentId: uuid,
    payload: z.discriminatedUnion('purpose', [
      z.object({ purpose: z.literal('form_review') }),
      z.object({
        purpose: z.literal('voice_note'),
        duration_ms: z.int().min(1).max(305000),
        amplitude: z.array(z.int().min(0).max(100)).max(128),
      }),
    ]).optional() }),
  base.extend({ kind: z.literal('workout'), payload: z.object({
    version, title: label, notes: optionalNotes, days: z.array(z.int().min(1).max(7)).max(7).optional(),
    exercises: z.array(z.object({
      name: label, exercise: exerciseId.optional(), sets: z.int().min(1).max(20), reps: z.int().min(1).max(200),
      repsMax: z.int().min(1).max(200).optional(),
      restSeconds: z.int().min(0).max(900),
      weightKg: z.number().min(0).max(1500).optional(),
      cue: z.string().trim().max(500).optional(),
    }).refine((row) => row.repsMax == null || row.repsMax >= row.reps)).min(1).max(25),
  }) }),
  base.extend({ kind: z.literal('check_in'), payload: z.object({
    version, title: label, questions: z.array(z.string().trim().min(1).max(250)).min(1).max(8),
  }) }),
  base.extend({ kind: z.literal('check_in_response'), replyTo: uuid, payload: z.object({
    version, answers: z.array(z.string().trim().max(500)).min(1).max(8),
  }) }),
  base.extend({ kind: z.literal('form_review'), replyTo: uuid, payload: z.object({
    version, notes: optionalNotes, reference: exerciseId.optional(),
    annotations: z.array(z.object({
      seconds: z.number().min(0).max(3600), note: z.string().trim().min(1).max(500),
    })).min(1).max(20),
  }) }),
  base.extend({ kind: z.literal('nutrition_plan'), payload: z.object({
    version, title: label, notes: optionalNotes,
    allergies: z.string().trim().max(500).optional(),
    targets: z.string().trim().max(500).optional(),
    substitutions: z.string().trim().max(500).optional(),
    items: z.array(z.object({
      food: catalogId, amount: z.number().positive().max(2500),
      meal: z.enum(['breakfast', 'lunch', 'dinner', 'snacks']),
    })).min(1).max(30),
  }) }),
  base.extend({ kind: z.literal('library_recipe'), payload: z.object({ version, recipe: catalogId }) }),
  base.extend({ kind: z.literal('nutrition_request'), payload: z.object({ version, notes: z.string().trim().min(1).max(2000) }) }),
  base.extend({ kind: z.literal('exercise_reference'), payload: z.object({ version, exercise: exerciseId, title: label }) }),
  base.extend({ kind: z.literal('progress_update'), payload: z.object({
    version, title: label, notes: z.string().trim().min(1).max(2000),
  }) }),
  base.extend({ kind: z.literal('appointment_share'), payload: z.object({ version, appointment: uuid }) }),
  base.extend({ kind: z.literal('skin_resource'), payload: z.object({
    version, lesson: catalogId, revision: z.int().positive(),
  }) }),
]);

export class RequestError extends Error {
  status: number;

  constructor(status: number, message: string) {
    super(message);
    this.status = status;
  }
}
