-- Lmaw9af PostGIS query cookbook (run in pgAdmin Query Tool).
-- Coordinate order is always longitude, latitude. Distances use geography/metres.

-- 1) K nearest approved providers in a category, limited to a service radius.
WITH input AS (
  SELECT -7.6366::float8 AS lon, 33.5821::float8 AS lat,
         'Plomberie'::text AS category_id, 15000::float8 AS radius_m, 5::int AS k
), origin AS (
  SELECT ST_SetSRID(ST_MakePoint(lon,lat),4326)::geography AS geog, * FROM input
)
SELECT p.id,p.public_name,p.average_rating,p.reviews_count,d.name_fr AS district,
       round(ST_Distance(p.location_geom::geography,o.geog)::numeric) AS distance_m
FROM app_providers p
JOIN app_districts d ON d.id=p.district_id
CROSS JOIN origin o
WHERE p.verification_status='APPROVED' AND p.is_available
  AND p.trades @> jsonb_build_array(o.category_id)
  AND ST_DWithin(p.location_geom::geography,o.geog,o.radius_m)
ORDER BY p.location_geom::geography <-> o.geog
LIMIT (SELECT k FROM input);

-- 2) Providers inside an exact radius (the GiST geography index is used).
WITH origin AS (SELECT ST_SetSRID(ST_MakePoint(-7.6366,33.5821),4326)::geography AS g)
SELECT p.id,p.public_name,ST_Distance(p.location_geom::geography,o.g)::integer AS distance_m
FROM app_providers p CROSS JOIN origin o
WHERE p.is_available AND p.verification_status='APPROVED'
  AND ST_DWithin(p.location_geom::geography,o.g,5000)
ORDER BY distance_m;

-- 3) Find the service area containing a point (approximate areas, not official borders).
SELECT id,name_fr,zone
FROM app_districts
WHERE ST_Covers(service_area_geom,ST_SetSRID(ST_MakePoint(-7.6366,33.5821),4326));

-- 4) Requests in the current map viewport (bbox uses lon/lat: minX,minY,maxX,maxY).
SELECT id,title,status,urgency,ST_AsGeoJSON(client_geom)::json AS point_geojson
FROM app_service_requests
WHERE client_geom && ST_MakeEnvelope(-7.70,33.52,-7.50,33.62,4326)
  AND status NOT IN ('CLOSED_BY_CLIENT','CANCELLED');

-- 5) Request density by district for an operational heat map.
SELECT d.id,d.name_fr,count(r.id) AS request_count,
       ST_AsGeoJSON(d.service_area_geom)::json AS area_geojson
FROM app_districts d
LEFT JOIN app_service_requests r ON r.district_id=d.id
  AND r.status NOT IN ('CLOSED_BY_CLIENT','CANCELLED')
GROUP BY d.id,d.name_fr,d.service_area_geom
ORDER BY request_count DESC;

-- 6) Cluster active requests within 1 km. eps is metres because points are geography;
-- transform to a Casablanca metric CRS before DBSCAN.
WITH points AS (
  SELECT id,ST_Transform(client_geom,32629) AS geom
  FROM app_service_requests
  WHERE status IN ('DRAFT_SENT','DISCUSSION','QUOTE_OFFERED','ACCEPTED','IN_PROGRESS')
), clustered AS (
  SELECT id,geom,ST_ClusterDBSCAN(geom,eps:=1000,minpoints:=3) OVER () AS cluster_id FROM points
)
SELECT cluster_id,count(*) AS requests,
       ST_Transform(ST_ConvexHull(ST_Collect(geom)),4326) AS cluster_geom
FROM clustered WHERE cluster_id IS NOT NULL
GROUP BY cluster_id ORDER BY requests DESC;

-- 7) K nearest requests for a provider (e.g. dispatch board).
WITH point AS (
  SELECT ST_SetSRID(ST_MakePoint(-7.6074,33.5684),4326)::geography AS g
)
SELECT r.id,r.title,r.status,r.urgency,
       round(ST_Distance(r.client_geom::geography,p.g)::numeric) AS distance_m
FROM app_service_requests r CROSS JOIN point p
WHERE r.status IN ('DRAFT_SENT','DISCUSSION','QUOTE_OFFERED')
ORDER BY r.client_geom::geography <-> p.g
LIMIT 10;

-- 8) Provider/request distance for the trip estimate (straight-line geodesic).
SELECT r.id,round((ST_Distance(r.client_geom::geography,p.location_geom::geography)/1000)::numeric,2) AS crow_distance_km
FROM app_service_requests r JOIN app_providers p ON p.id=r.provider_id
WHERE r.id='req_replace_with_request_id';

-- 9) Provider coverage hull and square kilometres in metric CRS EPSG:32629.
SELECT p.id,p.public_name,
       ST_Area(ST_Transform(ST_ConvexHull(ST_Collect(r.client_geom)),32629))/1000000 AS coverage_km2,
       ST_Transform(ST_ConvexHull(ST_Collect(r.client_geom)),4326) AS coverage_geom
FROM app_providers p JOIN app_service_requests r ON r.provider_id=p.id
WHERE r.status='CLOSED_BY_CLIENT'
GROUP BY p.id,p.public_name;

-- 10) Inspect whether a spatial index can serve the nearby-provider query.
EXPLAIN (ANALYZE,BUFFERS)
SELECT id FROM app_providers
WHERE is_available AND verification_status='APPROVED'
ORDER BY location_geom::geography <-> ST_SetSRID(ST_MakePoint(-7.6366,33.5821),4326)::geography
LIMIT 5;

-- 11) Stored artisan GPS trail for a request, measured in Casablanca's metric CRS.
SELECT request_id,provider_id,count(*) AS recorded_points,
       min(captured_at) AS started_at,max(captured_at) AS last_point_at,
       round(ST_Length(
         ST_Transform(ST_MakeLine(location_geom ORDER BY captured_at),32629)
       )::numeric) AS recorded_distance_m,
       ST_AsGeoJSON(ST_MakeLine(location_geom ORDER BY captured_at))::json AS route_geojson
FROM app_provider_location_events
WHERE request_id='req_replace_with_request_id'
  AND event_type IN ('provider_location_started','provider_location_update')
GROUP BY request_id,provider_id;

-- 12) Last active GPS point per provider for a request. A stop event hides it from the live map.
WITH latest AS (
  SELECT DISTINCT ON (provider_id)
         provider_id,event_type,location_geom,district_id,captured_at,received_at
  FROM app_provider_location_events
  WHERE request_id='req_replace_with_request_id'
  ORDER BY provider_id,received_at DESC,event_id DESC
)
SELECT l.provider_id,p.public_name,d.name_fr AS detected_district,
       ST_Y(l.location_geom) AS latitude,ST_X(l.location_geom) AS longitude,
       l.captured_at,l.received_at
FROM latest l
JOIN app_providers p ON p.id=l.provider_id
LEFT JOIN app_districts d ON d.id=l.district_id
WHERE l.event_type <> 'provider_location_stopped';
