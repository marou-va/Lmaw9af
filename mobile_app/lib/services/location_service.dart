import 'package:geolocator/geolocator.dart';

class LocationResult {
  final double latitude;
  final double longitude;
  final double accuracy;
  final bool isRealGps;
  final String? errorMessage;

  LocationResult({
    required this.latitude,
    required this.longitude,
    required this.accuracy,
    required this.isRealGps,
    this.errorMessage,
  });
}

class LocationService {
  static Future<void> ensureLocationPermission() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw StateError(
        'Activez le service de localisation pour partager votre position.',
      );
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      throw StateError(
        'Autorisez l’accès à la localisation pour partager votre position.',
      );
    }
    if (permission == LocationPermission.deniedForever) {
      throw StateError(
        'La localisation est bloquée dans les réglages de l’appareil.',
      );
    }
  }

  /// Récupère la position GPS réelle de l'appareil.
  /// Retourne null ou une erreur explicite si l'utilisateur refuse ou si le GPS est désactivé.
  static Future<LocationResult?> getCurrentPosition({
    bool throwOnError = false,
  }) async {
    try {
      await ensureLocationPermission();

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 8),
        ),
      );

      return LocationResult(
        latitude: pos.latitude,
        longitude: pos.longitude,
        accuracy: pos.accuracy,
        isRealGps: true,
      );
    } catch (_) {
      if (throwOnError) rethrow;
      return null;
    }
  }

  static Stream<Position> watchPosition() {
    return Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 10,
      ),
    );
  }
}
