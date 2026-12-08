-- Lmaw9af: normalized local application schema on PostgreSQL/PostGIS.
-- SRID 4326 stores WGS84 coordinates; use geography for meter distances.
CREATE EXTENSION IF NOT EXISTS postgis;
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

CREATE TABLE IF NOT EXISTS app_categories (
  id TEXT PRIMARY KEY,
  name_fr TEXT NOT NULL,
  name_ar TEXT NOT NULL,
  predefined_needs JSONB NOT NULL DEFAULT '[]'::jsonb,
  is_active BOOLEAN NOT NULL DEFAULT TRUE
);

CREATE TABLE IF NOT EXISTS app_districts (
  id TEXT PRIMARY KEY,
  name_fr TEXT NOT NULL,
  name_ar TEXT NOT NULL,
  zone TEXT NOT NULL,
  centroid_geom geometry(Point,4326) NOT NULL,
  service_area_geom geometry(MultiPolygon,4326) NOT NULL,
  area_is_approximate BOOLEAN NOT NULL DEFAULT TRUE,
  is_active BOOLEAN NOT NULL DEFAULT TRUE
);

CREATE TABLE IF NOT EXISTS app_users (
  id TEXT PRIMARY KEY,
  email TEXT NOT NULL UNIQUE,
  password_hash TEXT,
  google_id TEXT UNIQUE,
  full_name TEXT NOT NULL,
  phone TEXT,
  avatar_url TEXT,
  role TEXT NOT NULL CHECK (role IN ('CLIENT','PROVIDER','ADMIN')),
  status TEXT NOT NULL CHECK (status IN ('ACTIVE','SUSPENDED')),
  preferred_language TEXT NOT NULL DEFAULT 'fr' CHECK (preferred_language IN ('fr','ar')),
  created_at TIMESTAMPTZ NOT NULL,
  updated_at TIMESTAMPTZ NOT NULL,
  record_json JSONB NOT NULL
);

CREATE TABLE IF NOT EXISTS app_providers (
  id TEXT PRIMARY KEY,
  user_id TEXT NOT NULL UNIQUE REFERENCES app_users(id) ON DELETE CASCADE,
  public_name TEXT NOT NULL,
  bio TEXT NOT NULL DEFAULT '',
  district_id TEXT NOT NULL REFERENCES app_districts(id),
  location_geom geometry(Point,4326) NOT NULL,
  verification_status TEXT NOT NULL,
  is_available BOOLEAN NOT NULL DEFAULT TRUE,
  average_rating NUMERIC(3,2) NOT NULL DEFAULT 0 CHECK (average_rating BETWEEN 0 AND 5),
  reviews_count INTEGER NOT NULL DEFAULT 0 CHECK (reviews_count >= 0),
  indicative_hourly_rate NUMERIC(10,2),
  experience_years INTEGER,
  trades JSONB NOT NULL DEFAULT '[]'::jsonb,
  languages JSONB NOT NULL DEFAULT '[]'::jsonb,
  portfolio JSONB NOT NULL DEFAULT '[]'::jsonb,
  record_json JSONB NOT NULL
);

CREATE TABLE IF NOT EXISTS app_service_requests (
  id TEXT PRIMARY KEY,
  client_id TEXT NOT NULL REFERENCES app_users(id) ON DELETE RESTRICT,
  provider_id TEXT NOT NULL REFERENCES app_providers(id) ON DELETE RESTRICT,
  category_id TEXT NOT NULL REFERENCES app_categories(id),
  title TEXT NOT NULL,
  description TEXT NOT NULL,
  photos JSONB NOT NULL DEFAULT '[]'::jsonb,
  urgency TEXT NOT NULL DEFAULT 'THIS_WEEK' CHECK (urgency IN ('FLEXIBLE','THIS_WEEK','WITHIN_48H','EMERGENCY')),
  displacement_mode TEXT NOT NULL CHECK (displacement_mode IN ('MODE_A_CLIENT_MOVES','MODE_B_PROVIDER_MOVES','NO_TRAVEL')),
  district_id TEXT NOT NULL REFERENCES app_districts(id),
  exact_address TEXT NOT NULL,
  client_geom geometry(Point,4326) NOT NULL,
  status TEXT NOT NULL,
  scheduled_at TIMESTAMPTZ NOT NULL,
  created_at TIMESTAMPTZ NOT NULL,
  updated_at TIMESTAMPTZ NOT NULL,
  completed_at TIMESTAMPTZ,
  closed_at TIMESTAMPTZ,
  dispute_reason TEXT,
  delay_info JSONB,
  travel_outcome JSONB,
  record_json JSONB NOT NULL,
  CHECK (ST_SRID(client_geom) = 4326)
);

-- Persistent GPS history produced by the Kafka -> Sedona streaming pipeline.
CREATE TABLE IF NOT EXISTS app_provider_location_events (
  event_id TEXT PRIMARY KEY,
  request_id TEXT NOT NULL REFERENCES app_service_requests(id) ON DELETE CASCADE,
  provider_id TEXT NOT NULL REFERENCES app_providers(id) ON DELETE CASCADE,
  event_type TEXT NOT NULL CHECK (event_type IN (
    'provider_location_started', 'provider_location_update', 'provider_location_stopped'
  )),
  location_geom geometry(Point,4326) NOT NULL,
  district_id TEXT REFERENCES app_districts(id),
  accuracy_m DOUBLE PRECISION CHECK (accuracy_m IS NULL OR accuracy_m >= 0),
  distance_to_request_m DOUBLE PRECISION CHECK (
    distance_to_request_m IS NULL OR distance_to_request_m >= 0
  ),
  captured_at TIMESTAMPTZ NOT NULL,
  received_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CHECK (ST_SRID(location_geom) = 4326)
);

CREATE TABLE IF NOT EXISTS app_request_photos (
  request_id TEXT NOT NULL REFERENCES app_service_requests(id) ON DELETE CASCADE,
  position SMALLINT NOT NULL CHECK (position BETWEEN 0 AND 4),
  storage_url TEXT NOT NULL,
  PRIMARY KEY (request_id, position)
);

CREATE TABLE IF NOT EXISTS app_quotes (
  id TEXT PRIMARY KEY,
  request_id TEXT NOT NULL REFERENCES app_service_requests(id) ON DELETE CASCADE,
  version INTEGER NOT NULL CHECK (version > 0),
  labor_price NUMERIC(12,2) NOT NULL CHECK (labor_price >= 0),
  travel_price NUMERIC(12,2) NOT NULL DEFAULT 0 CHECK (travel_price >= 0),
  material_cost NUMERIC(12,2) NOT NULL DEFAULT 0 CHECK (material_cost >= 0),
  total_price NUMERIC(12,2) GENERATED ALWAYS AS (labor_price + travel_price + material_cost) STORED,
  material_items JSONB NOT NULL DEFAULT '[]'::jsonb,
  material_justification TEXT NOT NULL DEFAULT '',
  estimated_duration TEXT NOT NULL,
  estimated_travel_minutes INTEGER,
  travel_price_recommended BOOLEAN NOT NULL DEFAULT FALSE,
  estimated_travel_minutes_recommended BOOLEAN NOT NULL DEFAULT FALSE,
  estimated_duration_recommended BOOLEAN NOT NULL DEFAULT FALSE,
  notes TEXT NOT NULL DEFAULT '',
  status TEXT NOT NULL,
  created_at TIMESTAMPTZ NOT NULL,
  accepted_at TIMESTAMPTZ,
  record_json JSONB NOT NULL,
  UNIQUE (request_id, version)
);

CREATE TABLE IF NOT EXISTS app_messages (
  id TEXT PRIMARY KEY,
  request_id TEXT NOT NULL REFERENCES app_service_requests(id) ON DELETE CASCADE,
  sender_id TEXT NOT NULL,
  sender_name TEXT NOT NULL,
  sender_role TEXT NOT NULL,
  content TEXT NOT NULL,
  attachment_url TEXT,
  is_read BOOLEAN NOT NULL DEFAULT FALSE,
  created_at TIMESTAMPTZ NOT NULL,
  record_json JSONB NOT NULL
);

CREATE TABLE IF NOT EXISTS app_reviews (
  id TEXT PRIMARY KEY,
  request_id TEXT NOT NULL UNIQUE REFERENCES app_service_requests(id) ON DELETE RESTRICT,
  client_id TEXT NOT NULL REFERENCES app_users(id) ON DELETE RESTRICT,
  provider_id TEXT NOT NULL REFERENCES app_providers(id) ON DELETE RESTRICT,
  rating SMALLINT NOT NULL CHECK (rating BETWEEN 1 AND 5),
  comment TEXT NOT NULL DEFAULT '',
  moderation_status TEXT NOT NULL,
  created_at TIMESTAMPTZ NOT NULL,
  record_json JSONB NOT NULL
);

CREATE TABLE IF NOT EXISTS app_audit_logs (
  id TEXT PRIMARY KEY,
  admin_id TEXT NOT NULL REFERENCES app_users(id) ON DELETE RESTRICT,
  action TEXT NOT NULL,
  target_id TEXT NOT NULL,
  target_type TEXT NOT NULL,
  metadata JSONB NOT NULL DEFAULT '{}'::jsonb,
  created_at TIMESTAMPTZ NOT NULL,
  record_json JSONB NOT NULL
);

CREATE TABLE IF NOT EXISTS sedona_spatial_results (
  request_id TEXT PRIMARY KEY REFERENCES app_service_requests(id) ON DELETE CASCADE,
  matched_district_id TEXT REFERENCES app_districts(id),
  nearest_providers JSONB NOT NULL DEFAULT '[]'::jsonb,
  analyzed_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS sedona_demand_heatmap (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  request_id TEXT,
  district_id TEXT REFERENCES app_districts(id),
  demand_geom geometry(Point,4326) NOT NULL,
  event_type TEXT NOT NULL,
  processed_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS sedona_hotspots (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  batch_id TEXT NOT NULL,
  district_id TEXT REFERENCES app_districts(id),
  request_count INTEGER NOT NULL,
  hotspot_geom geometry(Geometry,4326) NOT NULL,
  generated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Plain JDBC landing tables for Spark Sedona. Trigger handlers convert coordinates
-- into native PostGIS geometry before they enter the query-facing result tables.
CREATE TABLE IF NOT EXISTS sedona_demand_events (
  request_id TEXT,
  latitude DOUBLE PRECISION NOT NULL,
  longitude DOUBLE PRECISION NOT NULL,
  matched_district_id TEXT,
  matched_district_name TEXT,
  matched_zone TEXT,
  event_type TEXT NOT NULL,
  kafka_timestamp TIMESTAMPTZ,
  processed_at TIMESTAMPTZ NOT NULL
);

CREATE TABLE IF NOT EXISTS sedona_hotspot_events (
  district_id TEXT,
  district_name TEXT,
  zone TEXT,
  centroid_lon DOUBLE PRECISION,
  centroid_lat DOUBLE PRECISION,
  active_requests_count BIGINT,
  is_hotspot BOOLEAN,
  analysis_timestamp TIMESTAMPTZ,
  batch_id TEXT
);

-- Spark JDBC landing table. Sedona merges each processed batch into the
-- query-facing table by event_id, making checkpoint replays idempotent.
CREATE TABLE IF NOT EXISTS sedona_provider_location_staging (
  event_id TEXT NOT NULL,
  request_id TEXT NOT NULL,
  provider_id TEXT NOT NULL,
  event_type TEXT NOT NULL,
  latitude DOUBLE PRECISION NOT NULL,
  longitude DOUBLE PRECISION NOT NULL,
  district_id TEXT,
  accuracy_m DOUBLE PRECISION,
  distance_to_request_m DOUBLE PRECISION,
  captured_at TIMESTAMPTZ NOT NULL,
  received_at TIMESTAMPTZ NOT NULL,
  batch_id BIGINT NOT NULL
);

CREATE OR REPLACE FUNCTION app_capture_sedona_demand_event() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  INSERT INTO sedona_demand_heatmap(request_id,district_id,demand_geom,event_type,processed_at)
  VALUES(NEW.request_id,NEW.matched_district_id,
         ST_SetSRID(ST_MakePoint(NEW.longitude,NEW.latitude),4326),NEW.event_type,NEW.processed_at);
  RETURN NEW;
END $$;

DROP TRIGGER IF EXISTS trg_capture_sedona_demand_event ON sedona_demand_events;
CREATE TRIGGER trg_capture_sedona_demand_event AFTER INSERT ON sedona_demand_events
FOR EACH ROW EXECUTE FUNCTION app_capture_sedona_demand_event();

CREATE OR REPLACE FUNCTION app_capture_sedona_hotspot() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF NEW.is_hotspot THEN
    INSERT INTO sedona_hotspots(batch_id,district_id,request_count,hotspot_geom)
    VALUES(NEW.batch_id,NEW.district_id,NEW.active_requests_count,
      COALESCE((SELECT service_area_geom FROM app_districts WHERE id=NEW.district_id),
        ST_Multi(ST_Buffer(ST_SetSRID(ST_MakePoint(NEW.centroid_lon,NEW.centroid_lat),4326)::geography,1000)::geometry)));
  END IF;
  RETURN NEW;
END $$;

DROP TRIGGER IF EXISTS trg_capture_sedona_hotspot ON sedona_hotspot_events;
CREATE TRIGGER trg_capture_sedona_hotspot AFTER INSERT ON sedona_hotspot_events
FOR EACH ROW EXECUTE FUNCTION app_capture_sedona_hotspot();

CREATE INDEX IF NOT EXISTS app_districts_area_gix ON app_districts USING GIST(service_area_geom);
CREATE INDEX IF NOT EXISTS app_providers_location_gix ON app_providers USING GIST(location_geom);
CREATE INDEX IF NOT EXISTS app_providers_geog_gix ON app_providers USING GIST((location_geom::geography));
CREATE INDEX IF NOT EXISTS app_requests_client_location_gix ON app_service_requests USING GIST(client_geom);
CREATE INDEX IF NOT EXISTS app_requests_client_geog_gix ON app_service_requests USING GIST((client_geom::geography));
CREATE INDEX IF NOT EXISTS app_requests_active_idx ON app_service_requests(status,category_id,created_at DESC);
CREATE INDEX IF NOT EXISTS app_quotes_request_version_idx ON app_quotes(request_id,version DESC);
CREATE INDEX IF NOT EXISTS sedona_heatmap_geom_gix ON sedona_demand_heatmap USING GIST(demand_geom);
CREATE INDEX IF NOT EXISTS sedona_hotspots_geom_gix ON sedona_hotspots USING GIST(hotspot_geom);
CREATE INDEX IF NOT EXISTS app_provider_locations_geom_gix ON app_provider_location_events USING GIST(location_geom);
CREATE INDEX IF NOT EXISTS app_provider_locations_request_provider_time_idx
  ON app_provider_location_events(request_id,provider_id,received_at DESC);
CREATE INDEX IF NOT EXISTS app_provider_locations_provider_time_idx
  ON app_provider_location_events(provider_id,received_at DESC);

-- Casablanca neighborhood centroids. Service polygons are approximate 1.5 km
-- buffers, not cadastral/official district boundaries; replace with official GIS
-- polygons before presenting them as legal administrative boundaries.
WITH districts(id,name_fr,name_ar,zone,lon,lat) AS (VALUES
 ('maarif','Maârif','المعاريف','Centre',-7.6366,33.5821),
 ('bourgogne','Bourgogne','بوركون','Centre',-7.6438,33.5975),
 ('gauthier','Gauthier','غوتيه','Centre',-7.6252,33.5905),
 ('anfa','Anfa Supérieur','أنفا العليا','Ouest',-7.6622,33.5867),
 ('ain_diab','Aïn Diab','عين الذئاب','Ouest',-7.6835,33.5843),
 ('derb_sultan','Derb Sultan','درب السلطان','Sud',-7.6074,33.5684),
 ('hay_hassani','Hay Hassani','الحي الحسني','Sud',-7.6744,33.5583),
 ('oulfa','Oulfa','الألفة','Sud',-7.6833,33.5458),
 ('sidi_maarouf','Sidi Maârouf','سيدي معروف','Périphérie',-7.6415,33.5322),
 ('californie','Californie','كاليفورنيا','Sud',-7.6186,33.5416),
 ('roches_noires','Roches Noires','الصخور السوداء','Est',-7.5912,33.5997),
 ('belvedere','Belvédère','بلفيدير','Est',-7.5991,33.5925),
 ('ain_sebaa','Aïn Sebaâ','عين السبع','Est',-7.5348,33.6062),
 ('hay_mohammadi','Hay Mohammadi','الحي المحمدي','Est',-7.5689,33.5872),
 ('sidi_moumen','Sidi Moumen','سيدي مومن','Est',-7.5251,33.5844),
 ('sbata','Sbata','سباتة','Sud',-7.5833,33.5492)
)
INSERT INTO app_districts(id,name_fr,name_ar,zone,centroid_geom,service_area_geom,area_is_approximate)
SELECT id,name_fr,name_ar,zone,
       ST_SetSRID(ST_MakePoint(lon,lat),4326),
       ST_Multi(ST_Buffer(ST_SetSRID(ST_MakePoint(lon,lat),4326)::geography,1500)::geometry),
       TRUE
FROM districts
ON CONFLICT (id) DO UPDATE SET name_fr=EXCLUDED.name_fr,name_ar=EXCLUDED.name_ar,
  zone=EXCLUDED.zone,centroid_geom=EXCLUDED.centroid_geom,service_area_geom=EXCLUDED.service_area_geom;

-- Non-overlapping approximate service zones from district centroids (Voronoi).
WITH cells AS (
  SELECT (ST_Dump(ST_VoronoiPolygons(
    ST_Collect(centroid_geom),0.0,ST_MakeEnvelope(-7.72,33.51,-7.49,33.64,4326)
  ))).geom AS geom
  FROM app_districts
)
UPDATE app_districts d SET service_area_geom=ST_Multi(c.geom)
FROM cells c WHERE ST_Covers(c.geom,d.centroid_geom);
