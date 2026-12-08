import bcrypt from 'bcrypt';
import { Pool } from 'pg';
import { GeoService } from './geo.service';
import { 
  User, 
  ProviderProfile, 
  ServiceRequest, 
  Quote, 
  ChatMessage, 
  Review, 
  AdminAuditLog,
  ServiceCategory
} from '../types';

export class DatabaseService {
  private static instance: DatabaseService;

  private users: Map<string, User> = new Map();
  private providers: Map<string, ProviderProfile> = new Map();
  private requests: Map<string, ServiceRequest> = new Map();
  private quotes: Map<string, Quote> = new Map();
  private messages: Map<string, ChatMessage> = new Map();
  private reviews: Map<string, Review> = new Map();
  private auditLogs: AdminAuditLog[] = [];
  private categories: ServiceCategory[] = [];
  private providerLocations = new Map<string, {
    latitude: number;
    longitude: number;
    capturedAt: string;
  }>();
  private pool?: Pool;
  private persistTimer?: NodeJS.Timeout;
  private persistQueue: Promise<void> = Promise.resolve();

  private constructor() {
    this.seedCategories();
    this.seedCasablancaData();
  }

  public static getInstance(): DatabaseService {
    if (!DatabaseService.instance) {
      DatabaseService.instance = new DatabaseService();
    }
    return DatabaseService.instance;
  }

  isPostgresEnabled(): boolean { return Boolean(this.pool); }

  /** Connects to PostgreSQL when DATABASE_URL is configured and restores all business records. */
  async initialize(): Promise<void> {
    const connectionString = process.env.DATABASE_URL;
    if (!connectionString) {
      console.warn('DATABASE_URL absent : stockage mémoire actif (non persistant).');
      return;
    }
    this.pool = new Pool({ connectionString, max: 10, connectionTimeoutMillis: 5000 });
    let connected = false;
    for (let attempt = 1; attempt <= 30; attempt++) {
      try { await this.pool.query('SELECT 1'); connected = true; break; }
      catch (error) {
        if (attempt === 30) throw error;
        await new Promise(resolve => setTimeout(resolve, 1000));
      }
    }
    if (!connected) throw new Error('PostgreSQL connection could not be established.');
    await this.ensureProviderLocationSchema();
    const counts = await this.pool.query<{ users_count: string; request_count: string }>(
      'SELECT (SELECT count(*) FROM app_users) AS users_count, (SELECT count(*) FROM app_service_requests) AS request_count',
    );
    const persistedCount = Number(counts.rows[0]?.users_count || 0) + Number(counts.rows[0]?.request_count || 0);
    if (persistedCount > 0) {
      await this.restoreRelationalState();
      console.log('PostGIS connecté : données relationnelles restaurées.');
    } else {
      // One-time compatibility import from the previous JSONB snapshot table.
      const legacyExists = await this.pool.query("SELECT to_regclass('public.app_entities') AS table_name");
      const legacy = legacyExists.rows[0].table_name
        ? await this.pool.query<{ entity_type: string; entity_id: string; payload: any }>('SELECT entity_type,entity_id,payload FROM app_entities')
        : { rows: [] as Array<{ entity_type: string; entity_id: string; payload: any }> };
      for (const row of legacy.rows) this.restoreEntity(row.entity_type, row.entity_id, row.payload);
      if (legacy.rows.length) this.reconcileLegacyReviews();
      await this.persistNow();
      console.log(legacy.rows.length
        ? `PostGIS connecté : ${legacy.rows.length} enregistrements migrés vers les tables métier.`
        : 'PostGIS connecté : données de démonstration initialisées dans les tables métier.');
    }
  }

  private async ensureProviderLocationSchema(): Promise<void> {
    if (!this.pool) return;
    await this.pool.query(`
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
      CREATE INDEX IF NOT EXISTS app_provider_locations_geom_gix
        ON app_provider_location_events USING GIST(location_geom);
      CREATE INDEX IF NOT EXISTS app_provider_locations_request_provider_time_idx
        ON app_provider_location_events(request_id,provider_id,received_at DESC);
      CREATE INDEX IF NOT EXISTS app_provider_locations_provider_time_idx
        ON app_provider_location_events(provider_id,received_at DESC);
    `);
  }

  async close(): Promise<void> {
    if (this.persistTimer) {
      clearTimeout(this.persistTimer);
      this.persistTimer = undefined;
      this.persistQueue = this.persistQueue.then(() => this.persistNow());
    }
    await this.persistQueue;
    await this.pool?.end();
  }

  private restoreEntity(type: string, id: string, payload: any): void {
    if (type === 'users') this.users.set(id, payload);
    else if (type === 'providers') this.providers.set(id, payload);
    else if (type === 'requests') this.requests.set(id, payload);
    else if (type === 'quotes') this.quotes.set(id, payload);
    else if (type === 'messages') this.messages.set(id, payload);
    else if (type === 'reviews') this.reviews.set(id, payload);
    else if (type === 'auditLogs') this.auditLogs.push(payload);
  }

  private reconcileLegacyReviews(): void {
    for (const review of this.reviews.values()) {
      if (this.requests.has(review.requestId)) continue;
      const matchingClosedRequest = Array.from(this.requests.values())
        .filter(request => request.clientId === review.clientId && request.providerId === review.providerId && request.status === 'CLOSED_BY_CLIENT')
        .sort((a,b) => (b.closedAt || b.updatedAt).localeCompare(a.closedAt || a.updatedAt))[0];
      if (matchingClosedRequest) review.requestId = matchingClosedRequest.id;
      else this.reviews.delete(review.id);
    }
  }

  private async restoreRelationalState(): Promise<void> {
    if (!this.pool) return;
    this.users.clear(); this.providers.clear(); this.requests.clear(); this.quotes.clear();
    this.messages.clear(); this.reviews.clear(); this.auditLogs = [];
    const tables = [
      ['users', 'app_users'], ['providers', 'app_providers'],
      ['requests', 'app_service_requests'], ['quotes', 'app_quotes'],
      ['messages', 'app_messages'], ['reviews', 'app_reviews'], ['auditLogs', 'app_audit_logs'],
    ] as const;
    for (const [type, table] of tables) {
      const { rows } = await this.pool.query<{ id: string; record_json: any }>(`SELECT id,record_json FROM ${table}`);
      for (const row of rows) this.restoreEntity(type, row.id, row.record_json);
    }
  }

  private schedulePersist(): void {
    if (!this.pool) return;
    if (this.persistTimer) clearTimeout(this.persistTimer);
    this.persistTimer = setTimeout(() => {
      this.persistQueue = this.persistQueue.then(() => this.persistNow()).catch((error) => {
        console.error('PostgreSQL save failed:', error);
      });
    }, 100);
  }

  private async persistNow(): Promise<void> {
    if (!this.pool) return;
    const client = await this.pool.connect();
    try {
      await client.query('BEGIN');
      for (const category of this.categories) {
        await client.query(
          `INSERT INTO app_categories(id,name_fr,name_ar,predefined_needs) VALUES($1,$2,$3,$4::jsonb)
           ON CONFLICT(id) DO UPDATE SET name_fr=EXCLUDED.name_fr,name_ar=EXCLUDED.name_ar,predefined_needs=EXCLUDED.predefined_needs`,
          [category.id, category.nameFr, category.nameAr, JSON.stringify(category.predefinedNeeds)],
        );
      }
      for (const user of this.users.values()) {
        await client.query(
          `INSERT INTO app_users(id,email,password_hash,google_id,full_name,phone,avatar_url,role,status,preferred_language,created_at,updated_at,record_json)
           VALUES($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13::jsonb)
           ON CONFLICT(id) DO UPDATE SET email=EXCLUDED.email,password_hash=EXCLUDED.password_hash,google_id=EXCLUDED.google_id,
             full_name=EXCLUDED.full_name,phone=EXCLUDED.phone,avatar_url=EXCLUDED.avatar_url,role=EXCLUDED.role,status=EXCLUDED.status,
             preferred_language=EXCLUDED.preferred_language,updated_at=EXCLUDED.updated_at,record_json=EXCLUDED.record_json`,
          [user.id,user.email,user.passwordHash || null,user.googleId || null,user.fullName,user.phone || null,user.avatarUrl || null,user.role,user.status,user.preferredLanguage,user.createdAt,user.updatedAt,JSON.stringify(user)],
        );
      }
      for (const provider of this.providers.values()) {
        const districtId = GeoService.getDistrictById(provider.casablancaDistrict)?.id || provider.casablancaDistrict;
        await client.query(
          `INSERT INTO app_providers(id,user_id,public_name,bio,district_id,location_geom,verification_status,is_available,average_rating,reviews_count,indicative_hourly_rate,experience_years,trades,languages,portfolio,record_json)
           VALUES($1,$2,$3,$4,$5,ST_SetSRID(ST_MakePoint($6,$7),4326),$8,$9,$10,$11,$12,$13,$14::jsonb,$15::jsonb,$16::jsonb,$17::jsonb)
           ON CONFLICT(id) DO UPDATE SET public_name=EXCLUDED.public_name,bio=EXCLUDED.bio,district_id=EXCLUDED.district_id,
             location_geom=EXCLUDED.location_geom,verification_status=EXCLUDED.verification_status,is_available=EXCLUDED.is_available,
             average_rating=EXCLUDED.average_rating,reviews_count=EXCLUDED.reviews_count,indicative_hourly_rate=EXCLUDED.indicative_hourly_rate,
             experience_years=EXCLUDED.experience_years,trades=EXCLUDED.trades,languages=EXCLUDED.languages,portfolio=EXCLUDED.portfolio,record_json=EXCLUDED.record_json`,
          [provider.id,provider.userId,provider.publicName,provider.bio || '',districtId,provider.longitude,provider.latitude,provider.verificationStatus,provider.isAvailable,provider.averageRating,provider.reviewsCount,provider.indicativeHourlyRate ?? null,provider.experienceYears ?? null,JSON.stringify(provider.trades || []),JSON.stringify(provider.languages || []),JSON.stringify(provider.portfolio || []),JSON.stringify(provider)],
        );
      }
      for (const request of this.requests.values()) {
        const districtId = GeoService.getDistrictById(request.casablancaDistrict)?.id || request.casablancaDistrict;
        const categoryId = request.serviceCategory || this.categories[0]?.id;
        if (!this.categories.some(c => c.id === categoryId)) {
          await client.query('INSERT INTO app_categories(id,name_fr,name_ar) VALUES($1,$1,$1) ON CONFLICT(id) DO NOTHING', [request.serviceCategory]);
        }
        await client.query(
          `INSERT INTO app_service_requests(id,client_id,provider_id,category_id,title,description,photos,urgency,displacement_mode,district_id,exact_address,client_geom,status,scheduled_at,created_at,updated_at,completed_at,closed_at,dispute_reason,delay_info,travel_outcome,record_json)
           VALUES($1,$2,$3,$4,$5,$6,$7::jsonb,$8,$9,$10,$11,ST_SetSRID(ST_MakePoint($12,$13),4326),$14,$15,$16,$17,$18,$19,$20,$21::jsonb,$22::jsonb,$23::jsonb)
           ON CONFLICT(id) DO UPDATE SET provider_id=EXCLUDED.provider_id,category_id=EXCLUDED.category_id,title=EXCLUDED.title,description=EXCLUDED.description,
             photos=EXCLUDED.photos,urgency=EXCLUDED.urgency,displacement_mode=EXCLUDED.displacement_mode,district_id=EXCLUDED.district_id,
             exact_address=EXCLUDED.exact_address,client_geom=EXCLUDED.client_geom,status=EXCLUDED.status,scheduled_at=EXCLUDED.scheduled_at,
             updated_at=EXCLUDED.updated_at,completed_at=EXCLUDED.completed_at,closed_at=EXCLUDED.closed_at,dispute_reason=EXCLUDED.dispute_reason,
             delay_info=EXCLUDED.delay_info,travel_outcome=EXCLUDED.travel_outcome,record_json=EXCLUDED.record_json`,
          [request.id,request.clientId,request.providerId,categoryId,request.title,request.description,JSON.stringify(request.photos || []),request.urgency || 'THIS_WEEK',request.displacementMode,districtId,request.exactAddress || `Quartier ${districtId}`,request.longitude,request.latitude,request.status,request.scheduledAt,request.createdAt,request.updatedAt,request.completedAt || null,request.closedAt || null,request.disputeReason || null,JSON.stringify(request.delayInfo || null),JSON.stringify(request.travelOutcome || null),JSON.stringify(request)],
        );
        await client.query('DELETE FROM app_request_photos WHERE request_id=$1',[request.id]);
        for (const [position,url] of (request.photos || []).slice(0,5).entries()) {
          await client.query('INSERT INTO app_request_photos(request_id,position,storage_url) VALUES($1,$2,$3)',[request.id,position,url]);
        }
      }
      for (const quote of this.quotes.values()) {
        await client.query(
          `INSERT INTO app_quotes(id,request_id,version,labor_price,travel_price,material_cost,material_items,material_justification,estimated_duration,estimated_travel_minutes,travel_price_recommended,estimated_travel_minutes_recommended,estimated_duration_recommended,notes,status,created_at,accepted_at,record_json)
           VALUES($1,$2,$3,$4,$5,$6,$7::jsonb,$8,$9,$10,$11,$12,$13,$14,$15,$16,$17,$18::jsonb)
           ON CONFLICT(id) DO UPDATE SET labor_price=EXCLUDED.labor_price,travel_price=EXCLUDED.travel_price,material_cost=EXCLUDED.material_cost,
             material_items=EXCLUDED.material_items,material_justification=EXCLUDED.material_justification,estimated_duration=EXCLUDED.estimated_duration,
             estimated_travel_minutes=EXCLUDED.estimated_travel_minutes,status=EXCLUDED.status,accepted_at=EXCLUDED.accepted_at,record_json=EXCLUDED.record_json`,
          [quote.id,quote.requestId,quote.version,quote.laborPrice,quote.travelPrice,quote.materialCost,JSON.stringify(quote.materialItems || []),quote.materialJustification || '',quote.estimatedDuration,quote.estimatedTravelMinutes ?? null,quote.travelPriceRecommended || false,quote.estimatedTravelMinutesRecommended || false,quote.estimatedDurationRecommended || false,quote.notes || '',quote.status,quote.createdAt,quote.acceptedAt || null,JSON.stringify(quote)],
        );
      }
      for (const message of this.messages.values()) {
        await client.query(
          `INSERT INTO app_messages(id,request_id,sender_id,sender_name,sender_role,content,attachment_url,is_read,created_at,record_json)
           VALUES($1,$2,$3,$4,$5,$6,$7,$8,$9,$10::jsonb) ON CONFLICT(id) DO UPDATE SET content=EXCLUDED.content,is_read=EXCLUDED.is_read,record_json=EXCLUDED.record_json`,
          [message.id,message.requestId,message.senderId,message.senderName,message.senderRole,message.content,message.attachmentUrl || null,message.isRead,message.createdAt,JSON.stringify(message)],
        );
      }
      for (const review of this.reviews.values()) {
        await client.query(
          `INSERT INTO app_reviews(id,request_id,client_id,provider_id,rating,comment,moderation_status,created_at,record_json)
           VALUES($1,$2,$3,$4,$5,$6,$7,$8,$9::jsonb) ON CONFLICT(id) DO UPDATE SET rating=EXCLUDED.rating,comment=EXCLUDED.comment,moderation_status=EXCLUDED.moderation_status,record_json=EXCLUDED.record_json`,
          [review.id,review.requestId,review.clientId,review.providerId,review.rating,review.comment,review.moderationStatus,review.createdAt,JSON.stringify(review)],
        );
      }
      for (const log of this.auditLogs) {
        await client.query(
          `INSERT INTO app_audit_logs(id,admin_id,action,target_id,target_type,metadata,created_at,record_json)
           VALUES($1,$2,$3,$4,$5,$6::jsonb,$7,$8::jsonb) ON CONFLICT(id) DO UPDATE SET metadata=EXCLUDED.metadata,record_json=EXCLUDED.record_json`,
          [log.id,log.adminId,log.action,log.targetId,log.targetType,JSON.stringify(log.metadata || {}),log.createdAt,JSON.stringify(log)],
        );
      }
      await client.query('COMMIT');
    } catch (error) {
      await client.query('ROLLBACK');
      throw error;
    } finally {
      client.release();
    }
  }

  // CATEGORIES & PREDEFINED NEEDS
  getAllCategories(): ServiceCategory[] {
    return this.categories;
  }

  // USERS
  findUserById(id: string): User | undefined {
    return this.users.get(id);
  }

  findUserByEmail(email: string): User | undefined {
    return Array.from(this.users.values()).find(u => u.email.toLowerCase() === email.toLowerCase());
  }

  saveUser(user: User): User {
    this.users.set(user.id, user);
    this.schedulePersist();
    return user;
  }

  // PROVIDERS
  findProviderById(id: string): ProviderProfile | undefined {
    return this.providers.get(id);
  }

  findProviderByUserId(userId: string): ProviderProfile | undefined {
    return Array.from(this.providers.values()).find(p => p.userId === userId);
  }

  createProviderProfile(profile: ProviderProfile): ProviderProfile {
    this.providers.set(profile.id, profile);
    this.schedulePersist();
    return profile;
  }

  updateProviderProfile(id: string, updates: Partial<ProviderProfile>): ProviderProfile | undefined {
    const existing = this.providers.get(id);
    if (!existing) return undefined;
    const updated = { ...existing, ...updates };
    this.providers.set(id, updated);
    this.schedulePersist();
    return updated;
  }

  getAllApprovedProviders(): ProviderProfile[] {
    return Array.from(this.providers.values()).filter(p => p.verificationStatus === 'APPROVED');
  }

  updateProviderLocation(
    providerId: string,
    location: { latitude: number; longitude: number; capturedAt: string },
  ): void {
    this.providerLocations.set(providerId, location);
  }

  findProviderLocation(providerId: string) {
    return this.providerLocations.get(providerId);
  }

  async getLatestRequestLocations(requestId: string): Promise<Array<{
    userId: string;
    role: string;
    latitude: number;
    longitude: number;
    updatedAt: string;
    eventType: string;
  }>> {
    if (!this.pool) return [];
    const { rows } = await this.pool.query<{
      userId: string;
      role: string;
      latitude: number;
      longitude: number;
      updatedAt: Date;
      eventType: string;
    }>(
      `WITH latest AS (
         SELECT DISTINCT ON (provider_id)
                provider_id,event_type,location_geom,captured_at,received_at
         FROM app_provider_location_events
         WHERE request_id=$1
         ORDER BY provider_id,received_at DESC,event_id DESC
       )
       SELECT p.user_id AS "userId",'PROVIDER' AS role,
              ST_Y(l.location_geom) AS latitude,ST_X(l.location_geom) AS longitude,
              l.captured_at AS "updatedAt",l.event_type AS "eventType"
       FROM latest l
       JOIN app_providers p ON p.id=l.provider_id
       WHERE l.event_type <> 'provider_location_stopped'
       ORDER BY l.received_at DESC`,
      [requestId],
    );
    return rows.map((row) => ({
      ...row,
      latitude: Number(row.latitude),
      longitude: Number(row.longitude),
      updatedAt: row.updatedAt.toISOString(),
    }));
  }

  async searchProvidersSpatial(options: {
    longitude?: number;
    latitude?: number;
    trade?: string;
    districtId?: string;
    maxDistanceMeters?: number;
    limit?: number;
  }): Promise<Array<{ provider: ProviderProfile; distanceKm: number | null }>> {
    if (!this.pool) return [];
    const lon = options.longitude ?? null;
    const lat = options.latitude ?? null;
    const radius = options.maxDistanceMeters ?? null;
    const districtId = options.districtId || null;
    const trade = options.trade?.trim() || null;
    const limit = Math.max(1, Math.min(100, options.limit || 20));
    const distanceOrder = lon === null || lat === null
      ? 'p.average_rating DESC, p.reviews_count DESC'
      : 'p.location_geom::geography <-> o.geog';
    const { rows } = await this.pool.query<{ provider: ProviderProfile; distance_km: number | null }>(
      `WITH origin AS (
         SELECT CASE WHEN $1::float8 IS NULL OR $2::float8 IS NULL THEN NULL::geography
                     ELSE ST_SetSRID(ST_MakePoint($1,$2),4326)::geography END AS geog
       )
       SELECT p.record_json AS provider,
              CASE WHEN o.geog IS NULL THEN NULL ELSE ST_Distance(p.location_geom::geography,o.geog)/1000.0 END AS distance_km
       FROM app_providers p CROSS JOIN origin o
       WHERE p.verification_status='APPROVED' AND p.is_available
         AND ($3::text IS NULL OR EXISTS (
           SELECT 1 FROM jsonb_array_elements_text(p.trades) trade
           WHERE trade ILIKE '%' || $3 || '%'
         ) OR p.bio ILIKE '%' || $3 || '%' OR p.public_name ILIKE '%' || $3 || '%')
         AND ($4::text IS NULL OR p.district_id=$4)
         AND (o.geog IS NULL OR $5::float8 IS NULL OR ST_DWithin(p.location_geom::geography,o.geog,$5))
       ORDER BY ${distanceOrder}
       LIMIT $6`,
      [lon, lat, trade, districtId, radius, limit],
    );
    return rows.map(row => ({ provider: row.provider, distanceKm: row.distance_km === null ? null : Number(row.distance_km) }));
  }

  async saveSpatialAnalysis(payload: Record<string, any>): Promise<void> {
    if (!this.pool || typeof payload.request_id !== 'string') return;
    const analyzedAt = payload.analyzed_at && Number.isFinite(Date.parse(payload.analyzed_at))
      ? new Date(payload.analyzed_at)
      : new Date();
    const districtId = typeof payload.matched_district_id === 'string'
      ? GeoService.getDistrictById(payload.matched_district_id)?.id || null
      : null;
    await this.pool.query(
      `INSERT INTO sedona_spatial_results(request_id,matched_district_id,nearest_providers,analyzed_at)
       VALUES($1,$2,$3::jsonb,$4)
       ON CONFLICT(request_id) DO UPDATE SET matched_district_id=EXCLUDED.matched_district_id,
         nearest_providers=EXCLUDED.nearest_providers,analyzed_at=EXCLUDED.analyzed_at`,
      [payload.request_id,districtId,JSON.stringify(payload.nearest_providers || []),analyzedAt],
    );
  }

  async spatialDistanceKm(lonA: number, latA: number, lonB: number, latB: number): Promise<number | null> {
    if (!this.pool) return null;
    const { rows } = await this.pool.query<{ distance_km: string }>(
      `SELECT ST_Distance(ST_SetSRID(ST_MakePoint($1,$2),4326)::geography,
                          ST_SetSRID(ST_MakePoint($3,$4),4326)::geography)/1000.0 AS distance_km`,
      [lonA,latA,lonB,latB],
    );
    return Number(rows[0]?.distance_km ?? 0);
  }

  getAllPendingProviders(): ProviderProfile[] {
    return Array.from(this.providers.values()).filter(p => p.verificationStatus === 'PENDING');
  }

  getAllProviders(): ProviderProfile[] {
    return Array.from(this.providers.values());
  }

  getAllRequests(): ServiceRequest[] {
    return Array.from(this.requests.values());
  }

  getAllQuotes(): Quote[] {
    return Array.from(this.quotes.values());
  }

  getAllReviews(): Review[] {
    return Array.from(this.reviews.values());
  }

  updateReview(id: string, updates: Partial<Review>): Review | undefined {
    const existing = this.reviews.get(id);
    if (!existing) return undefined;
    const updated = { ...existing, ...updates };
    this.reviews.set(id, updated);
    this.schedulePersist();
    return updated;
  }

  // REQUESTS
  saveRequest(req: ServiceRequest): ServiceRequest {
    this.requests.set(req.id, req);
    this.schedulePersist();
    return req;
  }

  findRequestById(id: string): ServiceRequest | undefined {
    return this.requests.get(id);
  }

  findRequestsByClientId(clientId: string): ServiceRequest[] {
    return Array.from(this.requests.values())
      .filter(r => r.clientId === clientId)
      .sort((a, b) => new Date(b.updatedAt).getTime() - new Date(a.updatedAt).getTime());
  }

  findRequestsByProviderId(providerId: string): ServiceRequest[] {
    return Array.from(this.requests.values())
      .filter(r => r.providerId === providerId)
      .sort((a, b) => new Date(b.updatedAt).getTime() - new Date(a.updatedAt).getTime());
  }

  updateRequest(id: string, updates: Partial<ServiceRequest>): ServiceRequest | undefined {
    const existing = this.requests.get(id);
    if (!existing) return undefined;
    const updated = { ...existing, ...updates, updatedAt: new Date().toISOString() };
    this.requests.set(id, updated);
    this.schedulePersist();
    return updated;
  }

  // QUOTES
  saveQuote(quote: Quote): Quote {
    this.quotes.set(quote.id, quote);
    this.schedulePersist();
    return quote;
  }

  findQuotesByRequestId(requestId: string): Quote[] {
    return Array.from(this.quotes.values())
      .filter(q => q.requestId === requestId)
      .sort((a, b) => b.version - a.version);
  }

  findLatestQuote(requestId: string): Quote | undefined {
    const quotes = this.findQuotesByRequestId(requestId);
    return quotes[0];
  }

  updateQuote(id: string, updates: Partial<Quote>): Quote | undefined {
    const existing = this.quotes.get(id);
    if (!existing) return undefined;
    const updated = { ...existing, ...updates };
    this.quotes.set(id, updated);
    this.schedulePersist();
    return updated;
  }

  // MESSAGES
  saveMessage(msg: ChatMessage): ChatMessage {
    this.messages.set(msg.id, msg);
    this.schedulePersist();
    return msg;
  }

  findMessagesByRequestId(requestId: string): ChatMessage[] {
    return Array.from(this.messages.values())
      .filter(m => m.requestId === requestId)
      .sort((a, b) => new Date(a.createdAt).getTime() - new Date(b.createdAt).getTime());
  }

  // REVIEWS
  saveReview(review: Review): Review {
    this.reviews.set(review.id, review);
    const provReviews = Array.from(this.reviews.values()).filter(
      r => r.providerId === review.providerId && r.moderationStatus === 'APPROVED'
    );
    const avg = provReviews.length > 0
      ? provReviews.reduce((sum, r) => sum + r.rating, 0) / provReviews.length
      : 0;
    const provider = this.providers.get(review.providerId);
    if (provider) {
      provider.averageRating = Math.round(avg * 10) / 10;
      provider.reviewsCount = provReviews.length;
    }
    this.schedulePersist();
    return review;
  }

  findReviewsByProviderId(providerId: string): Review[] {
    return Array.from(this.reviews.values()).filter(
      r => r.providerId === providerId && r.moderationStatus === 'APPROVED'
    );
  }

  // AUDIT LOGS
  saveAuditLog(log: AdminAuditLog): void {
    this.auditLogs.unshift(log);
    this.schedulePersist();
  }

  getAllAuditLogs(): AdminAuditLog[] {
    return this.auditLogs;
  }

  private seedCategories() {
    this.categories = [
      {
        id: 'Plomberie',
        nameFr: 'Plomberie & Sanitaire',
        nameAr: 'الترصيص الصحي (البلومبي)',
        predefinedNeeds: [
          { id: 'plumb_leak', titleFr: 'Réparation fuite robinet / évier', titleAr: 'إصلاح تسرب الماء فالروبيني أو لافابو' },
          { id: 'plumb_unclog', titleFr: 'Débouchage canalisation / WC', titleAr: 'تسريح القادوس أو المرحاض' },
          { id: 'plumb_heater', titleFr: 'Installation / réparation chauffe-eau', titleAr: 'تركيب أو إصلاح الشوفو (سخان الماء)' },
          { id: 'plumb_wc', titleFr: 'Remplacement chasse d\'eau / lavabo', titleAr: 'تبديل شاص دو أو لافابو جديد' },
          { id: 'plumb_pipe', titleFr: 'Détection et réparation fuite encastrée', titleAr: 'البحث عن تسرب الماء فالحيط وإصلاحه' }
        ]
      },
      {
        id: 'Électricité',
        nameFr: 'Électricité & Domotique',
        nameAr: 'الكهرباء المنزلية (التريسيان)',
        predefinedNeeds: [
          { id: 'elec_breaker', titleFr: 'Panne électrique / Disjoncteur qui saute', titleAr: 'مشكل انقطاع الضوء أو الديجونكتور كيطيح' },
          { id: 'elec_lights', titleFr: 'Installation lustres, spots LED et prises', titleAr: 'تركيب التريات، الليد والبريزات' },
          { id: 'elec_panel', titleFr: 'Mise aux normes tableau électrique', titleAr: 'إصلاح وتجديد الطابلو ديال الضوء' },
          { id: 'elec_intercom', titleFr: 'Installation interphone / caméra', titleAr: 'تركيب الأنترفون أو كاميرا المراقبة' }
        ]
      },
      {
        id: 'Ménage',
        nameFr: 'Ménage & Grand Nettoyage',
        nameAr: 'التنظيف والنظافة المنزلية',
        predefinedNeeds: [
          { id: 'clean_regular', titleFr: 'Ménage complet appartement / maison', titleAr: 'تنظيف شامل للدار أو الشقة' },
          { id: 'clean_postwork', titleFr: 'Grand nettoyage après travaux / déménagement', titleAr: 'تنظيف عميق من بعد الإصلاحات أو الرحيل' },
          { id: 'clean_kitchen', titleFr: 'Nettoyage cuisine, vitres et tapis', titleAr: 'تنظيف الكوزينة، الزاج والزرابي' },
          { id: 'clean_ironing', titleFr: 'Ménage + repassage linge', titleAr: 'التنظيف مع الحديد ديال الحوايج' }
        ]
      },
      {
        id: 'Menuiserie',
        nameFr: 'Menuiserie & Bois',
        nameAr: 'النجارة والخشب',
        predefinedNeeds: [
          { id: 'carp_door', titleFr: 'Réparation / ajustement porte en bois', titleAr: 'إصلاح أو تعديل باب ديال الخشب' },
          { id: 'carp_closet', titleFr: 'Fabrication / réparation placard & dressing', titleAr: 'تصنيع أو إصلاح البلاكار والدريسينغ' },
          { id: 'carp_kitchen', titleFr: 'Réparation charnières / tiroirs cuisine', titleAr: 'إصلاح المجورة والبيبان ديال الكوزينة' },
          { id: 'carp_custom', titleFr: 'Meuble sur mesure (salon / chambre)', titleAr: 'تصنيع أثاث على القياس' }
        ]
      },
      {
        id: 'Peinture',
        nameFr: 'Peinture & Décoration',
        nameAr: 'الصباغة والديكور',
        predefinedNeeds: [
          { id: 'paint_room', titleFr: 'Peinture complète chambre / salon', titleAr: 'صباغة كاملة لبيت أو الصالون' },
          { id: 'paint_humidity', titleFr: 'Traitement humidité et fissure mur', titleAr: 'معالجة البرودة (الرطوبة) والشقوق فالحيط' },
          { id: 'paint_facade', titleFr: 'Peinture décorative (Stucco / Khayal)', titleAr: 'صباغة الديكور (خيال / ستيكو / عنبرة)' }
        ]
      },
      {
        id: 'Serrurerie',
        nameFr: 'Serrurerie & Dépannage',
        nameAr: 'السوارجية وفتح الأقفال',
        predefinedNeeds: [
          { id: 'lock_open', titleFr: 'Ouverture de porte claquée / fermée', titleAr: 'فتح باب مسدود أو ضاع الساروت' },
          { id: 'lock_change', titleFr: 'Changement serrure / cylindre blindé', titleAr: 'تبديل القفل أو الساروت بأمان عالي' },
          { id: 'lock_metal', titleFr: 'Soudure grille / portail métallique', titleAr: 'سودور وإصلاح باب الحديد أو الكرياج' }
        ]
      },
      {
        id: 'Climatisation',
        nameFr: 'Climatisation & Froid',
        nameAr: 'المكيفات والتبريد',
        predefinedNeeds: [
          { id: 'hvac_clean', titleFr: 'Entretien, nettoyage et désinfection clim', titleAr: 'تنظيف وغسيل الكليماتيزور' },
          { id: 'hvac_gas', titleFr: 'Recharge gaz et réparation fuite clim', titleAr: 'تعمار الغاز وإصلاح الكليماتيزور' },
          { id: 'hvac_install', titleFr: 'Installation climatiseur split neuf', titleAr: 'تركيب كليماتيزور جديد' }
        ]
      }
    ];
  }

  private seedCasablancaData() {
    const defaultPasswordHash = bcrypt.hashSync('password123', 10);

    // 1. Admin Lmaw9af
    const adminUser: User = {
      id: 'usr_admin',
      email: 'admin@lmaw9af.ma',
      passwordHash: defaultPasswordHash,
      fullName: 'Mehdi Benali (Superviseur Lmaw9af)',
      phone: '+212 522 000000',
      avatarUrl: 'https://images.unsplash.com/photo-1472099645785-5658abf4ff4e?auto=format&fit=crop&w=300&q=80',
      role: 'ADMIN',
      status: 'ACTIVE',
      preferredLanguage: 'fr',
      createdAt: '2026-01-01T08:00:00Z',
      updatedAt: '2026-01-01T08:00:00Z'
    };
    this.users.set(adminUser.id, adminUser);

    // 2. Client Fatima Zahra (Bourgogne)
    const clientUser: User = {
      id: 'usr_client_fatima',
      email: 'fatima.zahra@gmail.com',
      passwordHash: defaultPasswordHash,
      fullName: 'Fatima Zahra Benjelloun',
      phone: '+212 661 123456',
      avatarUrl: 'https://images.unsplash.com/photo-1544005313-94ddf0286df2?auto=format&fit=crop&w=300&q=80',
      role: 'CLIENT',
      status: 'ACTIVE',
      preferredLanguage: 'fr',
      createdAt: '2026-01-15T10:00:00Z',
      updatedAt: '2026-01-15T10:00:00Z'
    };
    this.users.set(clientUser.id, clientUser);

    // 3. Artisans diversifiés à Casablanca
    const seededArtisans: Array<{ user: User; profile: ProviderProfile }> = [
      {
        user: {
          id: 'usr_artisan_brahim',
          email: 'brahim.plomberie@gmail.com',
          passwordHash: defaultPasswordHash,
          fullName: 'Si Brahim El Idrissi',
          phone: '+212 662 987654',
          avatarUrl: 'https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?auto=format&fit=crop&w=300&q=80',
          role: 'PROVIDER',
          status: 'ACTIVE',
          preferredLanguage: 'ar',
          createdAt: '2026-02-01T09:00:00Z',
          updatedAt: '2026-02-01T09:00:00Z'
        },
        profile: {
          id: 'prov_brahim',
          userId: 'usr_artisan_brahim',
          publicName: 'Si Brahim Plomberie & Sanitaire',
          avatarUrl: 'https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?auto=format&fit=crop&w=300&q=80',
          bio: 'Artisan plombier expérimenté depuis 18 ans. Dépannage rapide à Casablanca, recherche de fuite, installation sanitaires et chauffe-eau.',
          trades: ['Plomberie'],
          casablancaDistrict: 'Derb Sultan',
          latitude: 33.5684,
          longitude: -7.6074,
          verificationStatus: 'APPROVED',
          cinNumber: 'BK123456',
          verifiedAt: '2026-02-02T11:00:00Z',
          averageRating: 4.9,
          reviewsCount: 28,
          isAvailable: true,
          indicativeHourlyRate: 150,
          experienceYears: 18,
          languages: ['Darija', 'Arabe', 'Français'],
          portfolio: [
            {
              id: 'port_1',
              title: 'Rénovation tuyauterie salle de bain Maârif',
              description: 'Remplacement cuivre par multicouche sans casser le carrelage.',
              imageUrl: 'https://images.unsplash.com/photo-1584622650111-993a426fbf0a?auto=format&fit=crop&w=600&q=80',
              serviceCategory: 'Plomberie',
              createdAt: '2026-02-10T14:00:00Z'
            },
            {
              id: 'port_2',
              title: 'Installation chauffe-eau thermodynamique',
              description: 'Pose sécurisée avec vanne de sécurité.',
              imageUrl: 'https://images.unsplash.com/photo-1504148455328-c376907d081c?auto=format&fit=crop&w=600&q=80',
              serviceCategory: 'Plomberie',
              createdAt: '2026-02-14T16:00:00Z'
            }
          ]
        }
      },
      {
        user: {
          id: 'usr_artisan_karim',
          email: 'karim.electricite@gmail.com',
          passwordHash: defaultPasswordHash,
          fullName: 'Karim Alami',
          phone: '+212 663 554433',
          avatarUrl: 'https://images.unsplash.com/photo-1500648767791-00dcc994a43e?auto=format&fit=crop&w=300&q=80',
          role: 'PROVIDER',
          status: 'ACTIVE',
          preferredLanguage: 'fr',
          createdAt: '2026-02-05T10:00:00Z',
          updatedAt: '2026-02-05T10:00:00Z'
        },
        profile: {
          id: 'prov_karim',
          userId: 'usr_artisan_karim',
          publicName: 'Karim Électricité & Domotique',
          avatarUrl: 'https://images.unsplash.com/photo-1500648767791-00dcc994a43e?auto=format&fit=crop&w=300&q=80',
          bio: 'Électricien du bâtiment certifié. Tableaux électriques, disjoncteurs, éclairage LED, domotique et dépannage coupures.',
          trades: ['Électricité'],
          casablancaDistrict: 'Maârif',
          latitude: 33.5821,
          longitude: -7.6366,
          verificationStatus: 'APPROVED',
          cinNumber: 'BE789012',
          verifiedAt: '2026-02-06T12:00:00Z',
          averageRating: 4.8,
          reviewsCount: 19,
          isAvailable: true,
          indicativeHourlyRate: 180,
          experienceYears: 11,
          languages: ['Darija', 'Français'],
          portfolio: [
            {
              id: 'port_3',
              title: 'Remise aux normes tableau électrique 380V',
              description: 'Protection différentielle et disjoncteurs divisionnaires neufs.',
              imageUrl: 'https://images.unsplash.com/photo-1621905251189-08b45d6a269e?auto=format&fit=crop&w=600&q=80',
              serviceCategory: 'Électricité',
              createdAt: '2026-02-18T10:00:00Z'
            }
          ]
        }
      },
      {
        user: {
          id: 'usr_artisan_malika',
          email: 'malika.menage@gmail.com',
          passwordHash: defaultPasswordHash,
          fullName: 'Lalla Malika Cherkaoui',
          phone: '+212 664 112233',
          avatarUrl: 'https://images.unsplash.com/photo-1573496359142-b8d87734a5a2?auto=format&fit=crop&w=300&q=80',
          role: 'PROVIDER',
          status: 'ACTIVE',
          preferredLanguage: 'ar',
          createdAt: '2026-02-10T08:00:00Z',
          updatedAt: '2026-02-10T08:00:00Z'
        },
        profile: {
          id: 'prov_malika',
          userId: 'usr_artisan_malika',
          publicName: 'Lalla Malika Entretien & Ménage',
          avatarUrl: 'https://images.unsplash.com/photo-1573496359142-b8d87734a5a2?auto=format&fit=crop&w=300&q=80',
          bio: 'Professionnelle de l\'entretien à domicile, ménage régulier ou grand nettoyage après travaux. Sérieuse, discrète et ponctuelle.',
          trades: ['Ménage'],
          casablancaDistrict: 'Bourgogne',
          latitude: 33.5975,
          longitude: -7.6438,
          verificationStatus: 'APPROVED',
          cinNumber: 'BF334455',
          verifiedAt: '2026-02-11T09:30:00Z',
          averageRating: 5.0,
          reviewsCount: 35,
          isAvailable: true,
          indicativeHourlyRate: 75,
          experienceYears: 9,
          languages: ['Darija', 'Arabe'],
          portfolio: [
            {
              id: 'port_4',
              title: 'Remise à neuf appartement après déménagement',
              description: 'Nettoyage vitres, cuisine intégrée et sols marbre.',
              imageUrl: 'https://images.unsplash.com/photo-1581578731548-c64695cc6952?auto=format&fit=crop&w=600&q=80',
              serviceCategory: 'Ménage',
              createdAt: '2026-02-20T11:00:00Z'
            }
          ]
        }
      },
      {
        user: {
          id: 'usr_artisan_hassan',
          email: 'hassan.peinture@gmail.com',
          passwordHash: defaultPasswordHash,
          fullName: 'Mâalem Hassan Tazi',
          phone: '+212 666 445566',
          avatarUrl: 'https://images.unsplash.com/photo-1539571696357-5a69c17a67c6?auto=format&fit=crop&w=300&q=80',
          role: 'PROVIDER',
          status: 'ACTIVE',
          preferredLanguage: 'ar',
          createdAt: '2026-02-12T09:00:00Z',
          updatedAt: '2026-02-12T09:00:00Z'
        },
        profile: {
          id: 'prov_hassan',
          userId: 'usr_artisan_hassan',
          publicName: 'Mâalem Hassan Peinture & Décor',
          avatarUrl: 'https://images.unsplash.com/photo-1539571696357-5a69c17a67c6?auto=format&fit=crop&w=300&q=80',
          bio: 'Spécialiste peinture intérieure, traitement humidité, Stucco, Khayal et Ambra. Finitions soignées à Anfa et Gauthier.',
          trades: ['Peinture'],
          casablancaDistrict: 'Gauthier',
          latitude: 33.5905,
          longitude: -7.6252,
          verificationStatus: 'APPROVED',
          cinNumber: 'BL445566',
          verifiedAt: '2026-02-13T10:00:00Z',
          averageRating: 4.7,
          reviewsCount: 14,
          isAvailable: true,
          indicativeHourlyRate: 140,
          experienceYears: 15,
          languages: ['Darija', 'Français'],
          portfolio: [
            {
              id: 'port_5',
              title: 'Peinture salon moderne & moulures',
              description: 'Enduit général et deux couches satinées lavables.',
              imageUrl: 'https://images.unsplash.com/photo-1589939705384-5185137a7f0f?auto=format&fit=crop&w=600&q=80',
              serviceCategory: 'Peinture',
              createdAt: '2026-02-22T15:00:00Z'
            }
          ]
        }
      },
      {
        user: {
          id: 'usr_artisan_rachid',
          email: 'rachid.clim@gmail.com',
          passwordHash: defaultPasswordHash,
          fullName: 'Rachid Bennani',
          phone: '+212 667 778899',
          avatarUrl: 'https://images.unsplash.com/photo-1519085360753-af0119f7cbe7?auto=format&fit=crop&w=300&q=80',
          role: 'PROVIDER',
          status: 'ACTIVE',
          preferredLanguage: 'fr',
          createdAt: '2026-02-15T10:00:00Z',
          updatedAt: '2026-02-15T10:00:00Z'
        },
        profile: {
          id: 'prov_rachid',
          userId: 'usr_artisan_rachid',
          publicName: 'Rachid Froid & Climatisation',
          avatarUrl: 'https://images.unsplash.com/photo-1519085360753-af0119f7cbe7?auto=format&fit=crop&w=300&q=80',
          bio: 'Technicien frigoriste diplômé OFPPT. Pose split, nettoyage antibactérien, recharge gaz R32/R410A et dépannage.',
          trades: ['Climatisation', 'Électricité'],
          casablancaDistrict: 'Sidi Maârouf',
          latitude: 33.5322,
          longitude: -7.6415,
          verificationStatus: 'APPROVED',
          cinNumber: 'BM112299',
          verifiedAt: '2026-02-16T11:00:00Z',
          averageRating: 4.9,
          reviewsCount: 22,
          isAvailable: true,
          indicativeHourlyRate: 200,
          experienceYears: 8,
          languages: ['Darija', 'Français', 'Anglais'],
          portfolio: [
            {
              id: 'port_6',
              title: 'Installation unité Inverter Casanearshore',
              description: 'Pose propre avec goulotte PVC et tirage au vide.',
              imageUrl: 'https://images.unsplash.com/photo-1631545806609-243f14ee4f38?auto=format&fit=crop&w=600&q=80',
              serviceCategory: 'Climatisation',
              createdAt: '2026-02-23T12:00:00Z'
            }
          ]
        }
      },
      {
        user: {
          id: 'usr_artisan_omar',
          email: 'omar.serrurier@gmail.com',
          passwordHash: defaultPasswordHash,
          fullName: 'Omar Zemmouri',
          phone: '+212 668 223344',
          avatarUrl: 'https://images.unsplash.com/photo-1522075469751-3a6694fb2f61?auto=format&fit=crop&w=300&q=80',
          role: 'PROVIDER',
          status: 'ACTIVE',
          preferredLanguage: 'ar',
          createdAt: '2026-02-18T08:00:00Z',
          updatedAt: '2026-02-18T08:00:00Z'
        },
        profile: {
          id: 'prov_omar',
          userId: 'usr_artisan_omar',
          publicName: 'Omar Serrurerie Express 24/7',
          avatarUrl: 'https://images.unsplash.com/photo-1522075469751-3a6694fb2f61?auto=format&fit=crop&w=300&q=80',
          bio: 'Ouverture de portes sans casse, changement de barillets haute sécurité et travaux de ferronnerie/soudure.',
          trades: ['Serrurerie'],
          casablancaDistrict: 'Anfa Supérieur',
          latitude: 33.5867,
          longitude: -7.6622,
          verificationStatus: 'APPROVED',
          cinNumber: 'BN556677',
          verifiedAt: '2026-02-19T09:00:00Z',
          averageRating: 4.8,
          reviewsCount: 31,
          isAvailable: true,
          indicativeHourlyRate: 170,
          experienceYears: 12,
          languages: ['Darija', 'Français'],
          portfolio: [
            {
              id: 'port_7',
              title: 'Blindage porte d\'entrée Anfa',
              description: 'Installation serrure 5 points certifiée.',
              imageUrl: 'https://images.unsplash.com/photo-1558002038-1055907df827?auto=format&fit=crop&w=600&q=80',
              serviceCategory: 'Serrurerie',
              createdAt: '2026-02-24T17:00:00Z'
            }
          ]
        }
      },
      {
        user: {
          id: 'usr_artisan_nadia',
          email: 'nadia.clean@gmail.com',
          passwordHash: defaultPasswordHash,
          fullName: 'Nadia El Amrani',
          phone: '+212 669 334455',
          avatarUrl: 'https://images.unsplash.com/photo-1580489944761-15a19d654956?auto=format&fit=crop&w=300&q=80',
          role: 'PROVIDER',
          status: 'ACTIVE',
          preferredLanguage: 'fr',
          createdAt: '2026-02-20T09:00:00Z',
          updatedAt: '2026-02-20T09:00:00Z'
        },
        profile: {
          id: 'prov_nadia',
          userId: 'usr_artisan_nadia',
          publicName: 'Nadia Nettoyage Pro & Vitres',
          avatarUrl: 'https://images.unsplash.com/photo-1580489944761-15a19d654956?auto=format&fit=crop&w=300&q=80',
          bio: 'Grand nettoyage villas et appartements à Aïn Diab et Oulfa. Produits écologiques fournis sur demande.',
          trades: ['Ménage'],
          casablancaDistrict: 'Aïn Diab',
          latitude: 33.5843,
          longitude: -7.6835,
          verificationStatus: 'APPROVED',
          cinNumber: 'BP889900',
          verifiedAt: '2026-02-21T10:00:00Z',
          averageRating: 4.9,
          reviewsCount: 16,
          isAvailable: true,
          indicativeHourlyRate: 90,
          experienceYears: 6,
          languages: ['Darija', 'Français'],
          portfolio: [
            {
              id: 'port_8',
              title: 'Nettoyage baies vitrées villa Aïn Diab',
              description: 'Lavage vitres hauteur et terrasse.',
              imageUrl: 'https://images.unsplash.com/photo-1527515637462-cff94eecc1ac?auto=format&fit=crop&w=600&q=80',
              serviceCategory: 'Ménage',
              createdAt: '2026-02-25T10:00:00Z'
            }
          ]
        }
      },
      {
        user: {
          id: 'usr_artisan_said',
          email: 'said.bois@gmail.com',
          passwordHash: defaultPasswordHash,
          fullName: 'Saïd El Fassi',
          phone: '+212 670 112244',
          avatarUrl: 'https://images.unsplash.com/photo-1552058544-f2b08422138a?auto=format&fit=crop&w=300&q=80',
          role: 'PROVIDER',
          status: 'ACTIVE',
          preferredLanguage: 'ar',
          createdAt: '2026-02-21T08:00:00Z',
          updatedAt: '2026-02-21T08:00:00Z'
        },
        profile: {
          id: 'prov_said',
          userId: 'usr_artisan_said',
          publicName: 'Atelier Saïd Menuiserie & Bois',
          avatarUrl: 'https://images.unsplash.com/photo-1552058544-f2b08422138a?auto=format&fit=crop&w=300&q=80',
          bio: 'Menuisier ébéniste à Roches Noires. Portes, placards MDF/cèdre, réparation de meubles et pose parquet.',
          trades: ['Menuiserie'],
          casablancaDistrict: 'Roches Noires',
          latitude: 33.5997,
          longitude: -7.5912,
          verificationStatus: 'APPROVED',
          cinNumber: 'BQ223311',
          verifiedAt: '2026-02-22T09:00:00Z',
          averageRating: 4.8,
          reviewsCount: 24,
          isAvailable: true,
          indicativeHourlyRate: 160,
          experienceYears: 20,
          languages: ['Darija', 'Arabe', 'Français'],
          portfolio: [
            {
              id: 'port_9',
              title: 'Dressing chêne sur mesure',
              description: 'Conception et pose complète avec tiroirs soft-close.',
              imageUrl: 'https://images.unsplash.com/photo-1558997519-83ea9252edf8?auto=format&fit=crop&w=600&q=80',
              serviceCategory: 'Menuiserie',
              createdAt: '2026-02-26T14:00:00Z'
            }
          ]
        }
      },
      {
        user: {
          id: 'usr_artisan_tarik',
          email: 'tarik.plombier@gmail.com',
          passwordHash: defaultPasswordHash,
          fullName: 'Tarik Chraïbi',
          phone: '+212 671 665544',
          avatarUrl: 'https://images.unsplash.com/photo-1547425260-76bcadfb4f2c?auto=format&fit=crop&w=300&q=80',
          role: 'PROVIDER',
          status: 'ACTIVE',
          preferredLanguage: 'fr',
          createdAt: '2026-02-23T11:00:00Z',
          updatedAt: '2026-02-23T11:00:00Z'
        },
        profile: {
          id: 'prov_tarik',
          userId: 'usr_artisan_tarik',
          publicName: 'Tarik Plomberie Oulfa',
          avatarUrl: 'https://images.unsplash.com/photo-1547425260-76bcadfb4f2c?auto=format&fit=crop&w=300&q=80',
          bio: 'Intervention rapide sur Oulfa, Hay Hassani et Lissasfa. Débouchage haute pression et réparation chauffe-eau.',
          trades: ['Plomberie'],
          casablancaDistrict: 'Oulfa',
          latitude: 33.5458,
          longitude: -7.6833,
          verificationStatus: 'APPROVED',
          cinNumber: 'BR774411',
          verifiedAt: '2026-02-24T12:00:00Z',
          averageRating: 4.6,
          reviewsCount: 11,
          isAvailable: true,
          indicativeHourlyRate: 130,
          experienceYears: 7,
          languages: ['Darija', 'Français'],
          portfolio: []
        }
      },
      // Artisan en attente de validation Admin
      {
        user: {
          id: 'usr_artisan_youssef',
          email: 'youssef.bois@gmail.com',
          passwordHash: defaultPasswordHash,
          fullName: 'Youssef Mansouri',
          phone: '+212 665 998877',
          avatarUrl: 'https://images.unsplash.com/photo-1506794778202-cad84cf45f1d?auto=format&fit=crop&w=300&q=80',
          role: 'PROVIDER',
          status: 'ACTIVE',
          preferredLanguage: 'fr',
          createdAt: '2026-02-25T14:00:00Z',
          updatedAt: '2026-02-25T14:00:00Z'
        },
        profile: {
          id: 'prov_youssef',
          userId: 'usr_artisan_youssef',
          publicName: 'Youssef Menuiserie & Placards',
          avatarUrl: 'https://images.unsplash.com/photo-1506794778202-cad84cf45f1d?auto=format&fit=crop&w=300&q=80',
          bio: 'Menuiserie moderne et traditionnelle, portes, placards sur mesure et réparation serrures.',
          trades: ['Menuiserie', 'Serrurerie'],
          casablancaDistrict: 'Hay Hassani',
          latitude: 33.5583,
          longitude: -7.6744,
          verificationStatus: 'PENDING',
          cinNumber: 'BA998877',
          averageRating: 0,
          reviewsCount: 0,
          isAvailable: true,
          indicativeHourlyRate: 160,
          experienceYears: 5,
          languages: ['Darija', 'Français'],
          portfolio: []
        }
      }
    ];

    for (const item of seededArtisans) {
      this.users.set(item.user.id, item.user);
      this.providers.set(item.profile.id, item.profile);
    }

    // Avis de démo pour Si Brahim
    this.reviews.set('rev_1', {
      id: 'rev_1',
      requestId: 'req_demo_01',
      clientId: clientUser.id,
      clientName: clientUser.fullName,
      providerId: 'prov_brahim',
      rating: 5,
      comment: 'Si Brahim est intervenu en 30 minutes à Bourgogne pour une fuite importante. Très professionnel, devis respecté au dirham près et travail très propre !',
      moderationStatus: 'APPROVED',
      createdAt: '2026-02-12T18:00:00Z'
    });

    // Demande de démonstration (Devis avec justification d'achats)
    const demoRequest: ServiceRequest = {
      id: 'req_demo_01',
      clientId: clientUser.id,
      providerId: 'prov_brahim',
      serviceCategory: 'Plomberie',
      title: 'Réparation fuite robinet / évier',
      description: 'L\'eau s\'infiltre sous le meuble de cuisine depuis hier soir. Besoin d\'un remplacement du joint ou du siphon.',
      photos: ['https://images.unsplash.com/photo-1585704032915-c3400ca199e7?auto=format&fit=crop&w=600&q=80'],
      displacementMode: 'MODE_B_PROVIDER_MOVES',
      casablancaDistrict: 'Bourgogne',
      exactAddress: '14 Rue Taha Houceine, Résidence Al Manar 3ème étage, Bourgogne',
      latitude: 33.5975,
      longitude: -7.6438,
      status: 'QUOTE_OFFERED',
      scheduledAt: '2026-10-30T10:00:00Z',
      createdAt: '2026-10-29T14:00:00Z',
      updatedAt: '2026-10-29T14:30:00Z'
    };
    this.requests.set(demoRequest.id, demoRequest);

    const demoQuote: Quote = {
      id: 'quote_demo_01',
      requestId: demoRequest.id,
      version: 1,
      laborPrice: 150,
      travelPrice: 50,
      materialCost: 60,
      materialItems: [
        { id: 'mat_1', name: 'Siphon PVC renforcé Ø40', quantity: 1, unitPrice: 40, total: 40, receiptNote: 'Quincaillerie Derb Omar' },
        { id: 'mat_2', name: 'Lot joints caoutchouc + Téflon', quantity: 1, unitPrice: 20, total: 20, receiptNote: 'Ticket fourni sur place' }
      ],
      materialJustification: 'Pièces neuves achetées à la quincaillerie avec ticket remis au client.',
      totalPrice: 260,
      estimatedDuration: '1 heure',
      notes: 'Comprend la pose, le remplacement du siphon et le test d\'étanchéité.',
      status: 'OFFERED',
      createdAt: '2026-10-29T14:30:00Z'
    };
    this.quotes.set(demoQuote.id, demoQuote);

    this.messages.set('msg_1', {
      id: 'msg_1',
      requestId: demoRequest.id,
      senderId: clientUser.id,
      senderName: clientUser.fullName,
      senderRole: 'CLIENT',
      content: 'Salam Si Brahim, est-ce que vous seriez disponible demain matin vers 10h pour voir la fuite ?',
      isRead: true,
      createdAt: '2026-10-29T14:05:00Z'
    });

    this.messages.set('msg_2', {
      id: 'msg_2',
      requestId: demoRequest.id,
      senderId: 'usr_artisan_brahim',
      senderName: 'Si Brahim Plomberie & Sanitaire',
      senderRole: 'PROVIDER',
      content: 'Wa alaykoum salam Lalla Fatima. Oui je suis disponible. J\'ai préparé le devis détaillé avec le déplacement depuis Derb Sultan et le détail des pièces à acheter.',
      isRead: true,
      createdAt: '2026-10-29T14:31:00Z'
    });

    // Litige de démonstration pour la console Admin Web
    const disputeRequest: ServiceRequest = {
      id: 'req_dispute_01',
      clientId: clientUser.id,
      providerId: 'prov_karim',
      serviceCategory: 'Électricité',
      title: 'Panne électrique / Disjoncteur qui saute',
      description: 'L\'artisan est venu réparer le disjoncteur mais le disjoncteur différentiel saute encore après son départ.',
      photos: [],
      displacementMode: 'MODE_B_PROVIDER_MOVES',
      casablancaDistrict: 'Maârif',
      exactAddress: '45 Boulevard Al Massira Al Khadra, Maârif',
      latitude: 33.5821,
      longitude: -7.6366,
      status: 'DISPUTE',
      scheduledAt: '2026-10-28T11:00:00Z',
      createdAt: '2026-10-28T09:00:00Z',
      updatedAt: '2026-10-28T16:00:00Z'
    };
    this.requests.set(disputeRequest.id, disputeRequest);

    const disputeQuote: Quote = {
      id: 'quote_dispute_01',
      requestId: disputeRequest.id,
      version: 1,
      laborPrice: 180,
      travelPrice: 30,
      materialCost: 70,
      materialItems: [
        { id: 'mat_3', name: 'Disjoncteur différentiel 30mA', quantity: 1, unitPrice: 70, total: 70, receiptNote: 'Facture Ingélec' }
      ],
      materialJustification: 'Disjoncteur certifié acheté chez le fournisseur.',
      totalPrice: 280,
      estimatedDuration: '2 heures',
      notes: 'Diagnostic et changement fusible différentiel',
      status: 'ACCEPTED',
      createdAt: '2026-10-28T09:30:00Z',
      acceptedAt: '2026-10-28T10:00:00Z'
    };
    this.quotes.set(disputeQuote.id, disputeQuote);

    // Demande clôturée de démonstration (pour illustrer date ouverture / date fermeture et affichage grisé)
    const closedRequest: ServiceRequest = {
      id: 'req_closed_01',
      clientId: clientUser.id,
      providerId: 'prov_brahim',
      serviceCategory: 'Plomberie',
      title: 'Débouchage canalisation / WC',
      description: 'Intervention terminée avec succès sur l\'évacuation de la salle de bain.',
      photos: ['https://images.unsplash.com/photo-1585704032915-c3400ca199e7?auto=format&fit=crop&w=600&q=80'],
      displacementMode: 'MODE_B_PROVIDER_MOVES',
      casablancaDistrict: 'Bourgogne',
      exactAddress: '14 Rue Taha Houceine, Résidence Al Manar 3ème étage, Bourgogne',
      latitude: 33.5975,
      longitude: -7.6438,
      status: 'CLOSED_BY_CLIENT',
      scheduledAt: '2026-02-12T10:00:00Z',
      createdAt: '2026-02-11T09:15:00Z',
      updatedAt: '2026-02-12T17:45:00Z',
      completedAt: '2026-02-12T17:45:00Z',
      closedAt: '2026-02-12T17:45:00Z'
    };
    this.requests.set(closedRequest.id, closedRequest);

    const closedQuote: Quote = {
      id: 'quote_closed_01',
      requestId: closedRequest.id,
      version: 1,
      laborPrice: 200,
      travelPrice: 50,
      materialCost: 0,
      materialItems: [],
      materialJustification: '',
      totalPrice: 250,
      estimatedDuration: '1 h 30',
      estimatedTravelMinutes: 18,
      notes: 'Débouchage haute pression terminé.',
      status: 'ACCEPTED',
      createdAt: '2026-02-11T10:00:00Z',
      acceptedAt: '2026-02-11T10:30:00Z'
    };
    this.quotes.set(closedQuote.id, closedQuote);
  }
}
