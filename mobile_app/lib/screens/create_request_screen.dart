import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../services/location_service.dart';
import '../i18n/app_localizations.dart';
import '../theme/app_colors.dart';

class CreateRequestScreen extends StatefulWidget {
  final ProviderProfileModel provider;

  const CreateRequestScreen({super.key, required this.provider});

  @override
  State<CreateRequestScreen> createState() => _CreateRequestScreenState();
}

class _CreateRequestScreenState extends State<CreateRequestScreen> {
  List<ServiceCategoryModel> _categories = [];
  List<CasablancaDistrictModel> _districts = [];
  bool _isLoadingData = true;

  String _selectedCategoryId = '';
  String? _selectedNeedId;
  final _customTitleController = TextEditingController();
  final _descController = TextEditingController();
  final _addressController = TextEditingController();

  String _displacementMode = 'MODE_B_PROVIDER_MOVES';
  String _district = 'Bourgogne';
  bool _isSubmitting = false;
  bool _isLocating = false;
  LocationResult? _requestLocation;
  final _imagePicker = ImagePicker();
  final List<XFile> _problemImages = [];

  @override
  void initState() {
    super.initState();
    _selectedCategoryId = widget.provider.trades.isNotEmpty
        ? widget.provider.trades.first
        : 'Plomberie';
    _loadReferenceData();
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
        if (dists.isNotEmpty && !dists.any((d) => d.nameFr == _district)) {
          _district = dists.first.nameFr;
        }
        _isLoadingData = false;
      });
    } catch (e) {
      if (mounted) setState(() => _isLoadingData = false);
    }
  }

  ServiceCategoryModel? get _currentCategory =>
      _categories.where((c) => c.id == _selectedCategoryId).firstOrNull;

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
        body: _isLoadingData
            ? const Center(
                child: CircularProgressIndicator(color: AppColors.emerald),
              )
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

                    // 1. Catégorie de métier (depuis BDD)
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

                    // 2. Liste déroulante rapide pour le titre du besoin selon le métier (Gain de temps)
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
                      maxLines: 3,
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
                          onPressed: _isSubmitting
                              ? null
                              : () => _takeProblemPhoto(),
                          icon: const Icon(Icons.add_a_photo_outlined),
                          label: const Text('Prendre une photo'),
                        ),
                        ..._problemImages.asMap().entries.map(
                          (entry) => InputChip(
                            avatar: const Icon(Icons.image_outlined, size: 16),
                            label: Text('Photo ${entry.key + 1}'),
                            onDeleted: () => setState(
                              () => _problemImages.removeAt(entry.key),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Vous pourrez aussi envoyer des photos ou un message vocal dans la discussion.',
                      style: TextStyle(fontSize: 11, color: AppColors.slate500),
                    ),
                    const SizedBox(height: 14),

                    // 4. Mode de déplacement + Explication tarifaire claire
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
                            if (val != null)
                              setState(() => _displacementMode = val);
                          },
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),

                    // Encadré explicatif du tarif selon le mode de déplacement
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

                    // 5. Quartier Casablanca (depuis BDD)
                    _buildLabel(AppI18n.districtLabel),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.slate300),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: _districts.any((d) => d.nameFr == _district)
                              ? _district
                              : null,
                          isExpanded: true,
                          items: _districts
                              .map(
                                (d) => DropdownMenuItem(
                                  value: d.nameFr,
                                  child: Text(
                                    AppI18n.isArabic
                                        ? d.nameAr
                                        : '${d.nameFr} (${d.zone})',
                                    style: const TextStyle(fontSize: 13),
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (val) {
                            if (val != null) setState(() => _district = val);
                          },
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // 6. Adresse exacte
                    _buildLabel(AppI18n.exactAddressLabel),
                    TextField(
                      controller: _addressController,
                      decoration: InputDecoration(
                        hintText: AppI18n.isArabic
                            ? 'مثال: 14 زنقة طه حسين، إقامة المنار، الطابق 3'
                            : 'Ex: 14 Rue Taha Houceine, Résidence Al Manar, 3ème étage',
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
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: _isLocating ? null : _captureRequestLocation,
                      icon: _isLocating
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.my_location),
                      label: Text(
                        _requestLocation == null
                            ? AppI18n.requestLocationButton
                            : AppI18n.requestLocationSaved,
                      ),
                    ),
                    if (_requestLocation != null)
                      Text(
                        AppI18n.requestLocationPrivacy,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.slate500,
                        ),
                      ),
                    const SizedBox(height: 10),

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

    setState(() => _isSubmitting = true);
    try {
      final request = await ApiService.createRequest(
        providerId: widget.provider.id,
        title: title,
        description: _descController.text.trim().isNotEmpty
            ? _descController.text.trim()
            : title,
        serviceCategory: _selectedCategoryId,
        displacementMode: _displacementMode,
        casablancaDistrict: _district,
        exactAddress: _addressController.text.trim().isNotEmpty
            ? _addressController.text.trim()
            : 'Quartier $_district, Casablanca',
        latitude: _requestLocation?.latitude,
        longitude: _requestLocation?.longitude,
      );
      var mediaError = false;
      for (final image in _problemImages) {
        try {
          final ext = image.name.split('.').last.toLowerCase();
          final mediaUrl = await ApiService.uploadMedia(
            bytes: await image.readAsBytes(),
            filename: image.name,
            mimeType: ext == 'png'
                ? 'image/png'
                : (ext == 'webp' ? 'image/webp' : 'image/jpeg'),
          );
          await ApiService.sendMessage(
            request.id,
            'Photo du problème',
            attachmentUrl: mediaUrl,
          );
        } catch (_) {
          mediaError = true;
        }
      }
      if (mediaError) {
        debugPrint('Certaines photos n’ont pas pu être jointes à la demande.');
      }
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
      if (location.latitude < 33.4 ||
          location.latitude > 33.8 ||
          location.longitude < -7.8 ||
          location.longitude > -7.3) {
        throw StateError(
          'La position doit se trouver dans la zone de Casablanca.',
        );
      }
      if (mounted) setState(() => _requestLocation = location);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isLocating = false);
    }
  }

  Future<void> _pickProblemImage() async {
    final images = await _imagePicker.pickMultiImage(imageQuality: 82);
    if (!mounted || images.isEmpty) return;
    setState(() => _problemImages.addAll(images));
  }

  Future<void> _takeProblemPhoto() async {
    final image = await _imagePicker.pickImage(
      source: ImageSource.camera,
      imageQuality: 82,
    );
    if (mounted && image != null) setState(() => _problemImages.add(image));
  }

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
