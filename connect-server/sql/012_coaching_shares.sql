ALTER TABLE message DROP CONSTRAINT message_kind_check;
ALTER TABLE message ADD CONSTRAINT message_kind_check CHECK (kind IN (
  'text', 'attachment', 'workout', 'check_in', 'check_in_response', 'form_review',
  'nutrition_plan', 'library_recipe', 'skin_resource', 'nutrition_request',
  'exercise_reference', 'progress_update', 'appointment_share'
));
