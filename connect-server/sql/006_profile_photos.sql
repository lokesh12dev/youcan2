CREATE TABLE profile_photo (
  user_id uuid PRIMARY KEY REFERENCES connect_user(id) ON DELETE CASCADE,
  revision uuid NOT NULL DEFAULT gen_random_uuid(),
  image bytea NOT NULL CHECK (octet_length(image) BETWEEN 1 AND 262144)
);
