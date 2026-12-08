# Configuration locale du stockage et de la base

## Photos Cloudinary

Le téléversement des images passe par l’API backend, qui signe la requête Cloudinary. Le secret Cloudinary ne doit jamais être ajouté à Flutter ou Next.js. Les pièces de vérification restent dans le stockage privé local et ne sont pas envoyées au CDN public.

1. Créez un compte Cloudinary gratuit et ouvrez **Dashboard** pour relever le cloud name, l’API key et l’API secret.
2. Dans `backend`, le fichier `.env` (ignoré par Git) doit contenir les clés Cloudinary et `DATABASE_URL`. Un modèle est fourni dans [backend/.env.example](../backend/.env.example). Gardez les secrets dans ce fichier local et ne le commitez pas :

```dotenv
CLOUDINARY_CLOUD_NAME=votre_cloud_name
CLOUDINARY_API_KEY=votre_api_key
CLOUDINARY_API_SECRET=votre_api_secret
CLOUDINARY_FOLDER=lmaw9af
DATABASE_URL=postgresql://lmaw9af_user:lmaw9af_secret_password@localhost:5433/lmaw9af_db
```

3. Redémarrez le backend. Les nouvelles images de demande, messages et portfolio seront stockées sur Cloudinary. Sans ces quatre réglages, les images publiques sont enregistrées dans `backend/uploads`.
4. Les anciennes images locales ne sont pas copiées automatiquement. Le forfait gratuit Cloudinary est actuellement annoncé sans carte bancaire avec 25 crédits mensuels partagés entre stockage, transformations et bande passante ; vérifiez votre consommation dans le tableau de bord avant toute mise en production. [Détails des forfaits](https://cloudinary.com/documentation/billing_and_plans).

## PostgreSQL et pgAdmin

À la racine du dépôt, copiez `backend/.env.example` vers `backend/.env` si nécessaire, ajoutez-y vos clés Cloudinary, puis démarrez les services :

```powershell
docker compose up -d postgres pgadmin
```

Ouvrez `http://localhost:5050`. Identifiants initiaux : `admin@lmaw9af.ma` / `change-me-before-sharing` (ou les valeurs `PGADMIN_EMAIL` et `PGADMIN_PASSWORD` définies dans l’environnement Compose). Ajoutez un serveur avec l’hôte `postgres`, port `5432`, base `lmaw9af_db`, utilisateur `lmaw9af_user` et le mot de passe défini dans `docker-compose.yml`. Depuis pgAdmin hors de Docker, utilisez `localhost:5433`.

Le schéma PostGIS est initialisé lors de la première création du volume PostgreSQL par `backend/database/init_lmaw9af_postgis.sql`. L’API prend le `DATABASE_URL` du fichier `backend/.env` en mode local; dans Docker Compose, elle utilise le nom réseau `postgres`.

Comptes, artisans, demandes, photos, devis, messages, avis et journaux sont persistes dans `app_users`, `app_providers`, `app_service_requests`, `app_request_photos`, `app_quotes`, `app_messages`, `app_reviews` et `app_audit_logs`. Les coordonnees sont de vraies geometries PostGIS SRID 4326, indexees par GiST. Requetes spatiales : `backend/database/spatial_queries.sql`; documentation : `docs/POSTGIS_KAFKA_SEDONA.md`.
