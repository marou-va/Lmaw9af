import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/foundation.dart'
    show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;
import '../models/models.dart';

class AuthSession {
  final UserModel user;
  final String token;
  final ProviderProfileModel? providerProfile;

  AuthSession({required this.user, required this.token, this.providerProfile});
}

class ApiService {
  static const String _tokenKey = 'lmaw9af_jwt_token';
  static const String _serverUrlKey = 'lmaw9af_server_url';
  static const String _configuredServerOrigin =
      String.fromEnvironment('API_SERVER_ORIGIN');

  // Par défaut : localhost sur Web/Desktop, IP Wi-Fi locale sur mobile réel
  static String get defaultServerOrigin {
    if (_configuredServerOrigin.isNotEmpty) {
      return _configuredServerOrigin.replaceAll(RegExp(r'/+$'), '');
    }
    if (kIsWeb ||
        defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.macOS ||
        defaultTargetPlatform == TargetPlatform.linux) {
      return 'http://localhost:4000';
    }
    if (defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:4000';
    }
    return 'http://192.168.0.107:4000';
  }

  static String serverOrigin = defaultServerOrigin;
  static String? authToken;
  static UserModel? currentUser;
  static ProviderProfileModel? currentProviderProfile;

  static String get apiBaseUrl => '$serverOrigin/api/v1';

  static String mediaUrl(String url) =>
      Uri.parse(serverOrigin).resolve(url).toString();

  static Future<String> uploadMedia({
    required Uint8List bytes,
    required String filename,
    required String mimeType,
    String purpose = 'request',
  }) async {
    final request = http.MultipartRequest(
      'POST',
      Uri.parse('$apiBaseUrl/media/upload'),
    );
    if (authToken != null && authToken!.isNotEmpty) {
      request.headers['Authorization'] = 'Bearer $authToken';
    }
    request.fields['purpose'] = purpose;
    request.files.add(
      http.MultipartFile.fromBytes(
        'file',
        bytes,
        filename: filename,
        contentType: MediaType.parse(mimeType),
      ),
    );
    final streamed = await request.send().timeout(const Duration(seconds: 60));
    final response = await http
        .Response.fromStream(streamed)
        .timeout(const Duration(seconds: 30));
    dynamic data;
    try {
      data = jsonDecode(response.body);
    } catch (_) {
      data = null;
    }
    if (response.statusCode != 201 && response.statusCode != 200) {
      final errMsg = data is Map
          ? data['error']?.toString()
          : (response.body.isNotEmpty
                ? 'Erreur HTTP ${response.statusCode}'
                : null);
      throw Exception(errMsg ?? 'Échec de l’envoi du fichier');
    }
    if (data is! Map || data['url'] == null) {
      throw Exception('Réponse invalide lors du téléversement.');
    }
    return data['url'].toString();
  }

  static Map<String, String> get _headers {
    final headers = <String, String>{'Content-Type': 'application/json'};
    if (authToken != null && authToken!.isNotEmpty) {
      headers['Authorization'] = 'Bearer $authToken';
    }
    return headers;
  }

  static Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final savedUrl = prefs.getString(_serverUrlKey);
    if (_configuredServerOrigin.isNotEmpty) {
      serverOrigin = defaultServerOrigin;
      await prefs.setString(_serverUrlKey, serverOrigin);
    } else if (savedUrl != null && savedUrl.isNotEmpty) {
      final wasOldAndroidDefault =
          defaultTargetPlatform == TargetPlatform.android &&
          (savedUrl == 'http://192.168.11.111:4000' ||
              savedUrl == 'http://192.168.1.154:4000' ||
              savedUrl == 'http://192.168.1.35:4000');
      if (wasOldAndroidDefault) {
        serverOrigin = defaultServerOrigin;
        await prefs.setString(_serverUrlKey, serverOrigin);
      } else {
        serverOrigin = savedUrl;
      }
    }
    authToken = prefs.getString(_tokenKey);
  }

  static Future<void> setServerOrigin(String url) async {
    final clean = url.trim().replaceAll(RegExp(r'/+$'), '');
    serverOrigin = clean;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_serverUrlKey, clean);
  }

  static Future<void> _saveToken(String token) async {
    authToken = token;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, token);
  }

  static Future<void> logout() async {
    authToken = null;
    currentUser = null;
    currentProviderProfile = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
  }

  // ---------------------------------------------------------------------------
  // AUTHENTIFICATION SÉCURISÉE (BDD + JWT)
  // ---------------------------------------------------------------------------
  static Future<AuthSession?> restoreSession() async {
    await init();
    if (authToken == null || authToken!.isEmpty) return null;
    try {
      final res = await http
          .get(Uri.parse('$apiBaseUrl/auth/me'), headers: _headers)
          .timeout(const Duration(seconds: 6));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        currentUser = UserModel.fromJson(data['user']);
        currentProviderProfile = data['providerProfile'] != null
            ? ProviderProfileModel.fromJson(data['providerProfile'])
            : null;
        return AuthSession(
          user: currentUser!,
          token: authToken!,
          providerProfile: currentProviderProfile,
        );
      }
      await logout();
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<AuthSession> loginWithPassword(
    String email,
    String password,
  ) async {
    late final http.Response res;
    try {
      res = await http
          .post(
            Uri.parse('$apiBaseUrl/auth/login'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'email': email, 'password': password}),
          )
          .timeout(const Duration(seconds: 8));
    } on TimeoutException {
      throw Exception(
        'Le serveur API ne répond pas ($serverOrigin). Vérifiez qu’il est '
        'démarré et que l’adresse Serveur API est correcte.',
      );
    }

    final data = jsonDecode(res.body);
    if (res.statusCode != 200) {
      throw Exception(data['error'] ?? 'Erreur de connexion');
    }

    await _saveToken(data['token']);
    currentUser = UserModel.fromJson(data['user']);
    currentProviderProfile = data['providerProfile'] != null
        ? ProviderProfileModel.fromJson(data['providerProfile'])
        : null;

    return AuthSession(
      user: currentUser!,
      token: data['token'],
      providerProfile: currentProviderProfile,
    );
  }

  static Future<AuthSession> registerWithPassword({
    required String email,
    required String password,
    required String fullName,
    required String phone,
    required String chosenRole, // 'CLIENT' | 'PROVIDER'
    String? casablancaDistrict,
    List<String>? trades,
  }) async {
    final res = await http
        .post(
          Uri.parse('$apiBaseUrl/auth/register'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'email': email,
            'password': password,
            'fullName': fullName,
            'phone': phone,
            'chosenRole': chosenRole,
            'casablancaDistrict': casablancaDistrict,
            'trades': trades,
          }),
        )
        .timeout(const Duration(seconds: 8));

    final data = jsonDecode(res.body);
    if (res.statusCode != 201 && res.statusCode != 200) {
      throw Exception(data['error'] ?? 'Erreur d\'inscription');
    }

    await _saveToken(data['token']);
    currentUser = UserModel.fromJson(data['user']);
    currentProviderProfile = data['providerProfile'] != null
        ? ProviderProfileModel.fromJson(data['providerProfile'])
        : null;

    return AuthSession(
      user: currentUser!,
      token: data['token'],
      providerProfile: currentProviderProfile,
    );
  }

  static Future<AuthSession> googleAuth({
    required String email,
    required String fullName,
    required String chosenRole,
  }) async {
    final res = await http
        .post(
          Uri.parse('$apiBaseUrl/auth/google'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'googleId': 'goog_${email.hashCode}',
            'email': email,
            'fullName': fullName,
            'chosenRole': chosenRole,
          }),
        )
        .timeout(const Duration(seconds: 8));

    final data = jsonDecode(res.body);
    if (res.statusCode != 200) {
      throw Exception(data['error'] ?? 'Erreur Google Auth');
    }

    await _saveToken(data['token']);
    currentUser = UserModel.fromJson(data['user']);
    currentProviderProfile = data['providerProfile'] != null
        ? ProviderProfileModel.fromJson(data['providerProfile'])
        : null;

    return AuthSession(
      user: currentUser!,
      token: data['token'],
      providerProfile: currentProviderProfile,
    );
  }

  static Future<AuthSession> demoLogin(String userType) async {
    final res = await http
        .post(
          Uri.parse('$apiBaseUrl/auth/demo-login'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'userType': userType}),
        )
        .timeout(const Duration(seconds: 8));

    final data = jsonDecode(res.body);
    if (res.statusCode != 200) {
      throw Exception(data['error'] ?? 'Erreur de connexion démo');
    }

    await _saveToken(data['token']);
    currentUser = UserModel.fromJson(data['user']);
    currentProviderProfile = data['providerProfile'] != null
        ? ProviderProfileModel.fromJson(data['providerProfile'])
        : null;

    return AuthSession(
      user: currentUser!,
      token: data['token'],
      providerProfile: currentProviderProfile,
    );
  }

  // ---------------------------------------------------------------------------
  // RÉFÉRENTIELS BDD (CATÉGORIES & QUARTIERS CASABLANCA)
  // ---------------------------------------------------------------------------
  static Future<List<ServiceCategoryModel>> getCategories() async {
    final res = await http
        .get(Uri.parse('$apiBaseUrl/categories'), headers: _headers)
        .timeout(const Duration(seconds: 8));
    if (res.statusCode != 200)
      throw Exception('Impossible de charger les catégories');
    final List<dynamic> data = jsonDecode(res.body);
    return data.map((e) => ServiceCategoryModel.fromJson(e)).toList();
  }

  static Future<List<CasablancaDistrictModel>> getDistricts() async {
    final res = await http
        .get(
          Uri.parse('$apiBaseUrl/geo/casablanca/districts'),
          headers: _headers,
        )
        .timeout(const Duration(seconds: 8));
    if (res.statusCode != 200)
      throw Exception('Impossible de charger les quartiers');
    final List<dynamic> data = jsonDecode(res.body);
    return data.map((e) => CasablancaDistrictModel.fromJson(e)).toList();
  }

  // ---------------------------------------------------------------------------
  // RECHERCHE D'ARTISANS & KNN POSTGIS (100% BDD)
  // ---------------------------------------------------------------------------
  static Future<List<ProviderProfileModel>> searchProviders({
    String? trade,
    String? district,
    double? userLat,
    double? userLon,
  }) async {
    final params = <String, String>{};
    if (trade != null && trade.isNotEmpty) params['trade'] = trade;
    if (district != null && district.isNotEmpty) params['district'] = district;
    if (userLat != null && userLon != null) {
      params['userLat'] = userLat.toString();
      params['userLon'] = userLon.toString();
    }

    final uri = Uri.parse(
      '$apiBaseUrl/providers/search',
    ).replace(queryParameters: params);
    final res = await http
        .get(uri, headers: _headers)
        .timeout(const Duration(seconds: 8));
    if (res.statusCode != 200) throw Exception('Erreur recherche artisans');
    final List<dynamic> data = jsonDecode(res.body);
    return data.map((e) => ProviderProfileModel.fromJson(e)).toList();
  }

  static Future<List<ProviderProfileModel>> getKnnNearest({
    required double userLat,
    required double userLon,
    int k = 5,
    String? trade,
    String? district,
  }) async {
    final params = <String, String>{
      'userLat': userLat.toString(),
      'userLon': userLon.toString(),
      'k': k.toString(),
    };
    if (trade != null && trade.isNotEmpty) params['trade'] = trade;
    if (district != null && district.isNotEmpty) params['district'] = district;

    final uri = Uri.parse(
      '$apiBaseUrl/providers/knn',
    ).replace(queryParameters: params);
    final res = await http
        .get(uri, headers: _headers)
        .timeout(const Duration(seconds: 8));
    if (res.statusCode != 200) throw Exception('Erreur KNN');
    final Map<String, dynamic> data = jsonDecode(res.body);
    final List<dynamic> results = data['results'] ?? [];
    return results.map((e) => ProviderProfileModel.fromJson(e)).toList();
  }

  static Future<({ProviderProfileModel provider, List<ReviewModel> reviews})>
  getProviderDetail(String providerId) async {
    final res = await http
        .get(Uri.parse('$apiBaseUrl/providers/$providerId'), headers: _headers)
        .timeout(const Duration(seconds: 8));
    if (res.statusCode != 200) {
      final err = jsonDecode(res.body);
      throw Exception(err['error'] ?? 'Profil introuvable');
    }
    final data = jsonDecode(res.body);
    final provider = ProviderProfileModel.fromJson(data['provider']);
    final reviews =
        (data['reviews'] as List<dynamic>?)
            ?.map((e) => ReviewModel.fromJson(e))
            .toList() ??
        [];
    return (provider: provider, reviews: reviews);
  }

  static Future<Map<String, dynamic>> estimateTrip({
    required double originLat,
    required double originLon,
    required double destLat,
    required double destLon,
    String? displacementMode,
    String? providerId,
  }) async {
    final res = await http
        .post(
          Uri.parse('$apiBaseUrl/geo/estimate-trip'),
          headers: _headers,
          body: jsonEncode({
            'originLat': originLat,
            'originLon': originLon,
            'destLat': destLat,
            'destLon': destLon,
            if (displacementMode != null) 'displacementMode': displacementMode,
            if (providerId != null) 'providerId': providerId,
          }),
        )
        .timeout(const Duration(seconds: 8));
    if (res.statusCode != 200) throw Exception('Erreur estimation trajet');
    return jsonDecode(res.body);
  }

  static Future<List<Map<String, dynamic>>> searchIncidentAddress(
    String query,
  ) async {
    final uri = Uri.parse('$apiBaseUrl/geo/search-address')
        .replace(queryParameters: {'q': query});
    final response = await http
        .get(uri, headers: _headers)
        .timeout(const Duration(seconds: 12));
    final data = jsonDecode(response.body);
    if (response.statusCode != 200) {
      throw Exception(
        data is Map
            ? data['error'] ?? 'Recherche d’adresse indisponible.'
            : 'Recherche d’adresse indisponible.',
      );
    }
    return (data as List<dynamic>)
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  static Future<void> updateProviderLocation({
    required double latitude,
    required double longitude,
  }) async {
    final response = await http
        .post(
          Uri.parse('$apiBaseUrl/providers/location'),
          headers: _headers,
          body: jsonEncode({'latitude': latitude, 'longitude': longitude}),
        )
        .timeout(const Duration(seconds: 8));
    if (response.statusCode != 200) {
      final data = jsonDecode(response.body);
      throw Exception(data is Map ? data['error'] ?? 'Position artisan non enregistrée.' : 'Position artisan non enregistrée.');
    }
  }

  static Future<void> publishTrackingLocation({
    required String requestId,
    required String eventType,
    required double latitude,
    required double longitude,
    double? accuracyMeters,
    DateTime? capturedAt,
  }) async {
    final captured = capturedAt ?? DateTime.now();
    final eventId = '${currentUser?.id ?? 'provider'}_${captured.microsecondsSinceEpoch}';
    final response = await http
        .post(
          Uri.parse('$apiBaseUrl/requests/$requestId/locations'),
          headers: _headers,
          body: jsonEncode({
            'eventId': eventId,
            'eventType': eventType,
            'latitude': latitude,
            'longitude': longitude,
            if (accuracyMeters != null) 'accuracyMeters': accuracyMeters,
            'capturedAt': captured.toUtc().toIso8601String(),
          }),
        )
        .timeout(const Duration(seconds: 8));
    if (response.statusCode != 202) {
      dynamic data;
      try {
        data = jsonDecode(response.body);
      } catch (_) {
        data = null;
      }
      throw Exception(
        data is Map
            ? data['error']?.toString() ?? 'Position GPS non enregistrée.'
            : 'Position GPS non enregistrée.',
      );
    }
  }

  static Future<({bool trackingAllowed, List<LiveLocationModel> locations})>
  getRequestTrackingLocations(String requestId) async {
    final response = await http
        .get(
          Uri.parse('$apiBaseUrl/requests/$requestId/locations/latest'),
          headers: _headers,
        )
        .timeout(const Duration(seconds: 8));
    final data = jsonDecode(response.body);
    if (response.statusCode != 200) {
      throw Exception(
        data is Map
            ? data['error']?.toString() ?? 'Positions GPS indisponibles.'
            : 'Positions GPS indisponibles.',
      );
    }
    final locations = data['locations'] is List
        ? (data['locations'] as List<dynamic>)
              .whereType<Map>()
              .map(
                (item) => LiveLocationModel.fromJson(
                  Map<String, dynamic>.from(item),
                ),
              )
              .toList()
        : <LiveLocationModel>[];
    return (
      trackingAllowed: data['trackingAllowed'] == true,
      locations: locations,
    );
  }

  // ---------------------------------------------------------------------------
  // PROFIL ARTISAN & PORTFOLIO (BDD)
  // ---------------------------------------------------------------------------
  static Future<ProviderProfileModel> updateProviderProfile({
    String? publicName,
    String? bio,
    List<String>? trades,
    String? casablancaDistrict,
    double? latitude,
    double? longitude,
    String? locationAddress,
    bool? profileCompleted,
    bool? isAvailable,
    double? indicativeHourlyRate,
    int? experienceYears,
    List<String>? languages,
  }) async {
    final res = await http
        .patch(
          Uri.parse('$apiBaseUrl/providers/profile'),
          headers: _headers,
          body: jsonEncode({
            if (publicName != null) 'publicName': publicName,
            if (bio != null) 'bio': bio,
            if (trades != null) 'trades': trades,
            if (casablancaDistrict != null)
              'casablancaDistrict': casablancaDistrict,
            if (latitude != null) 'latitude': latitude,
            if (longitude != null) 'longitude': longitude,
            if (locationAddress != null) 'locationAddress': locationAddress,
            if (profileCompleted != null) 'profileCompleted': profileCompleted,
            if (isAvailable != null) 'isAvailable': isAvailable,
            if (indicativeHourlyRate != null)
              'indicativeHourlyRate': indicativeHourlyRate,
            if (experienceYears != null) 'experienceYears': experienceYears,
            if (languages != null) 'languages': languages,
          }),
        )
        .timeout(const Duration(seconds: 8));
    if (res.statusCode != 200) throw Exception('Erreur mise à jour profil');
    final updated = ProviderProfileModel.fromJson(jsonDecode(res.body));
    currentProviderProfile = updated;
    return updated;
  }

  static Future<ProviderProfileModel> addPortfolioItem({
    required String title,
    required String description,
    required String imageUrl,
    required String serviceCategory,
  }) async {
    final res = await http
        .post(
          Uri.parse('$apiBaseUrl/providers/portfolio'),
          headers: _headers,
          body: jsonEncode({
            'title': title,
            'description': description,
            'imageUrl': imageUrl,
            'serviceCategory': serviceCategory,
          }),
        )
        .timeout(const Duration(seconds: 30));
    if (res.statusCode != 201 && res.statusCode != 200) {
      String message = 'Erreur ajout portfolio (HTTP ${res.statusCode})';
      try {
        final err = jsonDecode(res.body);
        if (err is Map && err['error'] != null) {
          message = err['error'].toString();
        }
      } catch (_) {}
      throw Exception(message);
    }
    final updated = ProviderProfileModel.fromJson(jsonDecode(res.body));
    currentProviderProfile = updated;
    return updated;
  }

  static Future<ProviderProfileModel> submitVerification({
    required String cinNumber,
    required String casablancaDistrict,
    required List<String> trades,
    required String bio,
    required double hourlyRate,
    String? cinRectoUrl,
    String? cinVersoUrl,
  }) async {
    final res = await http
        .post(
          Uri.parse('$apiBaseUrl/providers/verification'),
          headers: _headers,
          body: jsonEncode({
            'cinNumber': cinNumber,
            'casablancaDistrict': casablancaDistrict,
            'trades': trades,
            'bio': bio,
            'hourlyRate': hourlyRate,
            if (cinRectoUrl != null) 'cinRectoUrl': cinRectoUrl,
            if (cinVersoUrl != null) 'cinVersoUrl': cinVersoUrl,
          }),
        )
        .timeout(const Duration(seconds: 8));
    if (res.statusCode != 200) throw Exception('Erreur soumission CIN');
    final data = jsonDecode(res.body);
    final updated = ProviderProfileModel.fromJson(data['profile']);
    currentProviderProfile = updated;
    return updated;
  }

  // ---------------------------------------------------------------------------
  // DEMANDES, DEVIS JUSTIFIÉS, RETARD, CHAT TEMPS RÉEL & AVIS (BDD)
  // ---------------------------------------------------------------------------
  static Future<ServiceRequestModel> createRequest({
    required String providerId,
    required String title,
    required String description,
    required String serviceCategory,
    required String displacementMode,
    required String casablancaDistrict,
    required String incidentAddress,
    String materialsNeeded = '',
    List<String> photos = const [],
    double? latitude,
    double? longitude,
  }) async {
    final res = await http
        .post(
          Uri.parse('$apiBaseUrl/requests'),
          headers: _headers,
          body: jsonEncode({
            'providerId': providerId,
            'title': title,
            'description': description,
            'materialsNeeded': materialsNeeded,
            'serviceCategory': serviceCategory,
            'displacementMode': displacementMode,
            'casablancaDistrict': casablancaDistrict,
            'incidentAddress': incidentAddress,
            if (photos.isNotEmpty) 'photos': photos,
            'latitude': ?latitude,
            'longitude': ?longitude,
          }),
        )
        .timeout(const Duration(seconds: 8));

    if (res.statusCode != 201 && res.statusCode != 200) {
      final err = jsonDecode(res.body);
      throw Exception(err['error'] ?? 'Erreur création demande');
    }
    return ServiceRequestModel.fromJson(jsonDecode(res.body));
  }

  static Future<List<ServiceRequestModel>> getRequests() async {
    final res = await http
        .get(Uri.parse('$apiBaseUrl/requests'), headers: _headers)
        .timeout(const Duration(seconds: 8));
    if (res.statusCode != 200) {
      var message = res.body.trim();
      try {
        final decoded = jsonDecode(res.body);
        if (decoded is Map<String, dynamic>) {
          message = decoded['error']?.toString() ?? message;
        }
      } catch (_) {
        // Keep the response text so the UI can show useful server diagnostics.
      }
      throw Exception(
        'HTTP ${res.statusCode}: ${message.isEmpty ? 'Erreur chargement demandes' : message}',
      );
    }
    final List<dynamic> data = jsonDecode(res.body);
    return data.map((e) => ServiceRequestModel.fromJson(e)).toList();
  }

  static Future<
    ({
      ServiceRequestModel request,
      ProviderProfileModel? provider,
      QuoteModel? latestQuote,
      List<ChatMessageModel> messages,
      String? clientName,
    })
  >
  getRequestDetail(String requestId) async {
    final res = await http
        .get(Uri.parse('$apiBaseUrl/requests/$requestId'), headers: _headers)
        .timeout(const Duration(seconds: 8));
    if (res.statusCode != 200)
      throw Exception('Erreur chargement détail demande');
    final data = jsonDecode(res.body);

    final req = ServiceRequestModel.fromJson(data['request']);
    final provider = data['provider'] != null
        ? ProviderProfileModel.fromJson(data['provider'])
        : null;
    final latestQuote = data['latestQuote'] != null
        ? QuoteModel.fromJson(data['latestQuote'])
        : null;
    final messages =
        (data['messages'] as List<dynamic>?)
            ?.map((e) => ChatMessageModel.fromJson(e))
            .toList() ??
        [];
    final clientName = data['client']?['fullName']?.toString();

    return (
      request: req,
      provider: provider,
      latestQuote: latestQuote,
      messages: messages,
      clientName: clientName,
    );
  }

  static Future<QuoteModel> submitQuote({
    required String requestId,
    required double laborPrice,
    required double? travelPrice,
    required int? estimatedTravelMinutes,
    required double materialCost,
    required List<MaterialItemModel> materialItems,
    required String materialJustification,
    required String duration,
    required String notes,
  }) async {
    final res = await http
        .post(
          Uri.parse('$apiBaseUrl/requests/$requestId/quotes'),
          headers: _headers,
          body: jsonEncode({
            'laborPrice': laborPrice,
            'travelPrice': travelPrice,
            'estimatedTravelMinutes': estimatedTravelMinutes,
            'materialCost': materialCost,
            'materialItems': materialItems.map((e) => e.toJson()).toList(),
            'materialJustification': materialJustification,
            'estimatedDuration': duration,
            'notes': notes,
          }),
        )
        .timeout(const Duration(seconds: 8));

    if (res.statusCode != 201 && res.statusCode != 200) {
      final err = jsonDecode(res.body);
      throw Exception(err['error'] ?? 'Erreur envoi devis');
    }
    return QuoteModel.fromJson(jsonDecode(res.body));
  }

  static Future<Map<String, dynamic>> getQuoteRecommendation(
    String requestId,
  ) async {
    final res = await http
        .get(
          Uri.parse('$apiBaseUrl/requests/$requestId/quotes/recommendation'),
          headers: _headers,
        )
        .timeout(const Duration(seconds: 8));
    final data = jsonDecode(res.body);
    if (res.statusCode != 200) {
      throw Exception(
        data is Map
            ? data['error'] ?? 'Impossible de charger la recommandation'
            : 'Impossible de charger la recommandation',
      );
    }
    return Map<String, dynamic>.from(data);
  }

  static Future<void> acceptQuote(String requestId) async {
    final res = await http
        .post(
          Uri.parse('$apiBaseUrl/requests/$requestId/quotes/accept'),
          headers: _headers,
        )
        .timeout(const Duration(seconds: 8));
    if (res.statusCode != 200) {
      final err = jsonDecode(res.body);
      throw Exception(err['error'] ?? 'Erreur acceptation devis');
    }
  }

  static Future<ServiceRequestModel> updateRequestStatus(
    String requestId,
    String newStatus, {
    String? disputeReason,
  }) async {
    final res = await http
        .patch(
          Uri.parse('$apiBaseUrl/requests/$requestId/status'),
          headers: _headers,
          body: jsonEncode({
            'newStatus': newStatus,
            if (disputeReason != null) 'disputeReason': disputeReason,
          }),
        )
        .timeout(const Duration(seconds: 8));
    if (res.statusCode != 200) {
      final err = jsonDecode(res.body);
      throw Exception(err['error'] ?? 'Transition non autorisée');
    }
    return ServiceRequestModel.fromJson(jsonDecode(res.body));
  }

  static Future<void> submitTravelOutcome({
    required String requestId,
    required double actualTravelPrice,
    required int actualTravelMinutes,
  }) async {
    final res = await http
        .post(
          Uri.parse('$apiBaseUrl/requests/$requestId/travel-outcome'),
          headers: _headers,
          body: jsonEncode({
            'actualTravelPrice': actualTravelPrice,
            'actualTravelMinutes': actualTravelMinutes,
          }),
        )
        .timeout(const Duration(seconds: 8));
    if (res.statusCode != 200) {
      final data = jsonDecode(res.body);
      throw Exception(
        data is Map
            ? data['error'] ?? 'Impossible d’enregistrer le trajet réel'
            : 'Impossible d’enregistrer le trajet réel',
      );
    }
  }

  static Future<void> declareDelay({
    required String requestId,
    required int delayMinutes,
    required String reason,
  }) async {
    final res = await http
        .post(
          Uri.parse('$apiBaseUrl/requests/$requestId/delay'),
          headers: _headers,
          body: jsonEncode({'delayMinutes': delayMinutes, 'reason': reason}),
        )
        .timeout(const Duration(seconds: 8));
    if (res.statusCode != 200) {
      final err = jsonDecode(res.body);
      throw Exception(err['error'] ?? 'Erreur déclaration retard');
    }
  }

  static Future<ChatMessageModel> sendMessage(
    String requestId,
    String content, {
    String? attachmentUrl,
  }) async {
    final res = await http
        .post(
          Uri.parse('$apiBaseUrl/requests/$requestId/messages'),
          headers: _headers,
          body: jsonEncode({
            'content': content,
            if (attachmentUrl != null) 'attachmentUrl': attachmentUrl,
          }),
        )
        .timeout(const Duration(seconds: 8));
    if (res.statusCode != 201 && res.statusCode != 200) {
      throw Exception('Erreur envoi message');
    }
    return ChatMessageModel.fromJson(jsonDecode(res.body));
  }

  static Future<void> submitReview({
    required String requestId,
    required int rating,
    required String comment,
  }) async {
    final res = await http
        .post(
          Uri.parse('$apiBaseUrl/requests/$requestId/reviews'),
          headers: _headers,
          body: jsonEncode({'rating': rating, 'comment': comment}),
        )
        .timeout(const Duration(seconds: 8));
    if (res.statusCode != 201 && res.statusCode != 200) {
      final err = jsonDecode(res.body);
      throw Exception(err['error'] ?? 'Erreur envoi avis');
    }
  }

  /// Connexion Socket.IO temps réel pour une conversation de demande
  static io.Socket connectRequestSocket(String requestId) {
    final socket = io.io(
      serverOrigin,
      io.OptionBuilder()
          .setTransports(['websocket', 'polling'])
          .setAuth({'token': authToken ?? '', 'requestId': requestId})
          .enableReconnection()
          .disableAutoConnect()
          .build(),
    );
    socket.connect();
    return socket;
  }
}
