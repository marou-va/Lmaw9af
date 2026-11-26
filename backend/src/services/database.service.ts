import { 
  User, 
  ProviderProfile, 
  ServiceRequest, 
  Quote, 
  ChatMessage, 
  Review, 
  AdminAuditLog,
  VerificationStatus,
  PortfolioItem,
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

  private constructor() {
    this.seedCasablancaData();
  }

  public static getInstance(): DatabaseService {
    if (!DatabaseService.instance) {
      DatabaseService.instance = new DatabaseService();
    }
    return DatabaseService.instance;
  }

  // CATEGORIES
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
    return profile;
  }

  updateProviderProfile(id: string, updates: Partial<ProviderProfile>): ProviderProfile | undefined {
    const existing = this.providers.get(id);
    if (!existing) return undefined;
    const updated = { ...existing, ...updates };
    this.providers.set(id, updated);
    return updated;
  }

  addPortfolioItem(providerId: string, item: PortfolioItem): PortfolioItem | undefined {
    const provider = this.providers.get(providerId);
    if (!provider) return undefined;
    provider.portfolio = [item, ...provider.portfolio];
    this.providers.set(providerId, provider);
    return item;
  }

  setProviderAvailability(providerId: string, isAvailable: boolean): boolean {
    const provider = this.providers.get(providerId);
    if (!provider) return false;
    provider.isAvailable = isAvailable;
    this.providers.set(providerId, provider);
    return true;
  }

  getAllApprovedProviders(): ProviderProfile[] {
    // Seuls les profils validés apparaissent publiquement
    return Array.from(this.providers.values()).filter(p => p.verificationStatus === 'APPROVED');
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
    return updated;
  }

  // REQUESTS
  saveRequest(req: ServiceRequest): ServiceRequest {
    this.requests.set(req.id, req);
    return req;
  }

  findRequestById(id: string): ServiceRequest | undefined {
    return this.requests.get(id);
  }

  findRequestsByClientId(clientId: string): ServiceRequest[] {
    return Array.from(this.requests.values()).filter(r => r.clientId === clientId);
  }

  findRequestsByProviderId(providerId: string): ServiceRequest[] {
    return Array.from(this.requests.values()).filter(r => r.providerId === providerId);
  }

  updateRequest(id: string, updates: Partial<ServiceRequest>): ServiceRequest | undefined {
    const existing = this.requests.get(id);
    if (!existing) return undefined;
    const updated = { ...existing, ...updates, updatedAt: new Date().toISOString() };
    this.requests.set(id, updated);
    return updated;
  }

  // QUOTES
  saveQuote(quote: Quote): Quote {
    this.quotes.set(quote.id, quote);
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
    return updated;
  }

  rejectQuote(requestId: string, notes?: string): Quote | undefined {
    const latest = this.findLatestQuote(requestId);
    if (!latest) return undefined;
    latest.status = 'REJECTED';
    if (notes) latest.notes = notes;
    this.quotes.set(latest.id, latest);
    return latest;
  }

  // MESSAGES
  saveMessage(msg: ChatMessage): ChatMessage {
    this.messages.set(msg.id, msg);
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
    // Recalcul de la moyenne du prestataire
    const provReviews = Array.from(this.reviews.values()).filter(r => r.providerId === review.providerId);
    const avg = provReviews.reduce((sum, r) => sum + r.rating, 0) / provReviews.length;
    const provider = this.providers.get(review.providerId);
    if (provider) {
      provider.averageRating = Math.round(avg * 10) / 10;
      provider.reviewsCount = provReviews.length;
    }
    return review;
  }

  findReviewsByProviderId(providerId: string): Review[] {
    return Array.from(this.reviews.values()).filter(r => r.providerId === providerId);
  }

  // AUDIT LOGS
  saveAuditLog(log: AdminAuditLog): void {
    this.auditLogs.unshift(log);
  }

  getAllAuditLogs(): AdminAuditLog[] {
    return this.auditLogs;
  }

  // Données de démonstration réalistes pour Casablanca
  private seedCasablancaData() {
    // 0. Référentiel des catégories de métiers à Casablanca
    this.categories = [
      { id: 'plumbing', nameFr: 'Plomberie', nameAr: 'الترصيص الصحي (البلومبي)', iconName: 'Wrench' },
      { id: 'electricity', nameFr: 'Électricité', nameAr: 'الكهرباء المنزلية (التريسيان)', iconName: 'Zap' },
      { id: 'cleaning', nameFr: 'Ménage', nameAr: 'التنظيف والنظافة المنزلية', iconName: 'Sparkles' },
      { id: 'carpentry', nameFr: 'Menuiserie', nameAr: 'النجارة والأثاث', iconName: 'Hammer' },
      { id: 'painting', nameFr: 'Peinture', nameAr: 'الصباغة والديكور', iconName: 'Paintbrush' },
      { id: 'locksmith', nameFr: 'Serrurerie', nameAr: 'الأقفال والحدادة (السوارجية)', iconName: 'Key' },
      { id: 'ac_heating', nameFr: 'Climatisation', nameAr: 'التكييف والتبريد', iconName: 'Wind' },
      { id: 'masonry', nameFr: 'Maçonnerie', nameAr: 'البناء والزليج', iconName: 'Layers' }
    ];

    // 1. Admin Lmaw9af
    const adminUser: User = {
      id: 'usr_admin',
      email: 'admin@lmaw9af.ma',
      fullName: 'Superviseur Lmaw9af Casablanca',
      phone: '+212 522 000000',
      avatarUrl: 'https://images.unsplash.com/photo-1472099645785-5658abf4ff4e?auto=format&fit=crop&w=200&q=80',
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
      fullName: 'Fatima Zahra Benjelloun',
      phone: '+212 661 123456',
      avatarUrl: 'https://images.unsplash.com/photo-1544005313-94ddf0286df2?auto=format&fit=crop&w=200&q=80',
      role: 'CLIENT',
      status: 'ACTIVE',
      preferredLanguage: 'fr',
      createdAt: '2026-01-15T10:00:00Z',
      updatedAt: '2026-01-15T10:00:00Z'
    };
    this.users.set(clientUser.id, clientUser);

    // 3. Artisans Casablanca
    // Artisan 1 : Si Brahim - Plombier (Derb Sultan) - Validé
    const brahimUser: User = {
      id: 'usr_artisan_brahim',
      email: 'brahim.plomberie@gmail.com',
      fullName: 'Si Brahim El Idrissi',
      phone: '+212 662 987654',
      avatarUrl: 'https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?auto=format&fit=crop&w=200&q=80',
      role: 'PROVIDER',
      status: 'ACTIVE',
      preferredLanguage: 'ar',
      createdAt: '2026-02-01T09:00:00Z',
      updatedAt: '2026-02-01T09:00:00Z'
    };
    this.users.set(brahimUser.id, brahimUser);

    const brahimProfile: ProviderProfile = {
      id: 'prov_brahim',
      userId: brahimUser.id,
      publicName: 'Brahim Plomberie & Chauffage',
      avatarUrl: brahimUser.avatarUrl,
      bio: 'Artisan plombier expérimenté depuis 18 ans. Dépannage rapide à Casablanca, recherche de fuite, installation sanitaires et chauffe-eau.',
      trades: ['Plomberie', 'Sanitaire', 'Chauffe-eau'],
      casablancaDistrict: 'Derb Sultan',
      latitude: 33.5684,
      longitude: -7.6074,
      verificationStatus: 'APPROVED',
      cinNumber: 'BK123456',
      cinRectoUrl: '/uploads/sample_cin_recto.jpg',
      cinVersoUrl: '/uploads/sample_cin_verso.jpg',
      verifiedAt: '2026-02-02T11:00:00Z',
      averageRating: 4.9,
      reviewsCount: 28,
      isAvailable: true,
      indicativeHourlyRate: 150,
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
          description: 'Pose sécurisée avec vanne de sécurité et raccordement électrique conforme.',
          imageUrl: 'https://images.unsplash.com/photo-1504148455328-c376907d081c?auto=format&fit=crop&w=600&q=80',
          serviceCategory: 'Plomberie',
          createdAt: '2026-02-14T16:00:00Z'
        }
      ]
    };
    this.providers.set(brahimProfile.id, brahimProfile);

    // Artisan 2 : Karim - Électricien (Maârif) - Validé
    const karimUser: User = {
      id: 'usr_artisan_karim',
      email: 'karim.electricite@gmail.com',
      fullName: 'Karim Alami',
      phone: '+212 663 554433',
      avatarUrl: 'https://images.unsplash.com/photo-1500648767791-00dcc994a43e?auto=format&fit=crop&w=200&q=80',
      role: 'PROVIDER',
      status: 'ACTIVE',
      preferredLanguage: 'fr',
      createdAt: '2026-02-05T10:00:00Z',
      updatedAt: '2026-02-05T10:00:00Z'
    };
    this.users.set(karimUser.id, karimUser);

    const karimProfile: ProviderProfile = {
      id: 'prov_karim',
      userId: karimUser.id,
      publicName: 'Karim Électricité Pro',
      avatarUrl: karimUser.avatarUrl,
      bio: 'Électricien du bâtiment certifié. Tableaux électriques, disjoncteurs, éclairage LED, domotique et dépannage coupures d\'électricité.',
      trades: ['Électricité', 'Domotique', 'Climatisation'],
      casablancaDistrict: 'Maârif',
      latitude: 33.5821,
      longitude: -7.6366,
      verificationStatus: 'APPROVED',
      cinNumber: 'BE789012',
      cinRectoUrl: '/uploads/sample_cin_recto.jpg',
      cinVersoUrl: '/uploads/sample_cin_verso.jpg',
      verifiedAt: '2026-02-06T12:00:00Z',
      averageRating: 4.8,
      reviewsCount: 19,
      isAvailable: true,
      indicativeHourlyRate: 180,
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
    };
    this.providers.set(karimProfile.id, karimProfile);

    // Artisan 3 : Malika - Services Ménage & Entretien (Bourgogne) - Validé
    const malikaUser: User = {
      id: 'usr_artisan_malika',
      email: 'malika.menage@gmail.com',
      fullName: 'Lalla Malika Cherkaoui',
      phone: '+212 664 112233',
      avatarUrl: 'https://images.unsplash.com/photo-1573496359142-b8d87734a5a2?auto=format&fit=crop&w=200&q=80',
      role: 'PROVIDER',
      status: 'ACTIVE',
      preferredLanguage: 'ar',
      createdAt: '2026-02-10T08:00:00Z',
      updatedAt: '2026-02-10T08:00:00Z'
    };
    this.users.set(malikaUser.id, malikaUser);

    const malikaProfile: ProviderProfile = {
      id: 'prov_malika',
      userId: malikaUser.id,
      publicName: 'Malika Entretien & Ménage Résidentiel',
      avatarUrl: malikaUser.avatarUrl,
      bio: 'Professionnelle de l\'entretien à domicile, ménage régulier ou grand nettoyage après travaux. Sérieuse, discrète et ponctuelle.',
      trades: ['Ménage', 'Grand Nettoyage', 'Repassage'],
      casablancaDistrict: 'Bourgogne',
      latitude: 33.5975,
      longitude: -7.6438,
      verificationStatus: 'APPROVED',
      cinNumber: 'BF334455',
      cinRectoUrl: '/uploads/sample_cin_recto.jpg',
      cinVersoUrl: '/uploads/sample_cin_verso.jpg',
      verifiedAt: '2026-02-11T09:30:00Z',
      averageRating: 5.0,
      reviewsCount: 35,
      isAvailable: true,
      indicativeHourlyRate: 70,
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
    };
    this.providers.set(malikaProfile.id, malikaProfile);

    // Artisan 4 : Youssef - Menuisier (Hay Hassani) - EN ATTENTE DE VALIDATION
    const youssefUser: User = {
      id: 'usr_artisan_youssef',
      email: 'youssef.bois@gmail.com',
      fullName: 'Youssef Mansouri',
      phone: '+212 665 998877',
      avatarUrl: 'https://images.unsplash.com/photo-1506794778202-cad84cf45f1d?auto=format&fit=crop&w=200&q=80',
      role: 'PROVIDER',
      status: 'ACTIVE',
      preferredLanguage: 'fr',
      createdAt: '2026-02-25T14:00:00Z',
      updatedAt: '2026-02-25T14:00:00Z'
    };
    this.users.set(youssefUser.id, youssefUser);

    const youssefProfile: ProviderProfile = {
      id: 'prov_youssef',
      userId: youssefUser.id,
      publicName: 'Youssef Menuiserie & Placards',
      avatarUrl: youssefUser.avatarUrl,
      bio: 'Menuiserie moderne et traditionnelle, portes, placards sur mesure et réparation serrures.',
      trades: ['Menuiserie', 'Serrurerie'],
      casablancaDistrict: 'Hay Hassani',
      latitude: 33.5583,
      longitude: -7.6744,
      verificationStatus: 'PENDING',
      cinNumber: 'BA998877',
      cinRectoUrl: '/uploads/sample_cin_recto.jpg',
      cinVersoUrl: '/uploads/sample_cin_verso.jpg',
      averageRating: 0,
      reviewsCount: 0,
      isAvailable: true,
      indicativeHourlyRate: 160,
      portfolio: []
    };
    this.providers.set(youssefProfile.id, youssefProfile);

    // Artisan 5 : Hicham - Peintre Décorateur (Roches Noires) - Validé
    const hichamUser: User = {
      id: 'usr_artisan_hicham',
      email: 'hicham.peinture@gmail.com',
      fullName: 'Hicham Tazi',
      phone: '+212 666 443322',
      avatarUrl: 'https://images.unsplash.com/photo-1522075469751-3a6694fb2f61?auto=format&fit=crop&w=200&q=80',
      role: 'PROVIDER',
      status: 'ACTIVE',
      preferredLanguage: 'fr',
      createdAt: '2026-02-15T09:00:00Z',
      updatedAt: '2026-02-15T09:00:00Z'
    };
    this.users.set(hichamUser.id, hichamUser);

    const hichamProfile: ProviderProfile = {
      id: 'prov_hicham',
      userId: hichamUser.id,
      publicName: 'Hicham Peinture & Décoration Casablanca',
      avatarUrl: hichamUser.avatarUrl,
      bio: 'Artisan peintre d\'intérieur et d\'extérieur. Peinture satinée, vinylique, papier peint et stucco vénitien.',
      trades: ['Peinture', 'Décoration', 'Plâtre'],
      casablancaDistrict: 'Roches Noires',
      latitude: 33.5997,
      longitude: -7.5912,
      verificationStatus: 'APPROVED',
      cinNumber: 'BJ445566',
      cinRectoUrl: '/uploads/sample_cin_recto.jpg',
      cinVersoUrl: '/uploads/sample_cin_verso.jpg',
      verifiedAt: '2026-02-16T10:00:00Z',
      averageRating: 4.9,
      reviewsCount: 22,
      isAvailable: true,
      indicativeHourlyRate: 140,
      portfolio: [
        {
          id: 'port_5',
          title: 'Peinture salon moderne et couloir Gauthier',
          description: 'Enduit complet deux couches et peinture velours anti-taches.',
          imageUrl: 'https://images.unsplash.com/photo-1562259949-e8e7689d7828?auto=format&fit=crop&w=600&q=80',
          serviceCategory: 'Peinture',
          createdAt: '2026-02-22T14:00:00Z'
        }
      ]
    };
    this.providers.set(hichamProfile.id, hichamProfile);

    // Artisan 6 : Rachid - Serrurier Métallier (Aïn Sebaâ) - Validé
    const rachidUser: User = {
      id: 'usr_artisan_rachid',
      email: 'rachid.serrurier@gmail.com',
      fullName: 'Rachid Benmoussa',
      phone: '+212 667 889900',
      avatarUrl: 'https://images.unsplash.com/photo-1519085360753-af0119f7cbe7?auto=format&fit=crop&w=200&q=80',
      role: 'PROVIDER',
      status: 'ACTIVE',
      preferredLanguage: 'ar',
      createdAt: '2026-02-18T11:00:00Z',
      updatedAt: '2026-02-18T11:00:00Z'
    };
    this.users.set(rachidUser.id, rachidUser);

    const rachidProfile: ProviderProfile = {
      id: 'prov_rachid',
      userId: rachidUser.id,
      publicName: 'Rachid Dépannage Serrurerie 24/7',
      avatarUrl: rachidUser.avatarUrl,
      bio: 'Serrurier professionnel. Ouverture de porte claquée sans dégâts, remplacement cylindre haute sécurité, rideaux métalliques.',
      trades: ['Serrurerie', 'Blindage', 'Sécurité'],
      casablancaDistrict: 'Aïn Sebaâ',
      latitude: 33.6062,
      longitude: -7.5348,
      verificationStatus: 'APPROVED',
      cinNumber: 'BL887766',
      cinRectoUrl: '/uploads/sample_cin_recto.jpg',
      cinVersoUrl: '/uploads/sample_cin_verso.jpg',
      verifiedAt: '2026-02-19T15:00:00Z',
      averageRating: 5.0,
      reviewsCount: 14,
      isAvailable: true,
      indicativeHourlyRate: 200,
      portfolio: [
        {
          id: 'port_6',
          title: 'Installation serrure multipoints A2P Anfa',
          description: 'Remplacement serrure ancienne par modèle blindé sécurisé.',
          imageUrl: 'https://images.unsplash.com/photo-1558002038-1055907df827?auto=format&fit=crop&w=600&q=80',
          serviceCategory: 'Serrurerie',
          createdAt: '2026-02-24T16:00:00Z'
        }
      ]
    };
    this.providers.set(rachidProfile.id, rachidProfile);

    // Avis de démo pour Si Brahim
    this.reviews.set('rev_1', {
      id: 'rev_1',
      requestId: 'req_seed_1',
      clientId: clientUser.id,
      clientName: clientUser.fullName,
      providerId: brahimProfile.id,
      rating: 5,
      comment: 'Si Brahim est intervenu en 30 minutes à Bourgogne pour une fuite importante. Très professionnel, devis respecté au dirham près et travail très propre. Je recommande vivement !',
      moderationStatus: 'APPROVED',
      createdAt: '2026-02-12T18:00:00Z'
    });

    // Exemple de demande de démonstration (en cours de discussion / devis)
    const demoRequest: ServiceRequest = {
      id: 'req_demo_01',
      clientId: clientUser.id,
      providerId: brahimProfile.id,
      serviceCategory: 'Plomberie',
      title: 'Réparation fuite robinet mélangeur et évacuation',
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

    // Devis de démonstration
    const demoQuote: Quote = {
      id: 'quote_demo_01',
      requestId: demoRequest.id,
      version: 1,
      laborPrice: 150,     // 150 MAD
      travelPrice: 40,      // 40 MAD (Déplacement Derb Sultan -> Bourgogne)
      materialCost: 60,     // 60 MAD (Siphon + joints neufs)
      totalPrice: 250,      // 250 MAD Total clair et figé
      estimatedDuration: '1 heure',
      notes: 'Comprend la fourniture d\'un nouveau siphon PVC certifié et test d\'étanchéité.',
      status: 'OFFERED',
      createdAt: '2026-10-29T14:30:00Z'
    };
    this.quotes.set(demoQuote.id, demoQuote);

    // Messages de discussion de la demande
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
      senderId: brahimUser.id,
      senderName: brahimProfile.publicName,
      senderRole: 'PROVIDER',
      content: 'Wa alaykoum salam Lalla Fatima. Oui je suis disponible. J\'ai préparé le devis complet avec déplacement depuis Derb Sultan et pièces de rechange.',
      isRead: true,
      createdAt: '2026-10-29T14:31:00Z'
    });

    // Exemple de litige pour l'administration
    const disputeRequest: ServiceRequest = {
      id: 'req_dispute_01',
      clientId: clientUser.id,
      providerId: karimProfile.id,
      serviceCategory: 'Électricité',
      title: 'Court-circuit tableau électrique suite intervention',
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
      totalPrice: 280,
      estimatedDuration: '2 heures',
      notes: 'Diagnostic et changement fusible différentiel',
      status: 'ACCEPTED',
      createdAt: '2026-10-28T09:30:00Z',
      acceptedAt: '2026-10-28T10:00:00Z'
    };
    this.quotes.set(disputeQuote.id, disputeQuote);
  }
}

