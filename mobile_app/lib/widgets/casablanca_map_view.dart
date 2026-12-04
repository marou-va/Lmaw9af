import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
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
  final bool isPickerMode;
  final void Function(double lat, double lon)? onLocationPicked;
  final double? destinationLat;
  final double? destinationLon;
  final String? destinationLabel;
  final double height;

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
    this.isPickerMode = false,
    this.onLocationPicked,
    this.destinationLat,
    this.destinationLon,
    this.destinationLabel,
    this.height = 280,
  });

  @override
  State<CasablancaMapView> createState() => _CasablancaMapViewState();
}

class _CasablancaMapViewState extends State<CasablancaMapView> {
  final MapController _mapController = MapController();
  bool _mapReady = false;
  bool _hasAutoFitted = false;

  LatLng get _primaryPoint {
    if (widget.isTrackingMode && widget.liveLocations.isNotEmpty) {
      return LatLng(
        widget.liveLocations.first.latitude,
        widget.liveLocations.first.longitude,
      );
    }
    return LatLng(widget.userLat, widget.userLon);
  }

  List<LatLng> _allPoints() {
    final pts = <LatLng>[];
    if (!widget.isTrackingMode) {
      pts.add(LatLng(widget.userLat, widget.userLon));
    }
    if (widget.destinationLat != null && widget.destinationLon != null) {
      pts.add(LatLng(widget.destinationLat!, widget.destinationLon!));
    }
    for (final p in widget.providers) {
      pts.add(LatLng(p.latitude, p.longitude));
    }
    for (final l in widget.liveLocations) {
      pts.add(LatLng(l.latitude, l.longitude));
    }
    return pts;
  }

  void _fitBoundsOrCenter() {
    if (!_mapReady) return;
    final pts = _allPoints();
    if (pts.isEmpty) return;
    if (pts.length == 1) {
      _mapController.move(pts.first, widget.isPickerMode ? 15.0 : 13.5);
      return;
    }
    final bounds = LatLngBounds.fromPoints(pts);
    // Avoid zero-area bounds if all points coincide
    if ((bounds.north - bounds.south).abs() < 0.0005 &&
        (bounds.east - bounds.west).abs() < 0.0005) {
      _mapController.move(pts.first, 14.5);
      return;
    }
    _mapController.fitCamera(
      CameraFit.bounds(
        bounds: bounds,
        padding: const EdgeInsets.all(42),
        maxZoom: 16.0,
      ),
    );
  }

  @override
  void didUpdateWidget(covariant CasablancaMapView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_mapReady) return;

    if (widget.isPickerMode &&
        (oldWidget.userLat != widget.userLat ||
            oldWidget.userLon != widget.userLon)) {
      _mapController.move(
        LatLng(widget.userLat, widget.userLon),
        _mapController.camera.zoom,
      );
    } else if (!widget.isTrackingMode &&
        (oldWidget.userLat != widget.userLat ||
            oldWidget.userLon != widget.userLon)) {
      _mapController.move(
        LatLng(widget.userLat, widget.userLon),
        _mapController.camera.zoom,
      );
    } else if (widget.isTrackingMode &&
        !_hasAutoFitted &&
        widget.liveLocations.isNotEmpty) {
      _hasAutoFitted = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _fitBoundsOrCenter());
    }
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  List<Polyline> _buildPolylines() {
    final polylines = <Polyline>[];
    if (widget.isPickerMode &&
        widget.destinationLat != null &&
        widget.destinationLon != null) {
      polylines.add(
        Polyline(
          points: [
            LatLng(widget.userLat, widget.userLon),
            LatLng(widget.destinationLat!, widget.destinationLon!),
          ],
          color: AppColors.emerald,
          strokeWidth: 3.5,
          pattern: StrokePattern.dashed(segments: const [8, 6]),
        ),
      );
    }

    if (widget.isTrackingMode) {
      final routePoints = <LatLng>[];
      final providerLive = widget.liveLocations
          .where((l) => l.role == 'PROVIDER')
          .firstOrNull;
      final clientLive = widget.liveLocations
          .where((l) => l.role == 'CLIENT')
          .firstOrNull;

      if (providerLive != null) {
        routePoints.add(LatLng(providerLive.latitude, providerLive.longitude));
      } else if (widget.providers.isNotEmpty) {
        routePoints.add(
          LatLng(
            widget.providers.first.latitude,
            widget.providers.first.longitude,
          ),
        );
      }

      if (clientLive != null) {
        routePoints.add(LatLng(clientLive.latitude, clientLive.longitude));
      } else if (widget.destinationLat != null &&
          widget.destinationLon != null) {
        routePoints.add(LatLng(widget.destinationLat!, widget.destinationLon!));
      }

      if (routePoints.length >= 2) {
        polylines.add(
          Polyline(
            points: routePoints,
            color: AppColors.emerald,
            strokeWidth: 4,
          ),
        );
      }
    }
    return polylines;
  }

  List<Marker> _buildMarkers() {
    final markers = <Marker>[];

    // Marqueur position client / point choisi (mode explorer & picker)
    if (!widget.isTrackingMode) {
      markers.add(
        Marker(
          point: LatLng(widget.userLat, widget.userLon),
          width: 44,
          height: 44,
          child: Tooltip(
            message: widget.isPickerMode
                ? 'Position de la demande'
                : 'Votre position',
            child: Container(
              decoration: BoxDecoration(
                color: Colors.blueAccent.withValues(alpha: 0.22),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.blueAccent, width: 2.5),
              ),
              child: Center(
                child: Container(
                  width: 12,
                  height: 12,
                  decoration: const BoxDecoration(
                    color: Colors.blueAccent,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    // Marqueur destination (lieu d'intervention ou atelier en mode suivi/picker)
    if (widget.destinationLat != null && widget.destinationLon != null) {
      markers.add(
        Marker(
          point: LatLng(widget.destinationLat!, widget.destinationLon!),
          width: 140,
          height: 60,
          alignment: Alignment.topCenter,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.slate900.withValues(alpha: 0.85),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.white70),
                ),
                child: Text(
                  widget.destinationLabel ??
                      (widget.isPickerMode ? 'Artisan' : 'Intervention'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const Icon(
                Icons.location_on,
                color: Colors.deepOrange,
                size: 32,
              ),
            ],
          ),
        ),
      );
    }

    // Épingles des artisans
    for (final p in widget.providers) {
      final isSelected = widget.selectedProvider?.id == p.id;
      markers.add(
        Marker(
          point: LatLng(p.latitude, p.longitude),
          width: 130,
          height: 58,
          alignment: Alignment.topCenter,
          child: GestureDetector(
            onTap: () => widget.onProviderSelected(p),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? AppColors.emerald
                        : AppColors.slate900.withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: isSelected ? Colors.white : AppColors.emeraldLight,
                      width: 1.2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.3),
                        blurRadius: 4,
                      ),
                    ],
                  ),
                  child: Text(
                    p.publicName.split(' ').take(2).join(' '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: isSelected ? 10.5 : 9.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Icon(
                  Icons.location_on,
                  color: isSelected
                      ? AppColors.emerald
                      : AppColors.emeraldText,
                  size: isSelected ? 34 : 26,
                ),
              ],
            ),
          ),
        ),
      );
    }

    // Marqueurs GPS en direct (Suivi de déplacement)
    for (final location in widget.liveLocations) {
      final isProv = location.role == 'PROVIDER';
      final color = isProv ? AppColors.emerald : Colors.blueAccent;
      final label = isProv
          ? AppI18n.trackingProviderLabel
          : AppI18n.trackingClientLabel;
      markers.add(
        Marker(
          point: LatLng(location.latitude, location.longitude),
          width: 110,
          height: 60,
          alignment: Alignment.topCenter,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.white, width: 1.2),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.25),
                      blurRadius: 4,
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isProv ? Icons.handyman : Icons.person_pin_circle,
                      color: Colors.white,
                      size: 11,
                    ),
                    const SizedBox(width: 3),
                    Text(
                      label,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.navigation, color: color, size: 28),
            ],
          ),
        ),
      );
    }

    return markers;
  }

  @override
  Widget build(BuildContext context) {
    final headerText = widget.isTrackingMode
        ? AppI18n.trackingMapHeader
        : widget.isPickerMode
        ? (AppI18n.isArabic
              ? 'اضغط على الخريطة لتعديل موقعك'
              : 'Touchez la carte OSM pour ajuster votre position')
        : widget.isGpsActive
        ? 'OSM • GPS (${widget.userLat.toStringAsFixed(4)}, ${widget.userLon.toStringAsFixed(4)})'
        : 'OpenStreetMap • Casablanca';

    return Container(
      height: widget.height,
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.slate100,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: AppColors.emerald.withValues(alpha: 0.35),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18.5),
        child: Stack(
          children: [
            FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                initialCenter: _primaryPoint,
                initialZoom: widget.isPickerMode ? 14.5 : 12.6,
                minZoom: 4,
                maxZoom: 19,
                interactionOptions: const InteractionOptions(
                  flags: InteractiveFlag.all,
                ),
                onMapReady: () {
                  _mapReady = true;
                  if (widget.isTrackingMode && _allPoints().length > 1) {
                    _hasAutoFitted = true;
                    _fitBoundsOrCenter();
                  }
                },
                onTap: widget.isPickerMode && widget.onLocationPicked != null
                    ? (_, point) =>
                          widget.onLocationPicked!(point.latitude, point.longitude)
                    : null,
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.lmaw9af.mobile',
                  maxZoom: 19,
                ),
                PolylineLayer(polylines: _buildPolylines()),
                MarkerLayer(markers: _buildMarkers()),
              ],
            ),

            // Badge En-tête OSM
            Positioned(
              top: 10,
              left: 10,
              right: 56,
              child: Align(
                alignment: Alignment.topLeft,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.slate900.withValues(alpha: 0.78),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white24),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        widget.isPickerMode
                            ? Icons.touch_app
                            : (widget.isGpsActive
                                  ? Icons.gps_fixed
                                  : Icons.map_outlined),
                        color: AppColors.emeraldLight,
                        size: 14,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          headerText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Contrôles de zoom et recentrage (+ / - / Centrer)
            Positioned(
              top: 10,
              right: 10,
              child: Column(
                children: [
                  _MapCtrlBtn(
                    icon: Icons.add,
                    tooltip: 'Zoom +',
                    onTap: () {
                      if (!_mapReady) return;
                      final cam = _mapController.camera;
                      _mapController.move(
                        cam.center,
                        (cam.zoom + 1).clamp(4.0, 19.0),
                      );
                    },
                  ),
                  const SizedBox(height: 6),
                  _MapCtrlBtn(
                    icon: Icons.remove,
                    tooltip: 'Zoom -',
                    onTap: () {
                      if (!_mapReady) return;
                      final cam = _mapController.camera;
                      _mapController.move(
                        cam.center,
                        (cam.zoom - 1).clamp(4.0, 19.0),
                      );
                    },
                  ),
                  const SizedBox(height: 6),
                  _MapCtrlBtn(
                    icon: Icons.my_location,
                    tooltip: 'Recentrer',
                    onTap: _fitBoundsOrCenter,
                  ),
                ],
              ),
            ),

            // Attribution OpenStreetMap
            Positioned(
              bottom: 6,
              right: 8,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.85),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Text(
                  '© OpenStreetMap',
                  style: TextStyle(fontSize: 9, color: AppColors.slate700),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MapCtrlBtn extends StatelessWidget {
  const _MapCtrlBtn({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.94),
      elevation: 2,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Tooltip(
          message: tooltip,
          child: SizedBox(
            width: 34,
            height: 34,
            child: Icon(icon, size: 18, color: AppColors.slate900),
          ),
        ),
      ),
    );
  }
}
