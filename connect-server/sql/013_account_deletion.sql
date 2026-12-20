ALTER TABLE connect_user ADD COLUMN deleted_at timestamptz;

CREATE INDEX connect_user_deleted ON connect_user (deleted_at) WHERE deleted_at IS NOT NULL;
