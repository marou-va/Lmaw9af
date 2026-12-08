# =============================================================================
# LMAW9AF (الموقف) — Job de Streaming Spatial Apache Sedona + Kafka
# Pipeline PySpark Structured Streaming qui consomme les événements Kafka,
# effectue l'analyse spatiale en temps réel (KNN, containment, hotspots),
# et publie les résultats vers Kafka et PostgreSQL/PostGIS.
# =============================================================================

import json
import os
import logging
from datetime import datetime
import psycopg2

from pyspark.sql import SparkSession, DataFrame
from pyspark.sql import functions as F
from pyspark.sql.types import (
    StructType, StructField, StringType, DoubleType,
    TimestampType, IntegerType, ArrayType
)

from sedona.spark import SedonaContext

from config import (
    SPARK_MASTER_URL, SPARK_APP_NAME, KAFKA_BROKERS,
    KAFKA_TOPICS_INPUT, KAFKA_TOPIC_SPATIAL_ANALYSIS,
    DB_HOST, DB_PORT, DB_NAME, DB_USER, DB_PASSWORD,
    JDBC_URL, JDBC_PROPERTIES,
    STREAMING_TRIGGER_INTERVAL, STREAMING_CHECKPOINT_DIR,
    KNN_K, HOTSPOT_THRESHOLD, BUFFER_RADIUS_DEGREES,
    get_district_polygons_wkt, get_district_centroids_list,
)

# Configuration du logging
logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] %(name)s — %(message)s"
)
logger = logging.getLogger("LMAW9AF-Sedona-Streaming")


# =============================================================================
# Schéma JSON des événements Kafka entrants
# =============================================================================
# Schéma commun pour les événements de demande de prestation
REQUEST_EVENT_SCHEMA = StructType([
    StructField("event_id", StringType(), True),
    StructField("event_type", StringType(), False),
    StructField("request_id", StringType(), False),
    StructField("client_id", StringType(), True),
    StructField("provider_id", StringType(), True),
    StructField("category_id", StringType(), True),
    StructField("district_id", StringType(), True),
    StructField("latitude", DoubleType(), True),
    StructField("longitude", DoubleType(), True),
    StructField("request_latitude", DoubleType(), True),
    StructField("request_longitude", DoubleType(), True),
    StructField("accuracy_m", DoubleType(), True),
    StructField("captured_at", StringType(), True),
    StructField("received_at", StringType(), True),
    StructField("status", StringType(), True),
    StructField("timestamp", StringType(), True),
])


def create_sedona_session() -> SparkSession:
    """
    Initialise une SparkSession avec Apache Sedona et les connecteurs Kafka/JDBC.
    Utilise SedonaContext.create() pour enregistrer toutes les fonctions spatiales.
    """
    logger.info("Initialisation de la SparkSession avec Apache Sedona...")

    # Création de la session Spark de base avec les dépendances nécessaires
    config = (
        SparkSession.builder
        .appName(SPARK_APP_NAME)
        .master(SPARK_MASTER_URL)
        # Paquets Spark pour Kafka et PostgreSQL JDBC
        .config(
            "spark.jars.packages",
            "org.apache.spark:spark-sql-kafka-0-10_2.12:3.5.0,"
            "org.postgresql:postgresql:42.7.1"
        )
        # Sérialisation Kryo pour de meilleures performances
        .config("spark.serializer", "org.apache.spark.serializer.KryoSerializer")
        .config("spark.kryo.registrator", "org.apache.sedona.core.serde.SedonaKryoRegistrator")
        # Configuration mémoire pour le traitement spatial
        .config("spark.driver.memory", "1g")
        .config("spark.executor.memory", "1g")
        # Répertoire de checkpoint pour le streaming structuré
        .config("spark.sql.streaming.checkpointLocation", STREAMING_CHECKPOINT_DIR)
    )

    spark = config.getOrCreate()

    # Enregistrement des fonctions spatiales Sedona via SedonaContext
    sedona = SedonaContext.create(spark)
    logger.info("SedonaContext initialisé avec succès — fonctions spatiales disponibles.")

    return sedona


def register_district_polygons(spark: SparkSession) -> None:
    """
    Charge les 16 polygones de quartiers de Casablanca en tant que vue temporaire
    Sedona pour les requêtes spatiales ST_Contains.
    Chaque polygone est un carré d'environ 1km de côté (~500m buffer).
    """
    logger.info("Enregistrement des 16 polygones de quartiers de Casablanca...")

    districts_query = """
    (SELECT id AS district_id,name_fr,name_ar,zone,
            ST_X(centroid_geom) AS longitude,ST_Y(centroid_geom) AS latitude,
            ST_AsText(service_area_geom) AS polygon_wkt
     FROM app_districts WHERE is_active=TRUE) AS districts_subquery
    """
    districts_df = spark.read.jdbc(url=JDBC_URL,table=districts_query,properties=JDBC_PROPERTIES)

    # Ajout de la colonne géométrique Sedona à partir du WKT
    districts_df = districts_df.withColumn(
        "polygon_geom",
        F.expr("ST_GeomFromText(polygon_wkt)")
    ).withColumn(
        "centroid_geom",
        F.expr("ST_Point(longitude, latitude)")
    )

    # Enregistrement en tant que vue temporaire globale pour les requêtes SQL
    districts_df.createOrReplaceTempView("casablanca_districts_sedona")

    logger.info(
        f"  → {districts_df.count()} quartiers enregistrés "
        f"avec polygones WKT et centroïdes Sedona."
    )


def load_providers_from_db(spark: SparkSession) -> DataFrame:
    """
    Charge les prestataires approuvés et disponibles depuis PostgreSQL/PostGIS.
    Convertit les coordonnées en géométries Sedona pour le calcul spatial.
    """
    logger.info("Chargement des prestataires depuis PostgreSQL/PostGIS...")

    # Requête SQL pour extraire les prestataires avec leurs coordonnées
    providers_query = """
    (SELECT
        p.id AS provider_id,
        p.public_name,
        p.district_id,
        p.average_rating,
        p.reviews_count,
        p.indicative_hourly_rate,
        p.is_available,
        ST_X(p.location_geom) AS longitude,
        ST_Y(p.location_geom) AS latitude
    FROM app_providers p
    WHERE p.verification_status = 'APPROVED'
      AND p.is_available = TRUE
    ) AS providers_subquery
    """

    providers_df = (
        spark.read
        .jdbc(url=JDBC_URL, table=providers_query, properties=JDBC_PROPERTIES)
    )

    # Création de la géométrie Sedona Point pour chaque prestataire
    providers_df = providers_df.withColumn(
        "provider_point",
        F.expr("ST_Point(longitude, latitude)")
    )

    # Enregistrement en vue temporaire pour les requêtes SQL Sedona
    providers_df.createOrReplaceTempView("providers_sedona")

    count = providers_df.count()
    logger.info(f"  → {count} prestataires chargés avec géométries Sedona.")

    return providers_df


def create_kafka_stream(spark: SparkSession) -> DataFrame:
    """
    Crée un flux Structured Streaming depuis les topics Kafka d'entrée.
    Désérialise les messages JSON Kafka en DataFrame structuré.
    """
    logger.info(f"Connexion au flux Kafka : {KAFKA_BROKERS}")
    logger.info(f"  → Topics surveillés : {KAFKA_TOPICS_INPUT}")

    # Lecture du flux Kafka via Spark Structured Streaming
    kafka_stream = (
        spark.readStream
        .format("kafka")
        .option("kafka.bootstrap.servers", KAFKA_BROKERS)
        .option("subscribe", ",".join(KAFKA_TOPICS_INPUT))
        .option("startingOffsets", "earliest")
        .option("failOnDataLoss", "false")
        .load()
    )

    # Désérialisation : extraction de la valeur JSON du message Kafka
    parsed_stream = (
        kafka_stream
        .selectExpr("CAST(key AS STRING) AS kafka_key", "CAST(value AS STRING) AS json_value", "topic", "timestamp AS kafka_timestamp")
        .withColumn("event", F.from_json(F.col("json_value"), REQUEST_EVENT_SCHEMA))
        .select(
            F.col("topic"),
            F.col("kafka_timestamp"),
            F.col("event.event_type").alias("event_type"),
            F.col("event.event_id").alias("event_id"),
            F.col("event.request_id").alias("request_id"),
            F.col("event.client_id").alias("client_id"),
            F.col("event.provider_id").alias("provider_id"),
            F.col("event.category_id").alias("category_id"),
            F.col("event.district_id").alias("district_id"),
            F.col("event.latitude").alias("latitude"),
            F.col("event.longitude").alias("longitude"),
            F.col("event.request_latitude").alias("request_latitude"),
            F.col("event.request_longitude").alias("request_longitude"),
            F.col("event.accuracy_m").alias("accuracy_m"),
            F.col("event.captured_at").alias("captured_at"),
            F.col("event.received_at").alias("received_at"),
            F.col("event.status").alias("status"),
            F.col("event.timestamp").alias("event_timestamp"),
        )
        # Filtrer les événements sans coordonnées géographiques
        .filter(F.col("latitude").isNotNull() & F.col("longitude").isNotNull())
        # Ajout de la géométrie Sedona Point pour chaque événement
        .withColumn("request_point", F.expr("ST_Point(longitude, latitude)"))
    )

    logger.info("  → Flux Kafka connecté et schéma appliqué.")
    return parsed_stream


def persist_provider_location_batch(location_df: DataFrame, batch_id: int) -> None:
    """Spatially enrich GPS events and persist an idempotent PostGIS history."""
    if location_df.isEmpty():
        return

    location_df.createOrReplaceTempView("provider_location_batch")
    enriched = location_df.sparkSession.sql("""
        SELECT
            l.event_id,
            l.request_id,
            l.provider_id,
            l.event_type,
            l.latitude,
            l.longitude,
            d.district_id,
            l.accuracy_m,
            CASE
              WHEN l.request_latitude IS NULL OR l.request_longitude IS NULL THEN NULL
              ELSE ST_Distance(
                ST_Transform(l.request_point, 'EPSG:4326', 'EPSG:32629'),
                ST_Transform(
                  ST_Point(l.request_longitude, l.request_latitude),
                  'EPSG:4326', 'EPSG:32629'
                )
              )
            END AS distance_to_request_m,
            to_timestamp(l.captured_at) AS captured_at,
            to_timestamp(l.received_at) AS received_at
        FROM provider_location_batch l
        LEFT JOIN casablanca_districts_sedona d
          ON ST_Contains(d.polygon_geom, l.request_point)
    """)

    staged = enriched.withColumn("batch_id", F.lit(batch_id).cast("long"))
    staged.write.jdbc(
        url=JDBC_URL,
        table="sedona_provider_location_staging",
        mode="append",
        properties=JDBC_PROPERTIES,
    )

    # Spark checkpoints provide at-least-once delivery. The event_id primary
    # key makes replays harmless when a micro-batch is retried.
    connection = psycopg2.connect(
        host=DB_HOST,
        port=int(DB_PORT),
        dbname=DB_NAME,
        user=DB_USER,
        password=DB_PASSWORD,
    )
    try:
        with connection:
            with connection.cursor() as cursor:
                cursor.execute("""
                    INSERT INTO app_provider_location_events(
                      event_id,request_id,provider_id,event_type,location_geom,
                      district_id,accuracy_m,distance_to_request_m,captured_at,received_at
                    )
                    SELECT event_id,request_id,provider_id,event_type,
                           ST_SetSRID(ST_MakePoint(longitude,latitude),4326),
                           district_id,accuracy_m,distance_to_request_m,captured_at,received_at
                    FROM (
                      SELECT DISTINCT ON (event_id) *
                      FROM sedona_provider_location_staging
                      WHERE batch_id=%s
                      ORDER BY event_id,received_at DESC
                    ) batch_events
                    ON CONFLICT(event_id) DO NOTHING
                """, (batch_id,))
                cursor.execute(
                    "DELETE FROM sedona_provider_location_staging WHERE batch_id=%s",
                    (batch_id,),
                )
    finally:
        connection.close()


def process_micro_batch(batch_df: DataFrame, batch_id: int) -> None:
    """
    Fonction de traitement pour chaque micro-batch du streaming structuré.
    Pour chaque lot d'événements entrants :
      1. Correspondance spatiale quartier (ST_Contains)
      2. Recherche KNN des K=3 prestataires les plus proches (ST_Distance)
      3. Détection de hotspots de demande par quartier
      4. Publication des résultats vers Kafka et PostgreSQL
    """
    if batch_df.isEmpty():
        return

    logger.info(f"=== Traitement du micro-batch #{batch_id} ({batch_df.count()} événements) ===")

    spark = batch_df.sparkSession

    tracking_batch = batch_df.filter(F.col("topic") == "lmaw9af.tracking.locations")
    persist_provider_location_batch(tracking_batch, batch_id)
    batch_df = batch_df.filter(F.col("topic") != "lmaw9af.tracking.locations")
    if batch_df.isEmpty():
        logger.info(f"=== Micro-batch GPS #{batch_id} persisté dans PostGIS ===")
        return

    # Enregistrer le batch en vue temporaire pour les requêtes SQL Sedona
    batch_df.createOrReplaceTempView("current_batch")

    # -------------------------------------------------------------------------
    # ÉTAPE 1 : Correspondance spatiale — Identifier le quartier (ST_Contains)
    # -------------------------------------------------------------------------
    logger.info("  [1/4] Correspondance spatiale quartier via ST_Contains...")

    district_matched_df = spark.sql("""
        SELECT
            b.request_id,
            b.client_id,
            b.provider_id,
            b.category_id,
            b.event_type,
            b.latitude,
            b.longitude,
            b.request_point,
            b.kafka_timestamp,
            d.district_id AS matched_district_id,
            d.name_fr AS matched_district_name,
            d.zone AS matched_zone
        FROM current_batch b
        LEFT JOIN casablanca_districts_sedona d
        ON ST_Contains(d.polygon_geom, b.request_point)
    """)

    district_matched_df.createOrReplaceTempView("batch_with_districts")

    # -------------------------------------------------------------------------
    # ÉTAPE 2 : Recherche KNN — Trouver les K=3 prestataires les plus proches
    # -------------------------------------------------------------------------
    logger.info(f"  [2/4] Recherche KNN (K={KNN_K}) des prestataires les plus proches via ST_Distance...")

    # Cross-join avec les prestataires, calcul de distance, et sélection top-K
    knn_results_df = spark.sql(f"""
        SELECT
            b.request_id,
            b.matched_district_id,
            b.matched_district_name,
            p.provider_id,
            p.public_name AS provider_name,
            p.average_rating,
            p.district_id AS provider_district_id,
            ST_Distance(
                ST_Transform(b.request_point, 'EPSG:4326', 'EPSG:3857'),
                ST_Transform(p.provider_point, 'EPSG:4326', 'EPSG:3857')
            ) AS distance_meters,
            ROW_NUMBER() OVER (
                PARTITION BY b.request_id
                ORDER BY ST_Distance(b.request_point, p.provider_point) ASC
            ) AS knn_rank
        FROM batch_with_districts b
        CROSS JOIN providers_sedona p
        WHERE b.event_type = 'request_created'
    """)

    # Filtrer pour garder uniquement les K plus proches
    knn_top_k = knn_results_df.filter(F.col("knn_rank") <= KNN_K)
    knn_top_k.createOrReplaceTempView("knn_results")

    logger.info(f"    → {knn_top_k.count()} correspondances KNN trouvées.")

    # -------------------------------------------------------------------------
    # ÉTAPE 3 : Détection de hotspots — Comptage demandes actives par quartier
    # -------------------------------------------------------------------------
    logger.info(f"  [3/4] Détection de hotspots (seuil = {HOTSPOT_THRESHOLD} demandes)...")

    hotspot_df = spark.sql(f"""
        SELECT
            d.district_id,
            d.name_fr AS district_name,
            d.zone,
            d.longitude AS centroid_lon,
            d.latitude AS centroid_lat,
            COUNT(b.request_id) AS active_requests_count,
            CASE
                WHEN COUNT(b.request_id) >= {HOTSPOT_THRESHOLD} THEN true
                ELSE false
            END AS is_hotspot,
            current_timestamp() AS analysis_timestamp
        FROM casablanca_districts_sedona d
        LEFT JOIN batch_with_districts b
        ON d.district_id = b.matched_district_id
        GROUP BY d.district_id, d.name_fr, d.zone, d.longitude, d.latitude
        ORDER BY active_requests_count DESC
    """)

    hotspot_df.createOrReplaceTempView("hotspot_analysis")

    hotspot_count = hotspot_df.filter(F.col("is_hotspot") == True).count()
    logger.info(f"    → {hotspot_count} quartier(s) identifié(s) comme hotspot(s).")

    # -------------------------------------------------------------------------
    # ÉTAPE 4 : Publication des résultats
    # -------------------------------------------------------------------------
    logger.info("  [4/4] Publication des résultats vers Kafka et PostgreSQL...")

    # 4a. Préparation du message de résultats pour Kafka
    # Agrégation des résultats KNN par demande
    knn_aggregated = spark.sql("""
        SELECT
            request_id,
            matched_district_id,
            matched_district_name,
            collect_list(
                named_struct(
                    'provider_id', provider_id,
                    'provider_name', provider_name,
                    'average_rating', average_rating,
                    'distance_meters', distance_meters,
                    'knn_rank', knn_rank
                )
            ) AS nearest_providers
        FROM knn_results
        GROUP BY request_id, matched_district_id, matched_district_name
    """)

    # Construction du message JSON pour Kafka
    kafka_output = knn_aggregated.select(
        F.col("request_id").alias("key"),
        F.to_json(
            F.struct(
                F.lit("spatial_analysis_result").alias("event_type"),
                F.col("request_id"),
                F.col("matched_district_id"),
                F.col("matched_district_name"),
                F.col("nearest_providers"),
                F.current_timestamp().alias("analyzed_at"),
            )
        ).alias("value")
    )

    # Écriture vers le topic Kafka de sortie
    try:
        (
            kafka_output.write
            .format("kafka")
            .option("kafka.bootstrap.servers", KAFKA_BROKERS)
            .option("topic", KAFKA_TOPIC_SPATIAL_ANALYSIS)
            .save()
        )
        logger.info(f"    → Résultats KNN publiés sur Kafka : {KAFKA_TOPIC_SPATIAL_ANALYSIS}")
    except Exception as e:
        logger.error(f"    ✗ Erreur d'écriture Kafka : {e}")

    # 4b. Écriture des hotspots dans PostgreSQL/PostGIS
    try:
        (
            hotspot_df
            .withColumn("batch_id", F.lit(batch_id))
            .write
            .jdbc(
                url=JDBC_URL,
                table="sedona_hotspot_events",
                mode="append",
                properties=JDBC_PROPERTIES,
            )
        )
        logger.info("    → Hotspots écrits dans le staging PostGIS via JDBC")
    except Exception as e:
        logger.error(f"    ✗ Erreur d'écriture PostgreSQL hotspots : {e}")

    # 4c. Écriture du heatmap de demande spatiale (carte de chaleur)
    try:
        heatmap_df = spark.sql("""
            SELECT
                b.request_id,
                b.latitude,
                b.longitude,
                b.matched_district_id,
                b.matched_district_name,
                b.matched_zone,
                b.event_type,
                b.kafka_timestamp,
                current_timestamp() AS processed_at
            FROM batch_with_districts b
            WHERE b.latitude IS NOT NULL AND b.longitude IS NOT NULL
        """)

        (
            heatmap_df.write
            .jdbc(
                url=JDBC_URL,
                table="sedona_demand_events",
                mode="append",
                properties=JDBC_PROPERTIES,
            )
        )
        logger.info("    → Événements heatmap convertis en geometry PostGIS par trigger")
    except Exception as e:
        logger.error(f"    ✗ Erreur d'écriture PostgreSQL heatmap : {e}")

    logger.info(f"=== Micro-batch #{batch_id} terminé ===\n")


def main():
    """
    Point d'entrée principal du job de streaming spatial LMAW9AF.
    Lance le pipeline Sedona + Kafka Structured Streaming.
    """
    logger.info("=" * 70)
    logger.info("LMAW9AF (الموقف) — Démarrage du Job de Streaming Spatial Apache Sedona")
    logger.info("=" * 70)

    # 1. Création de la session Sedona
    spark = create_sedona_session()

    # 2. Enregistrement des polygones de quartiers
    register_district_polygons(spark)

    # 3. Chargement des prestataires depuis PostGIS
    load_providers_from_db(spark)

    # 4. Création du flux Kafka Structured Streaming
    kafka_stream = create_kafka_stream(spark)

    # 5. Lancement du streaming avec traitement par micro-batch
    logger.info("Lancement du Streaming Structuré Spark...")
    logger.info(f"  → Intervalle micro-batch : {STREAMING_TRIGGER_INTERVAL}")
    logger.info(f"  → Checkpoint : {STREAMING_CHECKPOINT_DIR}")

    query = (
        kafka_stream.writeStream
        .foreachBatch(process_micro_batch)
        .trigger(processingTime=STREAMING_TRIGGER_INTERVAL)
        .option("checkpointLocation", STREAMING_CHECKPOINT_DIR)
        .outputMode("update")
        .start()
    )

    logger.info("✓ Streaming démarré — En attente d'événements Kafka...")
    logger.info(f"  → Topics surveillés : {KAFKA_TOPICS_INPUT}")
    logger.info(f"  → Résultats publiés sur : {KAFKA_TOPIC_SPATIAL_ANALYSIS}")

    # Attente indéfinie (le streaming tourne en continu)
    try:
        query.awaitTermination()
    except KeyboardInterrupt:
        logger.info("Arrêt du streaming demandé par l'utilisateur.")
        query.stop()
    finally:
        spark.stop()
        logger.info("SparkSession arrêtée. Au revoir.")


if __name__ == "__main__":
    main()
