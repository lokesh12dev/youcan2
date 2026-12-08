ALTER TABLE trainer_profile
  ADD COLUMN certifications text NOT NULL DEFAULT '',
  ADD COLUMN experience text NOT NULL DEFAULT '',
  ADD COLUMN working_hours text NOT NULL DEFAULT '';

ALTER TABLE coaching_relationship
  ADD COLUMN client_goals text NOT NULL DEFAULT '',
  ADD COLUMN trainer_notes text NOT NULL DEFAULT '';

ALTER TABLE message DROP CONSTRAINT message_kind_check;
ALTER TABLE message ADD CONSTRAINT message_kind_check CHECK (kind IN (
  'text', 'attachment', 'workout', 'check_in', 'check_in_response', 'form_review',
  'nutrition_plan', 'library_recipe', 'skin_resource', 'nutrition_request'
));
