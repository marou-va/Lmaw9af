import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../i18n/app_localizations.dart';
import '../theme/app_colors.dart';
import 'create_request_screen.dart';

class ProviderDetailScreen extends StatefulWidget {
  final ProviderProfileModel initialProvider;
  final double? userLat;
  final double? userLon;
  final bool isGpsActive;

  const ProviderDetailScreen({
    super.key,
    required this.initialProvider,
    this.userLat,
    this.userLon,
    this.isGpsActive = false,
  });

  @override
  State<ProviderDetailScreen> createState() => _ProviderDetailScreenState();
}

class _ProviderDetailScreenState extends State<ProviderDetailScreen> {
  late ProviderProfileModel provider;
  List<ReviewModel> reviews = [];
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    provider = widget.initialProvider;
    _loadDetail();
  }

  Future<void> _loadDetail() async {
    try {
      final res = await ApiService.getProviderDetail(provider.id);
      if (mounted) {
        setState(() {
          provider = res.provider;
          reviews = res.reviews;
          isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => isLoading = false);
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
          title: Text(
            provider.publicName,
            style: const TextStyle(color: AppColors.slate900, fontWeight: FontWeight.bold, fontSize: 16),
          ),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back, color: AppColors.slate900),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Carte en-tête artisan
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.slate200),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 36,
                          backgroundColor: AppColors.slate100,
                          backgroundImage: NetworkImage(provider.avatarUrl),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                provider.publicName,
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17, color: AppColors.slate900),
                              ),
                              const SizedBox(height: 4),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: AppColors.emeraldBg,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.verified, color: AppColors.emerald, size: 14),
                                    const SizedBox(width: 4),
                                    Text(
                                      AppI18n.verifiedBadge,
                                      style: const TextStyle(color: AppColors.emeraldText, fontSize: 11, fontWeight: FontWeight.bold),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  const Icon(Icons.location_on, size: 14, color: AppColors.slate500),
                                  const SizedBox(width: 3),
                                  Text(
                                    'Casablanca • ${provider.casablancaDistrict}',
                                    style: const TextStyle(color: AppColors.slate600, fontSize: 12),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 24),

                    // Stats rapides
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _buildStat(
                          Icons.star,
                          AppColors.amber,
                          '${provider.averageRating}',
                          '${provider.reviewsCount} avis',
                        ),
                        _buildStat(
                          Icons.work_history,
                          AppColors.emerald,
                          '${provider.experienceYears} ans',
                          AppI18n.isArabic ? 'الخبرة' : 'Expérience',
                        ),
                        _buildStat(
                          Icons.payments_outlined,
                          AppColors.emerald,
                          '${provider.indicativeHourlyRate.toInt()} MAD',
                          AppI18n.isArabic ? 'في الساعة' : 'Tarif / h',
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    Text(
                      provider.bio,
                      style: const TextStyle(color: AppColors.slate700, fontSize: 13, height: 1.4),
                    ),
                    const SizedBox(height: 12),

                    // Langues & Métiers
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        ...provider.trades.map((t) => Chip(
                              label: Text(t, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                              backgroundColor: AppColors.emeraldBg,
                              side: BorderSide.none,
                              visualDensity: VisualDensity.compact,
                            )),
                        ...provider.languages.map((l) => Chip(
                              label: Text(l, style: const TextStyle(fontSize: 11)),
                              backgroundColor: AppColors.slate100,
                              side: BorderSide.none,
                              visualDensity: VisualDensity.compact,
                            )),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // Portfolio Réalisations
              Text(
                AppI18n.isArabic ? 'معرض الأعمال والمنجزات' : 'Portfolio & Réalisations',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppColors.slate900),
              ),
              const SizedBox(height: 10),

              if (provider.portfolio.isEmpty)
                Container(
                  padding: const EdgeInsets.all(16),
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.slate200),
                  ),
                  child: Text(
                    AppI18n.isArabic ? 'لا توجد صور أعمال حالياً.' : 'Aucune photo de réalisation publiée pour le moment.',
                    style: const TextStyle(color: AppColors.slate500, fontSize: 12),
                  ),
                )
              else
                SizedBox(
                  height: 190,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    itemCount: provider.portfolio.length,
                    itemBuilder: (ctx, i) {
                      final item = provider.portfolio[i];
                      return Container(
                        width: 230,
                        margin: const EdgeInsets.only(right: 12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.slate200),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ClipRRect(
                              borderRadius: const BorderRadius.vertical(top: Radius.circular(13)),
                              child: Image.network(
                                ApiService.mediaUrl(item.imageUrl),
                                height: 115,
                                width: double.infinity,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => Container(
                                  height: 115,
                                  color: AppColors.slate200,
                                  child: const Icon(Icons.image_not_supported),
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(8),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    item.description,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(color: AppColors.slate500, fontSize: 10),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),

              const SizedBox(height: 20),

              // Avis clients vérifiés
              Text(
                AppI18n.isArabic ? 'تقييمات الزبناء' : 'Avis Clients Vérifiés (${reviews.length})',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppColors.slate900),
              ),
              const SizedBox(height: 10),

              if (isLoading)
                const Center(child: CircularProgressIndicator(color: AppColors.emerald))
              else if (reviews.isEmpty)
                Text(
                  AppI18n.isArabic ? 'لا توجد تقييمات بعد.' : 'Aucun avis publié pour cet artisan.',
                  style: const TextStyle(color: AppColors.slate500, fontSize: 12),
                )
              else
                ...reviews.map((r) => Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.slate200),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(r.clientName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                              Row(
                                children: List.generate(
                                  r.rating,
                                  (_) => const Icon(Icons.star, color: AppColors.amber, size: 14),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(r.comment, style: const TextStyle(color: AppColors.slate700, fontSize: 12)),
                        ],
                      ),
                    )),

              const SizedBox(height: 80),
            ],
          ),
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: SizedBox(
              height: 48,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.emerald,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                icon: const Icon(Icons.send_rounded, size: 18),
                label: Text(
                  AppI18n.requestService,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => CreateRequestScreen(
                        provider: provider,
                        initialLat: widget.userLat,
                        initialLon: widget.userLon,
                        isInitialGps: widget.isGpsActive,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStat(IconData icon, Color color, String value, String label) {
    return Column(
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 16),
            const SizedBox(width: 4),
            Text(value, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
          ],
        ),
        const SizedBox(height: 2),
        Text(label, style: const TextStyle(color: AppColors.slate500, fontSize: 11)),
      ],
    );
  }
}
