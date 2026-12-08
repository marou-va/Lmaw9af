# =============================================================================
# LMAW9AF (الموقف) — Configuration Apache Sedona
# Paramètres de connexion Kafka, PostgreSQL/PostGIS, et définitions spatiales
# des 16 quartiers de Casablanca sous forme de polygones WKT (~500m buffer).
# =============================================================================

import os

# ---------------------------------------------------------------------------
# Connexion Kafka (courtier de messages événementiels)
# ---------------------------------------------------------------------------
KAFKA_BROKERS = os.environ.get("KAFKA_BROKERS", "kafka:29092")

# Topics Kafka consommés par le streaming Sedona
KAFKA_TOPICS_INPUT = [
    "lmaw9af.requests.created",
    "lmaw9af.quotes.accepted",
    "lmaw9af.requests.closed",
]

# Topics Kafka de sortie (résultats d'analyse spatiale)
KAFKA_TOPIC_SPATIAL_ANALYSIS = "lmaw9af.sedona.spatial_analysis"
KAFKA_TOPIC_BATCH_RESULTS = "lmaw9af.sedona.batch_results"

# Tous les topics du projet (référence complète)
ALL_KAFKA_TOPICS = [
    "lmaw9af.requests.created",
    "lmaw9af.quotes.submitted",
    "lmaw9af.quotes.accepted",
    "lmaw9af.messages.sent",
    "lmaw9af.disputes.flagged",
    "lmaw9af.providers.verification_submitted",
    "lmaw9af.providers.verified",
    "lmaw9af.portfolio.updated",
    "lmaw9af.requests.closed",
    "lmaw9af.quotes.rejected",
    "lmaw9af.disputes.resolved",
]

# ---------------------------------------------------------------------------
# Connexion PostgreSQL / PostGIS via JDBC (pour Spark/Sedona)
# ---------------------------------------------------------------------------
DB_HOST = os.environ.get("DB_HOST", "postgres")
DB_PORT = os.environ.get("DB_PORT", "5432")
DB_NAME = os.environ.get("DB_NAME", "lmaw9af_db")
DB_USER = os.environ.get("DB_USER", "lmaw9af_user")
DB_PASSWORD = os.environ.get("DB_PASSWORD", "lmaw9af_secret_password")

JDBC_URL = os.environ.get(
    "DATABASE_URL",
    f"jdbc:postgresql://{DB_HOST}:{DB_PORT}/{DB_NAME}",
)

JDBC_PROPERTIES = {
    "user": DB_USER,
    "password": DB_PASSWORD,
    "driver": "org.postgresql.Driver",
}

# ---------------------------------------------------------------------------
# Paramètres Apache Sedona / Spark
# ---------------------------------------------------------------------------
SPARK_MASTER_URL = os.environ.get("SPARK_MASTER_URL", "spark://spark-master:7077")
SPARK_APP_NAME = "LMAW9AF-Sedona-Spatial-Analytics"

# Paramètres du streaming structuré (micro-batch)
STREAMING_TRIGGER_INTERVAL = "30 seconds"  # Intervalle de déclenchement du micro-batch
STREAMING_CHECKPOINT_DIR = os.environ.get("STREAMING_CHECKPOINT_DIR", "/app/output/checkpoints")
SPARK_IVY_DIR = os.environ.get("SPARK_IVY_DIR", "/tmp/spark-ivy")

# Paramètres d'analyse spatiale
KNN_K = 3                  # Nombre de prestataires les plus proches à trouver
HOTSPOT_THRESHOLD = 5      # Seuil de demandes actives pour déclarer un hotspot
BUFFER_RADIUS_DEGREES = 0.0045  # ~500m en degrés à la latitude de Casablanca (~33.5°N)

# Répertoire de sortie pour les fichiers GeoJSON
OUTPUT_DIR = os.environ.get("OUTPUT_DIR", "/app/output")

# ---------------------------------------------------------------------------
# Définitions des 16 quartiers de Casablanca — Polygones WKT
# Chaque polygone est un carré d'environ 1km de côté (~500m buffer) centré
# sur le centroïde GPS officiel du quartier (EPSG:4326 / WGS84).
# À la latitude de Casablanca (~33.5°N), 1° longitude ≈ 92.7 km, 1° latitude ≈ 111 km
# Donc ~500m ≈ 0.0054° en longitude et ~0.0045° en latitude.
# ---------------------------------------------------------------------------
BUFFER_LON = 0.0054  # ~500m en longitude à Casablanca
BUFFER_LAT = 0.0045  # ~500m en latitude à Casablanca

# Coordonnées centroïdes des 16 quartiers (longitude, latitude)
DISTRICT_CENTROIDS = {
    "maarif":         {"lon": -7.6366, "lat": 33.5821, "name_fr": "Maârif",           "name_ar": "المعاريف",         "zone": "Centre"},
    "bourgogne":      {"lon": -7.6438, "lat": 33.5975, "name_fr": "Bourgogne",        "name_ar": "بوركون",           "zone": "Centre"},
    "gauthier":       {"lon": -7.6252, "lat": 33.5905, "name_fr": "Gauthier",         "name_ar": "غوتيه",            "zone": "Centre"},
    "anfa":           {"lon": -7.6622, "lat": 33.5867, "name_fr": "Anfa Supérieur",   "name_ar": "أنفا العليا",       "zone": "Ouest"},
    "ain_diab":       {"lon": -7.6835, "lat": 33.5843, "name_fr": "Aïn Diab",        "name_ar": "عين الذئاب",        "zone": "Ouest"},
    "derb_sultan":    {"lon": -7.6074, "lat": 33.5684, "name_fr": "Derb Sultan",      "name_ar": "درب السلطان",       "zone": "Sud"},
    "hay_hassani":    {"lon": -7.6744, "lat": 33.5583, "name_fr": "Hay Hassani",      "name_ar": "الحي الحسني",       "zone": "Sud"},
    "oulfa":          {"lon": -7.6833, "lat": 33.5458, "name_fr": "Oulfa",            "name_ar": "الألفة",            "zone": "Sud"},
    "sidi_maarouf":   {"lon": -7.6415, "lat": 33.5322, "name_fr": "Sidi Maârouf",    "name_ar": "سيدي معروف",        "zone": "Périphérie"},
    "californie":     {"lon": -7.6186, "lat": 33.5416, "name_fr": "Californie",       "name_ar": "كاليفورنيا",        "zone": "Sud"},
    "roches_noires":  {"lon": -7.5912, "lat": 33.5997, "name_fr": "Roches Noires",   "name_ar": "الصخور السوداء",     "zone": "Est"},
    "belvedere":      {"lon": -7.5991, "lat": 33.5925, "name_fr": "Belvédère",       "name_ar": "بلفيدير",           "zone": "Est"},
    "ain_sebaa":      {"lon": -7.5348, "lat": 33.6062, "name_fr": "Aïn Sebaâ",       "name_ar": "عين السبع",         "zone": "Est"},
    "hay_mohammadi":  {"lon": -7.5689, "lat": 33.5872, "name_fr": "Hay Mohammadi",   "name_ar": "الحي المحمدي",      "zone": "Est"},
    "sidi_moumen":    {"lon": -7.5251, "lat": 33.5844, "name_fr": "Sidi Moumen",     "name_ar": "سيدي مومن",         "zone": "Est"},
    "sbata":          {"lon": -7.5833, "lat": 33.5492, "name_fr": "Sbata",            "name_ar": "سباتة",             "zone": "Sud"},
}


def _make_polygon_wkt(lon: float, lat: float) -> str:
    """
    Génère un polygone WKT carré d'environ 1km de côté centré sur (lon, lat).
    Les coordonnées sont arrondies à 6 décimales pour la lisibilité.
    """
    min_lon = round(lon - BUFFER_LON, 6)
    max_lon = round(lon + BUFFER_LON, 6)
    min_lat = round(lat - BUFFER_LAT, 6)
    max_lat = round(lat + BUFFER_LAT, 6)
    return (
        f"POLYGON(("
        f"{min_lon} {min_lat}, "
        f"{max_lon} {min_lat}, "
        f"{max_lon} {max_lat}, "
        f"{min_lon} {max_lat}, "
        f"{min_lon} {min_lat}"
        f"))"
    )


def get_district_polygons_wkt() -> dict:
    """
    Retourne un dictionnaire {district_id: wkt_polygon} pour les 16 quartiers.
    Chaque polygone est un carré ~1km×1km centré sur le centroïde officiel.
    """
    return {
        district_id: _make_polygon_wkt(info["lon"], info["lat"])
        for district_id, info in DISTRICT_CENTROIDS.items()
    }


def get_district_centroids_list() -> list:
    """
    Retourne la liste des centroïdes avec toutes les métadonnées,
    pratique pour créer un DataFrame Sedona.
    """
    return [
        {
            "district_id": district_id,
            "name_fr": info["name_fr"],
            "name_ar": info["name_ar"],
            "zone": info["zone"],
            "longitude": info["lon"],
            "latitude": info["lat"],
            "polygon_wkt": _make_polygon_wkt(info["lon"], info["lat"]),
        }
        for district_id, info in DISTRICT_CENTROIDS.items()
    ]
