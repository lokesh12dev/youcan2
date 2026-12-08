ALTER TABLE connect_call ADD COLUMN created_at timestamptz;
UPDATE connect_call SET created_at=COALESCE(accepted_at,expires_at-interval '90 seconds');
ALTER TABLE connect_call ALTER COLUMN created_at SET DEFAULT now(), ALTER COLUMN created_at SET NOT NULL;
ALTER TABLE connect_call ADD COLUMN appointment_id uuid REFERENCES appointment(id) ON DELETE SET NULL;
CREATE INDEX connect_call_conversation_history ON connect_call (conversation_id, created_at DESC);
