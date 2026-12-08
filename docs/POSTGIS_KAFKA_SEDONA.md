# Base spatiale locale : PostGIS, Kafka et Sedona

## Modèle de données

Le backend utilise maintenant les tables relationnelles `app_users`, `app_providers`, `app_service_requests`, `app_request_photos`, `app_quotes`, `app_messages`, `app_reviews` et `app_audit_logs`. Les demandes et les artisans ont un vrai `geometry(Point,4326)`. Les index GiST couvrent les recherches par proximité; les requêtes en mètres convertissent les points en `geography`. `record_json` conserve les attributs applicatifs complets pendant que les colonnes métier et spatiales sont interrogeables normalement.

`app_districts.service_area_geom` contient des cellules de Voronoï approximatives calculées à partir des centroïdes connus. Ce ne sont pas les limites administratives officielles de Casablanca. Le script les marque avec `area_is_approximate = true`; remplacez-les par un jeu de données SIG officiel avant un usage cadastral ou réglementaire.

## Création locale

Avec Compose, le volume local PostGIS est initialisé à partir de `backend/database/init_lmaw9af_postgis.sql`, puis du schéma applicatif `backend/database/app_spatial_schema.sql` :

```powershell
docker compose up -d postgres pgadmin backend
```

Pour une base PostgreSQL existante dont le volume a déjà été créé, appliquer le schéma idempotent une fois :

```powershell
docker compose exec -T postgres psql -v ON_ERROR_STOP=1 -U lmaw9af_user -d lmaw9af_db -f /docker-entrypoint-initdb.d/02_app_spatial_schema.sql
```

Pour créer une base autonome avec `psql` depuis la racine du dépôt, exécuter `backend/database/create_local_database.psql` comme superutilisateur. Changez le mot de passe de démonstration avant tout usage partagé.

Les requêtes KNN, rayon, affectation spatiale, emprise de carte, densité, DBSCAN, trajet, couverture et inspection d’index sont dans [`spatial_queries.sql`](../backend/database/spatial_queries.sql). Le fichier est exécutable dans pgAdmin Query Tool.

## Recherche spatiale de l’application

`GET /api/v1/providers/knn` et `GET /api/v1/providers/search` interrogent maintenant `app_providers` via PostGIS. Le KNN utilise `ORDER BY location_geom::geography <-> point` et le filtre de rayon utilise `ST_DWithin`; les réponses publiques floutent les coordonnées et omettent les champs de vérification CIN. `POST /api/v1/geo/estimate-trip` calcule la distance géodésique avec `ST_Distance` lorsque la base est connectée.

## Kafka et Apache Sedona

Les services événementiels et Spark/Sedona sont optionnels afin que le backend local puisse démarrer sans eux. Pour activer le traitement spatial streaming :

```powershell
docker compose --profile sedona up -d --build zookeeper kafka spark-master spark-worker sedona-streaming
```

Pour exécuter une analyse batch à la demande :

```powershell
docker compose --profile sedona run --rm sedona-batch
```

Le backend publie les coordonnées et champs normalisés (`request_id`, `latitude`, `longitude`, `district_id`, `category_id`, `event_type`) sur les topics demande créée, devis accepté et demande clôturée. Sedona lit ces événements, réalise `ST_Contains` et KNN, puis publie `lmaw9af.sedona.spatial_analysis`. Le backend lit ce topic et écrit le résultat dans `sedona_spatial_results`. Les résultats heatmap/hotspots arrivent par JDBC dans des tables de staging; des triggers PostGIS les convertissent en vraies géométries dans `sedona_demand_heatmap` et `sedona_hotspots`.

Les logs Sedona sont consultables avec `docker compose --profile sedona logs -f sedona-streaming`. Spark UI : <http://localhost:8080>. Kafka n’est pas requis pour les fonctions PostGIS synchrones; si Kafka n’est pas lancé, l’API retente la connexion pendant que son bus local reste disponible.
