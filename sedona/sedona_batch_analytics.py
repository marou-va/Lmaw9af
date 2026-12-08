# =============================================================================
# LMAW9AF (الموقف) — Analyses Spatiales Batch Apache Sedona
# Script d'analyse spatiale avancée exécuté périodiquement pour :
# - Validation de l'affectation prestataires-quartiers (ST_Contains)
# - Analyse de couverture par quartier (ST_ConvexHull, ST_Area)
# - Détection de hotspots de demande (ST_Buffer, agrégation spatiale)
# - Matrice de distances inter-quartiers (ST_DistanceSphere 16×16)
# - Clustering spatial des prestataires (DBSCAN)
# =============================================================================

import json
import os
import logging
from datetime import datetime

from pyspark.sql import SparkSession, DataFrame
from pyspark.sql import functions as F
from pyspark.sql.types import (
    StructType, StructField, StringType, DoubleType,
    IntegerType, BooleanType, ArrayType
)

from sedona.spark import SedonaContext

from config import (
    SPARK_MASTER_URL, SPARK_APP_NAME, KAFKA_BROKERS,
    KAFKA_TOPIC_BATCH_RESULTS, JDBC_URL, JDBC_PROPERTIES,
    OUTPUT_DIR, HOTSPOT_THRESHOLD, BUFFER_RADIUS_DEGREES,
    SPARK_IVY_DIR,
    get_district_polygons_wkt, get_district_centroids_list,
)

# Configuration du logging
logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] %(name)s — %(message)s"
)
logger = logging.getLogger("LMAW9AF-Sedona-Batch")


def create_sedona_session() -> SparkSession:
    """
    Initialise une SparkSession batch avec Apache Sedona pour les analyses spatiales.
    Mode batch (pas de streaming) pour les calculs lourds et les agrégations complètes.
    """
    logger.info("Initialisation de la SparkSession batch avec Apache Sedona...")

    config = (
        SparkSession.builder
        .appName(f"{SPARK_APP_NAME}-Batch")
        .master(SPARK_MASTER_URL)
        .config(
            "spark.jars.packages",
            "org.apache.spark:spark-sql-kafka-0-10_2.12:3.5.0,"
            "org.postgresql:postgresql:42.7.1"
        )
        .config("spark.jars.ivy", SPARK_IVY_DIR)
        .config("spark.serializer", "org.apache.spark.serializer.KryoSerializer")
        .config("spark.kryo.registrator", "org.apache.sedona.core.serde.SedonaKryoRegistrator")
        .config("spark.driver.memory", "768m")
        .config("spark.executor.memory", "768m")
        .config("spark.driver.cores", "1")
        .config("spark.executor.cores", "1")
        .config("spark.executor.instances", "1")
        .config("spark.sql.shuffle.partitions", "4")
    )

    spark = config.getOrCreate()

    # Enregistrement des fonctions spatiales Sedona
    sedona = SedonaContext.create(spark)
    logger.info("SedonaContext batch initialisé avec succès.")

    return sedona


def load_districts(spark: SparkSession) -> DataFrame:
    """
    Charge les 16 quartiers de Casablanca avec leurs polygones Sedona.
    Source : configuration locale (config.py) avec géométries WKT.
    """
    logger.info("Chargement des quartiers de Casablanca...")

    districts_query = """
    (SELECT id AS district_id,name_fr,name_ar,zone,
            ST_X(centroid_geom) AS longitude,ST_Y(centroid_geom) AS latitude,
            ST_AsText(service_area_geom) AS polygon_wkt
     FROM app_districts WHERE is_active=TRUE) AS districts_subquery
    """
    districts_df = spark.read.jdbc(url=JDBC_URL,table=districts_query,properties=JDBC_PROPERTIES)

    # Création des géométries Sedona
    districts_df = districts_df.withColumn(
        "district_polygon",
        F.expr("ST_GeomFromText(polygon_wkt)")
    ).withColumn(
        "centroid_point",
        F.expr("ST_Point(longitude, latitude)")
    )

    districts_df.createOrReplaceTempView("districts")
    logger.info(f"  → {districts_df.count()} quartiers chargés avec polygones Sedona.")
    return districts_df


def load_providers(spark: SparkSession) -> DataFrame:
    """
    Charge les prestataires depuis PostgreSQL/PostGIS via JDBC.
    Convertit les coordonnées PostGIS en géométries Sedona.
    """
    logger.info("Chargement des prestataires depuis PostgreSQL/PostGIS...")

    providers_query = """
    (SELECT
        p.id AS provider_id,
        p.user_id,
        p.public_name,
        p.district_id,
        p.average_rating,
        p.reviews_count,
        p.indicative_hourly_rate,
        p.is_available,
        p.verification_status,
        ST_X(p.location_geom) AS longitude,
        ST_Y(p.location_geom) AS latitude
    FROM app_providers p
    WHERE p.verification_status = 'APPROVED'
    ) AS providers_query
    """

    providers_df = spark.read.jdbc(
        url=JDBC_URL, table=providers_query, properties=JDBC_PROPERTIES
    )

    # Création du point géométrique Sedona
    providers_df = providers_df.withColumn(
        "provider_point",
        F.expr("ST_Point(longitude, latitude)")
    )

    providers_df.createOrReplaceTempView("providers")
    logger.info(f"  → {providers_df.count()} prestataires chargés.")
    return providers_df


def load_requests(spark: SparkSession) -> DataFrame:
    """
    Charge les demandes de prestation depuis PostgreSQL/PostGIS via JDBC.
    Inclut les coordonnées du client pour l'analyse spatiale.
    """
    logger.info("Chargement des demandes de prestation depuis PostgreSQL/PostGIS...")

    requests_query = """
    (SELECT
        sr.id AS request_id,
        sr.client_id,
        sr.provider_id,
        sr.category_id,
        sr.district_id,
        sr.status,
        sr.displacement_mode,
        sr.created_at,
        sr.completed_at,
        ST_X(sr.client_geom) AS longitude,
        ST_Y(sr.client_geom) AS latitude
    FROM app_service_requests sr
    ) AS requests_query
    """

    requests_df = spark.read.jdbc(
        url=JDBC_URL, table=requests_query, properties=JDBC_PROPERTIES
    )

    # Création du point géométrique Sedona
    requests_df = requests_df.withColumn(
        "request_point",
        F.expr("ST_Point(longitude, latitude)")
    )

    requests_df.createOrReplaceTempView("requests")
    logger.info(f"  → {requests_df.count()} demandes chargées.")
    return requests_df


# =============================================================================
# ANALYSE 1 : Validation de l'affectation prestataires-quartiers (ST_Contains)
# =============================================================================
def analyze_district_containment(spark: SparkSession) -> DataFrame:
    """
    Vérifie que chaque prestataire est correctement affecté à son quartier
    en utilisant ST_Contains pour tester l'inclusion géographique réelle.
    Identifie les prestataires mal-affectés ou hors de tout quartier.
    """
    logger.info("=" * 60)
    logger.info("ANALYSE 1 : Validation affectation prestataires-quartiers (ST_Contains)")

    containment_df = spark.sql("""
        SELECT
            p.provider_id,
            p.public_name,
            p.district_id AS assigned_district_id,
            p.longitude,
            p.latitude,
            d.district_id AS actual_district_id,
            d.name_fr AS actual_district_name,
            ST_Contains(d.district_polygon, p.provider_point) AS is_contained,
            CASE
                WHEN p.district_id = d.district_id AND ST_Contains(d.district_polygon, p.provider_point)
                    THEN 'CORRECT'
                WHEN ST_Contains(d.district_polygon, p.provider_point) AND p.district_id != d.district_id
                    THEN 'MAUVAIS_QUARTIER'
                ELSE 'HORS_QUARTIER'
            END AS validation_status
        FROM providers p
        CROSS JOIN districts d
        WHERE ST_Contains(d.district_polygon, p.provider_point)
    """)

    containment_df.createOrReplaceTempView("containment_results")

    # Statistiques de validation
    stats = spark.sql("""
        SELECT
            validation_status,
            COUNT(*) AS count
        FROM containment_results
        GROUP BY validation_status
        ORDER BY count DESC
    """)

    logger.info("  Résultats de la validation :")
    stats.show(truncate=False)

    return containment_df


# =============================================================================
# ANALYSE 2 : Couverture par quartier (ST_ConvexHull, ST_Area)
# =============================================================================
def analyze_coverage(spark: SparkSession) -> DataFrame:
    """
    Pour chaque quartier, calcule :
    - Le nombre de prestataires disponibles
    - La note moyenne des prestataires
    - L'enveloppe convexe (ST_ConvexHull) et la superficie couverte (ST_Area)
    """
    logger.info("=" * 60)
    logger.info("ANALYSE 2 : Couverture par quartier (ST_ConvexHull, ST_Area)")

    coverage_df = spark.sql("""
        SELECT
            d.district_id,
            d.name_fr AS district_name,
            d.zone,
            COUNT(p.provider_id) AS provider_count,
            ROUND(AVG(p.average_rating), 2) AS avg_rating,
            ROUND(AVG(p.indicative_hourly_rate), 2) AS avg_hourly_rate,
            SUM(CASE WHEN p.is_available THEN 1 ELSE 0 END) AS available_count,
            -- Enveloppe convexe des positions de prestataires dans ce quartier
            CASE
                WHEN COUNT(p.provider_id) >= 3
                THEN ST_Area(
                    ST_Transform(
                        ST_ConvexHull(ST_Collect(p.provider_point)),
                        'EPSG:4326', 'EPSG:3857'
                    )
                )
                ELSE 0.0
            END AS coverage_area_sq_meters,
            -- Rayon moyen de couverture autour du centroïde (en mètres)
            CASE
                WHEN COUNT(p.provider_id) > 0
                THEN ROUND(AVG(
                    ST_DistanceSphere(d.centroid_point, p.provider_point)
                ), 0)
                ELSE 0.0
            END AS avg_coverage_radius_meters
        FROM districts d
        LEFT JOIN providers p ON p.district_id = d.district_id
        GROUP BY d.district_id, d.name_fr, d.zone
        ORDER BY provider_count DESC
    """)

    coverage_df.createOrReplaceTempView("coverage_analysis")

    logger.info("  Couverture par quartier :")
    coverage_df.show(truncate=False)

    return coverage_df


# =============================================================================
# ANALYSE 3 : Détection de hotspots de demande (ST_Buffer, agrégation)
# =============================================================================
def analyze_demand_hotspots(spark: SparkSession) -> DataFrame:
    """
    Identifie les zones à forte demande en utilisant ST_Buffer pour créer
    des zones tampon autour de chaque quartier et en comptant les demandes
    actives dans chaque zone. Les quartiers dépassant le seuil sont des hotspots.
    """
    logger.info("=" * 60)
    logger.info("ANALYSE 3 : Détection de hotspots de demande (ST_Buffer)")

    hotspot_df = spark.sql(f"""
        SELECT
            d.district_id,
            d.name_fr AS district_name,
            d.zone,
            d.longitude AS centroid_lon,
            d.latitude AS centroid_lat,
            -- Zone tampon élargie (double du buffer standard)
            ST_Buffer(d.centroid_point, {BUFFER_RADIUS_DEGREES * 2}) AS buffer_zone,
            -- Comptage des demandes dans le quartier
            COUNT(DISTINCT r.request_id) AS total_requests,
            SUM(CASE WHEN r.status IN ('DRAFT_SENT', 'DISCUSSION', 'QUOTE_OFFERED')
                THEN 1 ELSE 0 END) AS active_requests,
            SUM(CASE WHEN r.status IN ('CLOSED_BY_CLIENT', 'COMPLETED_BY_PROVIDER')
                THEN 1 ELSE 0 END) AS completed_requests,
            SUM(CASE WHEN r.status = 'DISPUTE' THEN 1 ELSE 0 END) AS dispute_requests,
            -- Classification hotspot
            CASE
                WHEN SUM(CASE WHEN r.status IN ('DRAFT_SENT', 'DISCUSSION', 'QUOTE_OFFERED')
                    THEN 1 ELSE 0 END) >= {HOTSPOT_THRESHOLD}
                THEN 'HOTSPOT'
                WHEN SUM(CASE WHEN r.status IN ('DRAFT_SENT', 'DISCUSSION', 'QUOTE_OFFERED')
                    THEN 1 ELSE 0 END) >= {HOTSPOT_THRESHOLD // 2}
                THEN 'ZONE_ACTIVE'
                ELSE 'ZONE_CALME'
            END AS demand_level,
            -- Densité de demande (demandes / km² approximatif)
            ROUND(
                COUNT(DISTINCT r.request_id) /
                GREATEST(ST_Area(ST_Transform(d.district_polygon, 'EPSG:4326', 'EPSG:3857')) / 1000000.0, 0.001),
                2
            ) AS request_density_per_sq_km,
            current_timestamp() AS analyzed_at
        FROM districts d
        LEFT JOIN requests r
        ON ST_Contains(
            ST_Buffer(d.centroid_point, {BUFFER_RADIUS_DEGREES * 2}),
            r.request_point
        )
        GROUP BY d.district_id, d.name_fr, d.zone, d.longitude, d.latitude,
                 d.centroid_point, d.district_polygon
        ORDER BY active_requests DESC
    """)

    hotspot_df.createOrReplaceTempView("hotspot_analysis")

    logger.info("  Hotspots de demande :")
    hotspot_df.select(
        "district_id", "district_name", "total_requests",
        "active_requests", "demand_level", "request_density_per_sq_km"
    ).show(truncate=False)

    return hotspot_df


# =============================================================================
# ANALYSE 4 : Matrice de distances inter-quartiers (ST_DistanceSphere 16×16)
# =============================================================================
def analyze_travel_matrix(spark: SparkSession) -> DataFrame:
    """
    Calcule la matrice de distances sphériques 16×16 entre tous les centroïdes
    des quartiers de Casablanca en utilisant ST_DistanceSphere.
    Résultat : distance en mètres entre chaque paire de quartiers.
    """
    logger.info("=" * 60)
    logger.info("ANALYSE 4 : Matrice de distances inter-quartiers (ST_DistanceSphere 16×16)")

    travel_matrix_df = spark.sql("""
        SELECT
            d1.district_id AS from_district_id,
            d1.name_fr AS from_district_name,
            d2.district_id AS to_district_id,
            d2.name_fr AS to_district_name,
            ROUND(
                ST_DistanceSphere(d1.centroid_point, d2.centroid_point),
                0
            ) AS distance_meters,
            ROUND(
                ST_DistanceSphere(d1.centroid_point, d2.centroid_point) / 1000.0,
                2
            ) AS distance_km
        FROM districts d1
        CROSS JOIN districts d2
        ORDER BY d1.district_id, distance_km ASC
    """)

    travel_matrix_df.createOrReplaceTempView("travel_matrix")

    # Affichage des paires les plus éloignées
    logger.info("  Top 10 des paires de quartiers les plus éloignées :")
    spark.sql("""
        SELECT from_district_name, to_district_name, distance_km
        FROM travel_matrix
        WHERE from_district_id != to_district_id
        ORDER BY distance_km DESC
        LIMIT 10
    """).show(truncate=False)

    # Statistiques résumées
    logger.info("  Statistiques de distance :")
    spark.sql("""
        SELECT
            ROUND(MIN(distance_km), 2) AS min_distance_km,
            ROUND(AVG(distance_km), 2) AS avg_distance_km,
            ROUND(MAX(distance_km), 2) AS max_distance_km,
            COUNT(*) AS total_pairs
        FROM travel_matrix
        WHERE from_district_id != to_district_id
    """).show(truncate=False)

    return travel_matrix_df


# =============================================================================
# ANALYSE 5 : Clustering spatial des prestataires (DBSCAN)
# =============================================================================
def analyze_provider_clustering(spark: SparkSession) -> DataFrame:
    """
    Identifie les clusters naturels de prestataires en utilisant
    ST_ClusterDBSCAN (Density-Based Spatial Clustering of Applications with Noise).
    Epsilon = 500m (~0.0054° en longitude à Casablanca), minPoints = 3.
    """
    logger.info("=" * 60)
    logger.info("ANALYSE 5 : Clustering spatial des prestataires (DBSCAN)")

    # Paramètres DBSCAN adaptés à l'échelle de Casablanca
    epsilon_degrees = 0.0054  # ~500m en longitude à Casablanca
    min_points = 3            # Minimum 3 prestataires pour former un cluster

    # Utilisation de ST_ClusterDBSCAN comme fonction fenêtre (window function)
    clustering_df = spark.sql(f"""
        SELECT
            provider_id,
            public_name,
            district_id,
            longitude,
            latitude,
            average_rating,
            is_available,
            ST_ClusterDBSCAN(provider_point, {epsilon_degrees}, {min_points})
                OVER () AS cluster_id
        FROM providers
        WHERE is_available = TRUE
    """)

    clustering_df.createOrReplaceTempView("provider_clusters")

    # Résumé par cluster
    cluster_summary = spark.sql("""
        SELECT
            cluster_id,
            CASE WHEN cluster_id IS NULL THEN 'BRUIT (isolé)' ELSE CAST(cluster_id AS STRING) END AS cluster_label,
            COUNT(*) AS provider_count,
            ROUND(AVG(average_rating), 2) AS avg_rating,
            ROUND(AVG(longitude), 6) AS centroid_lon,
            ROUND(AVG(latitude), 6) AS centroid_lat,
            collect_set(district_id) AS districts_covered
        FROM provider_clusters
        GROUP BY cluster_id
        ORDER BY provider_count DESC
    """)

    logger.info("  Clusters de prestataires identifiés :")
    cluster_summary.show(truncate=False)

    return clustering_df


# =============================================================================
# Publication et export des résultats
# =============================================================================
def publish_to_kafka(spark: SparkSession, results: dict) -> None:
    """
    Publie les résultats d'analyse batch vers le topic Kafka dédié.
    """
    logger.info("Publication des résultats batch vers Kafka...")

    # Création d'un DataFrame avec les résultats résumés
    summary_data = []
    for analysis_name, df in results.items():
        count = df.count() if df is not None else 0
        summary_data.append({
            "analysis_type": analysis_name,
            "result_count": count,
            "analyzed_at": datetime.utcnow().isoformat(),
        })

    summary_df = spark.createDataFrame(summary_data)

    kafka_output = summary_df.select(
        F.lit("batch_results").alias("key"),
        F.to_json(
            F.struct(
                F.lit("batch_analysis_complete").alias("event_type"),
                F.col("analysis_type"),
                F.col("result_count"),
                F.col("analyzed_at"),
            )
        ).alias("value")
    )

    try:
        (
            kafka_output.write
            .format("kafka")
            .option("kafka.bootstrap.servers", KAFKA_BROKERS)
            .option("topic", KAFKA_TOPIC_BATCH_RESULTS)
            .save()
        )
        logger.info(f"  → Résultats publiés sur Kafka : {KAFKA_TOPIC_BATCH_RESULTS}")
    except Exception as e:
        logger.error(f"  ✗ Erreur de publication Kafka : {e}")


def save_geojson(spark: SparkSession, results: dict) -> None:
    """
    Exporte les résultats d'analyse spatiale en fichiers GeoJSON.
    Les fichiers sont sauvegardés dans le répertoire de sortie configuré.
    """
    logger.info("Export des résultats en GeoJSON...")
    os.makedirs(OUTPUT_DIR, exist_ok=True)
    timestamp = datetime.utcnow().strftime("%Y%m%d_%H%M%S")

    # --- GeoJSON : Couverture par quartier ---
    if "coverage" in results and results["coverage"] is not None:
        coverage_rows = results["coverage"].collect()
        features = []
        for row in coverage_rows:
            feature = {
                "type": "Feature",
                "properties": {
                    "district_id": row["district_id"],
                    "district_name": row["district_name"],
                    "zone": row["zone"],
                    "provider_count": row["provider_count"],
                    "available_count": row["available_count"],
                    "avg_rating": float(row["avg_rating"]) if row["avg_rating"] else 0.0,
                    "avg_hourly_rate": float(row["avg_hourly_rate"]) if row["avg_hourly_rate"] else 0.0,
                    "avg_coverage_radius_meters": float(row["avg_coverage_radius_meters"]) if row["avg_coverage_radius_meters"] else 0.0,
                },
                "geometry": {
                    "type": "Point",
                    "coordinates": [
                        float(row["district_id"] and 0),  # sera remplacé ci-dessous
                        float(row["district_id"] and 0),
                    ]
                }
            }
            # Récupérer les coordonnées depuis la config
            from config import DISTRICT_CENTROIDS
            if row["district_id"] in DISTRICT_CENTROIDS:
                coords = DISTRICT_CENTROIDS[row["district_id"]]
                feature["geometry"]["coordinates"] = [coords["lon"], coords["lat"]]
            features.append(feature)

        geojson_coverage = {
            "type": "FeatureCollection",
            "name": "LMAW9AF_Coverage_Analysis",
            "generated_at": datetime.utcnow().isoformat(),
            "features": features
        }

        filepath = os.path.join(OUTPUT_DIR, f"coverage_analysis_{timestamp}.geojson")
        with open(filepath, "w", encoding="utf-8") as f:
            json.dump(geojson_coverage, f, ensure_ascii=False, indent=2)
        logger.info(f"  → Couverture exportée : {filepath}")

    # --- GeoJSON : Hotspots de demande ---
    if "hotspots" in results and results["hotspots"] is not None:
        hotspot_rows = results["hotspots"].collect()
        features = []
        for row in hotspot_rows:
            feature = {
                "type": "Feature",
                "properties": {
                    "district_id": row["district_id"],
                    "district_name": row["district_name"],
                    "zone": row["zone"],
                    "total_requests": row["total_requests"],
                    "active_requests": row["active_requests"],
                    "completed_requests": row["completed_requests"],
                    "dispute_requests": row["dispute_requests"],
                    "demand_level": row["demand_level"],
                    "request_density_per_sq_km": float(row["request_density_per_sq_km"]) if row["request_density_per_sq_km"] else 0.0,
                },
                "geometry": {
                    "type": "Point",
                    "coordinates": [float(row["centroid_lon"]), float(row["centroid_lat"])]
                }
            }
            features.append(feature)

        geojson_hotspots = {
            "type": "FeatureCollection",
            "name": "LMAW9AF_Demand_Hotspots",
            "generated_at": datetime.utcnow().isoformat(),
            "features": features
        }

        filepath = os.path.join(OUTPUT_DIR, f"demand_hotspots_{timestamp}.geojson")
        with open(filepath, "w", encoding="utf-8") as f:
            json.dump(geojson_hotspots, f, ensure_ascii=False, indent=2)
        logger.info(f"  → Hotspots exportés : {filepath}")

    # --- GeoJSON : Matrice de distances (liens entre quartiers) ---
    if "travel_matrix" in results and results["travel_matrix"] is not None:
        matrix_rows = results["travel_matrix"].filter(
            F.col("from_district_id") != F.col("to_district_id")
        ).collect()

        from config import DISTRICT_CENTROIDS
        features = []
        for row in matrix_rows:
            from_id = row["from_district_id"]
            to_id = row["to_district_id"]
            if from_id in DISTRICT_CENTROIDS and to_id in DISTRICT_CENTROIDS:
                from_coords = DISTRICT_CENTROIDS[from_id]
                to_coords = DISTRICT_CENTROIDS[to_id]
                feature = {
                    "type": "Feature",
                    "properties": {
                        "from_district": row["from_district_name"],
                        "to_district": row["to_district_name"],
                        "distance_km": float(row["distance_km"]),
                    },
                    "geometry": {
                        "type": "LineString",
                        "coordinates": [
                            [from_coords["lon"], from_coords["lat"]],
                            [to_coords["lon"], to_coords["lat"]],
                        ]
                    }
                }
                features.append(feature)

        geojson_matrix = {
            "type": "FeatureCollection",
            "name": "LMAW9AF_Travel_Matrix",
            "generated_at": datetime.utcnow().isoformat(),
            "features": features
        }

        filepath = os.path.join(OUTPUT_DIR, f"travel_matrix_{timestamp}.geojson")
        with open(filepath, "w", encoding="utf-8") as f:
            json.dump(geojson_matrix, f, ensure_ascii=False, indent=2)
        logger.info(f"  → Matrice de distances exportée : {filepath}")

    logger.info("  ✓ Export GeoJSON terminé.")


def save_results_to_db(spark: SparkSession, results: dict) -> None:
    """
    Sauvegarde les résultats d'analyse dans PostgreSQL pour consultation ultérieure.
    """
    logger.info("Sauvegarde des résultats dans PostgreSQL...")

    for table_name, df in [
        ("sedona_batch_coverage", results.get("coverage")),
        ("sedona_batch_hotspots", results.get("hotspots")),
        ("sedona_batch_travel_matrix", results.get("travel_matrix")),
    ]:
        if df is not None:
            try:
                # Supprimer les colonnes de géométrie Sedona non sérialisables en JDBC
                cols_to_drop = [c for c in df.columns if "polygon" in c.lower()
                                or "point" in c.lower() or "geom" in c.lower()
                                or "buffer" in c.lower() or "hull" in c.lower()]
                clean_df = df.drop(*cols_to_drop)

                # Supprimer aussi les colonnes array/struct complexes
                from pyspark.sql.types import ArrayType as SparkArrayType, StructType as SparkStructType
                for field in clean_df.schema.fields:
                    if isinstance(field.dataType, (SparkArrayType, SparkStructType)):
                        clean_df = clean_df.drop(field.name)

                clean_df.write.jdbc(
                    url=JDBC_URL,
                    table=table_name,
                    mode="overwrite",
                    properties=JDBC_PROPERTIES,
                )
                logger.info(f"  → {table_name} sauvegardée ({clean_df.count()} lignes)")
            except Exception as e:
                logger.error(f"  ✗ Erreur de sauvegarde {table_name} : {e}")


# =============================================================================
# Point d'entrée principal
# =============================================================================
def main():
    """
    Exécute toutes les analyses spatiales batch Apache Sedona pour LMAW9AF.
    """
    logger.info("=" * 70)
    logger.info("LMAW9AF (الموقف) — Analyses Spatiales Batch Apache Sedona")
    logger.info(f"  Heure d'exécution : {datetime.utcnow().isoformat()}")
    logger.info("=" * 70)

    # 1. Initialisation de la session Sedona
    spark = create_sedona_session()

    # 2. Chargement des données depuis PostgreSQL/PostGIS et la config
    load_districts(spark)
    load_providers(spark)
    load_requests(spark)

    # 3. Exécution des 5 analyses spatiales
    results = {}

    results["containment"] = analyze_district_containment(spark)
    results["coverage"] = analyze_coverage(spark)
    results["hotspots"] = analyze_demand_hotspots(spark)
    results["travel_matrix"] = analyze_travel_matrix(spark)
    results["clustering"] = analyze_provider_clustering(spark)

    # 4. Publication et export
    publish_to_kafka(spark, results)
    save_geojson(spark, results)
    save_results_to_db(spark, results)

    # 5. Fin
    logger.info("=" * 70)
    logger.info("✓ Toutes les analyses batch terminées avec succès.")
    logger.info("=" * 70)

    spark.stop()


if __name__ == "__main__":
    main()
