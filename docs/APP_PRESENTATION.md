# Lmaw9af — présentation de l’application

## En bref

Lmaw9af est une place de marché de services de proximité pour Casablanca. Elle met en relation des clients et des artisans vérifiés, permet de décrire une intervention, d’échanger et de négocier un devis, puis de suivre le déplacement et l’exécution du service. Les clients peuvent explorer les artisans sur une carte ou par métier, quartier et proximité.

Le dépôt contient trois applications : une application mobile Flutter, un site web Next.js et une API TypeScript/Express. PostgreSQL avec PostGIS assure la persistance relationnelle et les recherches géographiques. Kafka et Apache Spark/Sedona fournissent une voie analytique asynchrone optionnelle.

```mermaid
flowchart LR
  M[Application Flutter] -->|REST + Socket.IO| API[API TypeScript / Express]
  W[Site Next.js] -->|REST| API
  API --> DB[(PostgreSQL + PostGIS)]
  API -. événements optionnels .-> K[Kafka]
  K --> S[Spark + Apache Sedona]
  S -->|résultats spatiaux| DB
  API -->|images publiques, si configuré| C[Cloudinary]
  API -->|documents privés et secours local| FS[Stockage local]
```

## Fonctionnalités

### Côté client

- Inscription, connexion par mot de passe, connexion Google et accès de démonstration.
- Exploration des artisans approuvés, filtrage par métier et quartier, recherche par proximité et affichage cartographique.
- Géolocalisation et recherche d’adresse dans la zone de Casablanca.
- Création d’une demande avec description, photos, catégorie, adresse ou point d’intervention, urgence et préférence de déplacement.
- Échange de messages, pièces jointes, réception de plusieurs versions de devis et acceptation d’un devis.
- Suivi de l’état de la demande, du déplacement et du partage de position en direct après acceptation.
- Évaluation de la prestation terminée et accès à l’historique des demandes.

### Côté artisan

- Profil professionnel avec métiers, quartier, description, tarifs indicatifs, langues et portfolio.
- Soumission de justificatifs et état de vérification administré.
- Réception et gestion des demandes, échanges avec les clients et préparation de devis détaillés (main-d’œuvre, fournitures et déplacement).
- Déclaration d’un retard, mise à jour du statut, partage de la position et consultation des demandes terminées.

### Administration et web

- Portail d’administration pour les validations d’artisans, les litiges, la modération des avis, les statistiques et les journaux d’audit.
- Site web Next.js avec une page d’accueil et un espace d’administration.
- Interface mobile localisée en français et en arabe, avec disposition droite-à-gauche en arabe.

## Stack technique

| Couche | Technologies |
| --- | --- |
| Mobile | Flutter, Dart, Material 3, `http`, Socket.IO client, stockage de session avec `shared_preferences`, GPS |
| Web | Next.js, React, TypeScript, CSS |
| API | Node.js, TypeScript, Express, JWT, Socket.IO, Multer |
| Données métier | PostgreSQL 15, `pg` (pool Node.js), SQL relationnel et JSONB pour les documents applicatifs |
| Géospatial | PostGIS, géométries WGS84 SRID 4326, types geography pour les distances métriques, index GiST |
| Événements et analytique | KafkaJS, Apache Kafka, Apache Spark, Apache Sedona (profils Docker facultatifs) |
| Cartographie et itinéraires | OpenStreetMap, recherche d’adresse Nominatim, itinéraires OSRM facultatifs avec estimation de secours |
| Médias | Cloudinary quand ses clés sont configurées; stockage local de secours. Les justificatifs CIN restent privés et servis par une route authentifiée. |
| Déploiement local | Docker Compose, conteneur PostGIS, volume persistant PostgreSQL, pgAdmin |

L’API est Express, pas NestJS. Elle utilise des requêtes SQL via `pg` plutôt qu’un ORM. Quand `DATABASE_URL` est défini, l’API ouvre le pool PostgreSQL, restaure les enregistrements et persiste les écritures; sans cette variable, elle garde le mode mémoire de démonstration. Docker Compose fournit le chemin persistant et conserve la base dans le volume `postgres_data`.

## Modèle de données et persistance

Le schéma applicatif crée des tables relationnelles pour les catégories et quartiers, utilisateurs, artisans, demandes, photos, devis, messages, avis et journaux d’audit. Les profils et demandes ont une colonne spatiale (`location_geom` ou `client_geom`) de type `geometry(Point,4326)`. Les champs relationnels structurés sont indexables; `record_json` conserve le document applicatif complet pour sa reconstitution par l’API. Les résultats Sedona disposent de tables dédiées pour les analyses, les événements de demande, les heatmaps et les hotspots.

Les modifications d’entités sont regroupées et écrites dans une transaction PostgreSQL avec des opérations `INSERT ... ON CONFLICT`. Le volume Docker nommé conserve les données au redémarrage des conteneurs. Le mode mémoire n’offre pas cette persistance. Les nouveaux scripts de schéma sont montés dans l’initialisation Postgres Compose; les volumes créés avant l’ajout du schéma doivent recevoir le script applicatif une fois manuellement.

## Requêtes spatiales et optimisation

### Requêtes utilisées par l’API

- **Artisans les plus proches (KNN)** : `GET /api/v1/providers/knn` filtre les profils approuvés/disponibles et ordonne par l’opérateur PostGIS `<->` sur `location_geom::geography`, puis limite le résultat à K.
- **Recherche par quartier, métier et rayon** : `GET /api/v1/providers/search` peut appliquer `ST_DWithin` en mètres, puis calculer la distance exacte avec `ST_Distance`.
- **Distance d’un trajet** : `POST /api/v1/geo/estimate-trip` interroge `ST_Distance` via PostGIS et utilise le calcul géodésique en mémoire en mode démo. La distance routière et le temps peuvent venir d’OSRM; sinon l’API renvoie une estimation.
- Les coordonnées affichées dans les résultats publics sont floutées et les champs privés de vérification ne sont pas inclus.

### Requêtes analytiques fournies

`backend/database/spatial_queries.sql` est un recueil exécutable pour pgAdmin : artisans dans un rayon et KNN, quartier contenant un point (`ST_Covers`), demandes dans une emprise cartographique (`&&` et `ST_MakeEnvelope`), volume par quartier, regroupement DBSCAN des demandes actives, demandes proches d’un artisan, distance demande-artisan, enveloppe de couverture et inspection du plan d’exécution avec `EXPLAIN (ANALYZE, BUFFERS)`.

Les calculs Spark/Sedona complémentaires font la correspondance point-quartier, le KNN analytique, l’analyse de couverture, la densité et les hotspots. En streaming, les événements Kafka alimentent l’analyse; les résultats sont réémis vers Kafka et enregistrés dans PostgreSQL/PostGIS. Ces composants s’activent avec le profil Docker `sedona`; ils ne sont pas nécessaires aux recherches synchrones PostGIS.

### Optimisations présentes

1. Des index **GiST** couvrent les points des artisans, les points des demandes, les zones de quartier, ainsi que les expressions `location_geom::geography` et `client_geom::geography` utilisées par les calculs en mètres.
2. `<->` permet à PostGIS d’exploiter l’ordre KNN GiST pour trouver les premiers voisins, au lieu de calculer puis trier toutes les distances côté Node.js.
3. `ST_DWithin` limite d’abord les candidats à un rayon et peut utiliser l’index spatial; `ST_Distance` sert ensuite à produire la distance exacte retournée à l’application.
4. Les filtres statut, catégorie et date disposent d’un index composite pour les listes opérationnelles; les versions de devis ont un index par demande et version.
5. Les distances de navigation utilisent `geography` afin que les rayons soient exprimés en mètres sur la surface terrestre. Les surfaces et regroupements métriques sont transformés vers EPSG:32629 avant calcul.
6. Les limites d’entrée et de nombre de résultats bornent les recherches exposées par l’API. Le SQL d’exemple inclut `EXPLAIN ANALYZE` pour contrôler les plans et buffers sur les données réelles.

Les quartiers fournis par le schéma sont des zones de service **approximatives** construites à partir de centroïdes, pas des frontières administratives officielles. Pour une exploitation administrative ou réglementaire, il faut charger un jeu de polygones de référence. Les index et requêtes rendent les opérations efficaces, mais leurs gains doivent être confirmés avec des volumes et plans de requête représentatifs.

## Exécution locale

À la racine du dépôt, `docker compose up -d postgres pgadmin backend` démarre la base persistante, pgAdmin et l’API. PostgreSQL écoute sur le port hôte 5433 par défaut; l’API sur 4000. Le web démarre sur 3000 via Compose. Kafka et Sedona sont activés séparément avec le profil `sedona`.

Le mobile Android émulateur utilise `10.0.2.2:4000`. Le défaut téléphone physique a été ajusté à l’adresse Wi-Fi actuelle de cette machine (`192.168.0.107:4000`); elle changera si le routeur attribue une autre adresse. L’adresse peut aussi être passée à Flutter par `--dart-define=API_SERVER_ORIGIN=http://<adresse>:4000`.
