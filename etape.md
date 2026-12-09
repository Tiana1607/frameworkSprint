# Projet médical : patients, QR code et diagnostic (framework sprint)

Document de cadrage adapté à la structure `framework/sprint/patient` : sujet, architecture, organisation des dossiers, usage du framework `mg.itu` et configuration de l'environnement. Le découpage détaillé en sections vient ensuite.

---

## 1. Compréhension du sujet

### Objectif

Gérer des patients (antécédents médicaux, ordonnances, médecins). Chaque patient a un **id unique** et un **QR code**. Scanner le QR code ouvre une page PHP qui reçoit l'id en paramètre et interroge un **web service Java**, construit avec **le framework sprint**.

### Exigences fonctionnelles

- CRUD patient
- Antécédents médicaux, ordonnances, médecins
- Saisie de symptômes puis **modèle de classification / prédiction** qui propose un diagnostic
- Rôles : **anonyme**, **patient**, **médecin**

### Exigences techniques

- **MVC** avec le framework sprint (pas de Spring MVC)
- **Microservices / multi-tiers**
- **Sécurité** : n'exposer que les infos nécessaires (surtout côté PHP, donc côté anonyme)
- Pas de librairie externe pour l'instant : s'appuyer sur HTTP (client HTTP du JDK, `curl` en PHP)

---

## 2. Architecture cible

```
                +-------------------+
 Scan QR  --->  |  PHP (Apache :77) |  --HTTP-->  Web service Java (Tomcat 10.0.16 :8081)
                |  /patient/[id]    |             /monapp/app/*  (framework sprint)
                +-------------------+             controllers -> repository -> PostgreSQL
                         ^                                  ^
                         | sert les images                  | GET getAll() (JSON)
                +-------------------+                       |
                |   CDN (dossier)   |       +--------------------------------+
                |  /usr/local/cdn   | <---- | Programme autonome (standalone) |
                +-------------------+       +--------------------------------+
```

### Programme autonome

1. Client HTTP : appelle `getAll()` du `PatientController` et récupère la liste JSON des patients
2. Pour chaque patient : génère un QR code dont le contenu est `http://localhost:77/patient/[id]` (URL lue depuis un fichier de configuration, jamais en dur)
3. Sauvegarde en JPEG : `/usr/local/cdn/patient/qrcode/[id]_qrcode.jpeg`, **seulement si le fichier est absent**
4. Apache sert ensuite ce dossier

### Flux avec RabbitMQ (étape suivante)

```
Standalone QR -> Producer -> [ Queue RabbitMQ ] -> Consumer -> génération / sauvegarde QR
```

### Points d'attention

- **QR sans librairie externe** : générer un QR code à la main est très lourd (encodage, correction d'erreur Reed-Solomon, masques). À clarifier avec le prof : « pas de librairie externe » vaut-il pour tout le projet ou seulement pour le PHP / HTTP ?
- **Port 77** : port privilégié (< 1024). Apache le gère (démarré en root), pas un programme Java lancé en simple utilisateur.
- **Sécurité PHP** : valider l'id (entier), aucune donnée sensible dans l'URL, réponse limitée au strict nécessaire pour un anonyme, entêtes de sécurité.

---

## 3. Structure des dossiers

### 3.1 Le web service `patient/` (ta structure actuelle)

```
patient/
├── build/
│   └── classes/                  # sortie de compilation (ignorée par git)
├── src/
│   └── main/
│       ├── java/
│       │   ├── controllers/      # PatientController, MedecinController, ...
│       │   ├── models/           # Patient, Medecin, Antecedent, Ordonnance, Symptome, Diagnostic
│       │   └── repository/       # accès à PostgreSQL
│       └── webapp/
│           └── WEB-INF/
│               └── views/        # vues (sources)
├── test/                         # appli de déploiement / test (comme ton dossier test/ du framework)
│   ├── build/
│   └── webapp/
│       └── WEB-INF/
│           ├── classes/          # classes compilées déployées
│           └── lib/              # jar du framework + dépendances
└── webapp/
    └── WEB-INF/
        └── views/                # copie des vues (à confirmer : générée par deploy.sh ?)
```

### 3.2 Rôle de chaque dossier

| Dossier                                | Contenu pour ce projet                                                                                              |
| -------------------------------------- | ------------------------------------------------------------------------------------------------------------------- |
| `src/main/java/controllers`            | Contrôleurs du framework : `PatientController` (CRUD + `getAll()` JSON), contrôleurs médecin, ordonnance, symptômes |
| `src/main/java/models`                 | Classes métier et objets de formulaire                                                                              |
| `src/main/java/repository`             | Requêtes PostgreSQL (le framework reste indépendant de Spring ; la persistance est côté appli)                      |
| `src/main/webapp/WEB-INF/views`        | Vues renvoyées via `ModelView`                                                                                      |
| `build/classes`                        | Compilation du code de `src/main/java`                                                                              |
| `test/webapp/WEB-INF/classes` et `lib` | Ce qui est réellement déployé sur Tomcat : classes + jar du framework                                               |
| `webapp/WEB-INF/views`                 | Doublon des vues : à confirmer s'il est copié par `deploy.sh`, auquel cas on l'ignore dans git                      |

### 3.3 Flux de build supposé (à confirmer avec ton `deploy.sh`)

```
src/main/java  --javac-->  build/classes  --copie-->  test/webapp/WEB-INF/classes
framework.jar  ----------------------------copie-->  test/webapp/WEB-INF/lib
src/main/webapp/WEB-INF/views  --copie-->  webapp/WEB-INF/views  -->  war  -->  Tomcat (:8081, /monapp)
```

### 3.4 Dossiers frères de `patient/` (dans `sprint/`)

```
sprint/
├── src/main/java/mg/itu/   # le framework lui-même
├── patient/                # web service médical (ci-dessus)
├── qr-standalone/          # programme autonome : client HTTP + génération QR (+ producer/consumer RabbitMQ)
├── php/                    # pages PHP, copiées dans /var/www/medical
└── deploy.sh
```

---

## 4. Utilisation du framework sprint

### 4.1 Ce que le framework apporte déjà

| Besoin du projet                  | Fonctionnalité du framework                                          | Où dans `patient/`                    |
| --------------------------------- | -------------------------------------------------------------------- | ------------------------------------- |
| Point d'entrée unique             | `FrontControllerServlet`, servlet sur `/app/*`                       | Configuré une fois                    |
| Découverte des contrôleurs        | Annotations + `ClassScanner`, `UrlMapping` / `UrlMethod`             | `controllers/`                        |
| `getAll()` en JSON                | `@WebAPI` (sprint 6)                                                 | `PatientController`                   |
| Pages et formulaires              | `ModelView` (sprint 5), arguments de formulaire et objets (7 / 7bis) | `controllers/` + `views/` + `models/` |
| Fichiers importés                 | `MapFile` (sprint 8)                                                 | Pièces jointes éventuelles            |
| Utilisateur connecté              | `MySession` (sprint 9)                                               | Authentification                      |
| Rôles anonyme / patient / médecin | `@Authenticated` (10) et `@Role` (10bis)                             | Sur les méthodes des contrôleurs      |
| Contrôleurs sans état             | Singleton, `ControllerRegistry` (sprint 11)                          | Tous les contrôleurs                  |
| PostgreSQL                        | Couplage Spring (5bis) ou JDBC, hors du framework                    | `repository/`                         |

### 4.2 Principes à respecter

- Le **framework reste indépendant de Spring** ; `patient/` n'est qu'un consommateur du jar.
- Ne pas modifier `GetArgController` ; les besoins JSON passent par `JsonUtil`.
- Le jar du framework n'est jamais copié à la main dans `test/webapp/WEB-INF/lib` : c'est `deploy.sh` qui le fait (ce dossier est ignoré par git).

### 4.3 Correspondance rôles / accès

| Rôle    | Peut faire                                                                    |
| ------- | ----------------------------------------------------------------------------- |
| Anonyme | Consulter les infos minimales d'un patient via le QR (page PHP), rien de plus |
| Patient | Voir son dossier et ses ordonnances, saisir ses symptômes                     |
| Médecin | CRUD patient, antécédents, ordonnances, voir le diagnostic proposé            |

---

## 5. Configuration de l'environnement (Ubuntu)

### 5.1 Vue d'ensemble

| Composant      | Rôle                                | Port              |
| -------------- | ----------------------------------- | ----------------- |
| Tomcat 10.0.16 | Web service Java (framework sprint) | 8081              |
| PostgreSQL     | Base de données                     | 5432              |
| Apache + PHP   | Page du QR code + service du CDN    | 77                |
| RabbitMQ       | Message broker                      | 5672 (UI : 15672) |
| Dossier CDN    | Stockage des JPEG                   | /                 |

### 5.2 Paquets de base

```bash
sudo apt update
sudo apt install -y openjdk-17-jdk maven curl git
java -version
mvn -version
```

> Tomcat 10.0.16 (jakarta.servlet) fonctionne avec Java 11 ou 17.

### 5.3 PostgreSQL

```bash
sudo apt install -y postgresql
sudo systemctl enable --now postgresql
sudo -u postgres psql -c "CREATE DATABASE medical;"
sudo -u postgres psql -c "CREATE USER medical_user WITH PASSWORD 'change_me';"
sudo -u postgres psql -c "GRANT ALL PRIVILEGES ON DATABASE medical TO medical_user;"
```

Ne commite jamais le mot de passe : il va dans un fichier `*.local.properties` ou `.env`, ignoré par git.

### 5.4 Apache + PHP sur le port 77

```bash
sudo apt install -y apache2 php libapache2-mod-php php-curl
```

Dans `/etc/apache2/ports.conf`, ajouter :

```apache
Listen 77
```

Créer `/etc/apache2/sites-available/medical.conf` :

```apache
<VirtualHost *:77>
    DocumentRoot /var/www/medical

    # Les QR codes servis depuis le CDN
    Alias /cdn /usr/local/cdn
    <Directory /usr/local/cdn>
        Options -Indexes
        Require all granted
    </Directory>

    <Directory /var/www/medical>
        AllowOverride All
        Require all granted
    </Directory>
</VirtualHost>
```

Activer :

```bash
sudo mkdir -p /var/www/medical
sudo a2ensite medical
sudo a2enmod rewrite headers
sudo systemctl restart apache2
```

> `/patient/[id]` demandera une règle de réécriture (`mod_rewrite`) vers un script PHP.

### 5.5 Dossier CDN

```bash
sudo mkdir -p /usr/local/cdn/patient/qrcode
sudo chown -R $USER:www-data /usr/local/cdn
sudo chmod -R 775 /usr/local/cdn
```

Le programme autonome (ton utilisateur) écrit, Apache (`www-data`) lit.

```bash
echo test > /usr/local/cdn/patient/qrcode/test.txt
curl http://localhost:77/cdn/patient/qrcode/test.txt
```

### 5.6 RabbitMQ

```bash
sudo apt install -y rabbitmq-server
sudo systemctl enable --now rabbitmq-server
sudo rabbitmq-plugins enable rabbitmq_management
sudo rabbitmqctl add_user medical medical_pwd
sudo rabbitmqctl set_user_tags medical administrator
sudo rabbitmqctl set_permissions -p / medical ".*" ".*" ".*"
```

Interface web : http://localhost:15672

### 5.7 Tomcat et git

Tomcat 10.0.16, port 8081, contexte `/monapp`, servlet sur `/app/*`, déploiement via `deploy.sh`.

Git : le `.gitignore` fourni va à la racine du dépôt. Les dossiers `build/`, `test/build/`, `test/webapp/WEB-INF/classes/` et `test/webapp/WEB-INF/lib/` n'y sont jamais commités. Vérifie ce qui sera suivi avec :

```bash
git init   # si pas encore fait
git status --short
```

### 5.8 Vérification finale

```bash
systemctl is-active postgresql apache2 rabbitmq-server
curl -I http://localhost:77/
curl -I http://localhost:8081/
ls -ld /usr/local/cdn/patient/qrcode
```

Tout doit répondre avant de commencer les sections.

---

## 6. Découpage proposé en sections

1. **Web service sur le framework** : `models/` et `repository/`, puis `PatientController` (CRUD, `getAll()` en `@WebAPI`), singleton
2. **Rôles et sécurité** : `MySession`, `@Authenticated`, `@Role` (anonyme / patient / médecin)
3. **Page PHP sécurisée** : `/patient/[id]`, validation de l'id, infos minimales, appel HTTP vers le web service
4. **Programme autonome** : client HTTP sur `getAll()`, génération des QR, sauvegarde dans le CDN si absent
5. **RabbitMQ** : producer / consumer / queue
6. **Antécédents, ordonnances, médecins** : formulaires, `ModelView`, `views/`
7. **Symptômes et diagnostic** : saisie, modèle de classification / prédiction
