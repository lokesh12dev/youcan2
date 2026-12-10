ALTER TABLE trainer_profile
  ADD COLUMN timezone text NOT NULL DEFAULT 'UTC',
  ADD COLUMN appointment_minutes int NOT NULL DEFAULT 45 CHECK (appointment_minutes BETWEEN 15 AND 90),
  ADD COLUMN appointment_buffer int NOT NULL DEFAULT 10 CHECK (appointment_buffer BETWEEN 0 AND 60);

CREATE TABLE trainer_availability (
  trainer_id uuid NOT NULL REFERENCES trainer_profile(user_id) ON DELETE CASCADE,
  weekday int NOT NULL CHECK (weekday BETWEEN 1 AND 7),
  start_minute int NOT NULL CHECK (start_minute BETWEEN 0 AND 1439),
  end_minute int NOT NULL CHECK (end_minute BETWEEN 1 AND 1440),
  PRIMARY KEY (trainer_id, weekday, start_minute),
  CHECK (end_minute > start_minute)
);

CREATE TABLE trainer_availability_exception (
  trainer_id uuid NOT NULL REFERENCES trainer_profile(user_id) ON DELETE CASCADE,
  day date NOT NULL,
  start_minute int,
  end_minute int,
  PRIMARY KEY (trainer_id, day),
  CHECK ((start_minute IS NULL AND end_minute IS NULL)
    OR (start_minute BETWEEN 0 AND 1439 AND end_minute BETWEEN 1 AND 1440 AND end_minute > start_minute))
);
