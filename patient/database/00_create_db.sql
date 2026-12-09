-- =============================================================================
-- 00_create_db.sql : rôle et base de données (à exécuter en tant que postgres)
-- Idempotent : peut être relancé sans erreur.
-- =============================================================================

DO $$
BEGIN
    IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'medical_user') THEN
        CREATE ROLE medical_user LOGIN PASSWORD 'j';
    END IF;
END
$$;

SELECT 'CREATE DATABASE medical OWNER medical_user ENCODING ''UTF8'''
WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = 'medical')
\gexec
