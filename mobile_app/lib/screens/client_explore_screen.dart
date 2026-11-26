import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../widgets/casablanca_map_view.dart';
import '../i18n/app_localizations.dart';
import '../theme/app_colors.dart';
import 'create_request_screen.dart';

class ClientExploreScreen extends StatefulWidget {
  const ClientExploreScreen({super.key});

  @override
  State<ClientExploreScreen> createState() => _ClientExploreScreenState();
}

class _ClientExploreScreenState extends State<ClientExploreScreen> {
  List<CasablancaDistrictModel> districts = [];
  List<ProviderProfileModel> providers = [];
  List<ProviderProfileModel> knnNearestProviders = [];

  String? selectedDistrict;
  String? selectedTrade;
  bool isGpsActive = true;
  ProviderProfileModel? selectedProvider;
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => isLoading = true);
    final dList = await ApiService.getDistricts();
    final pList = await ApiService.searchProviders(
      trade: selectedTrade,
      district: selectedDistrict,
      userLat: isGpsActive ? 33.588 : null,
      userLon: isGpsActive ? -7.638 : null,
    );

    // Charger les 3 plus proches via KNN
    final knnList = await ApiService.getKnnNearest(
      userLat: 33.588,
      userLon: -7.638,
      k: 3,
      trade: selectedTrade,
    );

    if (mounted) {
      setState(() {
        districts = dList;
        providers = pList;
        knnNearestProviders = knnList;
        isLoading = false;
      });
    }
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
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                AppI18n.appName,
                style: const TextStyle(color: AppColors.slate900, fontWeight: FontWeight.bold, fontSize: 18),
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
                  style: const TextStyle(color: AppColors.emeraldText, fontSize: 10, fontWeight: FontWeight.bold),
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
            ? const Center(child: CircularProgressIndicator(color: AppColors.emerald))
            : RefreshIndicator(
                onRefresh: _loadData,
                color: AppColors.emerald,
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Sélecteurs : Quartier Casablanca & GPS
                      Row(
                        children: [
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: AppColors.slate300),
                              ),
                              child: DropdownButtonHideUnderline(
                                child: DropdownButton<String>(
                                  value: selectedDistrict,
                                  isExpanded: true,
                                  hint: Text(
                                    AppI18n.isArabic ? 'جميع الأحياء' : 'Tous les quartiers',
                                    style: const TextStyle(fontSize: 13),
                                  ),
                                  items: [
                                    DropdownMenuItem(
                                      value: null,
                                      child: Text(AppI18n.isArabic ? 'جميع أحياء الدار البيضاء' : 'Tous les quartiers'),
                                    ),
                                    ...districts.map((d) => DropdownMenuItem(
                                          value: d.nameFr,
                                          child: Text(AppI18n.isArabic ? d.nameAr : '${d.nameFr} (${d.zone})'),
                                        )),
                                  ],
                                  onChanged: (val) {
                                    setState(() => selectedDistrict = val);
                                    _loadData();
                                  },
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          // Bouton GPS
                          IconButton.filled(
                            style: IconButton.styleFrom(
                              backgroundColor: isGpsActive ? AppColors.emerald : AppColors.slate200,
                              foregroundColor: isGpsActive ? Colors.white : AppColors.slate700,
                            ),
                            icon: const Icon(Icons.my_location, size: 20),
                            onPressed: () {
                              setState(() => isGpsActive = !isGpsActive);
                              _loadData();
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Filtres des Métiers
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _buildTradeChip(null, AppI18n.allCategories),
                            _buildTradeChip('Plomberie', AppI18n.plumbing),
                            _buildTradeChip('Électricité', AppI18n.electricity),
                            _buildTradeChip('Ménage', AppI18n.cleaning),
                            _buildTradeChip('Menuiserie', AppI18n.carpentry),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Carte Interactive
                      CasablancaMapView(
                        providers: providers,
                        selectedProvider: selectedProvider,
                        isGpsActive: isGpsActive,
                        onProviderSelected: (p) {
                          setState(() => selectedProvider = p);
                        },
                      ),
                      const SizedBox(height: 16),

                      // Bannière KNN K=3
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: AppColors.emeraldBg,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.emerald.withValues(alpha: 0.3)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.near_me, color: AppColors.emerald, size: 20),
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
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppColors.emerald,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Text(
                                'K = 3 (PostGIS)',
                                style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Liste des Artisans
                      Text(
                        '${providers.length} artisans vérifiés à Casablanca',
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppColors.slate900),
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

  Widget _buildTradeChip(String? trade, String label) {
    final isSelected = selectedTrade == trade;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: isSelected,
        selectedColor: AppColors.emerald,
        labelStyle: TextStyle(
          color: isSelected ? Colors.white : AppColors.slate800,
          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          fontSize: 12,
        ),
        backgroundColor: Colors.white,
        side: BorderSide(color: isSelected ? AppColors.emerald : AppColors.slate300),
        onSelected: (_) {
          setState(() => selectedTrade = trade);
          _loadData();
        },
      ),
    );
  }

  Widget _buildProviderCard(ProviderProfileModel p) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.slate200),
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
              Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  color: AppColors.slate100,
                  borderRadius: BorderRadius.circular(14),
                  image: const DecorationImage(
                    image: NetworkImage('https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?auto=format&fit=crop&w=150&q=80'),
                    fit: BoxFit.cover,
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
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppColors.slate900),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        const Icon(Icons.verified, color: AppColors.emerald, size: 14),
                        const SizedBox(width: 4),
                        Text(
                          AppI18n.verifiedBadge,
                          style: const TextStyle(color: AppColors.emerald, fontSize: 11, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(Icons.location_on_outlined, size: 14, color: AppColors.slate500),
                        const SizedBox(width: 2),
                        Text(
                          'Casablanca, ${p.casablancaDistrict}',
                          style: const TextStyle(color: AppColors.slate600, fontSize: 12),
                        ),
                        if (p.distanceKm != null) ...[
                          const SizedBox(width: 4),
                          Text(
                            '• ${p.distanceKm} km',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.emerald),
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
            style: const TextStyle(color: AppColors.slate600, fontSize: 12, height: 1.3),
          ),
          const SizedBox(height: 10),

          Wrap(
            spacing: 6,
            children: p.trades
                .map((t) => Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: AppColors.slate100,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(t, style: const TextStyle(color: AppColors.slate700, fontSize: 11)),
                    ))
                .toList(),
          ),
          const Divider(height: 20),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(Icons.star, color: AppColors.amber, size: 18),
                  const SizedBox(width: 4),
                  Text(
                    '${p.averageRating}',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  Text(
                    ' (${p.reviewsCount})',
                    style: const TextStyle(color: AppColors.slate500, fontSize: 12),
                  ),
                ],
              ),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.emerald,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  elevation: 0,
                ),
                icon: const Icon(Icons.send_rounded, size: 14),
                label: Text(
                  AppI18n.requestService,
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                ),
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => CreateRequestScreen(provider: p),
                    ),
                  );
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}
