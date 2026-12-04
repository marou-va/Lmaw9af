# Lmaw9af (الموقف) — Livrables Techniques & Architecture (Phases 5 à 16)

---

## 5. Architecture Technique

### 5.1 Diagramme d'Architecture Globale (Mermaid)

```mermaid
graph TD
    subgraph Clients
        WebClient["App Web Client / Artisan (Next.js 14 / React - FR & AR/RTL)"]
        AdminWeb["Console d'Administration (React / Next.js)"]
    end

    subgraph API_Gateway_Backend["Backend API (NestJS / TypeScript)"]
        AuthModule["Auth Module (Google OAuth & JWT)"]
        ProfileModule["Profiles & Verification (CIN CNDP)"]
        RequestModule["Service Requests & Quotes State Machine"]
        GeoModule["Geo & Casablanca Districts Module"]
        ChatGateway["WebSocket Gateway (Socket.IO)"]
        KafkaProducer["Kafka Producer / Event Streamer"]
        S3Service["S3 Object Storage Service (AWS / MinIO)"]
    end

    subgraph Messaging_Stream["Event Streaming"]
        KafkaBroker["Apache Kafka Broker"]
        KafkaConsumer["Event Handlers & Notification Service"]
    end

    subgraph Data_Storage["Persistance & Données"]
        Postgres["PostgreSQL + PostGIS (Données Relationnelles & Coordonnées Spatiales)"]
        S3Bucket["Bucket S3 Privé (Portfolios & Justificatifs CIN chiffrés)"]
    end

    subgraph External_Services["Services Tiers"]
        GoogleAuth["Google Identity Platform"]
        GoogleMaps["Google Maps Platform (Distance Matrix & Geocoding)"]
    end

    WebClient -->|HTTPS REST| AuthModule
    WebClient -->|WSS Socket.IO| ChatGateway
    AdminWeb -->|HTTPS REST| RequestModule
    AdminWeb -->|HTTPS REST| ProfileModule

    AuthModule --> GoogleAuth
    GeoModule --> GoogleMaps
    ChatGateway --> KafkaProducer
    RequestModule --> KafkaProducer

    KafkaProducer --> KafkaBroker
    KafkaBroker --> KafkaConsumer

    ProfileModule --> Postgres
    RequestModule --> Postgres
    GeoModule --> Postgres
    ProfileModule --> S3Bucket
```

### 5.2 Responsabilités des Composants

1. **Frontend Bilingue (Next.js 14 / TypeScript / Tailwind CSS) :**
   * Support natif i18n Français et Arabe marocain (Darija) avec commutation dynamique LTR / RTL.
   * Rôle unique par profil : L'utilisateur s'enregistre soit comme `CLIENT`, soit comme `PROVIDER`.
   * Interface cartographique interactive centrée sur le Grand Casablanca avec fallback sélecteur de quartier.
   * Écran de négociation et de confirmation de devis figeant les conditions.
2. **Backend API (NestJS) :**
   * Authentification unifiée Google OAuth 2.0 avec émission de JWT signés (access + refresh tokens).
   * Moteur d'états strict des demandes de prestation et validation d'intégrité arithmétique des devis.
   * Contrôle d'accès basé sur les rôles (RBAC) : `CLIENT`, `PROVIDER`, `ADMIN`.
   * Anonymisation spatiale : Seul le quartier indicatif est exposé publiquement ; l'adresse exacte n'est révélée qu'après acceptation bilatérale du devis.
3. **Apache Kafka (Event Streaming) :**
   * Découplage asynchrone des flux critiques :
     * `lmaw9af.requests.created`
     * `lmaw9af.quotes.submitted`
     * `lmaw9af.quotes.accepted`
     * `lmaw9af.messages.sent`
     * `lmaw9af.providers.verified`
     * `lmaw9af.disputes.flagged`
   * Garantie de zéro perte de message même en cas de coupure réseau ou déconnexion d'un utilisateur.
4. **PostgreSQL avec extension PostGIS :**
   * Stockage relationnel strict, typé et indexé avec clés étrangères en cascade contrôlée.
   * Types géographiques `GEOMETRY(Point, 4326)` pour calcul indexé `ST_DWithin` et `ST_DistanceSphere`.
5. **Stockage S3 (AWS S3 Free Tier / MinIO en local) :**
   * Séparation stricte des buckets :
     * `lmaw9af-public-portfolio` (images publiques optimisées WebP).
     * `lmaw9af-private-documents` (documents CIN chiffrés côté serveur AES-256 avec URLs signées temporaires de 15 minutes max pour conformité CNDP).

---

## 6. Modèle Relationnel PostgreSQL & PostGIS

### 6.1 Diagramme Entité-Relation (Mermaid ER)

```mermaid
erDiagram
    USERS ||--o| PROVIDER_PROFILES : has
    USERS ||--o{ SERVICE_REQUESTS : creates_as_client
    PROVIDER_PROFILES ||--o{ SERVICE_REQUESTS : receives_as_provider
    PROVIDER_PROFILES ||--o{ PROVIDER_SERVICES : provides
    CATEGORIES ||--o{ SERVICES : contains
    SERVICES ||--o{ PROVIDER_SERVICES : categorized_in
    PROVIDER_PROFILES ||--o{ PORTFOLIO_MEDIA : publishes
    SERVICE_REQUESTS ||--o{ QUOTES : has_quotes
    SERVICE_REQUESTS ||--o{ MESSAGES : contains_messages
    USERS ||--o{ MESSAGES : sends
    SERVICE_REQUESTS ||--o| REVIEWS : receives_review
    USERS ||--o{ AUDIT_LOGS : performs_action

    USERS {
        uuid id PK
        string email UK
        string google_id UK
        string full_name
        string phone
        string avatar_url
        string role "CLIENT | PROVIDER | ADMIN"
        string status "ACTIVE | SUSPENDED"
        timestamp created_at
        timestamp updated_at
    }

    PROVIDER_PROFILES {
        uuid id PK
        uuid user_id FK
        string company_name
        text bio
        string casablanca_district "Maarif | Bourgogne | Derb Sultan | ..."
        geometry location_coords "Point 4326"
        string verification_status "PENDING | APPROVED | REJECTED | SUSPENDED"
        string cin_number
        string cin_card_recto_url
        string cin_card_verso_url
        float average_rating
        int reviews_count
        boolean is_available
        timestamp verified_at
    }

    SERVICE_REQUESTS {
        uuid id PK
        uuid client_id FK
        uuid provider_id FK
        uuid service_id FK
        text title
        text description
        string displacement_mode "MODE_A_CLIENT_MOVES | MODE_B_PROVIDER_MOVES | NO_TRAVEL"
        string casablanca_district
        string exact_address
        geometry client_coords "Point 4326"
        string status "DRAFT_SENT | DISCUSSION | QUOTE_OFFERED | ACCEPTED | IN_PROGRESS | COMPLETED_BY_PROVIDER | CLOSED_BY_CLIENT | CANCELLED | DISPUTE"
        timestamp scheduled_at
        timestamp completed_at
        timestamp created_at
    }

    QUOTES {
        uuid id PK
        uuid request_id FK
        int version
        decimal labor_price
        decimal travel_price
        decimal material_cost
        decimal total_price
        text notes
        string status "OFFERED | ACCEPTED | REJECTED | SUPERSEDED"
        timestamp accepted_at
        timestamp created_at
    }

    MESSAGES {
        uuid id PK
        uuid request_id FK
        uuid sender_id FK
        text content
        string attachment_url
        boolean is_read
        timestamp created_at
    }

    REVIEWS {
        uuid id PK
        uuid request_id FK
        uuid client_id FK
        uuid provider_id FK
        int rating "1 to 5"
        text comment
        string moderation_status "APPROVED | FLAGGED"
        timestamp created_at
    }
```

---

## 7. Conception API REST

### 7.1 Matrice des Endpoints Principaux

| Méthode | Endpoint | Rôle Requis | Description |
| :--- | :--- | :--- | :--- |
| `POST` | `/api/v1/auth/google` | Public | Authentification Google OAuth (échange token Google contre JWT) |
| `GET` | `/api/v1/auth/me` | Authentifié | Profil courant de l'utilisateur connecté |
| `GET` | `/api/v1/providers/search` | Public / Client | Recherche géo-localisée d'artisans validés à Casablanca |
| `GET` | `/api/v1/providers/:id` | Public / Client | Profil public et portfolio d'un artisan vérifié |
| `POST` | `/api/v1/providers/verification` | PROVIDER | Soumission du dossier de validation et CIN (privé) |
| `POST` | `/api/v1/requests` | CLIENT | Création d'une nouvelle demande de prestation |
| `GET` | `/api/v1/requests` | Authentifié | Liste des demandes (filtrées selon le rôle Client ou Prestataire) |
| `GET` | `/api/v1/requests/:id` | Participant | Détail de la demande et statut du devis |
| `POST` | `/api/v1/requests/:id/quotes` | PROVIDER | Soumission d'une proposition tarifaire décomposée |
| `POST` | `/api/v1/requests/:id/quotes/accept` | CLIENT | Acceptation formelle du devis (débloque l'adresse exacte) |
| `PATCH` | `/api/v1/requests/:id/status` | Participant | Transition d'état (démarrer, terminer, clôturer, litige) |
| `GET` | `/api/v1/requests/:id/messages` | Participant | Historique des messages de la discussion |
| `POST` | `/api/v1/requests/:id/reviews` | CLIENT | Notation et avis après clôture |
| `GET` | `/api/v1/admin/verifications` | ADMIN | File d'attente des dossiers artisans à auditer |
| `POST` | `/api/v1/admin/verifications/:id/decision` | ADMIN | Approbation ou rejet avec motif obligatoire |

---

## 8. Conception Cartographique & Recherche Spatiale à Casablanca

### 8.1 Référentiel des Quartiers de Casablanca (Fallback sans GPS)
Pour assurer le fonctionnement sans dépendance au GPS, Casablanca est découpée en ses arrondissements clés :
* **Casablanca Centre & Ouest :** Maârif, Bourgogne, Gautier, Gauthier, Racine, Anfa, Ain Diab, Racine.
* **Casablanca Sud & Est :** Derb Sultan, Roches Noires, Belvédère, Ain Sebaa, Sidi Moumen, Hay Mohammadi.
* **Casablanca Périphérie & Sud :** Sidi Maarouf, Hay Hassani, Oulfa, Californie, Bouskoura.

### 8.2 Règle de Floutage des Coordonnées (Confidentialité)
* **Avant accord bilatéral (`ACCEPTED`) :** Seuls le nom du quartier et un polygone/cercle de rayon 800m sont transmis à l'artisan. L'adresse exacte (rue, bâtiment, interphone) est masquée par le backend.
* **Après accord bilatéral (`ACCEPTED`) :** L'adresse textuelle complète et le repère précis sont transmis, ainsi que le numéro d'appel direct.

---

## 9. Sécurité, CNDP (Loi 09-08) & Bonnes Pratiques au Maroc

1. **Minimisation des données (Loi 09-08) :** Aucune collecte superflue. La CIN n'est demandée qu'aux prestataires pour finaliser leur homologation.
2. **Chiffrement des Justificatifs :** Les images des cartes d'identité sont stockées avec chiffrement côté serveur AES-256 dans un sous-dossier non public. Seuls les administrateurs authentifiés avec le rôle `ADMIN` peuvent générer une URL pré-signée d'une durée maximale de 15 minutes.
3. **Protection des Prix et Déplacements :** Le calcul du total est ré-exécuté côté serveur pour empêcher toute falsification frontend.
4. **Audit Log Immuable :** Chaque validation ou rejet d'un artisan par un administrateur est journalisé dans la table `admin_audit_logs` avec horodatage UTC et identifiant admin.

