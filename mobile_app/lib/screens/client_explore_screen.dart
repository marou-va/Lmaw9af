import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../services/location_service.dart';
import '../widgets/casablanca_map_view.dart';
import '../i18n/app_localizations.dart';
import '../theme/app_colors.dart';
import 'create_request_screen.dart';
import 'provider_detail_screen.dart';

class ClientExploreScreen extends StatefulWidget {
  const ClientExploreScreen({super.key});

  @override
  State<ClientExploreScreen> createState() => _ClientExploreScreenState();
}

class _ClientExploreScreenState extends State<ClientExploreScreen> {
  List<ProviderProfileModel> providers = [];
  List<ProviderProfileModel> knnNearestProviders = [];
  List<ServiceCategoryModel> _categories = [];
  List<CasablancaDistrictModel> _districts = [];
  String? _selectedTrade;
  String? _selectedDistrict;

  String? _searchedAddress;
  bool isGpsActive = true;
  double currentLat = 33.5880;
  double currentLon = -7.6380;
  bool isRealDeviceGps = false;

  ProviderProfileModel? selectedProvider;
  bool isLoading = true;
  bool _hasLoadedData = false;
  bool _isRefreshing = false;
  int _loadGeneration = 0;
  String? errorMsg;

  @override
  void initState() {
    super.initState();
    _initGpsAndLoad();
  }

  Future<void> _initGpsAndLoad() async {
    setState(() {
      isLoading = true;
      errorMsg = null;
    });

    if (isGpsActive) {
      final gps = await LocationService.getCurrentPosition();
      if (gps != null) {
        currentLat = gps.latitude;
        currentLon = gps.longitude;
        isRealDeviceGps = true;
      } else {
        isRealDeviceGps = false;
      }
    }

    await _loadFilterOptions();
    await _loadData();
  }

  Future<void> _loadFilterOptions() async {
    if (_categories.isNotEmpty && _districts.isNotEmpty) return;
    try {
      final categoriesFuture = ApiService.getCategories();
      final districtsFuture = ApiService.getDistricts();
      final categories = await categoriesFuture;
      final districts = await districtsFuture;
      if (!mounted) return;
      setState(() {
        _categories = categories;
        _districts = districts;
      });
    } catch (_) {
      // Keep exploration available if the filter reference data is unavailable.
    }
  }

  Future<void> _loadData() async {
    final generation = ++_loadGeneration;
    setState(() {
      isLoading = !_hasLoadedData;
      _isRefreshing = _hasLoadedData;
      errorMsg = null;
    });

    try {
      final results = await Future.wait([
        ApiService.searchProviders(
          trade: _selectedTrade,
          district: _selectedDistrict,
          userLat: isGpsActive || _searchedAddress != null ? currentLat : null,
          userLon: isGpsActive || _searchedAddress != null ? currentLon : null,
        ),
        ApiService.getKnnNearest(
          userLat: currentLat,
          userLon: currentLon,
          k: 5,
          trade: _selectedTrade,
          district: _selectedDistrict,
        ),
      ]);

      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        providers = results[0] as List<ProviderProfileModel>;
        knnNearestProviders = results[1] as List<ProviderProfileModel>;
        isLoading = false;
        _isRefreshing = false;
        _hasLoadedData = true;
      });
    } catch (e) {
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        errorMsg = e.toString().replaceFirst('Exception: ', '');
        isLoading = false;
        _isRefreshing = false;
      });
    }
  }

  Widget _buildExplorerFilters() {
    final hasFilters = _selectedTrade != null || _selectedDistrict != null;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.slate200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.tune, color: AppColors.emerald, size: 18),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  AppI18n.exploreFilters,
                  style: const TextStyle(
                    color: AppColors.slate800,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              if (_isRefreshing) ...[
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.emerald,
                  ),
                ),
                const SizedBox(width: 6),
              ],
              if (hasFilters)
                TextButton(
                  onPressed: () {
                    setState(() {
                      _selectedTrade = null;
                      _selectedDistrict = null;
                    });
                    _loadData();
                  },
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  child: Text(AppI18n.clearFilters),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: _selectedTrade ?? '',
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: AppI18n.tradeFilterLabel,
                    prefixIcon: const Icon(Icons.handyman_outlined, size: 18),
                    isDense: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 10,
                    ),
                  ),
                  items: [
                    DropdownMenuItem<String>(
                      value: '',
                      child: Text(
                        AppI18n.allCategories,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    ..._categories.map(
                      (category) => DropdownMenuItem<String>(
                        value: category.nameFr,
                        child: Text(
                          AppI18n.isArabic ? category.nameAr : category.nameFr,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                  onChanged: (value) {
                    setState(() {
                      _selectedTrade = value == null || value.isEmpty
                          ? null
                          : value;
                    });
                    _loadData();
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: _selectedDistrict ?? '',
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: AppI18n.districtFilterLabel,
                    prefixIcon: const Icon(Icons.location_city, size: 18),
                    isDense: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 10,
                    ),
                  ),
                  items: [
                    DropdownMenuItem<String>(
                      value: '',
                      child: Text(
                        AppI18n.allDistricts,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    ..._districts.map(
                      (district) => DropdownMenuItem<String>(
                        value: district.nameFr,
                        child: Text(
                          AppI18n.isArabic
                              ? district.nameAr
                              : district.nameFr,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                  onChanged: (value) {
                    setState(() {
                      _selectedDistrict = value == null || value.isEmpty
                          ? null
                          : value;
                    });
                    _loadData();
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: AppI18n.textDirection,
      child: Scaffold(
        backgroundColor: AppColors.slate50,
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0.5,
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.emerald,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text(
                  'LW',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                AppI18n.appName,
                style: const TextStyle(
                  color: AppColors.slate900,
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.emeraldBg,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  AppI18n.casablancaBadge,
                  style: const TextStyle(
                    color: AppColors.emeraldText,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.language, color: AppColors.emerald),
              onPressed: () {
                setState(() {
                  AppI18n.isArabic = !AppI18n.isArabic;
                });
              },
            ),
          ],
        ),
        body: isLoading
            ? const Center(
                child: CircularProgressIndicator(color: AppColors.emerald),
              )
            : errorMsg != null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.cloud_off,
                        size: 48,
                        color: AppColors.slate400,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        errorMsg!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: AppColors.slate700,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 14),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.emerald,
                          foregroundColor: Colors.white,
                        ),
                        icon: const Icon(Icons.refresh),
                        label: Text(
                          AppI18n.isArabic ? 'إعادة المحاولة' : 'Réessayer',
                        ),
                        onPressed: _initGpsAndLoad,
                      ),
                    ],
                  ),
                ),
              )
            : RefreshIndicator(
                onRefresh: _initGpsAndLoad,
                color: AppColors.emerald,
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              _searchedAddress ??
                                  (AppI18n.isArabic
                                      ? 'ابحث عن عنوان على الخريطة'
                                      : 'Recherchez une adresse sur la carte'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.slate600,
                                fontSize: 12,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Tooltip(
                            message: isGpsActive
                                ? AppI18n.gpsActiveLabel
                                : AppI18n.gpsOffLabel,
                            child: IconButton.filled(
                              style: IconButton.styleFrom(
                                backgroundColor: isGpsActive
                                    ? AppColors.emerald
                                    : AppColors.slate200,
                                foregroundColor: isGpsActive
                                    ? Colors.white
                                    : AppColors.slate700,
                              ),
                              icon: Icon(
                                isRealDeviceGps && isGpsActive
                                    ? Icons.gps_fixed
                                    : Icons.my_location,
                                size: 20,
                              ),
                              onPressed: () {
                                final enableGps = !isGpsActive;
                                setState(() {
                                  isGpsActive = enableGps;
                                  if (enableGps) _searchedAddress = null;
                                });
                                _initGpsAndLoad();
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Icon(
                            (isRealDeviceGps && isGpsActive) ||
                                    _searchedAddress != null
                                ? Icons.check_circle
                                : Icons.info_outline,
                            size: 13,
                            color: (isRealDeviceGps && isGpsActive) ||
                                    _searchedAddress != null
                                ? AppColors.emerald
                                : AppColors.slate500,
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              _searchedAddress != null
                                  ? (AppI18n.isArabic
                                        ? 'العنوان المحدد على الخريطة'
                                        : 'Adresse recherchée : ' + (_searchedAddress ?? ''))
                                  : (isRealDeviceGps && isGpsActive
                                        ? (AppI18n.isArabic
                                              ? 'تم تحديد موقعك عبر GPS'
                                              : 'Position GPS détectée sur votre téléphone')
                                        : (AppI18n.isArabic
                                              ? 'استخدم البحث على الخريطة أو فعّل GPS'
                                              : 'Recherchez une adresse sur la carte ou activez le GPS')),
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.slate500,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      _buildExplorerFilters(),
                      const SizedBox(height: 12),

                      // Carte Interactive Casablanca avec position actuelle
                      CasablancaMapView(
                        height: 420,
                        providers: providers,
                        selectedProvider: selectedProvider,
                        enableAddressSearch: true,
                        isGpsActive: isGpsActive && _searchedAddress == null,
                        userLat: currentLat,
                        userLon: currentLon,
                        onProviderSelected: (p) {
                          setState(() => selectedProvider = p);
                        },
                        onAddressSelected: (latitude, longitude, address) {
                          setState(() {
                            currentLat = latitude;
                            currentLon = longitude;
                            isGpsActive = false;
                            isRealDeviceGps = false;
                            _searchedAddress = address;
                            selectedProvider = null;
                          });
                          _loadData();
                        },
                      ),
                      const SizedBox(height: 16),

                      // Section Top 5 KNN (K=5)
                      if (knnNearestProviders.isNotEmpty) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.emeraldBg,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: AppColors.emerald.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.near_me,
                                color: AppColors.emerald,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  AppI18n.knnTitle,
                                  style: const TextStyle(
                                    color: AppColors.emeraldText,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.emerald,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Text(
                                  'KNN K=5',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          height: 86,
                          child: ListView.builder(
                            scrollDirection: Axis.horizontal,
                            itemCount: knnNearestProviders.length,
                            itemBuilder: (ctx, i) {
                              final kp = knnNearestProviders[i];
                              return GestureDetector(
                                onTap: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => ProviderDetailScreen(
                                        initialProvider: kp,
                                        userLat: currentLat,
                                        userLon: currentLon,
                                        isGpsActive: _searchedAddress != null ||
                                            (isRealDeviceGps && isGpsActive),
                                      ),
                                    ),
                                  );
                                },
                                child: Container(
                                  width: 220,
                                  margin: const EdgeInsets.only(right: 10),
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: AppColors.emerald.withValues(
                                        alpha: 0.3,
                                      ),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      CircleAvatar(
                                        radius: 22,
                                        backgroundImage: NetworkImage(kp.avatarUrl),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            Text(
                                              kp.publicName,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 12,
                                              ),
                                            ),
                                            Text(
                                              '${kp.casablancaDistrict} • ${kp.distanceKm?.toStringAsFixed(2) ?? '?'} km',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                color: AppColors.emerald,
                                                fontSize: 11,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                            if (kp.drivingEstimate != null)
                                              Text(
                                                '~${kp.drivingEstimate!.durationMinutes} min',
                                                style: const TextStyle(
                                                  color: AppColors.slate500,
                                                  fontSize: 10,
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],

                      Text(
                        '${providers.length} ${AppI18n.artisansCountSuffix}',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: AppColors.slate900,
                        ),
                      ),
                      const SizedBox(height: 10),

                      ...providers.map((p) => _buildProviderCard(p)),
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  Widget _buildProviderCard(ProviderProfileModel p) {
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ProviderDetailScreen(
              initialProvider: p,
              userLat: currentLat,
              userLon: currentLon,
              isGpsActive: _searchedAddress != null ||
                  (isRealDeviceGps && isGpsActive),
            ),
          ),
        );
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selectedProvider?.id == p.id
                ? AppColors.emerald
                : AppColors.slate200,
            width: selectedProvider?.id == p.id ? 1.5 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Photo réelle et diversifiée de l'artisan depuis la BDD
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Image.network(
                    p.avatarUrl,
                    width: 60,
                    height: 60,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      width: 60,
                      height: 60,
                      color: AppColors.slate200,
                      child: const Icon(Icons.person),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        p.publicName,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                          color: AppColors.slate900,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          const Icon(
                            Icons.verified,
                            color: AppColors.emerald,
                            size: 14,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            AppI18n.verifiedBadge,
                            style: const TextStyle(
                              color: AppColors.emerald,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(
                            Icons.location_on_outlined,
                            size: 14,
                            color: AppColors.slate500,
                          ),
                          const SizedBox(width: 2),
                          Text(
                            'Casablanca, ${p.casablancaDistrict}',
                            style: const TextStyle(
                              color: AppColors.slate600,
                              fontSize: 12,
                            ),
                          ),
                          if (p.distanceKm != null) ...[
                            const SizedBox(width: 4),
                            Text(
                              '• ${p.distanceKm!.toStringAsFixed(2)} km',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                                color: AppColors.emerald,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              p.bio,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.slate600,
                fontSize: 12,
                height: 1.3,
              ),
            ),
            const SizedBox(height: 10),

            // Portfolio miniatures si disponibles
            if (p.portfolio.isNotEmpty) ...[
              SizedBox(
                height: 52,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: p.portfolio.length,
                  itemBuilder: (ctx, i) => Container(
                    margin: const EdgeInsets.only(right: 8),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.network(
                        ApiService.mediaUrl(p.portfolio[i].imageUrl),
                        width: 68,
                        height: 52,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) => Container(
                          width: 68,
                          height: 52,
                          color: AppColors.slate200,
                          child: const Icon(
                            Icons.image_not_supported_outlined,
                            size: 18,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],

            Wrap(
              spacing: 6,
              children: p.trades
                  .map(
                    (t) => Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.slate100,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        t,
                        style: const TextStyle(
                          color: AppColors.slate700,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
            const Divider(height: 20),

            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                _RequestCountBadge(
                  icon: Icons.mark_email_unread_outlined,
                  label: 'Ouvertes',
                  count: p.openRequestsCount,
                  color: AppColors.emeraldText,
                  background: AppColors.emeraldBg,
                ),
                _RequestCountBadge(
                  icon: Icons.task_alt_outlined,
                  label: 'Fermées',
                  count: p.closedRequestsCount,
                  color: AppColors.slate600,
                  background: AppColors.slate100,
                ),
              ],
            ),
            const SizedBox(height: 4),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    const Icon(Icons.star, color: AppColors.amber, size: 18),
                    const SizedBox(width: 4),
                    Text(
                      '${p.averageRating}',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                    Text(
                      ' (${p.reviewsCount})',
                      style: const TextStyle(
                        color: AppColors.slate500,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
                Row(
                  children: [
                    TextButton(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => ProviderDetailScreen(
                              initialProvider: p,
                              userLat: currentLat,
                              userLon: currentLon,
                              isGpsActive: _searchedAddress != null ||
                                  (isRealDeviceGps && isGpsActive),
                            ),
                          ),
                        );
                      },
                      child: Text(
                        AppI18n.viewProfileBtn,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.emerald,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.emerald,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        elevation: 0,
                      ),
                      icon: const Icon(Icons.send_rounded, size: 14),
                      label: Text(
                        AppI18n.requestService,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => CreateRequestScreen(
                              provider: p,
                              initialLat: currentLat,
                              initialLon: currentLon,
                              initialAddress: _searchedAddress,
                              isInitialGps: isRealDeviceGps && isGpsActive,
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _RequestCountBadge extends StatelessWidget {
  final IconData icon;
  final String label;
  final int count;
  final Color color;
  final Color background;

  const _RequestCountBadge({
    required this.icon,
    required this.label,
    required this.count,
    required this.color,
    required this.background,
  });

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: color),
        const SizedBox(width: 4),
        Text(
          '$count $label',
          style: TextStyle(
            fontSize: 10.5,
            color: color,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    ),
  );
}
