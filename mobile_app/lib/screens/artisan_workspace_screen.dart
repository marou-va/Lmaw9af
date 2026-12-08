import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../i18n/app_localizations.dart';
import '../theme/app_colors.dart';
import 'request_detail_screen.dart';

class ArtisanWorkspaceScreen extends StatefulWidget {
  const ArtisanWorkspaceScreen({super.key});

  @override
  State<ArtisanWorkspaceScreen> createState() => _ArtisanWorkspaceScreenState();
}

class _ArtisanWorkspaceScreenState extends State<ArtisanWorkspaceScreen> {
  List<ServiceRequestModel> _requests = [];
  Map<String, dynamic>? _spatialInsights;
  bool _loadingRequests = true;
  bool _loadingSpatialInsights = true;
  String? _loadError;
  String? _spatialInsightsError;
  int _selectedFilter = 0;

  List<ServiceRequestModel> get _visibleRequests => switch (_selectedFilter) {
    0 => _requests.where((request) => !request.isClosed).toList(),
    1 => _requests
        .where((request) => request.isClosed && request.status != 'DISPUTE')
        .toList(),
    _ => _requests.where((request) => request.status == 'DISPUTE').toList(),
  };

  Widget _buildRequestFilters() {
    final labels = AppI18n.isArabic
        ? const ['المفتوحة', 'المغلقة', 'المبلغ عنها']
        : const ['Ouvertes', 'Fermées', 'Signalées'];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: List.generate(labels.length, (index) {
          final selected = _selectedFilter == index;
          return Padding(
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: ChoiceChip(
              label: Text(labels[index]),
              selected: selected,
              selectedColor: AppColors.emerald,
              backgroundColor: Colors.white,
              side: BorderSide(
                color: selected ? AppColors.emerald : AppColors.slate300,
              ),
              labelStyle: TextStyle(
                color: selected ? Colors.white : AppColors.slate700,
                fontWeight: FontWeight.w600,
              ),
              onSelected: (_) => setState(() => _selectedFilter = index),
            ),
          );
        }),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _loadRequests();
    _loadSpatialInsights();
  }

  Future<void> _refreshWorkspace() async {
    await Future.wait([_loadRequests(), _loadSpatialInsights()]);
  }

  Future<void> _loadRequests() async {
    try {
      final requests = await ApiService.getRequests();
      if (!mounted) return;
      setState(() {
        _requests = requests;
        _loadError = null;
        _loadingRequests = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadError = e.toString();
        _loadingRequests = false;
      });
    }
  }

  Future<void> _loadSpatialInsights() async {
    try {
      final insights = await ApiService.getProviderSpatialInsights();
      if (!mounted) return;
      setState(() {
        _spatialInsights = insights;
        _spatialInsightsError = null;
        _loadingSpatialInsights = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _spatialInsightsError = e.toString().replaceFirst('Exception: ', '');
        _loadingSpatialInsights = false;
      });
    }
  }

  Widget _buildSpatialInsightsCard() {
    final insights = _spatialInsights;
    final count = int.tryParse('${insights?['active_requests_count'] ?? 0}') ?? 0;
    final isHotspot = insights?['is_hotspot'] == true;
    final district = insights?['district_name']?.toString() ??
        ApiService.currentProviderProfile?.casablancaDistrict ?? 'Casablanca';

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 18),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.emerald.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.insights, color: AppColors.emerald, size: 20),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Demande dans votre secteur',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Actualiser',
                onPressed: _loadSpatialInsights,
                icon: const Icon(Icons.refresh, size: 18),
              ),
            ],
          ),
          Text('Casablanca • $district', style: const TextStyle(color: AppColors.slate500, fontSize: 11)),
          const SizedBox(height: 8),
          if (_loadingSpatialInsights)
            const LinearProgressIndicator(minHeight: 2)
          else if (_spatialInsightsError != null)
            Text(_spatialInsightsError!, style: const TextStyle(color: AppColors.slate500, fontSize: 12))
          else if (insights == null)
            const Text(
              'Sedona prépare la première analyse de ce quartier. Elle apparaîtra après le prochain traitement des demandes.',
              style: TextStyle(color: AppColors.slate600, fontSize: 12),
            )
          else
            Row(
              children: [
                Expanded(
                  child: Text(
                    '$count demande(s) active(s) dans le quartier',
                    style: const TextStyle(color: AppColors.slate700, fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                  decoration: BoxDecoration(
                    color: isHotspot ? const Color(0xFFFFF1E8) : AppColors.emeraldBg,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    isHotspot ? 'Forte demande' : 'Activité normale',
                    style: TextStyle(
                      color: isHotspot ? Colors.deepOrange : AppColors.emerald,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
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
    final provider = ApiService.currentProviderProfile;

    return Directionality(
      textDirection: AppI18n.textDirection,
      child: Scaffold(
        backgroundColor: AppColors.slate50,
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0.5,
          title: Text(
            AppI18n.navArtisanRequests,
            style: const TextStyle(color: AppColors.slate900, fontWeight: FontWeight.bold, fontSize: 16),
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh, color: AppColors.emerald),
            onPressed: _refreshWorkspace,
            ),
          ],
        ),
        body: RefreshIndicator(
          onRefresh: _refreshWorkspace,
          color: AppColors.emerald,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.emerald.withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    const CircleAvatar(
                      radius: 24,
                      backgroundColor: AppColors.emerald,
                      child: Icon(Icons.verified, color: Colors.white, size: 28),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            provider?.publicName ?? ApiService.currentUser?.fullName ?? AppI18n.navArtisanProfile,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                          ),
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: AppColors.emeraldBg,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  (provider?.isApproved ?? false) ? AppI18n.verifiedBadge : AppI18n.pendingBadge,
                                  style: const TextStyle(color: AppColors.emerald, fontSize: 10, fontWeight: FontWeight.bold),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            provider == null
                                ? AppI18n.navArtisanProfile
                                : 'CIN vérifiée : ${provider.cinNumber ?? '—'} • Casablanca, ${provider.casablancaDistrict}',
                            style: const TextStyle(color: AppColors.slate500, fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              _buildSpatialInsightsCard(),

              const Text(
                'Demandes d\'intervention reçues',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppColors.slate900),
              ),
              const SizedBox(height: 10),
              _buildRequestFilters(),
              const SizedBox(height: 10),

              if (_loadingRequests)
                const Center(child: Padding(
                  padding: EdgeInsets.all(24),
                  child: CircularProgressIndicator(),
                ))
              else if (_loadError != null)
                Center(
                  child: TextButton.icon(
                    onPressed: () {
                      setState(() => _loadingRequests = true);
                      _loadRequests();
                    },
                    icon: const Icon(Icons.refresh),
                    label: Text(_loadError!),
                  ),
                )
              else if (_visibleRequests.isEmpty)
                Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      _requests.isEmpty
                          ? 'Aucune demande reçue pour le moment.'
                          : 'Aucune demande dans cette catégorie.',
                    ),
                  ),
                )
              else
              ..._visibleRequests.map((r) {
                final isClosed = r.isClosed;
                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: isClosed ? const Color(0xFFF1F5F9) : Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isClosed ? AppColors.slate300 : AppColors.slate200,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              r.serviceCategory,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: isClosed ? AppColors.slate500 : AppColors.emerald,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: isClosed ? AppColors.slate200 : AppColors.slate100,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                isClosed
                                    ? '${AppI18n.closedBadgeLabel} • ${AppI18n.translateStatus(r.status)}'
                                    : AppI18n.translateStatus(r.status),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: isClosed ? AppColors.slate600 : AppColors.slate800,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        r.title,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          color: isClosed
                              ? AppColors.slate600
                              : AppColors.slate900,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                        decoration: BoxDecoration(
                          color: r.urgency == 'EMERGENCY' ? AppColors.amberBg : AppColors.emeraldBg,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(r.urgency == 'EMERGENCY' ? Icons.priority_high : Icons.schedule, size: 14, color: r.urgency == 'EMERGENCY' ? AppColors.amberText : AppColors.emerald),
                            const SizedBox(width: 5),
                            Text(
                              '${AppI18n.isArabic ? 'الموعد المطلوب' : 'Délai souhaité'} : ${AppI18n.translateUrgency(r.urgency)}',
                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: r.urgency == 'EMERGENCY' ? AppColors.amberText : AppColors.emeraldText),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        r.description,
                        style: const TextStyle(
                          color: AppColors.slate600,
                          fontSize: 12,
                        ),
                      ),
                      if (r.clientName != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Client : ${r.clientName}',
                          style: const TextStyle(
                            color: AppColors.slate700,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 10,
                        runSpacing: 2,
                        children: [
                          Text(
                            '${AppI18n.openedAtLabel} : ${AppI18n.formatDateTime(r.createdAt)}',
                            style: const TextStyle(
                              color: AppColors.slate500,
                              fontSize: 11,
                            ),
                          ),
                          if (isClosed && r.closingDate != null)
                            Text(
                              '${AppI18n.closedAtLabel} : ${AppI18n.formatDateTime(r.closingDate)}',
                              style: const TextStyle(
                                color: AppColors.slate600,
                                fontWeight: FontWeight.w600,
                                fontSize: 11,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Quartier : ${r.casablancaDistrict} • Mode : ${r.displacementMode}',
                        style: const TextStyle(
                          color: AppColors.slate500,
                          fontSize: 11,
                        ),
                      ),
                      if (r.tripEstimate != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Trajet estimé : ~${r.tripEstimate!.drivingDistanceKm} km • ${r.tripEstimate!.durationMinutes} min'
                          '${r.displacementMode == 'MODE_B_PROVIDER_MOVES' ? ' • Dépl. suggéré ~${r.tripEstimate!.suggestedTravelCostMad.toInt()} MAD' : ''}',
                          style: TextStyle(
                            color: isClosed
                                ? AppColors.slate500
                                : AppColors.emeraldText,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                      if (r.photos.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        SizedBox(
                          height: 48,
                          child: ListView.builder(
                            scrollDirection: Axis.horizontal,
                            itemCount: r.photos.length,
                            itemBuilder: (_, pIdx) => Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: Image.network(
                                  ApiService.mediaUrl(r.photos[pIdx]),
                                  width: 56,
                                  height: 48,
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stackTrace) => Container(
                                    width: 56,
                                    height: 48,
                                    color: AppColors.slate200,
                                    child: const Icon(
                                      Icons.image_outlined,
                                      size: 18,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),

                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: isClosed
                                    ? AppColors.slate500
                                    : AppColors.emerald,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              icon: const Icon(
                                Icons.calculate_outlined,
                                size: 16,
                              ),
                              label: Text(
                                isClosed
                                    ? 'Consulter (Fermée)'
                                    : 'Ouvrir la demande',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              onPressed: () async {
                                await Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        RequestDetailScreen(request: r),
                                  ),
                                );
                                _loadRequests();
                              },
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              }),
            ],
          ),
        ),
        ),
      ),
    );
  }
}
