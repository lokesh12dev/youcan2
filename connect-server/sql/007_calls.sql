CREATE TABLE connect_call (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  conversation_id uuid NOT NULL REFERENCES conversation(id),
  caller_id uuid NOT NULL REFERENCES connect_user(id),
  video boolean NOT NULL,
  expires_at timestamptz NOT NULL DEFAULT (now() + interval '90 seconds'),
  accepted_at timestamptz,
  closed_at timestamptz,
  grant_until timestamptz,
  cleaned_at timestamptz
);
CREATE UNIQUE INDEX connect_call_one_open ON connect_call (conversation_id) WHERE closed_at IS NULL;
CREATE INDEX connect_call_cleanup ON connect_call (closed_at, expires_at) WHERE cleaned_at IS NULL;
