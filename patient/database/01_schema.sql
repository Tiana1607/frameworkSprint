-- =============================================================================
-- 01_schema.sql : schéma du projet médical (base "medical")
-- Rôles applicatifs : PATIENT, MEDECIN (l'anonyme n'a pas de compte).
-- =============================================================================

BEGIN;

-- ---------- Comptes ----------
CREATE TABLE utilisateur (
    id                BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    email             VARCHAR(150) NOT NULL UNIQUE,
    sel               VARCHAR(32)  NOT NULL,
    mot_de_passe_hash CHAR(64)     NOT NULL,   -- SHA-256 hex de (sel || mot de passe)
    role              VARCHAR(10)  NOT NULL CHECK (role IN ('PATIENT', 'MEDECIN')),
    actif             BOOLEAN      NOT NULL DEFAULT TRUE,
    cree_le           TIMESTAMP    NOT NULL DEFAULT NOW()
);

-- ---------- Médecins ----------
CREATE TABLE medecin (
    id              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    utilisateur_id  BIGINT       NOT NULL UNIQUE REFERENCES utilisateur(id) ON DELETE CASCADE,
    nom             VARCHAR(80)  NOT NULL,
    prenom          VARCHAR(80)  NOT NULL,
    specialite      VARCHAR(100),
    numero_ordre    VARCHAR(30)  NOT NULL UNIQUE
);

-- ---------- Patients (l'id sert aussi pour le QR code : [id]_qrcode.jpeg) ----------
CREATE TABLE patient (
    id                  BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    utilisateur_id      BIGINT       UNIQUE REFERENCES utilisateur(id) ON DELETE SET NULL,
    nom                 VARCHAR(80)  NOT NULL,
    prenom              VARCHAR(80)  NOT NULL,
    date_naissance      DATE         NOT NULL CHECK (date_naissance <= CURRENT_DATE),
    sexe                CHAR(1)      NOT NULL CHECK (sexe IN ('M', 'F')),
    groupe_sanguin      VARCHAR(3)   CHECK (groupe_sanguin IN ('A+','A-','B+','B-','AB+','AB-','O+','O-')),
    telephone           VARCHAR(30),
    adresse             VARCHAR(200),
    medecin_referent_id BIGINT       REFERENCES medecin(id) ON DELETE SET NULL,
    cree_le             TIMESTAMP    NOT NULL DEFAULT NOW()
);

-- ---------- Antécédents médicaux ----------
CREATE TABLE antecedent (
    id          BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    patient_id  BIGINT       NOT NULL REFERENCES patient(id) ON DELETE CASCADE,
    type        VARCHAR(12)  NOT NULL CHECK (type IN ('MEDICAL', 'CHIRURGICAL', 'FAMILIAL', 'ALLERGIE')),
    description VARCHAR(500) NOT NULL,
    date_debut  DATE,
    cree_le     TIMESTAMP    NOT NULL DEFAULT NOW()
);

-- ---------- Consultations ----------
CREATE TABLE consultation (
    id               BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    patient_id       BIGINT       NOT NULL REFERENCES patient(id) ON DELETE CASCADE,
    medecin_id       BIGINT       REFERENCES medecin(id) ON DELETE SET NULL,
    date_consultation TIMESTAMP   NOT NULL DEFAULT NOW(),
    motif            VARCHAR(300),
    notes            TEXT
);

-- ---------- Symptômes (catalogue) et symptômes saisis ----------
CREATE TABLE symptome (
    id      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code    VARCHAR(40)  NOT NULL UNIQUE,      -- identifiant stable pour le modèle de prédiction
    libelle VARCHAR(120) NOT NULL
);

CREATE TABLE consultation_symptome (
    consultation_id BIGINT   NOT NULL REFERENCES consultation(id) ON DELETE CASCADE,
    symptome_id     BIGINT   NOT NULL REFERENCES symptome(id),
    intensite       SMALLINT NOT NULL DEFAULT 1 CHECK (intensite BETWEEN 1 AND 5),
    PRIMARY KEY (consultation_id, symptome_id)
);

-- ---------- Diagnostics (proposés par le modèle ou posés par le médecin) ----------
CREATE TABLE diagnostic (
    id              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    consultation_id BIGINT        NOT NULL REFERENCES consultation(id) ON DELETE CASCADE,
    maladie         VARCHAR(150)  NOT NULL,
    probabilite     NUMERIC(5,4)  CHECK (probabilite BETWEEN 0 AND 1),
    source          VARCHAR(10)   NOT NULL CHECK (source IN ('MODELE', 'MEDECIN')),
    valide          BOOLEAN       NOT NULL DEFAULT FALSE,   -- confirmé par un médecin
    cree_le         TIMESTAMP     NOT NULL DEFAULT NOW()
);

-- ---------- Ordonnances ----------
CREATE TABLE ordonnance (
    id              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    consultation_id BIGINT       REFERENCES consultation(id) ON DELETE SET NULL,
    patient_id      BIGINT       NOT NULL REFERENCES patient(id) ON DELETE CASCADE,
    medecin_id      BIGINT       REFERENCES medecin(id) ON DELETE SET NULL,
    date_emission   DATE         NOT NULL DEFAULT CURRENT_DATE,
    remarques       VARCHAR(500)
);

CREATE TABLE ordonnance_ligne (
    id            BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    ordonnance_id BIGINT       NOT NULL REFERENCES ordonnance(id) ON DELETE CASCADE,
    medicament    VARCHAR(150) NOT NULL,
    posologie     VARCHAR(200) NOT NULL,
    duree_jours   SMALLINT     CHECK (duree_jours > 0)
);

-- ---------- Index ----------
CREATE INDEX idx_patient_medecin      ON patient(medecin_referent_id);
CREATE INDEX idx_antecedent_patient   ON antecedent(patient_id);
CREATE INDEX idx_consultation_patient ON consultation(patient_id);
CREATE INDEX idx_consultation_medecin ON consultation(medecin_id);
CREATE INDEX idx_diagnostic_consult   ON diagnostic(consultation_id);
CREATE INDEX idx_ordonnance_patient   ON ordonnance(patient_id);
CREATE INDEX idx_ligne_ordonnance     ON ordonnance_ligne(ordonnance_id);

-- ---------- Droits pour l'utilisateur applicatif ----------
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO medical_user;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO medical_user;

COMMIT;
