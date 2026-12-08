# Lmaw9af (الموقف) — Plateforme de Mise en Relation d'Artisans à Casablanca

Plateforme marocaine de mise en relation directe entre clients et artisans / prestataires de proximité, conçue selon le cahier des charges fonctionnel et technique.

---

## 🌟 Caractéristiques & Choix d'Implémentation Validés

1. **Zone Pilote Exclusive :** **Grand Casablanca** et ses 16 arrondissements & quartiers majeurs (Maârif, Bourgogne, Gauthier, Anfa, Ain Diab, Derb Sultan, Hay Hassani, Sidi Maârouf, Oulfa, Roches Noires, Belvédère, Ain Sebaâ, Sidi Moumen, etc.).
2. **Event Streaming Apache Kafka :** Découplage asynchrone pour les événements vitaux (`lmaw9af.requests.created`, `lmaw9af.quotes.submitted`, `lmaw9af.quotes.accepted`, `lmaw9af.messages.sent`, `lmaw9af.providers.verified`).
3. **Authentification Google & Rôle Unique :** Inscription avec choix unique et immuable du rôle : soit **Client**, soit **Prestataire / Artisan** (sécurité et étanchéité des responsabilités).
4. **Bilingue Intégral :** Français & Arabe marocain / Darija (avec bascule automatique du sens de lecture LTR / RTL).
5. **Transparence Tarifaire & Devis Figé :** Calcul vérifié serveur : `Total = Main d'œuvre + Déplacement + Matériel`.
6. **Confidentialité & Protection de la Vie Privée (Loi CNDP 09-08) :** L'adresse exacte du domicile reste rigoureusement masquée tant que les deux parties n'ont pas validé le devis.
7. **Deux Modes de Déplacement :** Mode A (Le client se déplace) ou Mode B (L'artisan se déplace à domicile) ou Sans déplacement.
8. **Stockage d'images Cloudinary :** Photos de demandes, réalisations et pièces jointes publiques via un preset unsigned; les pièces d'identité CIN restent privées.

---

## 🏗️ Architecture du Projet

```
Lmaw9af/
├── backend/                  # API NestJS / Express + TypeScript
│   ├── src/
│   │   ├── controllers/      # Routes REST API
│   │   ├── services/         # Kafka, Geo/Casablanca, S3 Storage, Auth, DB
│   │   ├── middlewares/      # Auth JWT & Role Guards (CLIENT, PROVIDER, ADMIN)
│   │   ├── types/            # Interfaces de données TypeScript
│   │   └── main.ts           # Point d'entrée HTTP + WebSockets Socket.IO
│   ├── Dockerfile
│   └── package.json
│
├── frontend/                 # Application Web Next.js 14 / React + Tailwind CSS
│   ├── app/
│   │   ├── page.tsx          # Interface interactive (Explorer, Devis, Chat, Espace Artisan, Admin)
│   │   ├── i18n.ts           # Dictionnaire bilingue FR / AR (RTL)
│   │   ├── layout.tsx
│   │   └── globals.css
│   ├── Dockerfile
│   └── package.json
│
├── docs/                     # Documentation complète des Livrables 1 à 16
│   ├── LIVRABLES_1_A_4.md    # Cadrage produit, personas, stories Gherkin, matrice MVP
│   └── LIVRABLES_5_A_16.md   # Architecture, PostGIS, Kafka, API REST, CNDP
│
└── docker-compose.yml        # PostgreSQL/PostGIS, pgAdmin, backend; Kafka disponible via profil events
```

---

## Démarrage local (Windows / PowerShell)

Les services ne démarrent pas automatiquement. Prérequis : Node.js 20+, Flutter et Dart
compatibles avec `mobile_app/pubspec.yaml` (Dart 3.11.4), et Google Chrome pour la version web
de l’application Flutter. Docker n’est pas requis pour ce mode.

### 1. Installer les dépendances (une fois)

Depuis la racine du projet, ouvrez un terminal PowerShell pour chaque commande :

```powershell
cd backend
npm ci
```

```powershell
cd frontend
npm ci
```

```powershell
cd mobile_app
flutter pub get
```

Le backend utilise Cloudinary pour les photos de demandes, les réalisations et les photos
envoyées dans la messagerie. Le preset unsigned `flutter_Lmaw9af` place les fichiers dans
`flutter_uploads`. Pour un lancement local sans Docker, créez `backend/.env` à partir de
`backend/.env.example`. Le Cloud name et le preset sont publics par conception pour un preset
unsigned; aucune clé API ni clé secrète Cloudinary ne doit être ajoutée au dépôt. Les documents
de vérification (CIN) restent dans le stockage privé local et ne sont pas envoyés avec ce preset.

### 2. Lancer les trois services

Laissez chaque commande tourner dans son propre terminal :

```powershell
cd backend
npm run start:dev
```

```powershell
cd frontend
npm run dev
```

```powershell
cd mobile_app
flutter run -d web-server --release --web-hostname 0.0.0.0 --web-port=8082
```

### 3. Vérifier les accès

- **Portail Web :** <http://localhost:3000>
- **Administration :** <http://localhost:3000/admin>
- **Application Flutter :** <http://localhost:8082>
- **État de l’API :** <http://localhost:4000/health> (doit afficher `"status":"UP"`)

### Ouvrir l’application sur un téléphone

Le téléphone et le PC doivent être connectés au même réseau Wi-Fi. Dans le terminal du PC,
exécutez `ipconfig` et repérez l’adresse IPv4 de l’adaptateur Wi-Fi (par exemple
`192.168.1.25`). Sur le téléphone, ouvrez `http://<IP-DU-PC>:8082`. Dans l’application mobile,
ouvrez la configuration **Serveur API**, saisissez `http://<IP-DU-PC>:4000`, puis validez.
Autorisez Flutter/Dart dans le pare-feu Windows si celui-ci le demande. Pour un émulateur
Android, l’adresse API par défaut est `http://10.0.2.2:4000` (la passerelle vers le PC hôte).
Un appareil Android physique peut aussi être lancé avec `flutter run -d <ID_APPAREIL>` après
activation du débogage USB ; configurez alors l’adresse IP du PC comme pour le téléphone.

### Limites du mode local

Mode memoire : secours lorsque PostgreSQL est desactive. Pour la persistance locale, demarrez PostgreSQL/PostGIS et l?API avec `docker compose up -d postgres pgadmin backend`. Le port PostgreSQL sur l?hote est 5433 par defaut.

### Devis recommandés et suivi de déplacement

- Dans le formulaire de devis artisan, laisser vides le prix de déplacement, la durée de trajet
  ou la durée d’intervention pour appliquer les recommandations. Le calcul part de la distance
  estimée et s’ajuste avec les devis acceptés comparables et les trajets réels déclarés.
- Après l’acceptation, un message système apparaît dans la conversation et l’artisan peut choisir
  **Partager ma position**. Le partage GPS est volontaire et limité à la demande acceptée/en cours.
  Le mobile envoie les points par REST à l’API ; Kafka les transporte et Sedona les enrichit avant
  leur insertion durable dans `app_provider_location_events` via PostGIS. La carte interroge la
  dernière position par REST toutes les 5 secondes. Socket.IO reste utilisé pour le chat. Le suivi
  fonctionne lorsque l’écran de demande reste ouvert (pas de suivi en arrière-plan).
- L’artisan peut déclarer le coût et la durée réellement constatés avant de terminer son
  intervention en mode B ; en mode A, le client peut déclarer la durée à la clôture. Ce relevé
  est facultatif. Les positions du trajet sont conservées dans PostGIS avec leur horodatage ; les
  coordonnées GPS et l’historique sont écrits par le flux Kafka/Sedona.
- Les cartes utilisent les tuiles OpenStreetMap et affichent les positions partagées ainsi
  que le tracé routier lorsqu’un moteur OSRM est configuré. Kafka et le profil Docker `sedona`
  doivent être actifs pour accepter et persister les positions GPS.
- Pour obtenir une distance, une durée et un tracé sur les routes OSM, définissez
  `OSRM_BASE_URL` avec l’adresse d’un serveur OSRM privé (ex. `http://osrm:5000` depuis
  Docker, ou `http://localhost:5000` en lancement local). Sans ce réglage, l’API conserve
  l’estimation indicative actuelle et la carte montre un segment direct. Le serveur de
  démonstration OSRM est réservé à un usage non commercial raisonnable, limité à une requête
  par seconde et sans garantie de disponibilité ([règles du serveur de démonstration](https://github.com/Project-OSRM/osrm-backend/wiki/Demo-server)).

### Afficher la base PostGIS dans pgAdmin (optionnel)

Le port hôte Docker est `5433` par défaut afin de ne pas entrer en conflit avec un PostgreSQL
déjà installé sur `5432`. Depuis la racine du projet, démarrez uniquement la base :

```powershell
docker compose up -d postgres pgadmin backend
```

Dans pgAdmin, enregistrez un nouveau serveur avec :

- **Host name/address :** `postgres` (pgAdmin conteneurisé) ou `localhost` (pgAdmin externe)
- **Port :** `5432` (conteneurisé) ou `5433` (depuis l’hôte)
- **Maintenance database :** `lmaw9af_db`
- **Username / Password :** les valeurs `POSTGRES_USER` / `POSTGRES_PASSWORD` de
  `docker-compose.yml`

Développez ensuite **Databases → lmaw9af_db → Schemas → public → Tables**. Le script SQL
initialise les tables PostGIS lors de la première création du volume. Pour utiliser un autre
port hôte, définissez `$env:POSTGRES_PORT` avant `docker compose up -d postgres`.

L?API persiste comptes, artisans, demandes, photos, devis, messages, avis et journaux dans des tables relationnelles. Les emplacements sont des geometries PostGIS SRID 4326 avec index GiST. Les requetes spatiales, Kafka et Sedona sont documentes dans `docs/POSTGIS_KAFKA_SEDONA.md`; Cloudinary et pgAdmin sont decrits dans `docs/CONFIGURATION_STOCKAGE.md`.
