import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../i18n/app_localizations.dart';
import '../theme/app_colors.dart';
import 'request_detail_screen.dart';

class ClientRequestsScreen extends StatefulWidget {
  const ClientRequestsScreen({super.key});

  @override
  State<ClientRequestsScreen> createState() => _ClientRequestsScreenState();
}

class _ClientRequestsScreenState extends State<ClientRequestsScreen> {
  List<ServiceRequestModel> _requests = [];
  bool _isLoading = true;
  String? _errorMessage;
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
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: SingleChildScrollView(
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
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _loadRequests();
  }

  Future<void> _loadRequests() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final list = await ApiService.getRequests();
      if (mounted) {
        setState(() {
          _requests = list;
          _errorMessage = null;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.toString().replaceFirst('Exception: ', '');
          _isLoading = false;
        });
      }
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
            AppI18n.navRequests,
            style: const TextStyle(color: AppColors.slate900, fontWeight: FontWeight.bold, fontSize: 16),
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh, color: AppColors.emerald),
              onPressed: _loadRequests,
            ),
          ],
        ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator(color: AppColors.emerald))
            : _errorMessage != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.cloud_off_outlined, size: 42, color: AppColors.slate400),
                          const SizedBox(height: 12),
                          const Text('Impossible de charger vos demandes', style: TextStyle(fontWeight: FontWeight.bold)),
                          const SizedBox(height: 8),
                          Text(_errorMessage!, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.slate600)),
                          const SizedBox(height: 12),
                          FilledButton.icon(onPressed: _loadRequests, icon: const Icon(Icons.refresh), label: const Text('Réessayer')),
                        ],
                      ),
                    ),
                  )
            : RefreshIndicator(
                onRefresh: _loadRequests,
                color: AppColors.emerald,
                child: ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: _visibleRequests.length + 1,
                        itemBuilder: (ctx, idx) {
                          if (idx == 0) return _buildRequestFilters();
                          if (_visibleRequests.isEmpty) {
                            return Padding(
                              padding: const EdgeInsets.only(top: 54),
                              child: Center(
                                child: Text(
                                  AppI18n.isArabic
                                      ? (_requests.isEmpty
                                            ? 'لا توجد طلبات حالياً.'
                                            : 'لا توجد طلبات في هذه الفئة.')
                                      : (_requests.isEmpty
                                            ? 'Aucune demande pour le moment.'
                                            : 'Aucune demande dans cette catégorie.'),
                                  style: const TextStyle(color: AppColors.slate500),
                                ),
                              ),
                            );
                          }
                          final req = _visibleRequests[idx - 1];
                          final isClosed = req.isClosed;
                          return Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            decoration: BoxDecoration(
                              color: isClosed
                                  ? const Color(0xFFF1F5F9)
                                  : Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: isClosed
                                    ? AppColors.slate300
                                    : AppColors.slate200,
                              ),
                              boxShadow: isClosed
                                  ? const []
                                  : [
                                      BoxShadow(
                                        color: Colors.black.withValues(
                                          alpha: 0.03,
                                        ),
                                        blurRadius: 6,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                            ),
                            child: ListTile(
                              contentPadding: const EdgeInsets.all(14),
                              title: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(child: Text(
                                    req.serviceCategory,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: isClosed
                                          ? AppColors.slate500
                                          : AppColors.emerald,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                    ),
                                  )),
                                  Flexible(child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isClosed
                                          ? AppColors.slate200
                                          : (req.status == 'ACCEPTED'
                                                ? AppColors.emeraldBg
                                                : AppColors.slate100),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      isClosed
                                          ? '${AppI18n.closedBadgeLabel} • ${AppI18n.translateStatus(req.status)}'
                                          : AppI18n.translateStatus(req.status),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: isClosed
                                            ? AppColors.slate600
                                            : (req.status == 'ACCEPTED'
                                                  ? AppColors.emeraldText
                                                  : AppColors.slate700),
                                        fontWeight: FontWeight.bold,
                                        fontSize: 10,
                                      ),
                                    ),
                                  )),
                                ],
                              ),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const SizedBox(height: 4),
                                  Text(
                                    req.title,
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                      color: isClosed
                                          ? AppColors.slate600
                                          : AppColors.slate900,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${req.providerName ?? 'Artisan'} • ${req.casablancaDistrict}',
                                    style: const TextStyle(
                                      color: AppColors.slate500,
                                      fontSize: 12,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Wrap(
                                    spacing: 10,
                                    runSpacing: 2,
                                    children: [
                                      Text(
                                        '${AppI18n.openedAtLabel} : ${AppI18n.formatDateTime(req.createdAt)}',
                                        style: const TextStyle(
                                          color: AppColors.slate500,
                                          fontSize: 11,
                                        ),
                                      ),
                                      if (isClosed && req.closingDate != null)
                                        Text(
                                          '${AppI18n.closedAtLabel} : ${AppI18n.formatDateTime(req.closingDate)}',
                                          style: const TextStyle(
                                            color: AppColors.slate600,
                                            fontWeight: FontWeight.w600,
                                            fontSize: 11,
                                          ),
                                        ),
                                    ],
                                  ),
                                  if (req.tripEstimate != null) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      'Trajet : ~${req.tripEstimate!.drivingDistanceKm} km • ${req.tripEstimate!.durationMinutes} min'
                                      '${req.displacementMode == 'MODE_B_PROVIDER_MOVES' ? ' • Dépl. ~${req.tripEstimate!.suggestedTravelCostMad.toInt()} MAD' : ''}',
                                      style: TextStyle(
                                        color: isClosed
                                            ? AppColors.slate500
                                            : AppColors.slate600,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ],
                                  if (req.photos.isNotEmpty) ...[
                                    const SizedBox(height: 6),
                                    SizedBox(
                                      height: 42,
                                      child: ListView.builder(
                                        scrollDirection: Axis.horizontal,
                                        itemCount: req.photos.length,
                                        itemBuilder: (_, pIdx) => Padding(
                                          padding: const EdgeInsets.only(
                                            right: 6,
                                          ),
                                          child: ClipRRect(
                                            borderRadius: BorderRadius.circular(
                                              6,
                                            ),
                                            child: ColorFiltered(
                                              colorFilter: isClosed
                                                  ? const ColorFilter.mode(
                                                      Colors.grey,
                                                      BlendMode.saturation,
                                                    )
                                                  : const ColorFilter.mode(
                                                      Colors.transparent,
                                                      BlendMode.multiply,
                                                    ),
                                              child: Image.network(
                                                ApiService.mediaUrl(
                                                  req.photos[pIdx],
                                                ),
                                                width: 48,
                                                height: 42,
                                                fit: BoxFit.cover,
                                                errorBuilder: (context, error, stackTrace) =>
                                                    Container(
                                                      width: 48,
                                                      height: 42,
                                                      color: AppColors.slate200,
                                                      child: const Icon(
                                                        Icons.image_outlined,
                                                        size: 16,
                                                      ),
                                                    ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                  if (req.delayInfo != null) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      '⏰ ${AppI18n.delayAlertTitle} (+${req.delayInfo!.delayMinutes} min)',
                                      style: const TextStyle(
                                        color: AppColors.amberText,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ],
                                  if (req.latestQuote != null) ...[
                                    const SizedBox(height: 6),
                                    Text(
                                      '${AppI18n.quoteTitle} : ${req.latestQuote!.totalPrice.toInt()} MAD (${AppI18n.translateQuoteStatus(req.latestQuote!.status)})',
                                      style: TextStyle(
                                        color: isClosed
                                            ? AppColors.slate600
                                            : AppColors.emerald,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              trailing: const Icon(
                                Icons.chevron_right,
                                color: AppColors.slate400,
                              ),
                              onTap: () async {
                                await Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) =>
                                        RequestDetailScreen(request: req),
                                  ),
                                );
                                _loadRequests();
                              },
                            ),
                          );
                        },
                      ),
              ),
      ),
    );
  }
}
