# =============================================================================
# LMAW9AF (الموقف) — Dockerfile Apache Sedona Analytics
# Image PySpark 3.5 + Apache Sedona 1.6.0 pour streaming et batch spatiaux
# =============================================================================

FROM apache/spark:3.5.0

USER root

# Installation des dépendances système nécessaires (build-essential, libgeos pour la géométrie)
RUN apt-get update && apt-get install -y --no-install-recommends \
    curl \
    python3-pip \
    libgeos-dev \
    gcc \
    python3-dev \
    && rm -rf /var/lib/apt/lists/*

# Téléchargement et installation des JARs Apache Sedona dans le répertoire Spark jars
# Sedona 1.6.0 compatible Spark 3.5 (Scala 2.12)
ENV SEDONA_VERSION=1.6.0
ENV SPARK_JARS_DIR=/opt/spark/jars

RUN curl -sSL "https://repo1.maven.org/maven2/org/apache/sedona/sedona-spark-shaded-3.5_2.12/${SEDONA_VERSION}/sedona-spark-shaded-3.5_2.12-${SEDONA_VERSION}.jar" \
    -o "${SPARK_JARS_DIR}/sedona-spark-shaded-3.5_2.12-${SEDONA_VERSION}.jar" && \
    curl -sSL "https://repo1.maven.org/maven2/org/datasyslab/geotools-wrapper/1.6.0-28.2/geotools-wrapper-1.6.0-28.2.jar" \
    -o "${SPARK_JARS_DIR}/geotools-wrapper-1.6.0-28.2.jar" && \
    curl -sSL "https://repo1.maven.org/maven2/org/postgresql/postgresql/42.7.1/postgresql-42.7.1.jar" \
    -o "${SPARK_JARS_DIR}/postgresql-42.7.1.jar"

# Définition du répertoire de travail applicatif
WORKDIR /app

# Copie et installation des dépendances Python (apache-sedona, pyspark, kafka-python, psycopg2)
COPY requirements.txt /app/
RUN pip3 install --no-cache-dir -r requirements.txt

# Création du dossier pour les sorties et checkpoints
RUN mkdir -p /app/output /app/output/checkpoints /tmp/spark-local /tmp/spark-ivy && \
    chmod -R 777 /app/output /tmp/spark-local /tmp/spark-ivy

ENV SPARK_LOCAL_DIRS=/tmp/spark-local

# Copie du code applicatif Sedona
COPY config.py /app/
COPY sedona_streaming_job.py /app/
COPY sedona_batch_analytics.py /app/

# Utilisateur non-root bitnami par défaut
USER 185

# Commande de démarrage par défaut : exécution du job de streaming Kafka + Sedona
CMD ["python3", "/app/sedona_streaming_job.py"]
