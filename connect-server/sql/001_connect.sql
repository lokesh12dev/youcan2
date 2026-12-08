CREATE TABLE connect_user (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  clerk_id text UNIQUE NOT NULL,
  name text NOT NULL DEFAULT '',
  onboarding_preference text CHECK (onboarding_preference IN ('client', 'trainer')),
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE trainer_profile (
  user_id uuid PRIMARY KEY REFERENCES connect_user(id),
  bio text NOT NULL DEFAULT '',
  qualifications text NOT NULL DEFAULT '',
  specialties text NOT NULL DEFAULT '',
  languages text NOT NULL DEFAULT '',
  availability text NOT NULL DEFAULT '',
  verified_at timestamptz,
  revoked_at timestamptz
);

CREATE TABLE coaching_invitation (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  trainer_id uuid NOT NULL REFERENCES trainer_profile(user_id),
  digest text UNIQUE NOT NULL,
  expires_at timestamptz NOT NULL,
  consumed_by uuid REFERENCES connect_user(id),
  revoked_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX invitation_by_trainer ON coaching_invitation (trainer_id, created_at DESC);

CREATE TABLE coaching_relationship (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  trainer_id uuid NOT NULL REFERENCES trainer_profile(user_id),
  client_id uuid NOT NULL REFERENCES connect_user(id),
  started_at timestamptz NOT NULL DEFAULT now(),
  ended_at timestamptz,
  CHECK (trainer_id <> client_id)
);
CREATE UNIQUE INDEX one_active_relationship ON coaching_relationship (trainer_id, client_id) WHERE ended_at IS NULL;
CREATE INDEX relationship_by_client ON coaching_relationship (client_id, started_at DESC);

CREATE TABLE conversation (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  relationship_id uuid UNIQUE NOT NULL REFERENCES coaching_relationship(id),
  channel text NOT NULL DEFAULT 'youcan' CHECK (channel = 'youcan'),
  last_sequence bigint NOT NULL DEFAULT 0,
  activity_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE conversation_member (
  conversation_id uuid NOT NULL REFERENCES conversation(id),
  user_id uuid NOT NULL REFERENCES connect_user(id),
  delivered_through bigint NOT NULL DEFAULT 0,
  read_through bigint NOT NULL DEFAULT 0,
  muted boolean NOT NULL DEFAULT false,
  archived boolean NOT NULL DEFAULT false,
  pinned boolean NOT NULL DEFAULT false,
  PRIMARY KEY (conversation_id, user_id),
  CHECK (delivered_through >= read_through)
);
CREATE INDEX conversation_by_user ON conversation_member (user_id, conversation_id);

CREATE TABLE attachment (
  id uuid PRIMARY KEY,
  conversation_id uuid NOT NULL REFERENCES conversation(id),
  owner_id uuid NOT NULL REFERENCES connect_user(id),
  filename text NOT NULL,
  mime text NOT NULL,
  size_bytes integer NOT NULL CHECK (size_bytes > 0),
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (conversation_id, id)
);
CREATE TABLE message (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  conversation_id uuid NOT NULL,
  sender_id uuid NOT NULL,
  client_id uuid NOT NULL,
  sequence bigint NOT NULL,
  kind text NOT NULL CHECK (kind IN ('text', 'attachment', 'workout', 'check_in', 'check_in_response', 'form_review')),
  body text NOT NULL DEFAULT '',
  payload jsonb NOT NULL DEFAULT '{}',
  attachment_id uuid,
  reply_to uuid,
  created_at timestamptz NOT NULL DEFAULT now(),
  edited_at timestamptz,
  deleted_at timestamptz,
  UNIQUE (conversation_id, sender_id, client_id),
  UNIQUE (conversation_id, sequence),
  UNIQUE (conversation_id, id),
  UNIQUE (attachment_id),
  FOREIGN KEY (conversation_id, sender_id) REFERENCES conversation_member(conversation_id, user_id),
  FOREIGN KEY (conversation_id, reply_to) REFERENCES message(conversation_id, id),
  FOREIGN KEY (conversation_id, attachment_id) REFERENCES attachment(conversation_id, id)
);
CREATE TABLE message_reaction (
  message_id uuid NOT NULL REFERENCES message(id),
  user_id uuid NOT NULL REFERENCES connect_user(id),
  emoji text NOT NULL,
  PRIMARY KEY (message_id, user_id)
);
CREATE TABLE hidden_message (
  message_id uuid NOT NULL REFERENCES message(id),
  user_id uuid NOT NULL REFERENCES connect_user(id),
  PRIMARY KEY (message_id, user_id)
);
CREATE TABLE coaching_response (
  message_id uuid PRIMARY KEY REFERENCES message(id),
  user_id uuid NOT NULL REFERENCES connect_user(id),
  decision text NOT NULL CHECK (decision IN ('accepted', 'declined', 'changes_requested')),
  updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE conversation_event (
  conversation_id uuid NOT NULL REFERENCES conversation(id),
  sequence bigint NOT NULL,
  kind text NOT NULL,
  message_id uuid REFERENCES message(id),
  created_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (conversation_id, sequence)
);

CREATE TABLE coaching_block (
  user_id uuid NOT NULL REFERENCES connect_user(id),
  blocked_id uuid NOT NULL REFERENCES connect_user(id),
  created_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, blocked_id)
);
CREATE TABLE connect_audit (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  actor_id uuid REFERENCES connect_user(id),
  action text NOT NULL,
  target_id uuid NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE external_event (
  session_id text NOT NULL,
  digest text NOT NULL,
  provider_message_id text NOT NULL,
  event_type text NOT NULL,
  received_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (session_id, digest)
);
