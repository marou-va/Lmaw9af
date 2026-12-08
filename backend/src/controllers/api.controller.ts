import { Router, Response } from 'express';
import { randomUUID } from 'crypto';
import { AuthenticatedRequest, authMiddleware, roleGuard } from '../middlewares/auth.middleware';
import { DatabaseService } from '../services/database.service';
import { AuthService } from '../services/auth.service';
import { GeoService, CASABLANCA_DISTRICTS } from '../services/geo.service';
import { QuoteRecommendationService } from '../services/quote-recommendation.service';
import { KafkaService } from '../services/kafka.service';
import { StorageService } from '../services/storage.service';
import { OsmRoutingService } from '../services/osm-routing.service';
import { CloudinaryService } from '../services/cloudinary.service';
import { NominatimService } from '../services/nominatim.service';
import multer from 'multer';
import { 
  ServiceRequest, 
  Quote, 
  ChatMessage, 
  Review, 
  AdminAuditLog, 
  DisplacementMode, 
  RequestStatus,
  UserRole,
  ProviderProfile
} from '../types';

export const apiRouter = Router();
const db = DatabaseService.getInstance();
const kafka = KafkaService.getInstance();
const mediaUpload = multer({
  storage: multer.memoryStorage(),
  limits: { fileSize: 25 * 1024 * 1024 },
});

apiRouter.post('/media/upload', authMiddleware, (req: AuthenticatedRequest, res: Response) => {
  mediaUpload.single('file')(req, res, async (uploadErr: any) => {
    if (uploadErr) {
      if (uploadErr.code === 'LIMIT_FILE_SIZE') {
        return res.status(413).json({ error: 'Fichier trop volumineux (max 25 Mo).' });
      }
      return res.status(400).json({ error: uploadErr.message || 'Erreur lors du téléversement du fichier.' });
    }

    const file = req.file;
    if (!file) return res.status(400).json({ error: 'Fichier manquant.' });
    const purpose = String(req.body.purpose || 'request');
    const allowedImageTypes = [
      'image/jpeg',
      'image/jpg',
      'image/pjpeg',
      'image/png',
      'image/webp',
      'image/gif',
      'image/heic',
      'image/heif',
      'image/avif',
    ];
    const allowedAudioTypes = [
      'audio/mp4',
      'audio/m4a',
      'audio/aac',
      'audio/mpeg',
      'audio/wav',
      'audio/x-wav',
      'audio/ogg',
      'audio/webm',
    ];
    const allowedTypes = purpose === 'verification'
      ? [...allowedImageTypes, 'application/pdf']
      : [...allowedImageTypes, ...allowedAudioTypes];
    const ext = (file.originalname.split('.').pop() || '').toLowerCase();
    const isOctetImageOrAudio =
      file.mimetype === 'application/octet-stream' &&
      ['jpg', 'jpeg', 'png', 'webp', 'gif', 'heic', 'heif', 'avif', 'm4a', 'mp3', 'wav', 'ogg', 'webm', 'pdf'].includes(ext);

    if (!allowedTypes.includes(file.mimetype.toLowerCase()) && !isOctetImageOrAudio) {
      return res.status(415).json({ error: `Format de fichier non pris en charge (${file.mimetype}).` });
    }
    if (purpose === 'verification' && req.user!.role !== 'PROVIDER') {
      return res.status(403).json({ error: 'Réservé aux comptes artisans.' });
    }
    try {
      const isImage = file.mimetype.toLowerCase().startsWith('image/') ||
        (file.mimetype === 'application/octet-stream' &&
          ['jpg', 'jpeg', 'png', 'webp', 'gif', 'heic', 'heif', 'avif'].includes(ext));
      const imageMimeType = file.mimetype.toLowerCase().startsWith('image/')
        ? file.mimetype
        : ({
            jpg: 'image/jpeg',
            jpeg: 'image/jpeg',
            png: 'image/png',
            webp: 'image/webp',
            gif: 'image/gif',
            heic: 'image/heic',
            heif: 'image/heif',
            avif: 'image/avif',
          } as Record<string, string>)[ext] || 'image/jpeg';
      const cloudinaryFile = isImage && purpose !== 'verification'
        ? await CloudinaryService.uploadImage(
            file.buffer,
            file.originalname,
            imageMimeType,
          )
        : null;
      const saved = cloudinaryFile ?? StorageService.saveFile(
        file.buffer,
        file.originalname,
        purpose === 'verification',
      );
      res.status(201).json({
        url: saved.fileUrl,
        filename: saved.filename,
        mimeType: file.mimetype,
      });
    } catch (error) {
      console.error('Media upload failed:', error);
      res.status(500).json({
        error: error instanceof Error
          ? `Échec du téléversement : ${error.message}`
          : 'Impossible d’enregistrer la photo. Réessayez.',
      });
    }
  });
});

apiRouter.get('/storage/private/cin/:filename', authMiddleware, (req: AuthenticatedRequest, res: Response) => {
  const user = req.user!;
  const filename = String(req.params.filename);
  const profile = db.findProviderByUserId(user.id);
  const ownsDocument = [profile?.cinRectoUrl, profile?.cinVersoUrl]
    .some(url => url?.endsWith(`/${filename}`));
  if (user.role !== 'ADMIN' && !ownsDocument) {
    return res.status(403).json({ error: 'Accès au justificatif refusé.' });
  }
  const filePath = StorageService.privateCinPath(filename);
  res.sendFile(filePath, error => {
    if (error && !res.headersSent) res.status(404).json({ error: 'Justificatif introuvable.' });
  });
});

// -----------------------------------------------------------------------------
// 1. AUTH & PROFIL (Inscription / Connexion Sécurisée & Google Auth)
// -----------------------------------------------------------------------------
apiRouter.post('/auth/register', async (req, res) => {
  try {
    const { email, password, fullName, phone, chosenRole, casablancaDistrict, trades } = req.body;
    if (!email || !password || !fullName || !phone) {
      return res.status(400).json({ error: 'Email, mot de passe, nom complet et téléphone sont obligatoires.' });
    }
    if (String(password).length < 6) {
      return res.status(400).json({ error: 'Le mot de passe doit contenir au moins 6 caractères.' });
    }

    const role: UserRole = chosenRole === 'PROVIDER' ? 'PROVIDER' : 'CLIENT';
    const result = await AuthService.registerWithPassword({
      email,
      password,
      fullName,
      phone,
      chosenRole: role,
      casablancaDistrict,
      trades
    });
    res.status(201).json(result);
  } catch (error: any) {
    res.status(400).json({ error: error.message });
  }
});

apiRouter.post('/auth/login', async (req, res) => {
  try {
    const { email, password } = req.body;
    if (!email || !password) {
      return res.status(400).json({ error: 'Email et mot de passe obligatoires.' });
    }
    const result = await AuthService.loginWithPassword({ email, password });
    res.json(result);
  } catch (error: any) {
    res.status(401).json({ error: error.message });
  }
});

apiRouter.post('/auth/google', async (req, res) => {
  try {
    const { googleId, email, fullName, avatarUrl, chosenRole, phone } = req.body;

    if (!email || !fullName) {
      return res.status(400).json({ error: 'Email et nom complet obligatoires.' });
    }

    const role: UserRole = chosenRole === 'PROVIDER' ? 'PROVIDER' : 'CLIENT';

    const result = await AuthService.authenticateWithGoogle({
      googleId: googleId || `goog_${Date.now()}`,
      email,
      fullName,
      avatarUrl,
      chosenRole: role,
      phone
    });

    res.json(result);
  } catch (error: any) {
    res.status(500).json({ error: error.message });
  }
});

// Connexion rapide de démo (Fatima Zahra, Si Brahim, Admin)
apiRouter.post('/auth/demo-login', async (req, res) => {
  const { userType } = req.body; // 'client' | 'provider' | 'admin'
  if (userType === 'admin') {
    return res.status(403).json({ error: 'Connectez-vous avec les identifiants administrateur.' });
  }
  let targetEmail = 'fatima.zahra@gmail.com';
  if (userType === 'provider') targetEmail = 'brahim.plomberie@gmail.com';

  const user = db.findUserByEmail(targetEmail);
  if (!user) return res.status(404).json({ error: 'Utilisateur de démo introuvable.' });

  const providerProfile = user.role === 'PROVIDER' ? db.findProviderByUserId(user.id) : undefined;
  const token = AuthService.generateToken(user);
  res.json({ user: AuthService.sanitizeUser(user), token, providerProfile });
});

apiRouter.get('/auth/me', authMiddleware, (req: AuthenticatedRequest, res: Response) => {
  const user = req.user!;
  let providerProfile = undefined;
  if (user.role === 'PROVIDER') {
    providerProfile = db.findProviderByUserId(user.id);
  }
  res.json({ user: AuthService.sanitizeUser(user), providerProfile });
});

// -----------------------------------------------------------------------------
// 2. CATÉGORIES DE MÉTIERS, BESOINS PRÉDÉFINIS & GÉOLOCALISATION CASABLANCA
// -----------------------------------------------------------------------------
apiRouter.get('/categories', (req, res) => {
  res.json(db.getAllCategories());
});

apiRouter.get('/geo/casablanca/districts', (req, res) => {
  res.json(CASABLANCA_DISTRICTS);
});

apiRouter.get('/geo/search-address', authMiddleware, roleGuard(['CLIENT', 'PROVIDER']), async (req, res) => {
  const query = typeof req.query.q === 'string' ? req.query.q.trim() : '';
  if (query.length < 3 || query.length > 180) {
    return res.status(400).json({ error: 'Saisissez une adresse de 3 à 180 caractères.' });
  }
  try {
    res.json(await NominatimService.searchCasablancaAddress(query));
  } catch (error) {
    res.status(502).json({
      error: error instanceof Error ? error.message : 'Recherche d’adresse indisponible.',
    });
  }
});

apiRouter.post('/geo/estimate-trip', async (req, res) => {
  const { originLat, originLon, destLat, destLon, displacementMode, providerId } = req.body;
  const oLat = Number(originLat);
  const oLon = Number(originLon);
  const dLat = Number(destLat);
  const dLon = Number(destLon);
  if (!Number.isFinite(oLat) || !Number.isFinite(oLon) || !Number.isFinite(dLat) || !Number.isFinite(dLon)) {
    return res.status(400).json({ error: 'Coordonnées de départ et d\'arrivée requises.' });
  }

  const provider = typeof providerId === 'string' ? db.findProviderById(providerId) : undefined;
  const providerPosition = provider
    ? getProviderRoutingPosition(provider)
    : { latitude: dLat, longitude: dLon };
  const noTravel = displacementMode === 'NO_TRAVEL';
  const clientMoves = displacementMode === 'MODE_A_CLIENT_MOVES';
  const routeOrigin = displacementMode === 'MODE_B_PROVIDER_MOVES'
    ? providerPosition
    : { latitude: oLat, longitude: oLon };
  const routeDestination = displacementMode === 'MODE_B_PROVIDER_MOVES'
    ? { latitude: oLat, longitude: oLon }
    : providerPosition;
  const crowDistanceKm = await db.spatialDistanceKm(
    routeOrigin.longitude,
    routeOrigin.latitude,
    routeDestination.longitude,
    routeDestination.latitude,
  ) ?? GeoService.calculateDistanceKm(
    routeOrigin.latitude,
    routeOrigin.longitude,
    routeDestination.latitude,
    routeDestination.longitude,
  );
  const roadRoute = noTravel
    ? null
    : await OsmRoutingService.getDrivingRoute(
        routeOrigin.latitude,
        routeOrigin.longitude,
        routeDestination.latitude,
        routeDestination.longitude,
      );
  const fallbackRoute = GeoService.estimateDrivingTimeAndDistance(crowDistanceKm);
  const drivingDistanceKm = roadRoute?.distanceKm ?? fallbackRoute.drivingDistanceKm;
  const durationMinutes = roadRoute?.durationMinutes ?? fallbackRoute.durationMinutes;
  const suggestedCost = noTravel || clientMoves
    ? 0
    : GeoService.suggestTravelCost(drivingDistanceKm);

  res.json({
    crowDistanceKm,
    drivingDistanceKm: noTravel ? 0 : drivingDistanceKm,
    durationMinutes: noTravel ? 0 : durationMinutes,
    suggestedTravelCostMad: suggestedCost,
    routePoints: roadRoute?.points ?? null,
    routeSource: roadRoute ? 'OPENSTREETMAP' : 'ESTIMATE',
  });
});

// -----------------------------------------------------------------------------
// 3. RECHERCHE D'ARTISANS & KNN (K-NEAREST NEIGHBORS K=5)
// -----------------------------------------------------------------------------
// Endpoint KNN : Les K plus proches artisans (par défaut K=5)
apiRouter.get('/providers/knn', async (req, res) => {
  const { userLat, userLon, trade, district, k } = req.query;
  const kLimit = Math.max(1, Math.min(20, Number(k) || 5));

  if (!userLat || !userLon) {
    return res.status(400).json({ error: 'Coordonnées GPS utilisateur (userLat, userLon) obligatoires pour KNN.' });
  }

  const uLat = parseFloat(userLat as string);
  const uLon = parseFloat(userLon as string);
  if (!Number.isFinite(uLat) || !Number.isFinite(uLon) || uLat < -90 || uLat > 90 || uLon < -180 || uLon > 180) {
    return res.status(400).json({ error: 'Coordonnées GPS invalides.' });
  }

  const selectedDistrict = typeof district === 'string' && district.trim()
    ? GeoService.getDistrictById(district)
    : undefined;
  if (typeof district === 'string' && district.trim() && !selectedDistrict) {
    return res.status(400).json({ error: 'Quartier de Casablanca inconnu.' });
  }

  if (db.isPostgresEnabled()) {
    try {
      const spatial = await db.searchProvidersSpatial({
        longitude: uLon,
        latitude: uLat,
        trade: typeof trade === 'string' ? trade : undefined,
        districtId: selectedDistrict?.id,
        limit: kLimit,
      });
      return res.json({
        k: kLimit,
        userLocation: { lat: uLat, lon: uLon },
        srid: 4326,
        results: spatial.map(({ provider, distanceKm }) => {
          const blurred = GeoService.blurCoordinates(provider.latitude, provider.longitude);
          return {
            ...toPublicProvider(provider, blurred.lat, blurred.lon),
            ...getProviderRequestCounts(provider.id),
            distanceKm,
            drivingEstimate: distanceKm === null
              ? null
              : GeoService.estimateDrivingTimeAndDistance(distanceKm),
          };
        }),
      });
    } catch (error) {
      console.error('PostGIS provider KNN query failed:', error);
      return res.status(503).json({ error: 'La recherche géographique est temporairement indisponible.' });
    }
  }

  // Seuls les profils validés APPROVED
  let providers = db.getAllApprovedProviders();

  if (trade && typeof trade === 'string' && trade.trim() !== '') {
    const tradeLower = trade.toLowerCase();
    providers = providers.filter(p => 
      p.trades.some(t => t.toLowerCase().includes(tradeLower)) ||
      p.bio.toLowerCase().includes(tradeLower) ||
      p.publicName.toLowerCase().includes(tradeLower)
    );
  }

  if (selectedDistrict) {
    providers = providers.filter(
      (provider) =>
        GeoService.getDistrictById(provider.casablancaDistrict)?.id ===
        selectedDistrict.id,
    );
  }

  // Calcul spatial KNN (équivalent de l'opérateur PostGIS <->)
  const sorted = providers
    .map(p => {
      const distanceKm = GeoService.calculateDistanceKm(uLat, uLon, p.latitude, p.longitude);
      const driving = GeoService.estimateDrivingTimeAndDistance(distanceKm);
      const blurred = GeoService.blurCoordinates(p.latitude, p.longitude);

      return {
        ...toPublicProvider(p, blurred.lat, blurred.lon),
        ...getProviderRequestCounts(p.id),
        distanceKm,
        drivingEstimate: driving
      };
    })
    .sort((a, b) => a.distanceKm - b.distanceKm)
    .slice(0, kLimit); // K plus proches voisins

  res.json({
    k: kLimit,
    userLocation: { lat: uLat, lon: uLon },
    srid: 4326,
    results: sorted
  });
});

apiRouter.get('/providers/search', async (req, res) => {
  const { trade, district, userLat, userLon, maxDistanceKm } = req.query;

  if (db.isPostgresEnabled()) {
    const hasLon = userLon !== undefined;
    const hasLat = userLat !== undefined;
    if (hasLon !== hasLat) return res.status(400).json({ error: 'Fournissez la latitude et la longitude ensemble.' });
    const lon = hasLon ? Number(userLon) : undefined;
    const lat = hasLat ? Number(userLat) : undefined;
    if ((lon !== undefined && (!Number.isFinite(lon) || lon < -180 || lon > 180)) ||
        (lat !== undefined && (!Number.isFinite(lat) || lat < -90 || lat > 90))) {
      return res.status(400).json({ error: 'Coordonnées GPS invalides.' });
    }
    const requestedRadiusKm = maxDistanceKm === undefined ? undefined : Number(maxDistanceKm);
    if (requestedRadiusKm !== undefined && (!Number.isFinite(requestedRadiusKm) || requestedRadiusKm <= 0 || requestedRadiusKm > 100)) {
      return res.status(400).json({ error: 'La distance maximale doit être comprise entre 0 et 100 km.' });
    }
    const districtId = typeof district === 'string' ? GeoService.getDistrictById(district)?.id : undefined;
    if (typeof district === 'string' && district.trim() && !districtId) {
      return res.status(400).json({ error: 'Quartier de Casablanca inconnu.' });
    }
    try {
      const spatial = await db.searchProvidersSpatial({
        longitude: lon,
        latitude: lat,
        trade: typeof trade === 'string' ? trade : undefined,
        districtId,
        maxDistanceMeters: requestedRadiusKm === undefined ? undefined : requestedRadiusKm * 1000,
        limit: 100,
      });
      return res.json(spatial.map(({ provider, distanceKm }) => {
        const blurred = GeoService.blurCoordinates(provider.latitude, provider.longitude);
        return {
          ...toPublicProvider(provider, blurred.lat, blurred.lon),
          ...getProviderRequestCounts(provider.id),
          distanceKm,
          drivingEstimate: distanceKm === null
            ? null
            : GeoService.estimateDrivingTimeAndDistance(distanceKm),
        };
      }));
    } catch (error) {
      console.error('PostGIS provider search failed:', error);
      return res.status(503).json({ error: 'La recherche géographique est temporairement indisponible.' });
    }
  }

  // Règle d'or : Seuls les profils APPROVED sont visibles publiquement
  let providers = db.getAllApprovedProviders();

  // Filtre par métier
  if (trade && typeof trade === 'string' && trade.trim() !== '') {
    const tradeLower = trade.toLowerCase();
    providers = providers.filter(p => 
      p.trades.some(t => t.toLowerCase().includes(tradeLower)) ||
      p.bio.toLowerCase().includes(tradeLower) ||
      p.publicName.toLowerCase().includes(tradeLower)
    );
  }

  // Filtre sans GPS (par quartier sélectionné à Casablanca)
  if (district && typeof district === 'string' && district.trim() !== '') {
    providers = providers.filter(p => 
      p.casablancaDistrict.toLowerCase() === district.toLowerCase()
    );
  }

  // Calcul de proximité si coordonnées GPS fournies
  const results = providers.map(p => {
    let distanceKm: number | null = null;
    let drivingEstimate = null;

    if (userLat && userLon) {
      const uLat = parseFloat(userLat as string);
      const uLon = parseFloat(userLon as string);
      if (!isNaN(uLat) && !isNaN(uLon)) {
        distanceKm = GeoService.calculateDistanceKm(uLat, uLon, p.latitude, p.longitude);
        drivingEstimate = GeoService.estimateDrivingTimeAndDistance(distanceKm);
      }
    }

    // Coordonnées publiques approximatives (floutage)
    const blurred = GeoService.blurCoordinates(p.latitude, p.longitude);

    return {
      ...toPublicProvider(p, blurred.lat, blurred.lon),
      ...getProviderRequestCounts(p.id),
      distanceKm,
      drivingEstimate
    };
  });

  // Tri par distance croissante si GPS fourni
  if (userLat && userLon) {
    results.sort((a, b) => (a.distanceKm ?? 9999) - (b.distanceKm ?? 9999));
  }

  res.json(results);
});

apiRouter.post('/providers/location', authMiddleware, roleGuard(['PROVIDER']), (req: AuthenticatedRequest, res: Response) => {
  const profile = db.findProviderByUserId(req.user!.id);
  if (!profile) return res.status(404).json({ error: 'Profil artisan introuvable.' });
  const latitude = Number(req.body.latitude);
  const longitude = Number(req.body.longitude);
  if (
    !Number.isFinite(latitude) || latitude < -90 || latitude > 90 ||
    !Number.isFinite(longitude) || longitude < -180 || longitude > 180
  ) {
    return res.status(400).json({ error: 'Coordonnées GPS invalides.' });
  }
  const capturedAt = new Date().toISOString();
  db.updateProviderLocation(profile.id, { latitude, longitude, capturedAt });
  res.json({ capturedAt });
});

apiRouter.get('/providers/:id', (req, res) => {
  const provider = db.findProviderById(req.params.id);
  if (!provider) {
    return res.status(404).json({ error: 'Prestataire introuvable.' });
  }

  // Seul un profil validé est accessible publiquement
  if (provider.verificationStatus !== 'APPROVED') {
    return res.status(403).json({ error: 'Ce profil est en cours de vérification par l\'administration Lmaw9af.' });
  }

  const reviews = db.findReviewsByProviderId(provider.id);
  res.json({
    provider: {
      ...toPublicProvider(
        provider,
        provider.latitude,
        provider.longitude,
      ),
      ...getProviderRequestCounts(provider.id),
    },
    reviews,
  });
});

// Soumission du dossier de vérification (Artisan)
apiRouter.post('/providers/verification', authMiddleware, roleGuard(['PROVIDER']), (req: AuthenticatedRequest, res: Response) => {
  const user = req.user!;
  const { trades, casablancaDistrict, cinNumber, bio, hourlyRate, cinRectoUrl, cinVersoUrl } = req.body;

  let profile = db.findProviderByUserId(user.id);
  if (!profile) {
    profile = db.createProviderProfile({
      id: `prov_${user.id}`,
      userId: user.id,
      publicName: user.fullName,
      bio: bio || '',
      trades: trades || ['Artisan'],
      casablancaDistrict: casablancaDistrict || 'Maârif',
      latitude: 33.5821,
      longitude: -7.6366,
      locationAddress: '',
      profileCompleted: false,
      verificationStatus: 'PENDING',
      cinNumber,
      cinRectoUrl,
      cinVersoUrl,
      averageRating: 5.0,
      reviewsCount: 0,
      isAvailable: true,
      indicativeHourlyRate: hourlyRate || 150,
      portfolio: []
    });
  } else {
    profile = db.updateProviderProfile(profile.id, {
      trades: trades || profile.trades,
      casablancaDistrict: casablancaDistrict || profile.casablancaDistrict,
      cinNumber: cinNumber || profile.cinNumber,
      bio: bio || profile.bio,
      indicativeHourlyRate: hourlyRate || profile.indicativeHourlyRate,
      cinRectoUrl: cinRectoUrl || profile.cinRectoUrl,
      cinVersoUrl: cinVersoUrl || profile.cinVersoUrl,
      verificationStatus: 'PENDING'
    })!;
  }

  // Émission événement Kafka
  kafka.publishEvent('lmaw9af.providers.verification_submitted', {
    providerId: profile.id,
    userId: user.id,
    district: profile.casablancaDistrict,
    trades: profile.trades
  });

  res.json({ message: 'Dossier de vérification soumis avec succès. Examen sous 24h ouvrées.', profile });
});

// Mise à jour du profil artisan (bio, tarifs, disponibilité, quartier, métiers)
apiRouter.patch('/providers/profile', authMiddleware, roleGuard(['PROVIDER']), (req: AuthenticatedRequest, res: Response) => {
  const user = req.user!;
  const profile = db.findProviderByUserId(user.id);
  if (!profile) return res.status(404).json({ error: 'Profil artisan introuvable.' });

  const {
    publicName,
    bio,
    trades,
    casablancaDistrict,
    isAvailable,
    indicativeHourlyRate,
    experienceYears,
    languages,
    latitude,
    longitude,
    locationAddress,
    profileCompleted,
  } = req.body;
  const district = casablancaDistrict ? GeoService.getDistrictById(casablancaDistrict) : undefined;
  const hasLatitude = latitude !== undefined;
  const hasLongitude = longitude !== undefined;
  if (hasLatitude !== hasLongitude) {
    return res.status(400).json({ error: 'Les deux coordonnées de position sont requises.' });
  }
  const requestedLatitude = Number(latitude);
  const requestedLongitude = Number(longitude);
  if (
    hasLatitude &&
    (!Number.isFinite(requestedLatitude) || requestedLatitude < -90 || requestedLatitude > 90 ||
      !Number.isFinite(requestedLongitude) || requestedLongitude < -180 || requestedLongitude > 180)
  ) {
    return res.status(400).json({ error: 'Coordonnées de position invalides.' });
  }
  if (profileCompleted === true && !hasLatitude && profile.profileCompleted !== true) {
    return res.status(400).json({ error: 'Choisissez votre position avant de terminer le profil.' });
  }

  const updated = db.updateProviderProfile(profile.id, {
    publicName: publicName ?? profile.publicName,
    bio: bio ?? profile.bio,
    trades: Array.isArray(trades) && trades.length > 0 ? trades : profile.trades,
    casablancaDistrict: district ? district.nameFr : (casablancaDistrict ?? profile.casablancaDistrict),
    latitude: hasLatitude ? requestedLatitude : district ? district.latitude : profile.latitude,
    longitude: hasLongitude ? requestedLongitude : district ? district.longitude : profile.longitude,
    locationAddress: locationAddress ?? profile.locationAddress,
    profileCompleted: typeof profileCompleted === 'boolean'
      ? profileCompleted
      : profile.profileCompleted ?? true,
    isAvailable: typeof isAvailable === 'boolean' ? isAvailable : profile.isAvailable,
    indicativeHourlyRate: indicativeHourlyRate !== undefined ? Number(indicativeHourlyRate) : profile.indicativeHourlyRate,
    experienceYears: experienceYears !== undefined ? Number(experienceYears) : profile.experienceYears,
    languages: Array.isArray(languages) ? languages : profile.languages
  });

  res.json(updated);
});

// Ajout d'une réalisation au portfolio de l'artisan
apiRouter.post('/providers/portfolio', authMiddleware, roleGuard(['PROVIDER']), (req: AuthenticatedRequest, res: Response) => {
  const user = req.user!;
  let profile = db.findProviderByUserId(user.id);
  if (!profile) {
    profile = db.createProviderProfile({
      id: `prov_${user.id}`,
      userId: user.id,
      publicName: user.fullName,
      avatarUrl: user.avatarUrl,
      bio: 'Artisan qualifié à Casablanca',
      trades: ['Artisan'],
      casablancaDistrict: 'Maârif',
      latitude: 33.5821,
      longitude: -7.6366,
      locationAddress: '',
      profileCompleted: false,
      verificationStatus: 'PENDING',
      averageRating: 0,
      reviewsCount: 0,
      isAvailable: true,
      indicativeHourlyRate: 150,
      experienceYears: 1,
      languages: ['Darija', 'Français'],
      portfolio: []
    });
  }

  const { title, description, imageUrl, serviceCategory } = req.body;
  if (!title || !String(title).trim() || !imageUrl || !String(imageUrl).trim()) {
    return res.status(400).json({ error: 'Titre et URL de photo obligatoires.' });
  }

  const newItem = {
    id: `port_${Date.now()}`,
    title: String(title).trim(),
    description: String(description || '').trim(),
    imageUrl: String(imageUrl).trim(),
    serviceCategory: String(serviceCategory || profile.trades[0] || 'Divers').trim(),
    createdAt: new Date().toISOString()
  };

  const updated = db.updateProviderProfile(profile.id, {
    portfolio: [newItem, ...profile.portfolio]
  });

  res.status(201).json(updated);
});

// -----------------------------------------------------------------------------
// 4. DEMANDES DE PRESTATIONS & GESTION DE LA CONFIDENTIALITÉ
// -----------------------------------------------------------------------------
apiRouter.post('/requests', authMiddleware, roleGuard(['CLIENT']), (req: AuthenticatedRequest, res: Response) => {
  const user = req.user!;
  const {
    providerId,
    serviceCategory,
    title,
    description,
    materialsNeeded,
    photos,
    displacementMode,
    casablancaDistrict,
    incidentAddress,
    scheduledAt,
    latitude,
    longitude
  } = req.body;

  if (!providerId || !title || !description || !displacementMode || !casablancaDistrict) {
    return res.status(400).json({ error: 'Champs obligatoires manquants.' });
  }

  const resolvedStatuses = new Set(['CLOSED_BY_CLIENT', 'CANCELLED', 'DISPUTE']);
  const activeRequest = db.findRequestsByClientId(user.id).find(
    (item) => item.providerId === providerId && !resolvedStatuses.has(item.status),
  );
  if (activeRequest) {
    return res.status(409).json({
      error: 'Vous avez déjà une demande active avec cet artisan. Fermez-la ou signalez-la avant d’en créer une autre.',
      existingRequestId: activeRequest.id,
    });
  }

  const district = GeoService.getDistrictById(casablancaDistrict);
  const requestedLatitude = Number(latitude);
  const requestedLongitude = Number(longitude);
  const hasValidCoordinates =
    latitude !== undefined &&
    latitude !== null &&
    longitude !== undefined &&
    longitude !== null &&
    Number.isFinite(requestedLatitude) &&
    Number.isFinite(requestedLongitude) &&
    requestedLatitude >= -90 &&
    requestedLatitude <= 90 &&
    requestedLongitude >= -180 &&
    requestedLongitude <= 180;
  const lat = hasValidCoordinates ? requestedLatitude : district ? district.latitude : 33.5821;
  const lon = hasValidCoordinates ? requestedLongitude : district ? district.longitude : -7.6366;
  const normalizedPhotos = Array.isArray(photos)
    ? photos.map((p: any) => String(p)).filter((p: string) => p.trim().length > 0)
    : [];

  const newRequest: ServiceRequest = {
    id: `req_${Date.now()}_${Math.random().toString(36).substring(2, 6)}`,
    clientId: user.id,
    providerId,
    serviceCategory: serviceCategory || 'Divers',
    title,
    description,
    materialsNeeded: String(materialsNeeded || '').trim(),
    photos: normalizedPhotos,
    displacementMode: displacementMode as DisplacementMode,
    casablancaDistrict: district?.nameFr || String(casablancaDistrict),
    incidentAddress: String(incidentAddress || '').trim() ||
      `Point choisi sur la carte (${lat.toFixed(5)}, ${lon.toFixed(5)})`,
    latitude: lat,
    longitude: lon,
    status: 'DRAFT_SENT',
    scheduledAt: scheduledAt || new Date().toISOString(),
    createdAt: new Date().toISOString(),
    updatedAt: new Date().toISOString()
  };

  db.saveRequest(newRequest);

  // Émission Kafka
  kafka.publishEvent('lmaw9af.requests.created', {
    requestId: newRequest.id,
    clientId: newRequest.clientId,
    providerId: newRequest.providerId,
    displacementMode: newRequest.displacementMode,
    serviceCategory: newRequest.serviceCategory,
    casablancaDistrict: newRequest.casablancaDistrict,
    latitude: newRequest.latitude,
    longitude: newRequest.longitude,
    status: newRequest.status,
  });

  res.status(201).json(newRequest);
});

apiRouter.get('/requests', authMiddleware, (req: AuthenticatedRequest, res: Response) => {
  const user = req.user!;
  let requests: ServiceRequest[] = [];

  if (user.role === 'CLIENT') {
    requests = db.findRequestsByClientId(user.id);
  } else if (user.role === 'PROVIDER') {
    const provProfile = db.findProviderByUserId(user.id);
    if (provProfile) {
      requests = db.findRequestsByProviderId(provProfile.id);
    }
  } else if (user.role === 'ADMIN') {
    // Admin peut tout voir
    requests = (db as any).requests ? Array.from((db as any).requests.values()) : [];
  }

  // Application de la règle de confidentialité stricte de l'adresse + enrichissement
  const sanitized = requests.map(r => {
    const safeReq = sanitizeRequestAddress(r, user);
    const latestQuote = db.findLatestQuote(r.id);
    const provider = db.findProviderById(r.providerId);
    const client = db.findUserById(r.clientId);
    const tripEstimate = provider ? buildTripEstimate(safeReq, provider) : null;
    return {
      ...safeReq,
      latestQuote: latestQuote || null,
      tripEstimate,
      providerName: provider?.publicName || 'Artisan',
      providerAvatarUrl: provider?.avatarUrl || null,
      clientName: client?.fullName || 'Client'
    };
  });
  res.json(sanitized);
});

apiRouter.get('/requests/:id', authMiddleware, async (req: AuthenticatedRequest, res: Response) => {
  const user = req.user!;
  const request = db.findRequestById(req.params.id);
  if (!request) return res.status(404).json({ error: 'Demande introuvable.' });
  if (!canAccessRequest(user, request)) return res.status(403).json({ error: 'Accès à cette demande refusé.' });

  const client = db.findUserById(request.clientId);
  const provider = db.findProviderById(request.providerId);
  const quotes = db.findQuotesByRequestId(request.id);
  const latestQuote = db.findLatestQuote(request.id);
  const messages = db.findMessagesByRequestId(request.id);
  const sanitizedReq = sanitizeRequestAddress(request, user);
  const safeRequest = { ...request, latitude: sanitizedReq.latitude, longitude: sanitizedReq.longitude };
  const roadRoute = provider ? await getRequestRoadRoute(safeRequest, provider) : null;
  const tripEstimate = provider
    ? buildTripEstimate(safeRequest, provider, roadRoute)
    : null;

  res.json({
    request: { ...sanitizedReq, tripEstimate },
    client: client ? { id: client.id, fullName: client.fullName, avatarUrl: client.avatarUrl } : null,
    provider,
    quotes,
    latestQuote,
    tripEstimate,
    messages
  });
});

// GPS location events are sent to Kafka and persisted by the Sedona stream.
apiRouter.post('/requests/:id/locations', authMiddleware, roleGuard(['PROVIDER']), async (req: AuthenticatedRequest, res: Response) => {
  const user = req.user!;
  const request = db.findRequestById(req.params.id);
  if (!request) return res.status(404).json({ error: 'Demande introuvable.' });
  if (!canAccessRequest(user, request)) {
    return res.status(403).json({ error: 'Cette demande ne vous est pas destinée.' });
  }

  const eventType = String(req.body.eventType || 'provider_location_update');
  const allowedEvents = new Set([
    'provider_location_started',
    'provider_location_update',
    'provider_location_stopped',
  ]);
  if (!allowedEvents.has(eventType)) {
    return res.status(400).json({ error: 'Type d’événement de localisation invalide.' });
  }
  if (
    eventType !== 'provider_location_stopped' &&
    !['ACCEPTED', 'IN_PROGRESS'].includes(request.status)
  ) {
    return res.status(409).json({ error: 'Le partage GPS est disponible après acceptation du devis.' });
  }

  const latitude = Number(req.body.latitude);
  const longitude = Number(req.body.longitude);
  if (
    !Number.isFinite(latitude) || latitude < -90 || latitude > 90 ||
    !Number.isFinite(longitude) || longitude < -180 || longitude > 180
  ) {
    return res.status(400).json({ error: 'Coordonnées GPS invalides.' });
  }

  const rawAccuracy = req.body.accuracyMeters;
  const accuracyMeters = rawAccuracy === undefined || rawAccuracy === null
    ? null
    : Number(rawAccuracy);
  if (
    accuracyMeters !== null &&
    (!Number.isFinite(accuracyMeters) || accuracyMeters < 0 || accuracyMeters > 10000)
  ) {
    return res.status(400).json({ error: 'Précision GPS invalide.' });
  }

  const capturedAt = req.body.capturedAt ? new Date(req.body.capturedAt) : new Date();
  if (!Number.isFinite(capturedAt.getTime())) {
    return res.status(400).json({ error: 'Date de capture GPS invalide.' });
  }
  const provider = db.findProviderByUserId(user.id);
  if (!provider || provider.id !== request.providerId) {
    return res.status(403).json({ error: 'Seul l’artisan affecté peut partager sa position.' });
  }

  const eventId = typeof req.body.eventId === 'string' && req.body.eventId.length <= 120
    ? req.body.eventId
    : randomUUID();
  try {
    await kafka.publishRequiredEvent('lmaw9af.tracking.locations', {
      eventId,
      eventType,
      requestId: request.id,
      clientId: request.clientId,
      providerId: provider.id,
      serviceCategory: request.serviceCategory,
      casablancaDistrict: request.casablancaDistrict,
      latitude,
      longitude,
      requestLatitude: request.latitude,
      requestLongitude: request.longitude,
      accuracyMeters,
      capturedAt: capturedAt.toISOString(),
      status: request.status,
    }, `${request.id}:${provider.id}`);
    res.status(202).json({ eventId, accepted: true });
  } catch (error) {
    console.error('Could not publish provider location to Kafka:', error);
    res.status(503).json({ error: 'Kafka est indisponible. Réessayez dans quelques instants.' });
  }
});

apiRouter.get('/requests/:id/locations/latest', authMiddleware, async (req: AuthenticatedRequest, res: Response) => {
  const request = db.findRequestById(req.params.id);
  if (!request) return res.status(404).json({ error: 'Demande introuvable.' });
  if (!canAccessRequest(req.user!, request)) {
    return res.status(403).json({ error: 'Accès à cette demande refusé.' });
  }
  if (!['ACCEPTED', 'IN_PROGRESS'].includes(request.status)) {
    return res.json({ trackingAllowed: false, locations: [] });
  }
  if (!db.isPostgresEnabled()) {
    return res.status(503).json({ error: 'Le stockage des positions PostGIS n’est pas activé.' });
  }
  try {
    const locations = await db.getLatestRequestLocations(request.id);
    res.json({ trackingAllowed: true, locations });
  } catch (error) {
    console.error('Could not read provider locations from PostGIS:', error);
    res.status(503).json({ error: 'Historique de localisation temporairement indisponible.' });
  }
});

// -----------------------------------------------------------------------------
// 5. DEVIS, NÉGOCIATION & ACCEPTATION FIGEANT LES CONDITIONS
// -----------------------------------------------------------------------------
apiRouter.get('/requests/:id/quotes/recommendation', authMiddleware, roleGuard(['PROVIDER']), async (req: AuthenticatedRequest, res: Response) => {
  const request = db.findRequestById(req.params.id);
  if (!request) return res.status(404).json({ error: 'Demande introuvable.' });
  if (!canAccessRequest(req.user!, request)) {
    return res.status(403).json({ error: 'Cette demande ne vous est pas destinée.' });
  }

  const provider = db.findProviderById(request.providerId);
  if (!provider) return res.status(404).json({ error: 'Profil artisan introuvable.' });

  const safeRequest = sanitizeRequestAddress(request, req.user!);
  const roadRoute = await getRequestRoadRoute(safeRequest, provider);
  const recommendation = QuoteRecommendationService.recommend(
    safeRequest,
    provider,
    db.getAllRequests(),
    db.getAllProviders(),
    db.getAllQuotes(),
    roadRoute
      ? {
          drivingDistanceKm: roadRoute.distanceKm,
          durationMinutes: roadRoute.durationMinutes,
        }
      : null,
  );
  res.json(recommendation);
});

apiRouter.post('/requests/:id/quotes', authMiddleware, roleGuard(['PROVIDER']), async (req: AuthenticatedRequest, res: Response) => {
  const request = db.findRequestById(req.params.id);
  if (!request) return res.status(404).json({ error: 'Demande introuvable.' });
  if (!canAccessRequest(req.user!, request)) return res.status(403).json({ error: 'Cette demande ne vous est pas destinée.' });

  const provider = db.findProviderById(request.providerId);
  if (!provider) return res.status(404).json({ error: 'Profil artisan introuvable.' });

  const safeRequest = sanitizeRequestAddress(request, req.user!);
  const roadRoute = await getRequestRoadRoute(safeRequest, provider);
  const recommendation = QuoteRecommendationService.recommend(
    safeRequest,
    provider,
    db.getAllRequests(),
    db.getAllProviders(),
    db.getAllQuotes(),
    roadRoute
      ? {
          drivingDistanceKm: roadRoute.distanceKm,
          durationMinutes: roadRoute.durationMinutes,
        }
      : null,
  );
  const {
    laborPrice,
    travelPrice,
    materialCost,
    materialItems,
    materialJustification,
    estimatedDuration,
    estimatedTravelMinutes,
    notes
  } = req.body;

  const labor = Math.max(0, Number(laborPrice) || 0);
  // Règle métier mode déplacement : Mode A (client se déplace) ou Sans déplacement => frais de déplacement = 0 MAD
  const travelPriceRecommended =
    request.displacementMode === 'MODE_B_PROVIDER_MOVES' &&
    (travelPrice === undefined || travelPrice === null || String(travelPrice).trim() === '');
  const travel =
    request.displacementMode === 'MODE_B_PROVIDER_MOVES'
      ? travelPriceRecommended
        ? recommendation.travelPrice
        : Math.max(0, Number(travelPrice) || 0)
      : 0;
  const estimatedTravelMinutesRecommended =
    estimatedTravelMinutes === undefined ||
    estimatedTravelMinutes === null ||
    String(estimatedTravelMinutes).trim() === '';
  const travelMinutes = estimatedTravelMinutesRecommended
    ? recommendation.estimatedTravelMinutes
    : Math.max(0, Math.round(Number(estimatedTravelMinutes) || 0));
  const estimatedDurationRecommended =
    estimatedDuration === undefined ||
    estimatedDuration === null ||
    String(estimatedDuration).trim() === '';

  let parsedItems: any[] = [];
  let material = Math.max(0, Number(materialCost) || 0);

  if (Array.isArray(materialItems) && materialItems.length > 0) {
    parsedItems = materialItems.map((item: any, idx: number) => {
      const qty = Math.max(1, Number(item.quantity) || 1);
      const unitP = Math.max(0, Number(item.unitPrice) || 0);
      return {
        id: item.id || `mat_${Date.now()}_${idx}`,
        name: String(item.name || 'Fourniture'),
        quantity: qty,
        unitPrice: unitP,
        total: qty * unitP,
        receiptNote: item.receiptNote ? String(item.receiptNote) : ''
      };
    });
    material = parsedItems.reduce((sum, item) => sum + item.total, 0);
  }

  // Calcul immuable et vérifié côté serveur
  const total = labor + travel + material;

  const existingQuotes = db.findQuotesByRequestId(request.id);
  const nextVersion = existingQuotes.length + 1;

  const quote: Quote = {
    id: `quote_${Date.now()}_v${nextVersion}`,
    requestId: request.id,
    version: nextVersion,
    laborPrice: labor,
    travelPrice: travel,
    materialCost: material,
    materialItems: parsedItems,
    materialJustification: materialJustification || '',
    totalPrice: total,
    estimatedDuration: estimatedDurationRecommended
      ? recommendation.estimatedDuration
      : String(estimatedDuration).trim(),
    estimatedTravelMinutes: travelMinutes,
    travelPriceRecommended,
    estimatedTravelMinutesRecommended,
    estimatedDurationRecommended,
    notes: notes || '',
    status: 'OFFERED',
    createdAt: new Date().toISOString()
  };

  db.saveQuote(quote);
  db.updateRequest(request.id, { status: 'QUOTE_OFFERED' });

  // Événement Kafka
  kafka.publishEvent('lmaw9af.quotes.submitted', {
    quoteId: quote.id,
    requestId: request.id,
    totalPrice: quote.totalPrice,
    version: quote.version
  });

  res.status(201).json(quote);
});

apiRouter.post('/requests/:id/quotes/accept', authMiddleware, roleGuard(['CLIENT']), (req: AuthenticatedRequest, res: Response) => {
  const user = req.user!;
  const request = db.findRequestById(req.params.id);
  if (!request) return res.status(404).json({ error: 'Demande introuvable.' });
  if (!canAccessRequest(user, request)) return res.status(403).json({ error: 'Accès à cette demande refusé.' });

  if (request.clientId !== user.id) {
    return res.status(403).json({ error: 'Seul le client initiateur peut accepter le devis.' });
  }

  const latestQuote = db.findLatestQuote(request.id);
  if (!latestQuote) {
    return res.status(400).json({ error: 'Aucun devis disponible à accepter.' });
  }

  // Figeage des conditions
  const acceptedQuote = db.updateQuote(latestQuote.id, {
    status: 'ACCEPTED',
    acceptedAt: new Date().toISOString()
  });
  if (!acceptedQuote) {
    return res.status(500).json({ error: 'Impossible de confirmer le devis.' });
  }

  // Mise à jour de l'état : ACCEPTED (Débloque l'adresse exacte pour les deux parties)
  const updatedReq = db.updateRequest(request.id, { status: 'ACCEPTED' })!;
  const systemMessage: ChatMessage = {
    id: `msg_system_quote_accepted_${request.id}`,
    requestId: request.id,
    senderId: 'system',
    senderName: 'Lmaw9af',
    senderRole: 'SYSTEM',
    content: db.findUserById(request.clientId)?.preferredLanguage === 'ar'
      ? `تم قبول عرض السعر — ${acceptedQuote.totalPrice.toFixed(2)} درهم. أصبح العنوان ظاهراً للطرفين.`
      : `Devis accepté — ${acceptedQuote.totalPrice.toFixed(2)} MAD. L’adresse est maintenant visible aux deux participants.`,
    isRead: true,
    createdAt: new Date().toISOString(),
  };
  db.saveMessage(systemMessage);

  // Événement Kafka critique
  kafka.publishEvent('lmaw9af.quotes.accepted', {
    requestId: request.id,
    quoteId: acceptedQuote.id,
    totalAmount: acceptedQuote.totalPrice,
    clientId: request.clientId,
    providerId: request.providerId,
    serviceCategory: request.serviceCategory,
    casablancaDistrict: request.casablancaDistrict,
    latitude: request.latitude,
    longitude: request.longitude,
    status: updatedReq.status,
  });

  res.json({
    message: 'Devis accepté avec succès. Conditions tarifaires figées et adresse transmise.',
    request: updatedReq,
    quote: acceptedQuote
  });
});

apiRouter.post('/requests/:id/travel-outcome', authMiddleware, (req: AuthenticatedRequest, res: Response) => {
  const user = req.user!;
  const request = db.findRequestById(req.params.id);
  if (!request) return res.status(404).json({ error: 'Demande introuvable.' });
  if (!canAccessRequest(user, request)) {
    return res.status(403).json({ error: 'Accès à cette demande refusé.' });
  }
  if (!['IN_PROGRESS', 'COMPLETED_BY_PROVIDER'].includes(request.status)) {
    return res.status(409).json({ error: 'Le trajet réel peut être déclaré à la fin de l’intervention.' });
  }
  if (request.travelOutcome) {
    return res.status(409).json({ error: 'Le retour réel du trajet a déjà été enregistré.' });
  }

  const expectedRole = request.displacementMode === 'MODE_A_CLIENT_MOVES' ? 'CLIENT' : 'PROVIDER';
  if (user.role !== expectedRole || request.displacementMode === 'NO_TRAVEL') {
    return res.status(403).json({ error: 'Seul le participant qui s’est déplacé peut déclarer le trajet.' });
  }

  const actualTravelPrice = Number(req.body.actualTravelPrice);
  const actualTravelMinutes = Number(req.body.actualTravelMinutes);
  if (
    !Number.isFinite(actualTravelPrice) ||
    actualTravelPrice < 0 ||
    actualTravelPrice > 10000 ||
    !Number.isInteger(actualTravelMinutes) ||
    actualTravelMinutes < 1 ||
    actualTravelMinutes > 1440
  ) {
    return res.status(400).json({ error: 'Indiquez un coût entre 0 et 10 000 MAD et une durée de trajet entre 1 et 1 440 minutes.' });
  }

  const updatedRequest = db.updateRequest(request.id, {
    travelOutcome: {
      actualTravelPrice,
      actualTravelMinutes,
      reportedBy: user.id,
      reportedAt: new Date().toISOString(),
    },
  });
  res.json({ travelOutcome: updatedRequest?.travelOutcome });
});

// -----------------------------------------------------------------------------
// 6. MACHINE À ÉTATS DE LA DEMANDE (DÉMARRER, TERMINER, CLÔTURER, LITIGE)
// -----------------------------------------------------------------------------
apiRouter.patch('/requests/:id/status', authMiddleware, (req: AuthenticatedRequest, res: Response) => {
  const user = req.user!;
  const { newStatus, disputeReason } = req.body;
  const request = db.findRequestById(req.params.id);
  if (!request) return res.status(404).json({ error: 'Demande introuvable.' });
  if (!canAccessRequest(user, request)) return res.status(403).json({ error: 'Accès à cette demande refusé.' });

  // Validation des transitions autorisées selon le rôle
  if (newStatus === 'IN_PROGRESS' && user.role === 'PROVIDER') {
    db.updateRequest(request.id, { status: 'IN_PROGRESS' });
  } else if (newStatus === 'COMPLETED_BY_PROVIDER' && user.role === 'PROVIDER') {
    db.updateRequest(request.id, { status: 'COMPLETED_BY_PROVIDER' });
  } else if (newStatus === 'CLOSED_BY_CLIENT' && user.role === 'CLIENT') {
    // Le client valide la fin
    const closedTimestamp = new Date().toISOString();
    db.updateRequest(request.id, {
      status: 'CLOSED_BY_CLIENT',
      completedAt: closedTimestamp,
      closedAt: closedTimestamp
    });
    kafka.publishEvent('lmaw9af.requests.closed', {
      requestId: request.id,
      clientId: user.id,
      providerId: request.providerId,
      serviceCategory: request.serviceCategory,
      casablancaDistrict: request.casablancaDistrict,
      latitude: request.latitude,
      longitude: request.longitude,
      status: newStatus,
    });
  } else if (newStatus === 'DISPUTE') {
    if (user.role !== 'CLIENT' && user.role !== 'PROVIDER') {
      return res.status(400).json({ error: 'Seuls les participants peuvent signaler un litige.' });
    }
    db.updateRequest(request.id, { status: 'DISPUTE', disputeReason: disputeReason || '' });
    kafka.publishEvent('lmaw9af.disputes.flagged', {
      requestId: request.id,
      flaggedBy: user.id,
      reason: disputeReason || 'Désaccord signalé par un participant'
    });
  } else if (newStatus === 'CANCELLED') {
    const closedTimestamp = new Date().toISOString();
    db.updateRequest(request.id, { status: 'CANCELLED', closedAt: closedTimestamp });
  } else {
    return res.status(400).json({ error: 'Transition d\'état non autorisée pour votre rôle.' });
  }

  const updated = db.findRequestById(request.id);
  if (['COMPLETED_BY_PROVIDER', 'CLOSED_BY_CLIENT', 'CANCELLED', 'DISPUTE'].includes(newStatus)) {
    kafka.publishEvent('lmaw9af.requests.tracking_ended', {
      requestId: request.id,
      reason: newStatus
    });
  }
  res.json(updated);
});

// Déclaration d'un retard par le prestataire (avec notification automatique dans le chat & Kafka)
apiRouter.post('/requests/:id/delay', authMiddleware, roleGuard(['PROVIDER']), (req: AuthenticatedRequest, res: Response) => {
  const user = req.user!;
  const request = db.findRequestById(req.params.id);
  if (!request) return res.status(404).json({ error: 'Demande introuvable.' });
  if (!canAccessRequest(user, request) || user.role !== 'PROVIDER') {
    return res.status(403).json({ error: 'Seul l’artisan concerné peut déclarer un retard.' });
  }

  const { delayMinutes, reason } = req.body;
  const minutes = Math.max(5, Number(delayMinutes) || 15);
  const cleanReason = String(reason || 'Retard dû à la circulation à Casablanca');

  const delayInfo = {
    delayMinutes: minutes,
    reason: cleanReason,
    declaredAt: new Date().toISOString(),
    declaredBy: user.fullName
  };

  const updatedReq = db.updateRequest(request.id, { delayInfo });

  // Message automatique dans la discussion pour prévenir le client immédiatement
  const alertMsg: ChatMessage = {
    id: `msg_delay_${Date.now()}`,
    requestId: request.id,
    senderId: user.id,
    senderName: user.fullName,
    senderRole: user.role,
    content: `⏰ Retard déclaré (+${minutes} min) — Motif : ${cleanReason}`,
    isRead: false,
    createdAt: new Date().toISOString()
  };
  db.saveMessage(alertMsg);

  kafka.publishEvent('lmaw9af.messages.sent', alertMsg);
  kafka.publishEvent('lmaw9af.requests.delay_declared', {
    requestId: request.id,
    ...delayInfo
  });

  res.json({
    message: `Retard de ${minutes} minutes déclaré et notifié au client.`,
    request: updatedReq,
    alertMessage: alertMsg
  });
});

// -----------------------------------------------------------------------------
// 7. MESSAGERIE TEMPS RÉEL (CHAT)
// -----------------------------------------------------------------------------
apiRouter.post('/requests/:id/messages', authMiddleware, (req: AuthenticatedRequest, res: Response) => {
  const user = req.user!;
  const request = db.findRequestById(req.params.id);
  if (!request) return res.status(404).json({ error: 'Demande introuvable.' });

  const { content, attachmentUrl } = req.body;
  if (!canAccessRequest(user, request)) return res.status(403).json({ error: 'Accès à cette conversation refusé.' });
  if ((!content || content.trim() === '') && !attachmentUrl) {
    return res.status(400).json({ error: 'Message vide.' });
  }

  const message: ChatMessage = {
    id: `msg_${Date.now()}_${Math.random().toString(36).substring(2, 6)}`,
    requestId: request.id,
    senderId: user.id,
    senderName: user.fullName,
    senderRole: user.role,
    content: content || '',
    attachmentUrl,
    isRead: false,
    createdAt: new Date().toISOString()
  };

  db.saveMessage(message);

  // Émission Kafka (payload complet pour diffusion Socket.IO temps réel)
  kafka.publishEvent('lmaw9af.messages.sent', message);

  res.status(201).json(message);
});

// -----------------------------------------------------------------------------
// 8. AVIS APRÈS CLÔTURE
// -----------------------------------------------------------------------------
apiRouter.post('/requests/:id/reviews', authMiddleware, roleGuard(['CLIENT']), (req: AuthenticatedRequest, res: Response) => {
  const user = req.user!;
  const request = db.findRequestById(req.params.id);
  if (!request) return res.status(404).json({ error: 'Demande introuvable.' });

  // Règle d'or : Avis uniquement après clôture effective
  if (request.status !== 'CLOSED_BY_CLIENT') {
    return res.status(400).json({ error: 'Un avis ne peut être déposé qu\'après confirmation de clôture de la prestation.' });
  }

  const { rating, comment } = req.body;
  const numRating = Math.min(5, Math.max(1, Number(rating) || 5));

  const review: Review = {
    id: `rev_${Date.now()}`,
    requestId: request.id,
    clientId: user.id,
    clientName: user.fullName,
    providerId: request.providerId,
    rating: numRating,
    comment: comment || 'Prestation satisfaisante',
    moderationStatus: 'APPROVED',
    createdAt: new Date().toISOString()
  };

  db.saveReview(review);
  res.status(201).json(review);
});

// -----------------------------------------------------------------------------
// 9. ADMINISTRATION, STATISTIQUES CASABLANCA & AUDIT LOGS
// -----------------------------------------------------------------------------
apiRouter.get('/admin/stats', authMiddleware, roleGuard(['ADMIN']), (req, res) => {
  const allProviders = db.getAllProviders();
  const allRequests = db.getAllRequests();
  const allQuotes = db.getAllQuotes();
  const allReviews = db.getAllReviews();

  const approvedProviders = allProviders.filter(p => p.verificationStatus === 'APPROVED');
  const pendingProviders = allProviders.filter(p => p.verificationStatus === 'PENDING');
  const suspendedProviders = allProviders.filter(p => p.verificationStatus === 'SUSPENDED');

  const acceptedQuotes = allQuotes.filter(q => q.status === 'ACCEPTED');
  const totalVolumeMad = acceptedQuotes.reduce((sum, q) => sum + q.totalPrice, 0);

  const disputes = allRequests.filter(r => r.status === 'DISPUTE');

  // Répartition des demandes par quartier de Casablanca
  const districtCounts: Record<string, number> = {};
  for (const r of allRequests) {
    districtCounts[r.casablancaDistrict] = (districtCounts[r.casablancaDistrict] || 0) + 1;
  }

  // Répartition par métier
  const tradeCounts: Record<string, number> = {};
  for (const p of approvedProviders) {
    for (const t of p.trades) {
      tradeCounts[t] = (tradeCounts[t] || 0) + 1;
    }
  }

  res.json({
    kpis: {
      totalApprovedProviders: approvedProviders.length,
      totalPendingProviders: pendingProviders.length,
      totalSuspendedProviders: suspendedProviders.length,
      totalRequests: allRequests.length,
      totalVolumeMad,
      activeDisputesCount: disputes.length,
      totalReviewsCount: allReviews.length
    },
    districtBreakdown: districtCounts,
    tradeBreakdown: tradeCounts
  });
});

apiRouter.get('/admin/providers', authMiddleware, roleGuard(['ADMIN']), (req, res) => {
  const { status } = req.query;
  let list = db.getAllProviders();
  if (status && typeof status === 'string' && status !== 'ALL') {
    list = list.filter(p => p.verificationStatus === status);
  }
  res.json(list);
});

apiRouter.patch('/admin/providers/:id/status', authMiddleware, roleGuard(['ADMIN']), (req: AuthenticatedRequest, res: Response) => {
  const admin = req.user!;
  const { status, reason } = req.body; // 'APPROVED' | 'SUSPENDED' | 'REJECTED'

  const provider = db.findProviderById(req.params.id);
  if (!provider) return res.status(404).json({ error: 'Prestataire introuvable.' });

  const updated = db.updateProviderProfile(provider.id, {
    verificationStatus: status,
    verificationNotes: reason || provider.verificationNotes
  });

  // Audit log
  db.saveAuditLog({
    id: `audit_${Date.now()}`,
    adminId: admin.id,
    adminName: admin.fullName,
    action: `PROVIDER_STATUS_CHANGE_${status}`,
    targetId: provider.id,
    targetType: 'PROVIDER_PROFILE',
    metadata: { reason },
    createdAt: new Date().toISOString()
  });

  res.json({ message: `Statut mis à jour : ${status}`, provider: updated });
});

apiRouter.get('/admin/disputes', authMiddleware, roleGuard(['ADMIN']), (req, res) => {
  const allRequests = db.getAllRequests();
  const disputes = allRequests.filter(r => r.status === 'DISPUTE').map(req => {
    const client = db.findUserById(req.clientId);
    const provider = db.findProviderById(req.providerId);
    const latestQuote = db.findLatestQuote(req.id);
    const messages = db.findMessagesByRequestId(req.id);
    return {
      request: req,
      client,
      provider,
      latestQuote,
      messages
    };
  });
  res.json(disputes);
});

apiRouter.post('/admin/disputes/:id/resolve', authMiddleware, roleGuard(['ADMIN']), (req: AuthenticatedRequest, res: Response) => {
  const admin = req.user!;
  const { resolutionAction, notes } = req.body; // resolutionAction: 'REFUND_CLIENT' | 'PAY_PROVIDER' | 'DISMISS'

  const request = db.findRequestById(req.params.id);
  if (!request) return res.status(404).json({ error: 'Demande de litige introuvable.' });

  const newStatus = resolutionAction === 'DISMISS' ? 'CANCELLED' : 'CLOSED_BY_CLIENT';
  const closedTimestamp = new Date().toISOString();
  db.updateRequest(request.id, {
    status: newStatus,
    completedAt: closedTimestamp,
    closedAt: closedTimestamp
  });

  // Log audit
  db.saveAuditLog({
    id: `audit_${Date.now()}`,
    adminId: admin.id,
    adminName: admin.fullName,
    action: `DISPUTE_RESOLVED_${resolutionAction}`,
    targetId: request.id,
    targetType: 'SERVICE_REQUEST',
    metadata: { notes, resolutionAction },
    createdAt: new Date().toISOString()
  });

  kafka.publishEvent('lmaw9af.disputes.resolved', {
    requestId: request.id,
    adminId: admin.id,
    resolutionAction
  });

  res.json({ message: 'Litige résolu et clôturé par l\'administration.', request: db.findRequestById(request.id) });
});

apiRouter.get('/admin/reviews', authMiddleware, roleGuard(['ADMIN']), (req, res) => {
  const reviews = db.getAllReviews().map(r => {
    const provider = db.findProviderById(r.providerId);
    return { ...r, providerName: provider?.publicName || 'Artisan' };
  });
  res.json(reviews);
});

apiRouter.patch('/admin/reviews/:id/moderate', authMiddleware, roleGuard(['ADMIN']), (req: AuthenticatedRequest, res: Response) => {
  const admin = req.user!;
  const { moderationStatus } = req.body; // 'APPROVED' | 'FLAGGED'

  const updated = db.updateReview(req.params.id, { moderationStatus });
  if (!updated) return res.status(404).json({ error: 'Avis introuvable.' });

  db.saveAuditLog({
    id: `audit_${Date.now()}`,
    adminId: admin.id,
    adminName: admin.fullName,
    action: `REVIEW_MODERATED_${moderationStatus}`,
    targetId: updated.id,
    targetType: 'REVIEW',
    createdAt: new Date().toISOString()
  });

  res.json({ message: `Avis ${moderationStatus === 'APPROVED' ? 'approuvé' : 'masqué'}.`, review: updated });
});

apiRouter.get('/admin/verifications', authMiddleware, roleGuard(['ADMIN']), (req, res) => {
  const pending = db.getAllPendingProviders();
  res.json(pending);
});

apiRouter.post('/admin/verifications/:id/decision', authMiddleware, roleGuard(['ADMIN']), (req: AuthenticatedRequest, res: Response) => {
  const admin = req.user!;
  const { decision, reason } = req.body; // decision: 'APPROVED' | 'REJECTED'

  const provider = db.findProviderById(req.params.id);
  if (!provider) return res.status(404).json({ error: 'Prestataire introuvable.' });

  if (decision === 'APPROVED') {
    db.updateProviderProfile(provider.id, {
      verificationStatus: 'APPROVED',
      verifiedAt: new Date().toISOString()
    });
  } else {
    db.updateProviderProfile(provider.id, {
      verificationStatus: 'REJECTED',
      verificationNotes: reason || 'Justificatifs incomplets ou non lisibles'
    });
  }

  // Audit log immuable
  const log: AdminAuditLog = {
    id: `audit_${Date.now()}`,
    adminId: admin.id,
    adminName: admin.fullName,
    action: `PROVIDER_VERIFICATION_${decision}`,
    targetId: provider.id,
    targetType: 'PROVIDER_PROFILE',
    metadata: { reason },
    createdAt: new Date().toISOString()
  };
  db.saveAuditLog(log);

  // Kafka
  kafka.publishEvent('lmaw9af.providers.verified', {
    providerId: provider.id,
    adminId: admin.id,
    decision
  });

  res.json({ message: `Dossier ${decision === 'APPROVED' ? 'validé avec succès' : 'refusé'}.`, provider });
});

apiRouter.get('/admin/audit-logs', authMiddleware, roleGuard(['ADMIN']), (req, res) => {
  res.json(db.getAllAuditLogs());
});

// -----------------------------------------------------------------------------
// HELPER: RÈGLE STRICTE DE MASQUAGE DE L'ADRESSE (Vie Privée)
// -----------------------------------------------------------------------------
function toPublicProvider(
  provider: ProviderProfile,
  latitude: number,
  longitude: number,
): Partial<ProviderProfile> {
  return {
    id: provider.id,
    userId: provider.userId,
    publicName: provider.publicName,
    avatarUrl: provider.avatarUrl,
    bio: provider.bio,
    trades: provider.trades,
    casablancaDistrict: provider.casablancaDistrict,
    latitude,
    longitude,
    verificationStatus: provider.verificationStatus,
    averageRating: provider.averageRating,
    reviewsCount: provider.reviewsCount,
    isAvailable: provider.isAvailable,
    indicativeHourlyRate: provider.indicativeHourlyRate,
    experienceYears: provider.experienceYears,
    languages: provider.languages,
    portfolio: provider.portfolio,
  };
}

function buildTripEstimate(
  request: ServiceRequest,
  provider: any,
  roadRoute: Awaited<ReturnType<typeof OsmRoutingService.getDrivingRoute>> = null,
) {
  const routeProvider = { ...provider, ...getProviderRoutingPosition(provider) };
  const crowDistanceKm = GeoService.calculateDistanceKm(
    request.latitude,
    request.longitude,
    routeProvider.latitude,
    routeProvider.longitude,
  );
  const recommendation = QuoteRecommendationService.recommend(
    request,
    routeProvider,
    db.getAllRequests(),
    db.getAllProviders(),
    db.getAllQuotes(),
    roadRoute
      ? {
          drivingDistanceKm: roadRoute.distanceKm,
          durationMinutes: roadRoute.durationMinutes,
        }
      : null,
  );
  return {
    crowDistanceKm,
    drivingDistanceKm: request.displacementMode === 'NO_TRAVEL'
      ? 0
      : roadRoute?.distanceKm ?? recommendation.drivingDistanceKm,
    durationMinutes: request.displacementMode === 'NO_TRAVEL'
      ? 0
      : roadRoute?.durationMinutes ?? recommendation.estimatedTravelMinutes,
    suggestedTravelCostMad: recommendation.travelPrice,
    recommendedWorkDuration: recommendation.estimatedDuration,
    routePoints: roadRoute?.points,
    routeSource: roadRoute ? 'OPENSTREETMAP' as const : 'ESTIMATE' as const,
  };
}

function getRequestRoadRoute(request: ServiceRequest, provider: any) {
  if (request.displacementMode === 'NO_TRAVEL') return Promise.resolve(null);
  const providerPosition = getProviderRoutingPosition(provider);
  const origin = request.displacementMode === 'MODE_B_PROVIDER_MOVES'
    ? providerPosition
    : { latitude: request.latitude, longitude: request.longitude };
  const destination = request.displacementMode === 'MODE_B_PROVIDER_MOVES'
    ? { latitude: request.latitude, longitude: request.longitude }
    : providerPosition;
  return OsmRoutingService.getDrivingRoute(
    origin.latitude,
    origin.longitude,
    destination.latitude,
    destination.longitude,
  );
}

function getProviderRoutingPosition(provider: ProviderProfile): {
  latitude: number;
  longitude: number;
} {
  const lastLocation = db.findProviderLocation(provider.id);
  const capturedAt = lastLocation ? new Date(lastLocation.capturedAt).getTime() : NaN;
  const locationAge = Date.now() - capturedAt;
  if (lastLocation && Number.isFinite(capturedAt) && locationAge >= 0 && locationAge <= 2 * 60 * 60 * 1000) {
    return { latitude: lastLocation.latitude, longitude: lastLocation.longitude };
  }
  return { latitude: provider.latitude, longitude: provider.longitude };
}

function getProviderRequestCounts(providerId: string) {
  const resolvedStatuses = new Set(['CLOSED_BY_CLIENT', 'CANCELLED', 'DISPUTE']);
  const requests = db.findRequestsByProviderId(providerId);
  return {
    openRequestsCount: requests.filter((request) => !resolvedStatuses.has(request.status)).length,
    closedRequestsCount: requests.filter((request) => resolvedStatuses.has(request.status)).length,
  };
}

function canAccessRequest(user: AuthenticatedRequest['user'], request: ServiceRequest): boolean {
  if (!user) return false;
  if (user.role === 'ADMIN') return true;
  if (request.clientId === user.id) return true;
  return user.role === 'PROVIDER' && db.findProviderByUserId(user.id)?.id === request.providerId;
}

function sanitizeRequestAddress(req: ServiceRequest, viewer: any): ServiceRequest {
  const unlockedStatuses = ['ACCEPTED', 'IN_PROGRESS', 'COMPLETED_BY_PROVIDER', 'CLOSED_BY_CLIENT'];
  const canSeeExactLocation =
    unlockedStatuses.includes(req.status) ||
    viewer?.id === req.clientId ||
    viewer?.role === 'ADMIN';

  // New requests expose only the client-selected intervention point.
  if (req.incidentAddress) return req;

  // Si le devis n'est pas encore accepté, on masque l'adresse exacte pour préserver la vie privée
  if (!canSeeExactLocation) {
    const blurred = GeoService.blurCoordinates(req.latitude, req.longitude);
    return {
      ...req,
      latitude: blurred.lat,
      longitude: blurred.lon,
      exactAddress: `[Adresse masquée - Révélée après acceptation du devis. Secteur: ${req.casablancaDistrict}]`
    };
  }
  return req;
}

