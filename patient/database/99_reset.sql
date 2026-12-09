-- =============================================================================
-- 99_reset.sql : vide complètement la base "medical" (DEV uniquement !)
-- À exécuter sur la base medical, en tant que postgres, avant 01 et 02.
-- =============================================================================
DROP SCHEMA public CASCADE;
CREATE SCHEMA public;
GRANT ALL ON SCHEMA public TO postgres;
GRANT USAGE ON SCHEMA public TO medical_user;
