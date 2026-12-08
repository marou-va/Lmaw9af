import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../services/location_service.dart';
import '../i18n/app_localizations.dart';
import '../theme/app_colors.dart';
import '../widgets/casablanca_map_view.dart';
import 'request_detail_screen.dart';

class CreateRequestScreen extends StatefulWidget {
  final ProviderProfileModel provider;
  final double? initialLat;
  final double? initialLon;
  final String? initialAddress;
  final bool isInitialGps;

  const CreateRequestScreen({
    super.key,
    required this.provider,
    this.initialLat,
    this.initialLon,
    this.initialAddress,
    this.isInitialGps = false,
  });

  @override
  State<CreateRequestScreen> createState() => _CreateRequestScreenState();
}

class _CreateRequestScreenState extends State<CreateRequestScreen> {
  static const _urgencyValues = ['FLEXIBLE', 'THIS_WEEK', 'WITHIN_48H', 'EMERGENCY'];
  static const _urgencyLabels = ['Flexible', 'Cette semaine', 'Sous 48 h', 'Urgent'];
  static const _urgencyLabelsAr = ['مرن', 'هذا الأسبوع', 'خلال 48 ساعة', 'مستعجل'];
  List<ServiceCategoryModel> _categories = [];
  List<CasablancaDistrictModel> _districts = [];
  bool _isLoadingData = true;

  String _selectedCategoryId = '';
  String? _selectedNeedId;
  final _customTitleController = TextEditingController();
  final _descController = TextEditingController();
  final _materialsNeededController = TextEditingController();
  String? _incidentAddress;
  ServiceRequestModel? _activeRequest;
  bool _checkingExistingRequest = true;

  String _displacementMode = 'MODE_B_PROVIDER_MOVES';
  int _urgencyLevel = 1;
  String _district = 'Bourgogne';
  bool _isSubmitting = false;
  bool _isLocating = false;

  double _selectedLat = 33.5975;
  double _selectedLon = -7.6438;
  double? _clientLatitude;
  double? _clientLongitude;
  bool _incidentLocationChosen = false;
  bool _hasCustomOrGpsLocation = false;
  bool _isRealGps = false;

  Map<String, dynamic>? _tripEstimate;
  bool _isEstimatingTrip = false;
  int _tripEstimateGeneration = 0;

  final _imagePicker = ImagePicker();
  final List<XFile> _problemImages = [];

  @override
  void initState() {
    super.initState();
    _selectedCategoryId = widget.provider.trades.isNotEmpty
        ? widget.provider.trades.first
        : 'Plomberie';
    if (widget.initialLat != null && widget.initialLon != null) {
      _selectedLat = widget.initialLat!;
      _selectedLon = widget.initialLon!;
      _clientLatitude = widget.isInitialGps ? widget.initialLat : null;
      _clientLongitude = widget.isInitialGps ? widget.initialLon : null;
      _hasCustomOrGpsLocation = true;
      _isRealGps = widget.isInitialGps;
      if (widget.initialAddress != null && widget.initialAddress!.isNotEmpty) {
        _incidentAddress = widget.initialAddress;
        _incidentLocationChosen = true;
      } else if (widget.isInitialGps) {
        _incidentAddress = 'Position GPS actuelle';
      }
    }
    unawaited(_checkForActiveRequest());
    _loadReferenceData();
  }

  @override
  void dispose() {
    _customTitleController.dispose();
    _descController.dispose();
    _materialsNeededController.dispose();
    super.dispose();
  }

  Future<void> _checkForActiveRequest() async {
    try {
      final requests = await ApiService.getRequests();
      final active = requests
          .where(
            (request) =>
                request.providerId == widget.provider.id && !request.isClosed,
          )
          .firstOrNull;
      if (mounted) setState(() => _activeRequest = active);
    } catch (_) {
      // The server enforces the same rule when the form is submitted.
    } finally {
      if (mounted) setState(() => _checkingExistingRequest = false);
    }
  }

  void _selectNearestDistrict(double latitude, double longitude) {
    if (_districts.isEmpty) return;
    var nearest = _districts.first;
    var nearestDistance = double.infinity;
    for (final district in _districts) {
      final distance =
          (district.latitude - latitude) * (district.latitude - latitude) +
          (district.longitude - longitude) * (district.longitude - longitude);
      if (distance < nearestDistance) {
        nearest = district;
        nearestDistance = distance;
      }
    }
    if (mounted) setState(() => _district = nearest.nameFr);
  }

  Future<void> _loadReferenceData() async {
    try {
      final results = await Future.wait([
        ApiService.getCategories(),
        ApiService.getDistricts(),
      ]);
      if (!mounted) return;
      final cats = results[0] as List<ServiceCategoryModel>;
      final dists = results[1] as List<CasablancaDistrictModel>;

      setState(() {
        _categories = cats;
        _districts = dists;
        if (cats.isNotEmpty) {
          final matchingCat =
              cats.where((c) => c.id == _selectedCategoryId).firstOrNull ??
              cats.first;
          _selectedCategoryId = matchingCat.id;
          if (matchingCat.predefinedNeeds.isNotEmpty) {
            _selectedNeedId = matchingCat.predefinedNeeds.first.id;
          }
        }
        if (dists.isNotEmpty) {
          final foundDist =
              dists.where((d) => d.nameFr == _district).firstOrNull ??
              dists.first;
          _district = foundDist.nameFr;
          if (!_hasCustomOrGpsLocation) {
            _selectedLat = foundDist.latitude;
            _selectedLon = foundDist.longitude;
          }
        }
        _isLoadingData = false;
      });

      if (!_isRealGps) {
        final gps = await LocationService.getCurrentPosition();
        if (mounted && gps != null) {
          setState(() {
            _clientLatitude = gps.latitude;
            _clientLongitude = gps.longitude;
            if (!_incidentLocationChosen) {
              _selectedLat = gps.latitude;
              _selectedLon = gps.longitude;
              _incidentAddress = 'Position GPS pour l’intervention';
            }
            _hasCustomOrGpsLocation = true;
            _isRealGps = true;
          });
          _selectNearestDistrict(gps.latitude, gps.longitude);
        }
      }
      await _refreshTripEstimate();
    } catch (e) {
      if (mounted) setState(() => _isLoadingData = false);
    }
  }

  Future<void> _refreshTripEstimate() async {
    if (!mounted) return;
    final generation = ++_tripEstimateGeneration;
    setState(() => _isEstimatingTrip = true);
    try {
      final est = await ApiService.estimateTrip(
        originLat: _selectedLat,
        originLon: _selectedLon,
        destLat: widget.provider.latitude,
        destLon: widget.provider.longitude,
        displacementMode: _displacementMode,
        providerId: widget.provider.id,
      );
      if (mounted && generation == _tripEstimateGeneration) {
        setState(() {
          _tripEstimate = est;
          _isEstimatingTrip = false;
        });
      }
    } catch (_) {
      if (mounted && generation == _tripEstimateGeneration) {
        setState(() => _isEstimatingTrip = false);
      }
    }
  }

  ServiceCategoryModel? get _currentCategory =>
      _categories.where((c) => c.id == _selectedCategoryId).firstOrNull;

  List<List<double>> get _estimatedRoutePoints {
    final rawPoints = _tripEstimate?['routePoints'];
    if (rawPoints is! List) return const [];
    return rawPoints
        .whereType<List<dynamic>>()
        .where(
          (point) => point.length >= 2 && point[0] is num && point[1] is num,
        )
        .map(
          (point) => [
            (point[0] as num).toDouble(),
            (point[1] as num).toDouble(),
          ],
        )
        .toList();
  }

  String _resolveTitle() {
    if (_selectedNeedId == 'CUSTOM' || _selectedNeedId == null) {
      return _customTitleController.text.trim();
    }
    final need = _currentCategory?.predefinedNeeds
        .where((n) => n.id == _selectedNeedId)
        .firstOrNull;
    if (need == null) return _customTitleController.text.trim();
    return AppI18n.isArabic ? need.titleAr : need.titleFr;
  }

  bool get _isOutsideCasablanca =>
      _selectedLat < 33.4 ||
      _selectedLat > 33.8 ||
      _selectedLon < -7.8 ||
      _selectedLon > -7.3;

  @override
  Widget build(BuildContext context) {
    final needs = _currentCategory?.predefinedNeeds ?? [];

    return Directionality(
      textDirection: AppI18n.textDirection,
      child: Scaffold(
        backgroundColor: AppColors.slate50,
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0.5,
          title: Text(
            '${AppI18n.newRequestTitle} • ${widget.provider.publicName}',
            style: const TextStyle(
              color: AppColors.slate900,
              fontSize: 15,
              fontWeight: FontWeight.bold,
            ),
          ),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back, color: AppColors.slate900),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        body: _isLoadingData || _checkingExistingRequest
            ? const Center(
                child: CircularProgressIndicator(color: AppColors.emerald),
              )
            : _activeRequest != null
            ? _buildActiveRequestNotice(_activeRequest!)
            : SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Carte prestataire
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.slate200),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 22,
                            backgroundImage: NetworkImage(
                              widget.provider.avatarUrl,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  widget.provider.publicName,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                  ),
                                ),
                                Text(
                                  'Casablanca, ${widget.provider.casablancaDistrict}',
                                  style: const TextStyle(
                                    color: AppColors.slate500,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.emeraldBg,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '~${widget.provider.indicativeHourlyRate.toInt()} MAD/h',
                              style: const TextStyle(
                                color: AppColors.emerald,
                                fontWeight: FontWeight.bold,
                                fontSize: 11,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // 1. Catégorie de métier
                    _buildLabel(AppI18n.selectCategoryLabel),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.slate300),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value:
                              _categories.any(
                                (c) => c.id == _selectedCategoryId,
                              )
                              ? _selectedCategoryId
                              : null,
                          isExpanded: true,
                          items: _categories
                              .map(
                                (c) => DropdownMenuItem(
                                  value: c.id,
                                  child: Text(
                                    AppI18n.isArabic ? c.nameAr : c.nameFr,
                                    style: const TextStyle(fontSize: 13),
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (val) {
                            if (val != null) {
                              setState(() {
                                _selectedCategoryId = val;
                                final cat = _categories
                                    .where((c) => c.id == val)
                                    .firstOrNull;
                                _selectedNeedId =
                                    (cat != null &&
                                        cat.predefinedNeeds.isNotEmpty)
                                    ? cat.predefinedNeeds.first.id
                                    : 'CUSTOM';
                              });
                            }
                          },
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // 2. Liste déroulante rapide pour le titre
                    _buildLabel(AppI18n.selectQuickNeedLabel),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppColors.emerald.withValues(alpha: 0.5),
                        ),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: _selectedNeedId,
                          isExpanded: true,
                          items: [
                            ...needs.map(
                              (n) => DropdownMenuItem(
                                value: n.id,
                                child: Text(
                                  AppI18n.isArabic ? n.titleAr : n.titleFr,
                                  style: const TextStyle(fontSize: 13),
                                ),
                              ),
                            ),
                            DropdownMenuItem(
                              value: 'CUSTOM',
                              child: Text(
                                AppI18n.isArabic
                                    ? 'طلب آخر (كتابة يدوية)...'
                                    : 'Autre besoin (saisie libre)...',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontStyle: FontStyle.italic,
                                  color: AppColors.emerald,
                                ),
                              ),
                            ),
                          ],
                          onChanged: (val) =>
                              setState(() => _selectedNeedId = val),
                        ),
                      ),
                    ),

                    if (_selectedNeedId == 'CUSTOM' ||
                        _selectedNeedId == null) ...[
                      const SizedBox(height: 12),
                      _buildLabel(AppI18n.customTitleLabel),
                      TextField(
                        controller: _customTitleController,
                        decoration: InputDecoration(
                          hintText: AppI18n.isArabic
                              ? 'مثال: إصلاح باب خشبي'
                              : 'Ex: Réparation porte d\'entrée',
                          filled: true,
                          fillColor: Colors.white,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                              color: AppColors.slate300,
                            ),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),

                    // 3. Description
                    _buildLabel(AppI18n.descriptionLabel),
                    TextField(
                      controller: _descController,
                      minLines: 3,
                      maxLines: 6,
                      maxLength: 1000,
                      textCapitalization: TextCapitalization.sentences,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        hintText: AppI18n.isArabic
                            ? 'اشرح المشكل باختصار، الاستعجال، والوقت المناسب...'
                            : 'Précisez les détails, l\'urgence et les contraintes d\'accès...',
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(
                            color: AppColors.slate300,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    _buildLabel(
                      'Fournitures ou pièces nécessaires (facultatif)',
                    ),
                    TextField(
                      controller: _materialsNeededController,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        hintText:
                            'Indiquez les pièces déjà disponibles ou à prévoir…',
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 14),

                    _buildLabel('Photos du problème (facultatif)'),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          onPressed: _isSubmitting ? null : _pickProblemImage,
                          icon: const Icon(Icons.photo_library_outlined),
                          label: const Text('Choisir des photos'),
                        ),
                        OutlinedButton.icon(
                          onPressed: _isSubmitting ? null : _takeProblemPhoto,
                          icon: const Icon(Icons.add_a_photo_outlined),
                          label: const Text('Prendre une photo'),
                        ),
                      ],
                    ),
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: Text(
                        '${_descController.text.trim().length}/1000',
                        style: const TextStyle(fontSize: 11, color: AppColors.slate500),
                      ),
                    ),
                    const SizedBox(height: 10),
                    _buildLabel(AppI18n.isArabic ? 'وقت التدخل المطلوب' : 'Quand souhaitez-vous l’intervention ?'),
                    Slider(
                      value: _urgencyLevel.toDouble(),
                      min: 0,
                      max: 3,
                      divisions: 3,
                      label: AppI18n.isArabic ? _urgencyLabelsAr[_urgencyLevel] : _urgencyLabels[_urgencyLevel],
                      onChanged: (value) => setState(() => _urgencyLevel = value.round()),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _urgencyCaption(0, AppI18n.isArabic ? 'مرن' : 'Flexible'),
                        _urgencyCaption(1, AppI18n.isArabic ? 'هذا الأسبوع' : 'Cette semaine'),
                        _urgencyCaption(2, AppI18n.isArabic ? 'خلال 48 ساعة' : 'Sous 48 h'),
                        _urgencyCaption(3, AppI18n.isArabic ? 'مستعجل' : 'Urgent'),
                      ],
                    ),
                    if (_problemImages.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 88,
                        child: ListView.builder(
                          scrollDirection: Axis.horizontal,
                          itemCount: _problemImages.length,
                          itemBuilder: (ctx, i) {
                            final img = _problemImages[i];
                            return Stack(
                              children: [
                                Container(
                                  width: 88,
                                  height: 88,
                                  margin: const EdgeInsets.only(right: 10),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: AppColors.slate300,
                                    ),
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(11),
                                    child: FutureBuilder<Uint8List>(
                                      future: img.readAsBytes(),
                                      builder: (_, snap) {
                                        if (!snap.hasData) {
                                          return const Center(
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          );
                                        }
                                        return Image.memory(
                                          snap.data!,
                                          fit: BoxFit.cover,
                                        );
                                      },
                                    ),
                                  ),
                                ),
                                Positioned(
                                  top: 4,
                                  right: 14,
                                  child: GestureDetector(
                                    onTap: () => setState(
                                      () => _problemImages.removeAt(i),
                                    ),
                                    child: Container(
                                      padding: const EdgeInsets.all(2),
                                      decoration: const BoxDecoration(
                                        color: Colors.black87,
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(
                                        Icons.close,
                                        color: Colors.white,
                                        size: 14,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                    ],
                    const SizedBox(height: 6),
                    const Text(
                      'Les photos seront jointes à la demande et visibles côté client et côté artisan.',
                      style: TextStyle(fontSize: 11, color: AppColors.slate500),
                    ),
                    const SizedBox(height: 14),

                    // 4. Mode de déplacement
                    _buildLabel(AppI18n.displacementTitle),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.slate300),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: _displacementMode,
                          isExpanded: true,
                          items: [
                            DropdownMenuItem(
                              value: 'MODE_B_PROVIDER_MOVES',
                              child: Text(
                                AppI18n.modeBProviderMoves,
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                            DropdownMenuItem(
                              value: 'MODE_A_CLIENT_MOVES',
                              child: Text(
                                AppI18n.modeAClientMoves,
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                            DropdownMenuItem(
                              value: 'NO_TRAVEL',
                              child: Text(
                                AppI18n.modeNoTravel,
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                          ],
                          onChanged: (val) {
                            if (val != null) {
                              setState(() => _displacementMode = val);
                              _refreshTripEstimate();
                            }
                          },
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),

                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.emeraldBg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppColors.emerald.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.info_outline,
                            color: AppColors.emerald,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              AppI18n.getDisplacementExplanation(
                                _displacementMode,
                              ),
                              style: const TextStyle(
                                color: AppColors.emeraldText,
                                fontSize: 11.5,
                                height: 1.35,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // 6. Position actuelle & Carte OSM interactive pour régler la position
                    _buildLabel(
                      AppI18n.isArabic
                          ? 'تحديد الموقع على خريطة OpenStreetMap :'
                          : 'Position de la demande (carte OSM interactive) :',
                    ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.emerald,
                          ),
                          onPressed: _isLocating
                              ? null
                              : _captureRequestLocation,
                          icon: _isLocating
                              ? const SizedBox(
                                  width: 15,
                                  height: 15,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.my_location, size: 17),
                          label: Text(
                            'Actualiser ma position',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    CasablancaMapView(
                      height: 320,
                      providers: const [],
                      onProviderSelected: (_) {},
                      isPickerMode: true,
                      enableAddressSearch: true,
                      isGpsActive: _isRealGps,
                      userLat: _selectedLat,
                      userLon: _selectedLon,
                      currentPositionLat: _clientLatitude,
                      currentPositionLon: _clientLongitude,
                      destinationLat: widget.provider.latitude,
                      destinationLon: widget.provider.longitude,
                      destinationLabel: widget.provider.publicName,
                      routePoints: _estimatedRoutePoints,
                      onLocationPicked: (lat, lon) {
                        setState(() {
                          _selectedLat = lat;
                          _selectedLon = lon;
                          _hasCustomOrGpsLocation = true;
                          _incidentLocationChosen = true;
                          _isRealGps = false;
                          _incidentAddress =
                              'Point choisi sur la carte (${lat.toStringAsFixed(5)}, ${lon.toStringAsFixed(5)})';
                        });
                        _selectNearestDistrict(lat, lon);
                        _refreshTripEstimate();
                      },
                      onAddressSelected: (lat, lon, address) {
                        setState(() {
                          _selectedLat = lat;
                          _selectedLon = lon;
                          _hasCustomOrGpsLocation = true;
                          _incidentLocationChosen = true;
                          _isRealGps = false;
                          _incidentAddress = address;
                        });
                        _selectNearestDistrict(lat, lon);
                        _refreshTripEstimate();
                      },
                    ),
                    const SizedBox(height: 6),
                    Text(
                      AppI18n.isArabic
                          ? 'ابحث عن العنوان داخل الخريطة أو اضغط على نقطة مباشرة.'
                          : 'Recherchez une adresse dans la carte ou touchez-la pour choisir un point.',
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.slate500,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Position sélectionnée : ${_selectedLat.toStringAsFixed(5)}, ${_selectedLon.toStringAsFixed(5)}'
                      '${_isRealGps ? ' (GPS)' : ''}',
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.slate600,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (_isOutsideCasablanca)
                      const Padding(
                        padding: EdgeInsets.only(top: 4),
                        child: Text(
                          'Position hors zone Grand Casablanca détectée — vous pouvez toucher la carte pour déplacer le repère sur Casablanca si besoin.',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.amberText,
                          ),
                        ),
                      ),
                    const SizedBox(height: 10),

                    // Estimation automatique trajet / durée / coût déplacement
                    if (_tripEstimate != null || _isEstimatingTrip)
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: AppColors.emerald.withValues(alpha: 0.35),
                          ),
                        ),
                        child: _isEstimatingTrip
                            ? const Row(
                                children: [
                                  SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  ),
                                  SizedBox(width: 8),
                                  Text(
                                    'Calcul de l’estimation trajet...',
                                    style: TextStyle(fontSize: 12),
                                  ),
                                ],
                              )
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      const Icon(
                                        Icons.route,
                                        color: AppColors.emerald,
                                        size: 18,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        AppI18n.estimatedTripTitle,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12.5,
                                          color: AppColors.slate900,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      _EstBadge(
                                        label: 'Trajet',
                                        value:
                                            '${_tripEstimate!['drivingDistanceKm'] ?? 0} km',
                                      ),
                                      _EstBadge(
                                        label: 'Durée estimée',
                                        value:
                                            '${_tripEstimate!['durationMinutes'] ?? 0} min',
                                      ),
                                      _EstBadge(
                                        label: 'Déplacement',
                                        value:
                                            '${_tripEstimate!['suggestedTravelCostMad'] ?? 0} MAD',
                                        highlight: true,
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                      ),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.amberBg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppColors.amber.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.shield_outlined,
                            color: AppColors.amber,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              AppI18n.addressLockedAlert,
                              style: const TextStyle(
                                color: AppColors.amberText,
                                fontSize: 11,
                                height: 1.3,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),

                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.emerald,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          elevation: 1,
                        ),
                        onPressed: _isSubmitting ? null : _submitRequest,
                        child: _isSubmitting
                            ? const CircularProgressIndicator(
                                color: Colors.white,
                              )
                            : Text(
                                AppI18n.sendRequestBtn,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildActiveRequestNotice(ServiceRequestModel request) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.pending_actions,
              color: AppColors.emerald,
              size: 48,
            ),
            const SizedBox(height: 14),
            Text(
              'Vous avez déjà une demande ouverte avec ${widget.provider.publicName}.',
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 8),
            const Text(
              'Fermez-la ou signalez-la avant d’envoyer une nouvelle demande à cet artisan.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.slate600),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => RequestDetailScreen(request: request),
                  ),
                );
                _checkForActiveRequest();
              },
              icon: const Icon(Icons.open_in_new),
              label: const Text('Ouvrir ma demande actuelle'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _submitRequest() async {
    final title = _resolveTitle();
    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppI18n.isArabic
                ? 'يرجى تحديد عنوان الطلب'
                : 'Veuillez choisir ou saisir un titre.',
          ),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (_descController.text.trim().length < 10) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Décrivez le problème en au moins 10 caractères pour aider l’artisan à préparer son devis.')),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      final uploadedUrls = <String>[];
      for (final image in _problemImages) {
        final rawName = image.name.isNotEmpty ? image.name : 'photo.jpg';
        final filename = rawName.contains('.') ? rawName : '$rawName.jpg';
        try {
          final ext = filename.split('.').last.toLowerCase();
          final mimeType =
              (image.mimeType != null && image.mimeType!.startsWith('image/'))
              ? image.mimeType!
              : (ext == 'png'
                    ? 'image/png'
                    : (ext == 'webp' ? 'image/webp' : 'image/jpeg'));
          final mediaUrl = await ApiService.uploadMedia(
            bytes: await image.readAsBytes(),
            filename: filename,
            mimeType: mimeType,
          );
          uploadedUrls.add(mediaUrl);
        } catch (error) {
          throw Exception('Échec du téléversement de $filename : $error');
        }
      }

      await ApiService.createRequest(
        providerId: widget.provider.id,
        title: title,
        description: _descController.text.trim(),
        serviceCategory: _selectedCategoryId,
        displacementMode: _displacementMode,
        casablancaDistrict: _district,
        incidentAddress:
            _incidentAddress ??
            'Point choisi sur la carte (${_selectedLat.toStringAsFixed(5)}, ${_selectedLon.toStringAsFixed(5)})',
        materialsNeeded: _materialsNeededController.text.trim(),
        photos: uploadedUrls,
        latitude: _selectedLat,
        longitude: _selectedLon,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppI18n.isArabic
                      ? 'تم إرسال الطلب بنجاح!'
                      : 'Demande envoyée ! L\'artisan va vous proposer un devis.',
          ),
          backgroundColor: AppColors.emerald,
        ),
      );
      Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _captureRequestLocation() async {
    setState(() => _isLocating = true);
    try {
      final location = await LocationService.getCurrentPosition(
        throwOnError: true,
      );
      if (location == null) {
        throw StateError('Impossible de récupérer votre position.');
      }
      if (!mounted) return;
      setState(() {
        _clientLatitude = location.latitude;
        _clientLongitude = location.longitude;
        if (!_incidentLocationChosen) {
          _selectedLat = location.latitude;
          _selectedLon = location.longitude;
          _incidentAddress = 'Position GPS pour l’intervention';
        }
        _hasCustomOrGpsLocation = true;
        _isRealGps = !_incidentLocationChosen;
      });
      if (!_incidentLocationChosen) {
        _selectNearestDistrict(location.latitude, location.longitude);
      }
      await _refreshTripEstimate();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppI18n.requestLocationSaved),
          backgroundColor: AppColors.emerald,
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceFirst('Bad state: ', '')),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLocating = false);
    }
  }

  Future<void> _pickProblemImage() async {
    if (_problemImages.length >= 5) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Maximum 5 photos par demande.')));
      return;
    }
    try {
      final images = await _imagePicker.pickMultiImage(
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 80,
      );
      if (!mounted || images.isEmpty) return;
      setState(() => _problemImages.addAll(images.take(5 - _problemImages.length)));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Impossible de sélectionner les photos : $e')),
        );
      }
    }
  }

  Future<void> _takeProblemPhoto() async {
    if (_problemImages.length >= 5) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Maximum 5 photos par demande.')));
      return;
    }
    try {
      final image = await _imagePicker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 80,
      );
      if (mounted && image != null) setState(() => _problemImages.add(image));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Appareil photo indisponible sur cet appareil — utilisez « Choisir des photos ».',
            ),
          ),
        );
      }
    }
  }

  Widget _urgencyCaption(int index, String text) => Expanded(
    child: GestureDetector(
      onTap: () => setState(() => _urgencyLevel = index),
      child: Text(
        text,
        textAlign: index == 0 ? TextAlign.start : index == 3 ? TextAlign.end : TextAlign.center,
        style: TextStyle(
          fontSize: 10,
          fontWeight: _urgencyLevel == index ? FontWeight.bold : FontWeight.normal,
          color: _urgencyLevel == index ? AppColors.emerald : AppColors.slate500,
        ),
      ),
    ),
  );

  Widget _buildLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: const TextStyle(
          fontWeight: FontWeight.bold,
          fontSize: 13,
          color: AppColors.slate800,
        ),
      ),
    );
  }
}

class _EstBadge extends StatelessWidget {
  const _EstBadge({
    required this.label,
    required this.value,
    this.highlight = false,
  });

  final String label;
  final String value;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: highlight ? AppColors.emeraldBg : AppColors.slate50,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 10, color: AppColors.slate500),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 12.5,
              color: highlight ? AppColors.emeraldText : AppColors.slate900,
            ),
          ),
        ],
      ),
    );
  }
}
