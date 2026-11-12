import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/models.dart';

class ApiService {
  // URLs d'accès (Web / Windows Desktop / Émulateur Android)
  static const String baseUrl = 'http://localhost:4000/api/v1';
  static const String androidEmulatorUrl = 'http://10.0.2.2:4000/api/v1';

  static String activeBaseUrl = baseUrl;
  static bool useMockData = true; // Permet de tester instantanément avec mock data réaliste

  // ---------------------------------------------------------------------------
  // DONNÉES MOCK RÉALISTES POUR CASABLANCA (TESTS HORS-LIGNE & DEMO)
  // ---------------------------------------------------------------------------
  static final List<CasablancaDistrictModel> mockDistricts = [
    CasablancaDistrictModel(id: 'maarif', nameFr: 'Maârif', nameAr: 'المعاريف', latitude: 33.5821, longitude: -7.6366, zone: 'Centre'),
    CasablancaDistrictModel(id: 'bourgogne', nameFr: 'Bourgogne', nameAr: 'بوركون', latitude: 33.5975, longitude: -7.6438, zone: 'Centre'),
    CasablancaDistrictModel(id: 'gauthier', nameFr: 'Gauthier', nameAr: 'غوتيه', latitude: 33.5905, longitude: -7.6252, zone: 'Centre'),
    CasablancaDistrictModel(id: 'anfa', nameFr: 'Anfa Supérieur', nameAr: 'أنفا العليا', latitude: 33.5867, longitude: -7.6622, zone: 'Ouest'),
    CasablancaDistrictModel(id: 'ain_diab', nameFr: 'Aïn Diab', nameAr: 'عين الذئاب', latitude: 33.5843, longitude: -7.6835, zone: 'Ouest'),
    CasablancaDistrictModel(id: 'derb_sultan', nameFr: 'Derb Sultan', nameAr: 'درب السلطان', latitude: 33.5684, longitude: -7.6074, zone: 'Sud'),
    CasablancaDistrictModel(id: 'hay_hassani', nameFr: 'Hay Hassani', nameAr: 'الحي الحسني', latitude: 33.5583, longitude: -7.6744, zone: 'Sud'),
    CasablancaDistrictModel(id: 'oulfa', nameFr: 'Oulfa', nameAr: 'الألفة', latitude: 33.5458, longitude: -7.6833, zone: 'Sud'),
    CasablancaDistrictModel(id: 'sidi_maarouf', nameFr: 'Sidi Maârouf', nameAr: 'سيدي معروف', latitude: 33.5322, longitude: -7.6415, zone: 'Périphérie'),
  ];

  static final List<ProviderProfileModel> mockProviders = [
    ProviderProfileModel(
      id: 'prov_brahim',
      userId: 'usr_artisan_brahim',
      publicName: 'Si Brahim El Idrissi',
      bio: 'Artisan plombier expérimenté depuis 18 ans. Recherche de fuite, dépannage rapide à Casablanca, installation sanitaire et chauffe-eau.',
      trades: ['Plomberie', 'Sanitaire', 'Chauffe-eau'],
      casablancaDistrict: 'Derb Sultan',
      latitude: 33.5684,
      longitude: -7.6074,
      verificationStatus: 'APPROVED',
      averageRating: 4.9,
      reviewsCount: 28,
      isAvailable: true,
      indicativeHourlyRate: 150.0,
      distanceKm: 3.6,
      cinNumber: 'BK123456',
      portfolio: [
        PortfolioItemModel(
          id: 'port_1',
          title: 'Tuyauterie cuivre salle de bain Maârif',
          description: 'Remplacement sans casser le carrelage.',
          imageUrl: 'https://images.unsplash.com/photo-1584622650111-993a426fbf0a?auto=format&fit=crop&w=400&q=80',
          serviceCategory: 'Plomberie',
        ),
      ],
    ),
    ProviderProfileModel(
      id: 'prov_karim',
      userId: 'usr_artisan_karim',
      publicName: 'Karim Électricité Pro',
      bio: 'Électricien du bâtiment certifié. Tableaux électriques, disjoncteurs, éclairage LED, domotique et dépannage urgence.',
      trades: ['Électricité', 'Domotique', 'Climatisation'],
      casablancaDistrict: 'Maârif',
      latitude: 33.5821,
      longitude: -7.6366,
      verificationStatus: 'APPROVED',
      averageRating: 4.8,
      reviewsCount: 19,
      isAvailable: true,
      indicativeHourlyRate: 180.0,
      distanceKm: 0.7,
      cinNumber: 'BE789012',
      portfolio: [
        PortfolioItemModel(
          id: 'port_2',
          title: 'Remise aux normes tableau 380V',
          description: 'Protection différentielle et disjoncteurs neufs.',
          imageUrl: 'https://images.unsplash.com/photo-1621905251189-08b45d6a269e?auto=format&fit=crop&w=400&q=80',
          serviceCategory: 'Électricité',
        ),
      ],
    ),
    ProviderProfileModel(
      id: 'prov_malika',
      userId: 'usr_artisan_malika',
      publicName: 'Lalla Malika Cherkaoui',
      bio: 'Professionnelle de l\'entretien à domicile, ménage régulier ou grand nettoyage après travaux. Sérieuse, discrète et ponctuelle.',
      trades: ['Ménage', 'Grand Nettoyage', 'Repassage'],
      casablancaDistrict: 'Bourgogne',
      latitude: 33.5975,
      longitude: -7.6438,
      verificationStatus: 'APPROVED',
      averageRating: 5.0,
      reviewsCount: 35,
      isAvailable: true,
      indicativeHourlyRate: 70.0,
      distanceKm: 1.2,
      cinNumber: 'BF334455',
      portfolio: [],
    ),
  ];

  static List<ServiceRequestModel> mockRequests = [
    ServiceRequestModel(
      id: 'req_demo_01',
      clientId: 'usr_client_fatima',
      providerId: 'prov_brahim',
      serviceCategory: 'Plomberie',
      title: 'Réparation fuite robinet mélangeur cuisine',
      description: 'L\'eau s\'infiltre sous l\'évier depuis hier soir. Besoin d\'un remplacement de siphon ou joint.',
      displacementMode: 'MODE_B_PROVIDER_MOVES',
      casablancaDistrict: 'Bourgogne',
      exactAddress: '14 Rue Taha Houceine, Résidence Al Manar 3ème étage, Bourgogne',
      latitude: 33.5975,
      longitude: -7.6438,
      status: 'QUOTE_OFFERED',
      scheduledAt: '2026-10-30T10:00:00Z',
      latestQuote: QuoteModel(
        id: 'quote_demo_01',
        requestId: 'req_demo_01',
        version: 1,
        laborPrice: 150.0,
        travelPrice: 40.0,
        materialCost: 60.0,
        totalPrice: 250.0,
        estimatedDuration: '1 heure',
        notes: 'Comprend la fourniture d\'un nouveau siphon PVC certifié.',
        status: 'OFFERED',
      ),
    ),
  ];

  static List<ChatMessageModel> mockMessages = [
    ChatMessageModel(
      id: 'msg_1',
      requestId: 'req_demo_01',
      senderId: 'usr_client_fatima',
      senderName: 'Fatima Zahra',
      senderRole: 'CLIENT',
      content: 'Salam Si Brahim, est-ce que vous seriez disponible demain matin vers 10h pour voir la fuite ?',
      createdAt: '14:05',
    ),
    ChatMessageModel(
      id: 'msg_2',
      requestId: 'req_demo_01',
      senderId: 'usr_artisan_brahim',
      senderName: 'Si Brahim El Idrissi',
      senderRole: 'PROVIDER',
      content: 'Wa alaykoum salam Lalla Fatima. Oui je suis disponible. J\'ai préparé le devis complet avec déplacement depuis Derb Sultan et pièces de rechange.',
      createdAt: '14:31',
    ),
  ];

  // ---------------------------------------------------------------------------
  // METHODES D'API AVEC BASCULE AUTOMATIQUE (BACKEND / MOCK)
  // ---------------------------------------------------------------------------

  /// Récupérer les quartiers de Casablanca
  static Future<List<CasablancaDistrictModel>> getDistricts() async {
    try {
      final res = await http.get(Uri.parse('$activeBaseUrl/geo/casablanca/districts')).timeout(const Duration(seconds: 2));
      if (res.statusCode == 200) {
        final List<dynamic> data = jsonDecode(res.body);
        return data.map((e) => CasablancaDistrictModel.fromJson(e)).toList();
      }
    } catch (_) {}
    return mockDistricts;
  }

  /// Recherche d'artisans validés avec filtres & GPS
  static Future<List<ProviderProfileModel>> searchProviders({
    String? trade,
    String? district,
    double? userLat,
    double? userLon,
  }) async {
    try {
      String url = '$activeBaseUrl/providers/search?';
      if (trade != null && trade.isNotEmpty) url += 'trade=${Uri.encodeComponent(trade)}&';
      if (district != null && district.isNotEmpty) url += 'district=${Uri.encodeComponent(district)}&';
      if (userLat != null && userLon != null) url += 'userLat=$userLat&userLon=$userLon&';

      final res = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 2));
      if (res.statusCode == 200) {
        final List<dynamic> data = jsonDecode(res.body);
        return data.map((e) => ProviderProfileModel.fromJson(e)).toList();
      }
    } catch (_) {}

    // Mock filtering
    return mockProviders.where((p) {
      if (trade != null && trade.isNotEmpty && !p.trades.any((t) => t.toLowerCase().contains(trade.toLowerCase()))) {
        return false;
      }
      if (district != null && district.isNotEmpty && p.casablancaDistrict.toLowerCase() != district.toLowerCase()) {
        return false;
      }
      return p.isApproved;
    }).toList();
  }

  /// Recherche KNN des K=3 plus proches voisins
  static Future<List<ProviderProfileModel>> getKnnNearest({
    required double userLat,
    required double userLon,
    int k = 3,
    String? trade,
  }) async {
    try {
      String url = '$activeBaseUrl/providers/knn?userLat=$userLat&userLon=$userLon&k=$k&';
      if (trade != null && trade.isNotEmpty) url += 'trade=${Uri.encodeComponent(trade)}&';

      final res = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 2));
      if (res.statusCode == 200) {
        final Map<String, dynamic> data = jsonDecode(res.body);
        final List<dynamic> results = data['results'] ?? [];
        return results.map((e) => ProviderProfileModel.fromJson(e)).toList();
      }
    } catch (_) {}

    // Mock KNN : tri par distance
    final list = List<ProviderProfileModel>.from(mockProviders);
    list.sort((a, b) => (a.distanceKm ?? 99).compareTo(b.distanceKm ?? 99));
    return list.take(k).toList();
  }

  /// Créer une demande de service
  static Future<ServiceRequestModel> createRequest({
    required String providerId,
    required String title,
    required String description,
    required String serviceCategory,
    required String displacementMode,
    required String casablancaDistrict,
    required String exactAddress,
  }) async {
    final newReq = ServiceRequestModel(
      id: 'req_${DateTime.now().millisecondsSinceEpoch}',
      clientId: 'usr_client_fatima',
      providerId: providerId,
      serviceCategory: serviceCategory,
      title: title,
      description: description,
      displacementMode: displacementMode,
      casablancaDistrict: casablancaDistrict,
      exactAddress: exactAddress,
      latitude: 33.5821,
      longitude: -7.6366,
      status: 'DRAFT_SENT',
      scheduledAt: DateTime.now().add(const Duration(days: 1)).toIso8601String(),
    );

    mockRequests.insert(0, newReq);
    return newReq;
  }

  /// Accepter un devis (fige les conditions et débloque l'adresse)
  static Future<bool> acceptQuote(String requestId) async {
    final idx = mockRequests.indexWhere((r) => r.id == requestId);
    if (idx != -1) {
      final req = mockRequests[idx];
      mockRequests[idx] = ServiceRequestModel(
        id: req.id,
        clientId: req.clientId,
        providerId: req.providerId,
        serviceCategory: req.serviceCategory,
        title: req.title,
        description: req.description,
        displacementMode: req.displacementMode,
        casablancaDistrict: req.casablancaDistrict,
        exactAddress: req.exactAddress,
        latitude: req.latitude,
        longitude: req.longitude,
        status: 'ACCEPTED',
        scheduledAt: req.scheduledAt,
        latestQuote: req.latestQuote != null
            ? QuoteModel(
                id: req.latestQuote!.id,
                requestId: req.latestQuote!.requestId,
                version: req.latestQuote!.version,
                laborPrice: req.latestQuote!.laborPrice,
                travelPrice: req.latestQuote!.travelPrice,
                materialCost: req.latestQuote!.materialCost,
                totalPrice: req.latestQuote!.totalPrice,
                estimatedDuration: req.latestQuote!.estimatedDuration,
                notes: req.latestQuote!.notes,
                status: 'ACCEPTED',
              )
            : null,
      );
      return true;
    }
    return false;
  }

  /// Émettre un devis par l'artisan
  static Future<QuoteModel> submitQuote({
    required String requestId,
    required double laborPrice,
    required double travelPrice,
    required double materialCost,
    required String duration,
    required String notes,
  }) async {
    final total = laborPrice + travelPrice + materialCost;
    final quote = QuoteModel(
      id: 'quote_${DateTime.now().millisecondsSinceEpoch}',
      requestId: requestId,
      version: 1,
      laborPrice: laborPrice,
      travelPrice: travelPrice,
      materialCost: materialCost,
      totalPrice: total,
      estimatedDuration: duration,
      notes: notes,
      status: 'OFFERED',
    );

    final idx = mockRequests.indexWhere((r) => r.id == requestId);
    if (idx != -1) {
      final req = mockRequests[idx];
      mockRequests[idx] = ServiceRequestModel(
        id: req.id,
        clientId: req.clientId,
        providerId: req.providerId,
        serviceCategory: req.serviceCategory,
        title: req.title,
        description: req.description,
        displacementMode: req.displacementMode,
        casablancaDistrict: req.casablancaDistrict,
        exactAddress: req.exactAddress,
        latitude: req.latitude,
        longitude: req.longitude,
        status: 'QUOTE_OFFERED',
        scheduledAt: req.scheduledAt,
        latestQuote: quote,
      );
    }
    return quote;
  }

  /// Envoyer un message dans le chat
  static Future<ChatMessageModel> sendMessage(String requestId, String content, String senderRole) async {
    final msg = ChatMessageModel(
      id: 'msg_${DateTime.now().millisecondsSinceEpoch}',
      requestId: requestId,
      senderId: senderRole == 'CLIENT' ? 'usr_client_fatima' : 'usr_artisan_brahim',
      senderName: senderRole == 'CLIENT' ? 'Fatima Zahra' : 'Si Brahim El Idrissi',
      senderRole: senderRole,
      content: content,
      createdAt: '${DateTime.now().hour}:${DateTime.now().minute.toString().padLeft(2, '0')}',
    );
    mockMessages.add(msg);
    return msg;
  }
}

