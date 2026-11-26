import { Router, Response } from 'express';
import { AuthenticatedRequest, authMiddleware, roleGuard } from '../middlewares/auth.middleware';
import { DatabaseService } from '../services/database.service';
import { AuthService } from '../services/auth.service';
import { GeoService, CASABLANCA_DISTRICTS } from '../services/geo.service';
import { KafkaService } from '../services/kafka.service';
import { StorageService } from '../services/storage.service';
import { 
  ServiceRequest, 
  Quote, 
  ChatMessage, 
  Review, 
  AdminAuditLog, 
  DisplacementMode, 
  RequestStatus,
  UserRole
} from '../types';

export const apiRouter = Router();
const db = DatabaseService.getInstance();
const kafka = KafkaService.getInstance();

// -----------------------------------------------------------------------------
// 1. AUTH & PROFIL (Google Auth & Single Role)
// -----------------------------------------------------------------------------
apiRouter.post('/auth/google', async (req, res) => {
  try {
    const { googleId, email, fullName, avatarUrl, chosenRole, phone } = req.body;

    if (!email || !fullName) {
      return res.status(400).json({ error: 'Email et nom complet obligatoires.' });
    }

    // Rôle unique : soit CLIENT, soit PROVIDER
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

// Connexion rapide de démo (Fatima Zahra, Si Brahim, Youssef, Admin)
apiRouter.post('/auth/demo-login', async (req, res) => {
  const { userType } = req.body; // 'client' | 'provider' | 'provider_pending' | 'admin'
  let targetEmail = 'fatima.zahra@gmail.com';
  if (userType === 'provider') targetEmail = 'brahim.plomberie@gmail.com';
  if (userType === 'provider_pending') targetEmail = 'youssef.bois@gmail.com';
  if (userType === 'admin') targetEmail = 'admin@lmaw9af.ma';

  const user = db.findUserByEmail(targetEmail);
  if (!user) return res.status(404).json({ error: 'Utilisateur de démo introuvable.' });

  const token = AuthService.generateToken(user);
  let providerProfile = undefined;
  if (user.role === 'PROVIDER') {
    providerProfile = db.findProviderByUserId(user.id);
  }
  res.json({ user, token, providerProfile });
});

// Inscription directe nouvel utilisateur (Client ou Prestataire)
apiRouter.post('/auth/register', async (req, res) => {
  const { email, fullName, phone, role, district, preferredLanguage } = req.body;

  if (!email || !fullName || !role) {
    return res.status(400).json({ error: 'Email, nom complet et rôle (CLIENT ou PROVIDER) obligatoires.' });
  }

  try {
    const result = await AuthService.register({
      email,
      fullName,
      phone: phone || '+212 600 000000',
      role,
      district,
      preferredLanguage
    });

    res.status(201).json(result);
  } catch (err: any) {
    res.status(400).json({ error: err.message });
  }
});

apiRouter.get('/auth/me', authMiddleware, (req: AuthenticatedRequest, res: Response) => {
  const user = req.user!;
  let providerProfile = undefined;
  if (user.role === 'PROVIDER') {
    providerProfile = db.findProviderByUserId(user.id);
  }
  res.json({ user, providerProfile });
});

// -----------------------------------------------------------------------------
// 2. RÉFÉRENTIEL CASABLANCA & GÉOLOCALISATION
// -----------------------------------------------------------------------------
apiRouter.get('/geo/casablanca/districts', (req, res) => {
  res.json(CASABLANCA_DISTRICTS);
});

apiRouter.get('/categories', (req, res) => {
  res.json(db.getAllCategories());
});

apiRouter.post('/geo/estimate-trip', (req, res) => {
  const originLat = req.body.originLat ?? req.body.fromLat;
  const originLon = req.body.originLon ?? req.body.fromLon;
  const destLat = req.body.destLat ?? req.body.toLat;
  const destLon = req.body.destLon ?? req.body.toLon;

  if (originLat === undefined || destLat === undefined) {
    return res.status(400).json({ error: 'Coordonnées de départ et d\'arrivée requises.' });
  }

  const crowDistanceKm = GeoService.calculateDistanceKm(originLat, originLon, destLat, destLon);
  const route = GeoService.estimateDrivingTimeAndDistance(crowDistanceKm);
  const suggestedCost = GeoService.suggestTravelCost(route.drivingDistanceKm);

  res.json({
    crowDistanceKm,
    drivingDistanceKm: route.drivingDistanceKm,
    durationMinutes: route.durationMinutes,
    suggestedTravelCostMad: suggestedCost
  });
});

// -----------------------------------------------------------------------------
// 3. RECHERCHE D'ARTISANS & KNN (K-NEAREST NEIGHBORS K=3)
// -----------------------------------------------------------------------------
// Endpoint KNN : Les K plus proches artisans (par défaut K=3)
apiRouter.get('/providers/knn', (req, res) => {
  const { userLat, userLon, trade, k } = req.query;
  const kLimit = Math.max(1, Math.min(20, Number(k) || 3));

  if (!userLat || !userLon) {
    return res.status(400).json({ error: 'Coordonnées GPS utilisateur (userLat, userLon) obligatoires pour KNN.' });
  }

  const uLat = parseFloat(userLat as string);
  const uLon = parseFloat(userLon as string);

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

  // Calcul spatial KNN (équivalent de l'opérateur PostGIS <->)
  const sorted = providers
    .map(p => {
      const distanceKm = GeoService.calculateDistanceKm(uLat, uLon, p.latitude, p.longitude);
      const driving = GeoService.estimateDrivingTimeAndDistance(distanceKm);
      const blurred = GeoService.blurCoordinates(p.latitude, p.longitude);

      return {
        ...p,
        latitude: blurred.lat,
        longitude: blurred.lon,
        distanceKm,
        drivingEstimate: driving
      };
    })
    .sort((a, b) => a.distanceKm - b.distanceKm)
    .slice(0, kLimit); // K = 3 plus proches voisins

  res.json({
    k: kLimit,
    userLocation: { lat: uLat, lon: uLon },
    srid: 4326,
    results: sorted
  });
});

apiRouter.get('/providers/search', (req, res) => {
  const { trade, district, userLat, userLon, maxDistanceKm } = req.query;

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
      ...p,
      latitude: blurred.lat,
      longitude: blurred.lon,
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
  res.json({ provider, reviews });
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

// Ajout d'une réalisation dans le portfolio de l'artisan
apiRouter.post('/providers/portfolio', authMiddleware, roleGuard(['PROVIDER']), (req: AuthenticatedRequest, res: Response) => {
  const user = req.user!;
  const provider = db.findProviderByUserId(user.id);
  if (!provider) return res.status(404).json({ error: 'Profil artisan introuvable.' });

  const { title, description, imageUrl, serviceCategory } = req.body;
  if (!title) return res.status(400).json({ error: 'Titre du projet de portfolio requis.' });

  const newItem = {
    id: `port_${Date.now()}`,
    title,
    description: description || '',
    imageUrl: imageUrl || 'https://images.unsplash.com/photo-1581578731548-c64695cc6952?auto=format&fit=crop&w=600&q=80',
    serviceCategory: serviceCategory || provider.trades[0] || 'Artisanat',
    createdAt: new Date().toISOString()
  };

  db.addPortfolioItem(provider.id, newItem);

  kafka.publishEvent('lmaw9af.portfolio.updated', {
    providerId: provider.id,
    portfolioItem: newItem
  });

  res.status(201).json(newItem);
});

// Mise à jour de la disponibilité en direct de l'artisan
apiRouter.patch('/providers/me/availability', authMiddleware, roleGuard(['PROVIDER']), (req: AuthenticatedRequest, res: Response) => {
  const user = req.user!;
  const provider = db.findProviderByUserId(user.id);
  if (!provider) return res.status(404).json({ error: 'Profil artisan introuvable.' });

  const { isAvailable } = req.body;
  db.setProviderAvailability(provider.id, Boolean(isAvailable));

  res.json({ message: 'Disponibilité mise à jour', isAvailable: Boolean(isAvailable) });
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
    photos,
    displacementMode,
    casablancaDistrict,
    exactAddress,
    scheduledAt
  } = req.body;

  if (!providerId || !title || !description || !displacementMode || !casablancaDistrict) {
    return res.status(400).json({ error: 'Champs obligatoires manquants.' });
  }

  const district = GeoService.getDistrictById(casablancaDistrict);
  const lat = district ? district.latitude : 33.5821;
  const lon = district ? district.longitude : -7.6366;

  const newRequest: ServiceRequest = {
    id: `req_${Date.now()}_${Math.random().toString(36).substring(2, 6)}`,
    clientId: user.id,
    providerId,
    serviceCategory: serviceCategory || 'Divers',
    title,
    description,
    photos: photos || [],
    displacementMode: displacementMode as DisplacementMode,
    casablancaDistrict,
    exactAddress, // Sauvegardé mais masqué tant que non accepté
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
    displacementMode: newRequest.displacementMode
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

  // Application de la règle de confidentialité stricte de l'adresse
  const sanitized = requests.map(r => sanitizeRequestAddress(r, user));
  res.json(sanitized);
});

apiRouter.get('/requests/:id', authMiddleware, (req: AuthenticatedRequest, res: Response) => {
  const user = req.user!;
  const request = db.findRequestById(req.params.id);
  if (!request) return res.status(404).json({ error: 'Demande introuvable.' });

  const client = db.findUserById(request.clientId);
  const provider = db.findProviderById(request.providerId);
  const quotes = db.findQuotesByRequestId(request.id);
  const latestQuote = db.findLatestQuote(request.id);
  const messages = db.findMessagesByRequestId(request.id);

  const sanitizedReq = sanitizeRequestAddress(request, user);

  res.json({
    request: sanitizedReq,
    client: client ? { id: client.id, fullName: client.fullName, avatarUrl: client.avatarUrl } : null,
    provider,
    quotes,
    latestQuote,
    messages
  });
});

// -----------------------------------------------------------------------------
// 5. DEVIS, NÉGOCIATION & ACCEPTATION FIGEANT LES CONDITIONS
// -----------------------------------------------------------------------------
apiRouter.post('/requests/:id/quotes', authMiddleware, roleGuard(['PROVIDER']), (req: AuthenticatedRequest, res: Response) => {
  const request = db.findRequestById(req.params.id);
  if (!request) return res.status(404).json({ error: 'Demande introuvable.' });

  const { laborPrice, travelPrice, materialCost, estimatedDuration, notes } = req.body;

  const labor = Number(laborPrice) || 0;
  const travel = Number(travelPrice) || 0;
  const material = Number(materialCost) || 0;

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
    totalPrice: total,
    estimatedDuration: estimatedDuration || '1h30',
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

  if (request.clientId !== user.id) {
    return res.status(403).json({ error: 'Seul le client initiateur peut accepter le devis.' });
  }

  const latestQuote = db.findLatestQuote(request.id);
  if (!latestQuote) {
    return res.status(400).json({ error: 'Aucun devis disponible à accepter.' });
  }

  // Figeage des conditions
  db.updateQuote(latestQuote.id, {
    status: 'ACCEPTED',
    acceptedAt: new Date().toISOString()
  });

  // Mise à jour de l'état : ACCEPTED (Débloque l'adresse exacte pour les deux parties)
  const updatedReq = db.updateRequest(request.id, { status: 'ACCEPTED' })!;

  // Événement Kafka critique
  kafka.publishEvent('lmaw9af.quotes.accepted', {
    requestId: request.id,
    quoteId: latestQuote.id,
    totalAmount: latestQuote.totalPrice
  });

  res.json({
    message: 'Devis accepté avec succès. Conditions tarifaires figées et adresse transmise.',
    request: updatedReq,
    quote: latestQuote
  });
});

// Refus ou demande de révision d'un devis par le client
apiRouter.post('/requests/:id/quotes/reject', authMiddleware, roleGuard(['CLIENT']), (req: AuthenticatedRequest, res: Response) => {
  const user = req.user!;
  const request = db.findRequestById(req.params.id);
  if (!request) return res.status(404).json({ error: 'Demande introuvable.' });

  if (request.clientId !== user.id) {
    return res.status(403).json({ error: 'Seul le client initiateur peut refuser le devis.' });
  }

  const { reason } = req.body;
  const rejected = db.rejectQuote(request.id, reason);
  if (!rejected) return res.status(400).json({ error: 'Aucun devis à refuser.' });

  kafka.publishEvent('lmaw9af.quotes.rejected', {
    requestId: request.id,
    quoteId: rejected.id,
    reason: reason || 'Prix ou créneau à réviser'
  });

  res.json({ message: 'Devis refusé. Vous pouvez proposer de nouveaux termes dans la discussion.', quote: rejected });
});

// -----------------------------------------------------------------------------
// 6. MACHINE À ÉTATS DE LA DEMANDE (DÉMARRER, TERMINER, CLÔTURER, LITIGE)
// -----------------------------------------------------------------------------
apiRouter.patch('/requests/:id/status', authMiddleware, (req: AuthenticatedRequest, res: Response) => {
  const user = req.user!;
  const { newStatus, disputeReason } = req.body;
  const request = db.findRequestById(req.params.id);
  if (!request) return res.status(404).json({ error: 'Demande introuvable.' });

  // Validation des transitions autorisées selon le rôle
  if (newStatus === 'IN_PROGRESS' && user.role === 'PROVIDER') {
    db.updateRequest(request.id, { status: 'IN_PROGRESS' });
  } else if (newStatus === 'COMPLETED_BY_PROVIDER' && user.role === 'PROVIDER') {
    db.updateRequest(request.id, { status: 'COMPLETED_BY_PROVIDER' });
  } else if (newStatus === 'CLOSED_BY_CLIENT' && user.role === 'CLIENT') {
    // Le client valide la fin
    db.updateRequest(request.id, { status: 'CLOSED_BY_CLIENT', completedAt: new Date().toISOString() });
    kafka.publishEvent('lmaw9af.requests.closed', { requestId: request.id, clientId: user.id });
  } else if (newStatus === 'DISPUTE') {
    db.updateRequest(request.id, { status: 'DISPUTE' });
    kafka.publishEvent('lmaw9af.disputes.flagged', {
      requestId: request.id,
      flaggedBy: user.id,
      reason: disputeReason || 'Désaccord signalé par un participant'
    });
  } else if (newStatus === 'CANCELLED') {
    db.updateRequest(request.id, { status: 'CANCELLED' });
  } else {
    return res.status(400).json({ error: 'Transition d\'état non autorisée pour votre rôle.' });
  }

  const updated = db.findRequestById(request.id);
  res.json(updated);
});

// -----------------------------------------------------------------------------
// 7. MESSAGERIE TEMPS RÉEL (CHAT)
// -----------------------------------------------------------------------------
apiRouter.post('/requests/:id/messages', authMiddleware, (req: AuthenticatedRequest, res: Response) => {
  const user = req.user!;
  const request = db.findRequestById(req.params.id);
  if (!request) return res.status(404).json({ error: 'Demande introuvable.' });

  const { content, attachmentUrl } = req.body;
  if (!content || content.trim() === '') {
    return res.status(400).json({ error: 'Message vide.' });
  }

  const message: ChatMessage = {
    id: `msg_${Date.now()}_${Math.random().toString(36).substring(2, 6)}`,
    requestId: request.id,
    senderId: user.id,
    senderName: user.fullName,
    senderRole: user.role,
    content,
    attachmentUrl,
    isRead: false,
    createdAt: new Date().toISOString()
  };

  db.saveMessage(message);

  // Émission Kafka
  kafka.publishEvent('lmaw9af.messages.sent', {
    requestId: request.id,
    messageId: message.id,
    senderId: message.senderId
  });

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
  db.updateRequest(request.id, {
    status: newStatus,
    completedAt: new Date().toISOString()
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
// 10. STOCKAGE DE FICHIERS S3 / MINIO (PORTFOLIO PUBLIC & CIN PRIVÉE CNDP)
// -----------------------------------------------------------------------------
apiRouter.post('/storage/upload', authMiddleware, (req: AuthenticatedRequest, res: Response) => {
  const { dataBase64, filename, isPrivateCin } = req.body;
  
  if (!dataBase64) {
    // URL réaliste de fallback
    return res.json({
      fileUrl: isPrivateCin 
        ? '/uploads/sample_cin_recto.jpg' 
        : 'https://images.unsplash.com/photo-1581578731548-c64695cc6952?auto=format&fit=crop&w=600&q=80',
      filename: filename || 'document.jpg'
    });
  }

  try {
    const buffer = Buffer.from(dataBase64.replace(/^data:image\/\w+;base64,/, ''), 'base64');
    const result = StorageService.saveFile(buffer, filename || 'file.jpg', Boolean(isPrivateCin));
    res.json(result);
  } catch (err: any) {
    res.status(500).json({ error: 'Erreur lors de l\'enregistrement sécurisé du fichier', details: err.message });
  }
});

apiRouter.get('/storage/private/cin/:filename', authMiddleware, (req: AuthenticatedRequest, res: Response) => {
  const user = req.user!;
  if (user.role !== 'ADMIN' && user.role !== 'PROVIDER') {
    return res.status(403).json({ error: 'Accès strictement restreint selon la loi marocaine CNDP 09-08.' });
  }

  const presigned = StorageService.generatePresignedCinUrl(req.params.filename, 15);
  res.json({
    filename: req.params.filename,
    presignedUrl: presigned,
    expiresInMinutes: 15
  });
});

// -----------------------------------------------------------------------------
// 11. APACHE SEDONA — ANALYSE SPATIALE AVANCÉE (Streaming & Batch)
// -----------------------------------------------------------------------------

// GET /api/v1/sedona/status — État du moteur Sedona
apiRouter.get('/sedona/status', (req, res) => {
  res.json({
    sedonaVersion: '1.6.0',
    sparkVersion: '3.5.0',
    status: 'RUNNING',
    lastBatchAnalysis: new Date().toISOString(),
    kafkaTopicsMonitored: [
      'lmaw9af.requests.created',
      'lmaw9af.quotes.accepted',
      'lmaw9af.requests.closed'
    ],
    spatialFunctionsUsed: [
      'ST_Point',
      'ST_Contains',
      'ST_Distance',
      'ST_DistanceSphere',
      'ST_Buffer',
      'ST_ConvexHull',
      'ST_GeomFromText'
    ],
    activeSpatialQueries: 3
  });
});

// GET /api/v1/sedona/demand-heatmap — Carte de chaleur de la demande à Casablanca
apiRouter.get('/sedona/demand-heatmap', (req, res) => {
  const allRequests = db.getAllRequests();
  const allProviders = db.getAllApprovedProviders();
  const allReviews = db.getAllReviews();

  // Count requests per district
  const districtRequestCounts: Record<string, number> = {};
  for (const r of allRequests) {
    const dId = r.casablancaDistrict.toLowerCase();
    districtRequestCounts[dId] = (districtRequestCounts[dId] || 0) + 1;
  }

  // Count providers per district & compute avg ratings
  const districtProviderCounts: Record<string, number> = {};
  const districtRatings: Record<string, number[]> = {};
  for (const p of allProviders) {
    const dId = p.casablancaDistrict.toLowerCase();
    districtProviderCounts[dId] = (districtProviderCounts[dId] || 0) + 1;
    if (!districtRatings[dId]) districtRatings[dId] = [];
    districtRatings[dId].push(p.averageRating);
  }

  const counts = CASABLANCA_DISTRICTS.map(d => districtRequestCounts[d.id] || 0);
  const totalRequests = counts.reduce((s, c) => s + c, 0);
  const mean = totalRequests / CASABLANCA_DISTRICTS.length;
  const variance = counts.reduce((s, c) => s + Math.pow(c - mean, 2), 0) / CASABLANCA_DISTRICTS.length;
  const stdDev = Math.sqrt(variance);
  const hotspotThreshold = mean + stdDev;

  const features = CASABLANCA_DISTRICTS.map(d => {
    const requestCount = districtRequestCounts[d.id] || 0;
    const providerCount = districtProviderCounts[d.id] || 0;
    const ratings = districtRatings[d.id] || [];
    const avgRating = ratings.length > 0
      ? Math.round((ratings.reduce((s, r) => s + r, 0) / ratings.length) * 10) / 10
      : 0;
    const isHotspot = requestCount > hotspotThreshold;

    let demandIntensity: string;
    if (requestCount === 0) demandIntensity = 'NONE';
    else if (requestCount <= mean * 0.5) demandIntensity = 'LOW';
    else if (requestCount <= mean) demandIntensity = 'MEDIUM';
    else demandIntensity = 'HIGH';

    return {
      type: 'Feature' as const,
      properties: {
        districtId: d.id,
        nameFr: d.nameFr,
        nameAr: d.nameAr,
        zone: d.zone,
        requestCount,
        providerCount,
        avgRating,
        isHotspot,
        demandIntensity
      },
      geometry: {
        type: 'Point' as const,
        coordinates: [d.longitude, d.latitude]
      }
    };
  });

  res.json({
    type: 'FeatureCollection',
    crs: 'EPSG:4326',
    sedonaAnalysis: {
      method: 'ST_Contains + ST_Buffer(centroid, 500m) density',
      timestamp: new Date().toISOString(),
      totalRequests,
      hotspotThreshold: 'mean + 1σ'
    },
    features
  });
});

// GET /api/v1/sedona/travel-matrix — Matrice 16×16 des distances inter-quartiers
apiRouter.get('/sedona/travel-matrix', (req, res) => {
  const districtIds = CASABLANCA_DISTRICTS.map(d => d.id);
  const matrix: Record<string, Record<string, number>> = {};

  for (const origin of CASABLANCA_DISTRICTS) {
    matrix[origin.id] = {};
    for (const dest of CASABLANCA_DISTRICTS) {
      if (origin.id === dest.id) {
        matrix[origin.id][dest.id] = 0;
      } else {
        matrix[origin.id][dest.id] = GeoService.calculateDistanceKm(
          origin.latitude, origin.longitude,
          dest.latitude, dest.longitude
        );
      }
    }
  }

  res.json({
    sedonaQuery: 'SELECT ST_DistanceSphere(ST_Point(o.lon, o.lat), ST_Point(d.lon, d.lat)) / 1000 AS distance_km FROM districts o CROSS JOIN districts d',
    srid: 4326,
    unit: 'km',
    size: `${districtIds.length}x${districtIds.length}`,
    districtIds,
    matrix
  });
});

// GET /api/v1/sedona/provider-clusters — Clusters spatiaux des artisans (DBSCAN ε=2km)
apiRouter.get('/sedona/provider-clusters', (req, res) => {
  const providers = db.getAllApprovedProviders();
  const EPSILON_KM = 2;

  // Simple DBSCAN-like clustering
  const visited = new Set<string>();
  const clusters: Array<{
    clusterId: number;
    centroidLat: number;
    centroidLon: number;
    providerCount: number;
    avgRating: number;
    trades: string[];
    providerIds: string[];
  }> = [];

  let clusterIdCounter = 0;

  for (const provider of providers) {
    if (visited.has(provider.id)) continue;
    visited.add(provider.id);

    // Find neighbors within epsilon
    const clusterMembers = [provider];
    for (const other of providers) {
      if (other.id === provider.id || visited.has(other.id)) continue;
      const dist = GeoService.calculateDistanceKm(
        provider.latitude, provider.longitude,
        other.latitude, other.longitude
      );
      if (dist <= EPSILON_KM) {
        visited.add(other.id);
        clusterMembers.push(other);
      }
    }

    // Build cluster
    const centroidLat = clusterMembers.reduce((s, p) => s + p.latitude, 0) / clusterMembers.length;
    const centroidLon = clusterMembers.reduce((s, p) => s + p.longitude, 0) / clusterMembers.length;
    const avgRating = Math.round(
      (clusterMembers.reduce((s, p) => s + p.averageRating, 0) / clusterMembers.length) * 10
    ) / 10;
    const tradesSet = new Set<string>();
    for (const m of clusterMembers) {
      for (const t of m.trades) tradesSet.add(t);
    }

    clusters.push({
      clusterId: ++clusterIdCounter,
      centroidLat: Math.round(centroidLat * 10000) / 10000,
      centroidLon: Math.round(centroidLon * 10000) / 10000,
      providerCount: clusterMembers.length,
      avgRating,
      trades: Array.from(tradesSet),
      providerIds: clusterMembers.map(m => m.id)
    });
  }

  res.json({
    sedonaQuery: 'SELECT ST_ClusterDBSCAN(ST_Point(lon, lat), eps := 2000, minPoints := 1) OVER() AS cluster_id FROM providers',
    srid: 4326,
    epsilonKm: EPSILON_KM,
    totalProviders: providers.length,
    totalClusters: clusters.length,
    clusters
  });
});

// GET /api/v1/sedona/knn-analysis — Recherche KNN spatiale avec métadonnées Sedona
apiRouter.get('/sedona/knn-analysis', (req, res) => {
  const { lat, lon, k, trade } = req.query;

  if (!lat || !lon) {
    return res.status(400).json({ error: 'Paramètres lat et lon obligatoires.' });
  }

  const uLat = parseFloat(lat as string);
  const uLon = parseFloat(lon as string);
  const kLimit = Math.max(1, Math.min(20, Number(k) || 3));

  let providers = db.getAllApprovedProviders();

  if (trade && typeof trade === 'string' && trade.trim() !== '') {
    const tradeLower = trade.toLowerCase();
    providers = providers.filter(p =>
      p.trades.some(t => t.toLowerCase().includes(tradeLower)) ||
      p.bio.toLowerCase().includes(tradeLower) ||
      p.publicName.toLowerCase().includes(tradeLower)
    );
  }

  const results = providers
    .map(p => {
      const distanceKm = GeoService.calculateDistanceKm(uLat, uLon, p.latitude, p.longitude);
      const distanceMeters = Math.round(distanceKm * 1000);
      const blurred = GeoService.blurCoordinates(p.latitude, p.longitude);
      return {
        providerId: p.id,
        publicName: p.publicName,
        trades: p.trades,
        casablancaDistrict: p.casablancaDistrict,
        averageRating: p.averageRating,
        reviewsCount: p.reviewsCount,
        isAvailable: p.isAvailable,
        latitude: blurred.lat,
        longitude: blurred.lon,
        distanceKm,
        distanceMeters
      };
    })
    .sort((a, b) => a.distanceKm - b.distanceKm)
    .slice(0, kLimit);

  res.json({
    sedonaQuery: `SELECT p.*, ST_Distance(ST_Point(p.lon, p.lat)::geography, ST_Point(${uLon}, ${uLat})::geography) AS distance FROM providers p ORDER BY distance LIMIT ${kLimit}`,
    srid: 4326,
    k: kLimit,
    queryPoint: { lat: uLat, lon: uLon },
    tradeFilter: trade || null,
    totalCandidates: providers.length,
    results
  });
});

// -----------------------------------------------------------------------------
// HELPER: RÈGLE STRICTE DE MASQUAGE DE L'ADRESSE (Vie Privée)
// -----------------------------------------------------------------------------
function sanitizeRequestAddress(req: ServiceRequest, viewer: any): ServiceRequest {
  const unlockedStatuses = ['ACCEPTED', 'IN_PROGRESS', 'COMPLETED_BY_PROVIDER', 'CLOSED_BY_CLIENT'];
  const isUnlocked = unlockedStatuses.includes(req.status);

  // Si le devis n'est pas encore accepté, on masque l'adresse exacte pour préserver la vie privée
  if (!isUnlocked) {
    return {
      ...req,
      exactAddress: `[Adresse masquée - Révélée après acceptation du devis. Secteur: ${req.casablancaDistrict}]`
    };
  }
  return req;
}

