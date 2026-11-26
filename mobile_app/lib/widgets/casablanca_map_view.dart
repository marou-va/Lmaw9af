import 'package:flutter/material.dart';
import '../models/models.dart';
import '../theme/app_colors.dart';

class CasablancaMapView extends StatefulWidget {
  final List<ProviderProfileModel> providers;
  final ProviderProfileModel? selectedProvider;
  final Function(ProviderProfileModel) onProviderSelected;
  final bool isGpsActive;

  const CasablancaMapView({
    super.key,
    required this.providers,
    this.selectedProvider,
    required this.onProviderSelected,
    this.isGpsActive = true,
  });

  @override
  State<CasablancaMapView> createState() => _CasablancaMapViewState();
}

class _CasablancaMapViewState extends State<CasablancaMapView> {
  @override
  Widget build(BuildContext context) {
    return Container(
      height: 230,
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.slate900,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.emerald.withValues(alpha: 0.3), width: 1.5),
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
            // Fond Cartographique Canvas Casablanca
            CustomPaint(
              size: const Size(double.infinity, 230),
              painter: CasablancaMapPainter(
                providers: widget.providers,
                selectedProvider: widget.selectedProvider,
              ),
            ),

            // Badge En-tête : Carte Interactive Casablanca
            Positioned(
              top: 12,
              left: 12,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white24),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.radar, color: AppColors.emeraldLight, size: 14),
                    const SizedBox(width: 6),
                    Text(
                      widget.isGpsActive
                          ? 'Radar GPS actif (Casablanca WGS84)'
                          : 'Casablanca (Sélection Quartier)',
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

            // Épingles interactives des artisans sur la carte
            ...widget.providers.map((p) {
              final pos = _latLonToOffsets(p.latitude, p.longitude);
              final isSelected = widget.selectedProvider?.id == p.id;

              return Positioned(
                left: pos.dx - 18,
                top: pos.dy - 36,
                child: GestureDetector(
                  onTap: () => widget.onProviderSelected(p),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: isSelected ? AppColors.emerald : AppColors.slate800,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: isSelected ? Colors.white : AppColors.emeraldLight,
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
                          p.publicName.split(' ').first,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: isSelected ? 10 : 9,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      Icon(
                        Icons.location_on,
                        color: isSelected ? AppColors.emeraldLight : Colors.tealAccent,
                        size: isSelected ? 30 : 22,
                      ),
                    ],
                  ),
                ),
              );
            }),

            // Repère GPS Client (Fatima Zahra - Bourgogne)
            Positioned(
              left: _latLonToOffsets(33.5975, -7.6438).dx - 10,
              top: _latLonToOffsets(33.5975, -7.6438).dy - 10,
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
          ],
        ),
      ),
    );
  }

  // Projection cartographique normalisée pour Casablanca
  Offset _latLonToOffsets(double lat, double lon) {
    const minLat = 33.535;
    const maxLat = 33.615;
    const minLon = -7.700;
    const maxLon = -7.530;

    final xNorm = (lon - minLon) / (maxLon - minLon);
    final yNorm = 1.0 - ((lat - minLat) / (maxLat - minLat));

    return Offset(xNorm * 320 + 20, yNorm * 180 + 25);
  }
}

class CasablancaMapPainter extends CustomPainter {
  final List<ProviderProfileModel> providers;
  final ProviderProfileModel? selectedProvider;

  CasablancaMapPainter({required this.providers, this.selectedProvider});

  @override
  void paint(Canvas canvas, Size size) {
    final bgPaint = Paint()..color = AppColors.slate900;
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), bgPaint);

    // Océan Atlantique (Bord de mer Casablanca au Nord-Ouest)
    final oceanPaint = Paint()..color = const Color(0xFF0369A1).withValues(alpha: 0.25);
    final oceanPath = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height * 0.28)
      ..quadraticBezierTo(size.width * 0.6, size.height * 0.22, size.width * 0.3, size.height * 0.42)
      ..lineTo(0, size.height * 0.55)
      ..close();
    canvas.drawPath(oceanPath, oceanPaint);

    // Ligne côtière (Corniche Casablanca)
    final coastPaint = Paint()
      ..color = const Color(0xFF38BDF8).withValues(alpha: 0.5)
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    canvas.drawPath(oceanPath, coastPaint);

    // Grille radar de repérage spatial
    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.04)
      ..strokeWidth = 1;
    for (double i = 0; i < size.width; i += 40) {
      canvas.drawLine(Offset(i, 0), Offset(i, size.height), gridPaint);
    }
    for (double j = 0; j < size.height; j += 40) {
      canvas.drawLine(Offset(0, j), Offset(size.width, j), gridPaint);
    }

    // Cercles de distance radar (5 km, 10 km)
    final circlePaint = Paint()
      ..color = AppColors.emeraldLight.withValues(alpha: 0.12)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    canvas.drawCircle(Offset(size.width * 0.45, size.height * 0.55), 45, circlePaint);
    canvas.drawCircle(Offset(size.width * 0.45, size.height * 0.55), 90, circlePaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
