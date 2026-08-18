-- Run this in the Supabase SQL editor before pointing Passbolt at the project.
-- Use the direct Postgres connection (port 5432), not the transaction pooler.

CREATE SCHEMA IF NOT EXISTS passbolt;

GRANT USAGE, CREATE ON SCHEMA passbolt TO postgres;
GRANT ALL ON SCHEMA passbolt TO postgres;
ALTER DEFAULT PRIVILEGES IN SCHEMA passbolt GRANT ALL ON TABLES TO postgres;
ALTER DEFAULT PRIVILEGES IN SCHEMA passbolt GRANT ALL ON SEQUENCES TO postgres;
