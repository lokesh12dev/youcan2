ALTER TABLE conversation ADD COLUMN pinned_message_id uuid REFERENCES message(id) ON DELETE SET NULL;
