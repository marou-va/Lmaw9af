-- =============================================================================
-- LMAW9AF (الموقف) — Script SQL PostgreSQL 15 + Extension Spatiale PostGIS
-- Base de données relationnelle, index spatiaux GIST, règles d'intégrité,
-- triggers de calculs automatiques, données de référence Casablanca et requêtes natives.
-- =============================================================================

-- 1. EXTENSIONS POSTGRESQL & POSTGIS
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "postgis";

-- 2. TYPES ENUMÉRÉS (MACHINE D'ÉTATS & RÔLES)
DO $$ BEGIN
    CREATE TYPE user_role AS ENUM ('CLIENT', 'PROVIDER', 'ADMIN');
EXCEPTION
    WHEN duplicate_object THEN null;
END $$;

DO $$ BEGIN
    CREATE TYPE user_status AS ENUM ('ACTIVE', 'SUSPENDED');
EXCEPTION
    WHEN duplicate_object THEN null;
END $$;

DO $$ BEGIN
    CREATE TYPE verification_status AS ENUM ('PENDING', 'APPROVED', 'REJECTED', 'SUSPENDED');
EXCEPTION
    WHEN duplicate_object THEN null;
END $$;

DO $$ BEGIN
    CREATE TYPE displacement_mode AS ENUM (
        'MODE_A_CLIENT_MOVES',    -- Le client se déplace au point de rencontre
        'MODE_B_PROVIDER_MOVES',  -- Le prestataire se déplace chez le client
        'NO_TRAVEL'               -- Sans déplacement (à distance ou sur place)
    );
EXCEPTION
    WHEN duplicate_object THEN null;
END $$;

DO $$ BEGIN
    CREATE TYPE request_status AS ENUM (
        'DRAFT_SENT',             -- Client formule son besoin
        'DISCUSSION',             -- Échange ouvert
        'QUOTE_OFFERED',          -- Devis émis par le prestataire
        'ACCEPTED',               -- Devis accepté bilatéralement (Adresse révélée)
        'IN_PROGRESS',            -- Prestation démarrée
        'COMPLETED_BY_PROVIDER',  -- Prestataire déclare la fin
        'CLOSED_BY_CLIENT',       -- Client valide l'achèvement
        'CANCELLED',              -- Annulation selon règles
        'DISPUTE'                 -- Litige signalé
    );
EXCEPTION
    WHEN duplicate_object THEN null;
END $$;

DO $$ BEGIN
    CREATE TYPE quote_status AS ENUM ('OFFERED', 'ACCEPTED', 'REJECTED', 'SUPERSEDED');
EXCEPTION
    WHEN duplicate_object THEN null;
END $$;

DO $$ BEGIN
    CREATE TYPE moderation_status AS ENUM ('APPROVED', 'FLAGGED', 'REJECTED');
EXCEPTION
    WHEN duplicate_object THEN null;
END $$;

-- =============================================================================
-- 3. TABLES RELATIONNELLES & CONTRAINTES D'INTÉGRITÉ
-- =============================================================================

-- Table 3.1 : Référentiel des Quartiers de Casablanca (Fallback sans GPS)
CREATE TABLE IF NOT EXISTS casablanca_districts (
    id VARCHAR(50) PRIMARY KEY,
    name_fr VARCHAR(100) NOT NULL,
    name_ar VARCHAR(100) NOT NULL,
    zone VARCHAR(50) NOT NULL, -- 'Centre', 'Est', 'Ouest', 'Sud', 'Périphérie'
    centroid_coords GEOMETRY(Point, 4326) NOT NULL, -- Coordonnées GPS WGS84
    is_active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP
);

-- Table 3.2 : Utilisateurs (Compte Unique - Rôle Strict)
CREATE TABLE IF NOT EXISTS users (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    email VARCHAR(255) UNIQUE NOT NULL,
    phone VARCHAR(30) UNIQUE,
    google_id VARCHAR(255) UNIQUE,
    full_name VARCHAR(150) NOT NULL,
    avatar_url TEXT,
    role user_role NOT NULL,
    status user_status NOT NULL DEFAULT 'ACTIVE',
    preferred_language VARCHAR(5) DEFAULT 'fr' CHECK (preferred_language IN ('fr', 'ar')),
    consent_cndp_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP,
    created_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP
);

-- Table 3.3 : Profils Prestataires / Artisans (Vérification & Coordonnées PostGIS)
CREATE TABLE IF NOT EXISTS provider_profiles (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID UNIQUE NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    public_name VARCHAR(150) NOT NULL,
    bio TEXT,
    casablanca_district_id VARCHAR(50) NOT NULL REFERENCES casablanca_districts(id),
    location_coords GEOMETRY(Point, 4326) NOT NULL, -- Point spatial WGS84
    verification_status verification_status NOT NULL DEFAULT 'PENDING',
    cin_number VARCHAR(30),
    cin_recto_url TEXT, -- Fichier privé chiffré S3
    cin_verso_url TEXT, -- Fichier privé chiffré S3
    verification_notes TEXT,
    verified_at TIMESTAMPTZ,
    verified_by UUID REFERENCES users(id),
    average_rating NUMERIC(3, 2) DEFAULT 0.00 CHECK (average_rating >= 0 AND average_rating <= 5),
    reviews_count INT DEFAULT 0,
    is_available BOOLEAN DEFAULT TRUE,
    indicative_hourly_rate NUMERIC(10, 2) DEFAULT 150.00,
    created_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP
);

-- Table 3.4 : Catégories et Métiers
CREATE TABLE IF NOT EXISTS service_categories (
    id VARCHAR(50) PRIMARY KEY,
    name_fr VARCHAR(100) NOT NULL,
    name_ar VARCHAR(100) NOT NULL,
    description_fr TEXT,
    description_ar TEXT,
    icon_name VARCHAR(50),
    is_active BOOLEAN DEFAULT TRUE,
    display_order INT DEFAULT 0
);

-- Table 3.5 : Métiers Pratiqués par l'Artisan
CREATE TABLE IF NOT EXISTS provider_services (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    provider_id UUID NOT NULL REFERENCES provider_profiles(id) ON DELETE CASCADE,
    category_id VARCHAR(50) NOT NULL REFERENCES service_categories(id) ON DELETE RESTRICT,
    experience_years INT DEFAULT 1 CHECK (experience_years >= 0),
    indicative_price NUMERIC(10, 2),
    price_unit VARCHAR(30) DEFAULT 'MAD/heure',
    UNIQUE(provider_id, category_id)
);

-- Table 3.6 : Portfolio Photo & Vidéo des Chantiers
CREATE TABLE IF NOT EXISTS portfolio_media (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    provider_id UUID NOT NULL REFERENCES provider_profiles(id) ON DELETE CASCADE,
    category_id VARCHAR(50) REFERENCES service_categories(id),
    title VARCHAR(150) NOT NULL,
    description TEXT,
    media_type VARCHAR(10) DEFAULT 'IMAGE' CHECK (media_type IN ('IMAGE', 'VIDEO')),
    storage_url TEXT NOT NULL,
    thumbnail_url TEXT,
    file_size_bytes BIGINT,
    moderation_status moderation_status DEFAULT 'APPROVED',
    created_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP
);

-- Table 3.7 : Demandes de Prestation (Service Requests)
CREATE TABLE IF NOT EXISTS service_requests (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    client_id UUID NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
    provider_id UUID NOT NULL REFERENCES provider_profiles(id) ON DELETE RESTRICT,
    category_id VARCHAR(50) NOT NULL REFERENCES service_categories(id),
    title VARCHAR(200) NOT NULL,
    description TEXT NOT NULL,
    displacement_mode displacement_mode NOT NULL,
    casablanca_district_id VARCHAR(50) NOT NULL REFERENCES casablanca_districts(id),
    exact_address TEXT NOT NULL, -- Masqué par le backend tant que non accepté
    client_coords GEOMETRY(Point, 4326) NOT NULL, -- Position spatiale WGS84
    status request_status NOT NULL DEFAULT 'DRAFT_SENT',
    scheduled_at TIMESTAMPTZ NOT NULL,
    completed_at TIMESTAMPTZ,
    dispute_reason TEXT,
    created_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP
);

-- Table 3.8 : Devis / Propositions Chiffrées (Devis Décomposé Ferme)
CREATE TABLE IF NOT EXISTS quotes (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    request_id UUID NOT NULL REFERENCES service_requests(id) ON DELETE CASCADE,
    version INT NOT NULL DEFAULT 1,
    labor_price NUMERIC(10, 2) NOT NULL CHECK (labor_price >= 0),
    travel_price NUMERIC(10, 2) NOT NULL DEFAULT 0 CHECK (travel_price >= 0),
    material_cost NUMERIC(10, 2) NOT NULL DEFAULT 0 CHECK (material_cost >= 0),
    total_price NUMERIC(10, 2) NOT NULL CHECK (total_price >= 0),
    estimated_duration VARCHAR(50) NOT NULL,
    notes TEXT,
    status quote_status NOT NULL DEFAULT 'OFFERED',
    accepted_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT check_quote_sum CHECK (total_price = (labor_price + travel_price + material_cost)),
    UNIQUE(request_id, version)
);

-- Table 3.9 : Messagerie de la Demande (Discussion en direct & Kafka)
CREATE TABLE IF NOT EXISTS chat_messages (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    request_id UUID NOT NULL REFERENCES service_requests(id) ON DELETE CASCADE,
    sender_id UUID NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
    content TEXT NOT NULL,
    attachment_url TEXT,
    is_read BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP
);

-- Table 3.10 : Avis & Notations (Uniquement après clôture)
CREATE TABLE IF NOT EXISTS reviews (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    request_id UUID UNIQUE NOT NULL REFERENCES service_requests(id) ON DELETE RESTRICT,
    client_id UUID NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
    provider_id UUID NOT NULL REFERENCES provider_profiles(id) ON DELETE RESTRICT,
    rating INT NOT NULL CHECK (rating >= 1 AND rating <= 5),
    comment TEXT,
    moderation_status moderation_status DEFAULT 'APPROVED',
    created_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP
);

-- Table 3.11 : Favoris Clients
CREATE TABLE IF NOT EXISTS client_favorites (
    client_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    provider_id UUID NOT NULL REFERENCES provider_profiles(id) ON DELETE CASCADE,
    created_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY(client_id, provider_id)
);

-- Table 3.12 : Signalements & Litiges
CREATE TABLE IF NOT EXISTS reports_and_disputes (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    request_id UUID REFERENCES service_requests(id) ON DELETE SET NULL,
    reporter_id UUID NOT NULL REFERENCES users(id),
    reported_user_id UUID NOT NULL REFERENCES users(id),
    reason VARCHAR(100) NOT NULL,
    details TEXT NOT NULL,
    status VARCHAR(30) DEFAULT 'OPEN' CHECK (status IN ('OPEN', 'INVESTIGATING', 'RESOLVED', 'DISMISSED')),
    resolution_notes TEXT,
    resolved_by UUID REFERENCES users(id),
    created_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP,
    resolved_at TIMESTAMPTZ
);

-- Table 3.13 : Journal d'Audit Administratif Immuable
CREATE TABLE IF NOT EXISTS admin_audit_logs (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    admin_id UUID NOT NULL REFERENCES users(id),
    action VARCHAR(100) NOT NULL,
    target_type VARCHAR(50) NOT NULL,
    target_id VARCHAR(100) NOT NULL,
    metadata JSONB DEFAULT '{}'::jsonb,
    ip_address VARCHAR(45),
    created_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP
);

-- =============================================================================
-- 4. INDEX SPATIAUX POSTGIS (R-TREE VIA GIST) & INDEX DE RECHERCHE
-- =============================================================================

-- Extension btree_gist pour combiner attributs scalaires et spatiaux si besoin
CREATE EXTENSION IF NOT EXISTS "btree_gist";

-- Index R-Tree (GiST) Spatial & KNN sur les coordonnées WGS84 (SRID 4326)
-- R-Tree est INDISPENSABLE ici : un B-Tree 1D ne peut pas indexer un espace 2D
-- ni exploiter l'opérateur de plus proche voisin KNN (<->).
-- Cet index GiST partiel indexe uniquement les prestataires validés et disponibles.
CREATE INDEX IF NOT EXISTS idx_provider_profiles_knn_gist 
ON provider_profiles USING GIST (location_coords) 
WHERE verification_status = 'APPROVED' AND is_available = TRUE;

-- Index spatial R-Tree (GiST) casté en geography pour le calcul géodésique KNN en mètres
CREATE INDEX IF NOT EXISTS idx_provider_profiles_geog_knn_gist 
ON provider_profiles USING GIST (((location_coords)::geography)) 
WHERE verification_status = 'APPROVED' AND is_available = TRUE;

-- Index spatial GIST sur la position des demandes clients (SRID 4326)
CREATE INDEX IF NOT EXISTS idx_service_requests_coords_gist 
ON service_requests USING GIST (client_coords);

-- Index spatial GIST sur les centroïdes des quartiers de Casablanca (SRID 4326)
CREATE INDEX IF NOT EXISTS idx_casablanca_districts_geom_gist 
ON casablanca_districts USING GIST (centroid_coords);

-- Index B-Tree filtré : Seuls les prestataires validés APPROVED
CREATE INDEX IF NOT EXISTS idx_provider_profiles_approved 
ON provider_profiles (casablanca_district_id, average_rating DESC) 
WHERE verification_status = 'APPROVED' AND is_available = TRUE;

-- Index B-Tree sur les clés étrangères fréquentes
CREATE INDEX IF NOT EXISTS idx_service_requests_client ON service_requests(client_id);
CREATE INDEX IF NOT EXISTS idx_service_requests_provider ON service_requests(provider_id);
CREATE INDEX IF NOT EXISTS idx_service_requests_status ON service_requests(status);
CREATE INDEX IF NOT EXISTS idx_chat_messages_request ON chat_messages(request_id, created_at ASC);
CREATE INDEX IF NOT EXISTS idx_quotes_request ON quotes(request_id, version DESC);
CREATE INDEX IF NOT EXISTS idx_reviews_provider ON reviews(provider_id);

-- =============================================================================
-- 5. TRIGGERS AUTOMATIQUES
-- =============================================================================

-- 5.1 Recalcul automatique de la moyenne des avis après chaque nouvelle note
CREATE OR REPLACE FUNCTION update_provider_rating_stats()
RETURNS TRIGGER AS $$
BEGIN
    UPDATE provider_profiles
    SET 
        average_rating = (
            SELECT COALESCE(ROUND(AVG(rating)::numeric, 2), 0.00)
            FROM reviews
            WHERE provider_id = NEW.provider_id AND moderation_status = 'APPROVED'
        ),
        reviews_count = (
            SELECT COUNT(*)
            FROM reviews
            WHERE provider_id = NEW.provider_id AND moderation_status = 'APPROVED'
        ),
        updated_at = CURRENT_TIMESTAMP
    WHERE id = NEW.provider_id;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trigger_update_rating ON reviews;
CREATE TRIGGER trigger_update_rating
AFTER INSERT OR UPDATE ON reviews
FOR EACH ROW
EXECUTE FUNCTION update_provider_rating_stats();

-- 5.2 Sécurisation de l'intégrité du Devis avant insertion (Labor + Travel + Material = Total)
CREATE OR REPLACE FUNCTION enforce_quote_total()
RETURNS TRIGGER AS $$
BEGIN
    NEW.total_price := NEW.labor_price + NEW.travel_price + NEW.material_cost;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trigger_quote_total ON quotes;
CREATE TRIGGER trigger_quote_total
BEFORE INSERT OR UPDATE ON quotes
FOR EACH ROW
EXECUTE FUNCTION enforce_quote_total();

-- =============================================================================
-- 6. DONNÉES INITIALES (RÉFÉRENTIEL CASABLANCA & MÉTIERS)
-- =============================================================================

-- 6.1 Les 16 Quartiers Clés de Casablanca avec Coordonnées PostGIS (WGS84 EPSG:4326)
INSERT INTO casablanca_districts (id, name_fr, name_ar, zone, centroid_coords) VALUES
('maarif', 'Maârif', 'المعاريف', 'Centre', ST_SetSRID(ST_MakePoint(-7.6366, 33.5821), 4326)),
('bourgogne', 'Bourgogne', 'بوركون', 'Centre', ST_SetSRID(ST_MakePoint(-7.6438, 33.5975), 4326)),
('gauthier', 'Gauthier', 'غوتيه', 'Centre', ST_SetSRID(ST_MakePoint(-7.6252, 33.5905), 4326)),
('anfa', 'Anfa Supérieur', 'أنفا العليا', 'Ouest', ST_SetSRID(ST_MakePoint(-7.6622, 33.5867), 4326)),
('ain_diab', 'Aïn Diab', 'عين الذئاب', 'Ouest', ST_SetSRID(ST_MakePoint(-7.6835, 33.5843), 4326)),
('derb_sultan', 'Derb Sultan', 'درب السلطان', 'Sud', ST_SetSRID(ST_MakePoint(-7.6074, 33.5684), 4326)),
('hay_hassani', 'Hay Hassani', 'الحي الحسني', 'Sud', ST_SetSRID(ST_MakePoint(-7.6744, 33.5583), 4326)),
('oulfa', 'Oulfa', 'الألفة', 'Sud', ST_SetSRID(ST_MakePoint(-7.6833, 33.5458), 4326)),
('sidi_maarouf', 'Sidi Maârouf', 'سيدي معروف', 'Périphérie', ST_SetSRID(ST_MakePoint(-7.6415, 33.5322), 4326)),
('californie', 'Californie', 'كاليفورنيا', 'Sud', ST_SetSRID(ST_MakePoint(-7.6186, 33.5416), 4326)),
('roches_noires', 'Roches Noires', 'الصخور السوداء', 'Est', ST_SetSRID(ST_MakePoint(-7.5912, 33.5997), 4326)),
('belvedere', 'Belvédère', 'بلفيدير', 'Est', ST_SetSRID(ST_MakePoint(-7.5991, 33.5925), 4326)),
('ain_sebaa', 'Aïn Sebaâ', 'عين السبع', 'Est', ST_SetSRID(ST_MakePoint(-7.5348, 33.6062), 4326)),
('hay_mohammadi', 'Hay Mohammadi', 'الحي المحمدي', 'Est', ST_SetSRID(ST_MakePoint(-7.5689, 33.5872), 4326)),
('sidi_moumen', 'Sidi Moumen', 'سيدي مومن', 'Est', ST_SetSRID(ST_MakePoint(-7.5251, 33.5844), 4326)),
('sbata', 'Sbata', 'سباتة', 'Sud', ST_SetSRID(ST_MakePoint(-7.5833, 33.5492), 4326))
ON CONFLICT (id) DO NOTHING;

-- 6.2 Référentiel des Métiers
INSERT INTO service_categories (id, name_fr, name_ar, icon_name, display_order) VALUES
('plumbing', 'Plomberie & Sanitaire', 'السباكة والترصيص الصحي', 'wrench', 1),
('electricity', 'Électricité & Éclairage', 'الكهرباء والإنارة', 'zap', 2),
('cleaning', 'Ménage & Entretien', 'التنظيف والنظافة المنزلية', 'sparkles', 3),
('carpentry', 'Menuiserie & Bois', 'النجارة والخشب', 'hammer', 4),
('painting', 'Peinture & Décoration', 'الصباغة والديكور', 'paint-roller', 5),
('locksmith', 'Serrurerie & Dépannage', 'السوارجية وفتح الأقفال', 'key', 6),
('hvac', 'Climatisation & Chauffage', 'المكيفات والتهوية', 'wind', 7)
ON CONFLICT (id) DO NOTHING;

-- =============================================================================
-- 7. REQUÊTES GÉOGRAPHIQUES POSTGIS NATIVES D'EXEMPLE
-- =============================================================================

/*
-- -----------------------------------------------------------------------------
-- REQUÊTE 1 : KNN (K-Nearest Neighbors) — LES 3 ARTISANS LES PLUS PROCHES (K=3)
-- -----------------------------------------------------------------------------
-- Utilise l'opérateur spatial KNN (<->) supporté UNIQUEMENT par l'index R-Tree (GiST).
-- PostGIS effectue une descente d'arbre Branch-and-Bound et s'arrête exactement
-- dès que les 3 plus proches sont trouvés (Complexité O(log N)), sans balayer la table !
-- SRID utilisé : 4326 (WGS84 GPS mondial), converti en geography pour une distance
-- exacte en mètres/kilomètres sur le sphéroïde terrestre.

SELECT 
    p.id,
    p.public_name,
    p.average_rating,
    p.reviews_count,
    p.indicative_hourly_rate,
    d.name_fr AS district_name,
    -- Distance géodésique réelle calculée par l'opérateur KNN <-> (convertie en km)
    ROUND(((p.location_coords::geography <-> ST_SetSRID(ST_MakePoint(-7.6366, 33.5821), 4326)::geography) / 1000.0)::numeric, 2) AS distance_km,
    -- Floutage des coordonnées pour l'affichage public préalable
    ST_X(ST_SnapToGrid(p.location_coords, 0.005)) AS blurred_lon,
    ST_Y(ST_SnapToGrid(p.location_coords, 0.005)) AS blurred_lat
FROM provider_profiles p
JOIN casablanca_districts d ON d.id = p.casablanca_district_id
JOIN provider_services ps ON ps.provider_id = p.id
WHERE 
    p.verification_status = 'APPROVED'
    AND p.is_available = TRUE
    AND ps.category_id = 'plumbing'
ORDER BY 
    -- Opérateur KNN indexé par R-Tree (GiST)
    p.location_coords::geography <-> ST_SetSRID(ST_MakePoint(-7.6366, 33.5821), 4326)::geography
LIMIT 3; -- K = 3 plus proches voisins

-- -----------------------------------------------------------------------------
-- REQUÊTE 2 : RECHERCHE DANS UN RAYON (ex: 10 KM)
-- -----------------------------------------------------------------------------
SELECT 
    p.id,
    p.public_name,
    ROUND((ST_Distance(
        p.location_coords::geography, 
        ST_SetSRID(ST_MakePoint(-7.6366, 33.5821), 4326)::geography
    ) / 1000.0)::numeric, 1) AS distance_km
FROM provider_profiles p
WHERE 
    p.verification_status = 'APPROVED'
    AND p.is_available = TRUE
    AND ST_DWithin(
        p.location_coords::geography,
        ST_SetSRID(ST_MakePoint(-7.6366, 33.5821), 4326)::geography,
        10000 -- 10 000 mètres (10 km)
    )
ORDER BY distance_km ASC;

-- REQUÊTE 2 : Recherche spatiale dans le viewport de la carte (Bounding Box interactive)
-- Utilise l'opérateur spatial d'intersection && avec l'index spatial GIST
SELECT 
    p.id,
    p.public_name,
    d.name_fr,
    ST_X(p.location_coords) AS longitude,
    ST_Y(p.location_coords) AS latitude
FROM provider_profiles p
JOIN casablanca_districts d ON d.id = p.casablanca_district_id
WHERE 
    p.verification_status = 'APPROVED'
    AND p.location_coords && ST_MakeEnvelope(-7.7000, 33.5200, -7.5000, 33.6200, 4326);

-- REQUÊTE 3 : Recherche Fallback sans GPS par Quartier de Casablanca
SELECT 
    p.id,
    p.public_name,
    p.average_rating,
    p.indicative_hourly_rate
FROM provider_profiles p
WHERE 
    p.verification_status = 'APPROVED'
    AND p.casablanca_district_id = 'bourgogne';
*/

