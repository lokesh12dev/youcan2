CREATE TABLE connect_device (
  token text PRIMARY KEY,
  user_id uuid NOT NULL REFERENCES connect_user(id) ON DELETE CASCADE,
  installation uuid NOT NULL,
  updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (installation)
);
CREATE INDEX connect_device_owner ON connect_device (user_id);

CREATE TABLE push_delivery (
  conversation_id uuid NOT NULL REFERENCES conversation(id) ON DELETE CASCADE,
  user_id uuid NOT NULL REFERENCES connect_user(id) ON DELETE CASCADE,
  generation uuid NOT NULL DEFAULT gen_random_uuid(),
  due_at timestamptz NOT NULL DEFAULT now(),
  attempts integer NOT NULL DEFAULT 0,
  PRIMARY KEY (conversation_id, user_id)
);
CREATE INDEX push_delivery_due ON push_delivery (due_at);
