import bcrypt from 'bcrypt';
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

  getAllApprovedProviders(): ProviderProfile[] {
    return Array.from(this.providers.values()).filter(p => p.verificationStatus === 'APPROVED');
  }

  getAllPendingProviders(): ProviderProfile[] {
    return Array.from(this.providers.values()).filter(p => p.verificationStatus === 'PENDING');
  }

  getAllProviders(): ProviderProfile[] {
    return Array.from(this.providers.values());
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
