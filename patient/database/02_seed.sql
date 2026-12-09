-- =============================================================================
-- 02_seed.sql : données de démonstration (DEV uniquement)
-- Mots de passe de démo : medecin123 / patient123
-- Hash = SHA-256 hex de (sel || mot de passe). À reproduire côté Java avec
-- MessageDigest("SHA-256") : aucune librairie externe nécessaire.
-- =============================================================================

BEGIN;

-- ---------- Comptes ----------
INSERT INTO utilisateur (email, sel, mot_de_passe_hash, role) VALUES
 ('dr.rakoto@medical.test',    'selA1', encode(sha256(convert_to('selA1' || 'medecin123', 'UTF8')), 'hex'), 'MEDECIN'),
 ('dr.rasoa@medical.test',     'selA2', encode(sha256(convert_to('selA2' || 'medecin123', 'UTF8')), 'hex'), 'MEDECIN'),
 ('jean.andria@medical.test',  'selB1', encode(sha256(convert_to('selB1' || 'patient123', 'UTF8')), 'hex'), 'PATIENT'),
 ('lala.ravao@medical.test',   'selB2', encode(sha256(convert_to('selB2' || 'patient123', 'UTF8')), 'hex'), 'PATIENT');

-- ---------- Médecins ----------
INSERT INTO medecin (utilisateur_id, nom, prenom, specialite, numero_ordre)
SELECT id, 'Rakoto', 'Hery', 'Médecine générale', 'ORD-0001' FROM utilisateur WHERE email = 'dr.rakoto@medical.test';
INSERT INTO medecin (utilisateur_id, nom, prenom, specialite, numero_ordre)
SELECT id, 'Rasoa', 'Naina', 'Pédiatrie', 'ORD-0002' FROM utilisateur WHERE email = 'dr.rasoa@medical.test';

-- ---------- Patients (4 avec ou sans compte) ----------
INSERT INTO patient (utilisateur_id, nom, prenom, date_naissance, sexe, groupe_sanguin, telephone, adresse, medecin_referent_id)
SELECT u.id, 'Andria', 'Jean', DATE '1990-04-12', 'M', 'O+', '034 00 000 01', 'Antananarivo',
       (SELECT id FROM medecin WHERE numero_ordre = 'ORD-0001')
FROM utilisateur u WHERE u.email = 'jean.andria@medical.test';

INSERT INTO patient (utilisateur_id, nom, prenom, date_naissance, sexe, groupe_sanguin, telephone, adresse, medecin_referent_id)
SELECT u.id, 'Ravao', 'Lala', DATE '1985-09-30', 'F', 'A+', '034 00 000 02', 'Antananarivo',
       (SELECT id FROM medecin WHERE numero_ordre = 'ORD-0001')
FROM utilisateur u WHERE u.email = 'lala.ravao@medical.test';

INSERT INTO patient (nom, prenom, date_naissance, sexe, groupe_sanguin, telephone, adresse, medecin_referent_id) VALUES
 ('Razafy',  'Miora', DATE '2018-02-05', 'F', 'B+', '034 00 000 03', 'Antsirabe',  (SELECT id FROM medecin WHERE numero_ordre = 'ORD-0002')),
 ('Rabe',    'Tojo',  DATE '1972-11-18', 'M', 'AB-', '034 00 000 04', 'Toamasina', (SELECT id FROM medecin WHERE numero_ordre = 'ORD-0001'));

-- ---------- Antécédents ----------
INSERT INTO antecedent (patient_id, type, description, date_debut)
SELECT id, 'ALLERGIE', 'Allergie à la pénicilline', DATE '2010-06-01' FROM patient WHERE nom = 'Andria';
INSERT INTO antecedent (patient_id, type, description, date_debut)
SELECT id, 'CHIRURGICAL', 'Appendicectomie', DATE '2005-03-14' FROM patient WHERE nom = 'Ravao';
INSERT INTO antecedent (patient_id, type, description)
SELECT id, 'FAMILIAL', 'Diabète de type 2 chez le père' FROM patient WHERE nom = 'Rabe';

-- ---------- Catalogue de symptômes ----------
INSERT INTO symptome (code, libelle) VALUES
 ('FIEVRE',        'Fièvre'),
 ('TOUX',          'Toux'),
 ('CEPHALEE',      'Maux de tête'),
 ('FATIGUE',       'Fatigue'),
 ('NAUSEE',        'Nausées'),
 ('DOULEUR_GORGE', 'Mal de gorge'),
 ('COURBATURES',   'Courbatures'),
 ('DIARRHEE',      'Diarrhée');

-- ---------- Une consultation complète ----------
INSERT INTO consultation (patient_id, medecin_id, motif, notes)
SELECT p.id, p.medecin_referent_id, 'Fièvre et toux depuis 3 jours', 'Pas de difficulté respiratoire.'
FROM patient p WHERE p.nom = 'Andria';

INSERT INTO consultation_symptome (consultation_id, symptome_id, intensite)
SELECT c.id, s.id, v.intensite
FROM consultation c
JOIN patient p ON p.id = c.patient_id AND p.nom = 'Andria'
JOIN (VALUES ('FIEVRE', 4), ('TOUX', 3), ('COURBATURES', 2)) AS v(code, intensite) ON TRUE
JOIN symptome s ON s.code = v.code;

INSERT INTO diagnostic (consultation_id, maladie, probabilite, source, valide)
SELECT c.id, 'Grippe', 0.7800, 'MODELE', TRUE
FROM consultation c JOIN patient p ON p.id = c.patient_id AND p.nom = 'Andria';

INSERT INTO ordonnance (consultation_id, patient_id, medecin_id, remarques)
SELECT c.id, c.patient_id, c.medecin_id, 'Repos et hydratation'
FROM consultation c JOIN patient p ON p.id = c.patient_id AND p.nom = 'Andria';

INSERT INTO ordonnance_ligne (ordonnance_id, medicament, posologie, duree_jours)
SELECT o.id, v.medicament, v.posologie, v.duree
FROM ordonnance o
JOIN (VALUES ('Paracétamol 500 mg', '1 comprimé toutes les 6 heures si fièvre', 5),
             ('Sirop antitussif',   '10 ml matin et soir', 5)) AS v(medicament, posologie, duree) ON TRUE;

COMMIT;
