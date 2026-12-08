CREATE TABLE appointment (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  conversation_id uuid NOT NULL REFERENCES conversation(id),
  requested_by uuid NOT NULL REFERENCES connect_user(id),
  starts_at timestamptz NOT NULL,
  ends_at timestamptz NOT NULL,
  status text NOT NULL DEFAULT 'requested' CHECK (status IN ('requested', 'confirmed', 'canceled')),
  version integer NOT NULL DEFAULT 1,
  updated_at timestamptz NOT NULL DEFAULT now(),
  CHECK (ends_at > starts_at)
);
CREATE INDEX appointment_by_conversation ON appointment (conversation_id, starts_at DESC);
CREATE INDEX confirmed_appointment_times ON appointment (starts_at, ends_at) WHERE status='confirmed';
CREATE UNIQUE INDEX appointment_one_request_per_slot ON appointment (conversation_id, starts_at) WHERE status<>'canceled';
CREATE INDEX attachment_upload_quota ON attachment (owner_id, created_at DESC);
CREATE INDEX connect_message_send_quota ON message (conversation_id, sender_id, created_at DESC);
