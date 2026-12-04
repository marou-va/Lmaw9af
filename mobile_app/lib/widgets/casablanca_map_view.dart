import 'package:flutter/material.dart';
import '../i18n/app_localizations.dart';
import '../models/models.dart';
import '../theme/app_colors.dart';

class CasablancaMapView extends StatefulWidget {
  final List<ProviderProfileModel> providers;
  final ProviderProfileModel? selectedProvider;
  final Function(ProviderProfileModel) onProviderSelected;
  final bool isGpsActive;
  final double userLat;
  final double userLon;
  final bool isTrackingMode;
  final List<LiveLocationModel> liveLocations;

  const CasablancaMapView({
    super.key,
    required this.providers,
    this.selectedProvider,
    required this.onProviderSelected,
    this.isGpsActive = true,
    this.userLat = 33.5880,
    this.userLon = -7.6380,
    this.isTrackingMode = false,
    this.liveLocations = const [],
  });

  @override
  State<CasablancaMapView> createState() => _CasablancaMapViewState();
}

class _CasablancaMapViewState extends State<CasablancaMapView> {
  @override
  Widget build(BuildContext context) {
    final userOffset = _latLonToOffsets(widget.userLat, widget.userLon);

    return Container(
      height: 230,
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.slate900,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: AppColors.emerald.withValues(alpha: 0.3),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.15),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(19),
        child: Stack(
          children: [
            CustomPaint(
              size: const Size(double.infinity, 230),
              painter: CasablancaMapPainter(
                providers: widget.providers,
                selectedProvider: widget.selectedProvider,
                userOffset: userOffset,
                isTrackingMode: widget.isTrackingMode,
              ),
            ),

            // Badge En-tête
            Positioned(
              top: 12,
              left: 12,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white24),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      widget.isGpsActive
                          ? Icons.gps_fixed
                          : Icons.location_city,
                      color: AppColors.emeraldLight,
                      size: 14,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      widget.isTrackingMode
                          ? AppI18n.trackingMapHeader
                          : widget.isGpsActive
                          ? 'GPS Actuel (${widget.userLat.toStringAsFixed(3)}, ${widget.userLon.toStringAsFixed(3)})'
                          : 'Casablanca (Quartier sélectionné)',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Épingles interactives des artisans
            ...widget.providers.map((p) {
              final pos = _latLonToOffsets(p.latitude, p.longitude);
              final isSelected = widget.selectedProvider?.id == p.id;

              return Positioned(
                left: pos.dx.clamp(16.0, 310.0) - 18,
                top: pos.dy.clamp(30.0, 210.0) - 36,
                child: GestureDetector(
                  onTap: () => widget.onProviderSelected(p),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? AppColors.emerald
                              : AppColors.slate800,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: isSelected
                                ? Colors.white
                                : AppColors.emeraldLight,
                            width: 1.2,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.4),
                              blurRadius: 4,
                            ),
                          ],
                        ),
                        child: Text(
                          p.publicName.split(' ').take(2).join(' '),
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: isSelected ? 10 : 9,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      Icon(
                        Icons.location_on,
                        color: isSelected
                            ? AppColors.emeraldLight
                            : Colors.tealAccent,
                        size: isSelected ? 30 : 22,
                      ),
                    ],
                  ),
                ),
              );
            }),

            // Repère GPS Client en temps réel
            if (!widget.isTrackingMode)
              Positioned(
                left: userOffset.dx.clamp(16.0, 320.0) - 10,
                top: userOffset.dy.clamp(30.0, 210.0) - 10,
                child: Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    color: Colors.blueAccent.withValues(alpha: 0.3),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.blueAccent, width: 2),
                  ),
                  child: Center(
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: Colors.blueAccent,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ),
              ),
            ...widget.liveLocations.map((location) {
              final pos = _latLonToOffsets(
                location.latitude,
                location.longitude,
              );
              final color = location.role == 'PROVIDER'
                  ? AppColors.emeraldLight
                  : Colors.lightBlueAccent;
              final label = location.role == 'PROVIDER'
                  ? AppI18n.trackingProviderLabel
                  : AppI18n.trackingClientLabel;
              return Positioned(
                left: pos.dx.clamp(18.0, 310.0) - 12,
                top: pos.dy.clamp(34.0, 205.0) - 34,
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.75),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        label,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                        ),
                      ),
                    ),
                    Icon(Icons.location_on, color: color, size: 30),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  Offset _latLonToOffsets(double lat, double lon) {
    final minLat = widget.isTrackingMode ? 33.4 : 33.520;
    final maxLat = widget.isTrackingMode ? 33.8 : 33.615;
    final minLon = widget.isTrackingMode ? -7.8 : -7.705;
    final maxLon = widget.isTrackingMode ? -7.3 : -7.520;

    final xNorm = (lon - minLon) / (maxLon - minLon);
    final yNorm = 1.0 - ((lat - minLat) / (maxLat - minLat));

    return Offset(xNorm * 310 + 20, yNorm * 170 + 30);
  }
}

class CasablancaMapPainter extends CustomPainter {
  final List<ProviderProfileModel> providers;
  final ProviderProfileModel? selectedProvider;
  final Offset userOffset;
  final bool isTrackingMode;

  CasablancaMapPainter({
    required this.providers,
    this.selectedProvider,
    required this.userOffset,
    this.isTrackingMode = false,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final bgPaint = Paint()..color = AppColors.slate900;
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), bgPaint);

    // Océan Atlantique (Bord de mer Casablanca au Nord-Ouest)
    final oceanPaint = Paint()
      ..color = const Color(0xFF0369A1).withValues(alpha: 0.25);
    final oceanPath = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height * 0.26)
      ..quadraticBezierTo(
        size.width * 0.6,
        size.height * 0.20,
        size.width * 0.3,
        size.height * 0.40,
      )
      ..lineTo(0, size.height * 0.52)
      ..close();
    canvas.drawPath(oceanPath, oceanPaint);

    final coastPaint = Paint()
      ..color = const Color(0xFF38BDF8).withValues(alpha: 0.5)
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    canvas.drawPath(oceanPath, coastPaint);

    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.04)
      ..strokeWidth = 1;
    for (double i = 0; i < size.width; i += 40) {
      canvas.drawLine(Offset(i, 0), Offset(i, size.height), gridPaint);
    }
    for (double j = 0; j < size.height; j += 40) {
      canvas.drawLine(Offset(0, j), Offset(size.width, j), gridPaint);
    }

    // Cercles radar centrés sur l'utilisateur
    final circlePaint = Paint()
      ..color = AppColors.emeraldLight.withValues(alpha: 0.14)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    if (!isTrackingMode) {
      canvas.drawCircle(userOffset, 45, circlePaint);
      canvas.drawCircle(userOffset, 90, circlePaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
