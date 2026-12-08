# 🌍 LMAW9AF — Module d'Analyse Spatiale Apache Sedona (أباتشي سيدونا)

Ce module fournit le moteur de traitement géospatial distribué à grande échelle pour la plateforme **LMAW9AF (الموقف)** à Casablanca, couplé à **Apache Kafka**, **Apache Spark 3.5**, et **PostgreSQL 15 / PostGIS**.

---

## 📌 Architecture Globale

```text
                               ┌────────────────────────────────┐
                               │   Application Client / Web     │
                               │   (Next.js / Flutter)          │
                               └──────────────┬─────────────────┘
                                              │ REST API (GPS) / Socket.IO (chat)
                                              ▼
                               ┌────────────────────────────────┐
                               │       Backend Express         │
                               │    (api.controller.ts)         │
                               └──────────────┬─────────────────┘
                                              │ Événements métier + GPS
                                              ▼
┌────────────────────────────────────────────────────────────────────────────────────────┐
│                               APACHE KAFKA CLUSTER                                     │
│  Topics:                                                                               │
│  - lmaw9af.requests.created           - lmaw9af.quotes.accepted                        │
│  - lmaw9af.tracking.locations         - lmaw9af.sedona.spatial_analysis (Sortie Sedona) │
└───────────────────────┬────────────────────────────────────────▲───────────────────────┘
                        │ Flux d'événements                      │ Résultats spatiaux
                        ▼                                        │ en streaming
┌────────────────────────────────────────────────────────────────┴───────────────────────┐
│                          MOTEUR APACHE SEDONA (SPARK 3.5)                              │
│                                                                                        │
│  1. Streaming Temps Réel (sedona_streaming_job.py):                                    │
│     - Ingestion Spark Structured Streaming depuis Kafka                                │
│     - ST_Point(lon, lat) & SRID 4326 (WGS84)                                          │
│     - ST_Contains : Détection du quartier d'appartenance (16 polygones WKT)            │
│     - KNN Spatial K=3 : Recherche des 3 artisans les plus proches                      │
│     - Détection de hotspots sur les événements de demande                              │
│     - Quartier GPS et distance au chantier pour les positions d'artisan                 │
│     - Persistance idempotente de l'historique GPS dans PostGIS                          │
│                                                                                        │
│  2. Analyses Spatiales Batch (sedona_batch_analytics.py):                              │
│     - ST_Contains : Vérification d'affectation prestataires-quartiers                  │
│     - ST_ConvexHull & ST_Area : Analyse de surface de couverture par métier            │
│     - ST_Buffer : Zones tampons de densité de demande                                  │
│     - ST_DistanceSphere : Matrice 16x16 de distances inter-quartiers Casablanca        │
│     - ST_ClusterDBSCAN : Découverte automatique des pôles d'artisans (ε = 2 km)        │
└───────────────────────┬────────────────────────────────────────────────────────────────┘
                        │ Synchronisation spatiale JDBC
                        ▼
┌────────────────────────────────────────────────────────────────────────────────────────┐
│                        POSTGRESQL 15 + POSTGIS (lmaw9af_db)                            │
│  Tables spatiales indexées par R-Tree (GiST) & requêtes natives                        │
└────────────────────────────────────────────────────────────────────────────────────────┘
```

---

## ⚙️ Fonctions Spatiales Apache Sedona Utilisées

| Fonction Sedona | Utilisation dans LMAW9AF | Code Source |
|---|---|---|
| `ST_Point(lon, lat)` | Projection des coordonnées GPS des clients et artisans en WGS84 (SRID 4326). | `sedona_streaming_job.py` |
| `ST_GeomFromText(wkt)` | Instanciation des 16 polygones de quartiers de Casablanca (~500m de rayon). | `config.py`, `sedona_batch_analytics.py` |
| `ST_Contains(poly, pt)` | Détermination exacte du quartier d'une demande client sans géocodeur externe. | `sedona_streaming_job.py` |
| `ST_Distance(p1, p2)` | Algorithme KNN pour trouver les K=3 prestataires les plus proches d'une demande. | `sedona_streaming_job.py` |
| `ST_Transform` + `ST_Distance` | Distance métrique entre chaque position GPS de l'artisan et le lieu d'intervention. | `sedona_streaming_job.py` |
| `ST_DistanceSphere(p1, p2)` | Calcul métrique précis de la matrice 16×16 de distances inter-quartiers. | `sedona_batch_analytics.py` |
| `ST_Buffer(geom, radius)` | Génération de zones d'influence et de polygones de service autour des chantiers. | `sedona_batch_analytics.py` |
| `ST_ConvexHull(geoms)` | Enveloppe convexe de la zone de chantiers couverte par chaque artisan. | `sedona_batch_analytics.py` |
| `ST_Area(polygon)` | Calcul de la superficie couverte par les corps de métiers dans Casablanca. | `sedona_batch_analytics.py` |
| `ST_ClusterDBSCAN(geom, eps)` | Partitionnement spatial non-supervisé des artisans pour identifier les pôles. | `sedona_batch_analytics.py` |

---

## 📂 Contenu du Répertoire

- `config.py` : Paramètres Kafka, JDBC PostgreSQL, coordonnées des 16 quartiers de Casablanca, générateurs WKT.
- `requirements.txt` : Dépendances Python (`apache-sedona==1.6.0`, `pyspark==3.5.0`, `kafka-python`, `psycopg2-binary`).
- `Dockerfile` : Image basée sur `bitnami/spark:3.5.0` avec JARs Sedona pré-installés.
- `sedona_streaming_job.py` : Job Spark Structured Streaming consommant Kafka et exécutant les calculs spatiaux en continu.
- `sedona_batch_analytics.py` : Script d'analyses géospatiales batch poussées (matrices de distance, clusters, enveloppes).

---

## 🚀 Démarrage et Exécution

### 1. Via Docker Compose (Recommandé)

Kafka, Spark, Sedona, l'API et PostGIS sont automatiquement orchestrés :

```bash
docker compose --profile sedona up -d --build
```

### 2. Exécution Locale Manuelle (Développement)

```bash
# Installer les dépendances
pip install -r requirements.txt

# Lancer le streaming job
python sedona_streaming_job.py

# Lancer les analyses batch
python sedona_batch_analytics.py
```

---

## Résultats et requêtes

Les résultats streaming et événements de demande sont écrits dans `sedona_spatial_results`, `sedona_demand_heatmap` et `sedona_hotspots`. L'historique des trajets est dans `app_provider_location_events` ; chaque événement contient une géométrie WGS84, le quartier Sedona détecté et la distance au lieu d'intervention. L'API expose la dernière position aux participants avec `GET /api/v1/requests/:id/locations/latest`. Les requêtes PostGIS destinées à l'application et à pgAdmin se trouvent dans `../backend/database/spatial_queries.sql`.

Pour les commandes Compose à jour, les prérequis et le flux Kafka → Sedona → PostGIS, voir `../docs/POSTGIS_KAFKA_SEDONA.md`.
