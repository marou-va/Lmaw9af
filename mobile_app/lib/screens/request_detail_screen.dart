import 'package:flutter/material.dart';
import 'dart:async';
import 'dart:io';
import 'package:audioplayers/audioplayers.dart';
import 'package:image_picker/image_picker.dart';
import 'package:record/record.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;
import '../models/models.dart';
import '../services/api_service.dart';
import '../services/location_service.dart';
import '../i18n/app_localizations.dart';
import '../theme/app_colors.dart';
import '../widgets/casablanca_map_view.dart';

class RequestDetailScreen extends StatefulWidget {
  final ServiceRequestModel request;

  const RequestDetailScreen({super.key, required this.request});

  @override
  State<RequestDetailScreen> createState() => _RequestDetailScreenState();
}

class _RequestDetailScreenState extends State<RequestDetailScreen>
    with WidgetsBindingObserver {
  late ServiceRequestModel req;
  ProviderProfileModel? provider;
  QuoteModel? latestQuote;
  List<ChatMessageModel> messages = [];
  String? clientName;

  bool isLoading = true;
  bool isSendingMsg = false;
  final _msgController = TextEditingController();
  final _scrollController = ScrollController();
  final _imagePicker = ImagePicker();
  final _audioRecorder = AudioRecorder();
  io.Socket? _socket;
  StreamSubscription<dynamic>? _positionSubscription;
  List<LiveLocationModel> _liveLocations = [];
  final Set<String> _sharingUserIds = {};
  bool _isSharingLocation = false;
  bool _isRecording = false;
  bool _requestDetailsExpanded = false;
  Map<String, dynamic>? _spatialAnalysis;
  Timer? _spatialAnalysisPollTimer;
  int _spatialAnalysisPollAttempts = 0;
  bool _isLoadingSpatialAnalysis = false;
  String? _spatialAnalysisError;

  bool get isProvider => ApiService.currentUser?.role == UserRole.provider;
  bool get isClient => ApiService.currentUser?.role == UserRole.client;

  TripEstimateModel? _fallbackTripEstimate;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    req = widget.request;
    latestQuote = widget.request.latestQuote;
    _loadDetail();
    _initSocket();
  }

  void _initSocket() {
    _socket = ApiService.connectRequestSocket(req.id);
    _socket?.on('new_message', (data) {
      if (!mounted) return;
      if (data is Map<String, dynamic>) {
        final msg = ChatMessageModel.fromJson(data);
        if (!messages.any((m) => m.id == msg.id)) {
          setState(() => messages.add(msg));
        }
      } else {
        _loadDetail();
      }
    });
    _socket?.on('quote_updated', (_) => _loadDetail());
    _socket?.on('quote_accepted', (_) => _loadDetail());
    _socket?.on('delay_declared', (_) => _loadDetail());
    _socket?.on('location_snapshot', _handleLocationSnapshot);
    _socket?.on('live_location_update', _handleLiveLocationUpdate);
    _socket?.on('location_sharing_state', _handleSharingState);
    _socket?.on('location_tracking_ended', (_) {
      _positionSubscription?.cancel();
      if (!mounted) return;
      setState(() {
        _isSharingLocation = false;
        _sharingUserIds.clear();
        _liveLocations.clear();
      });
    });
    _socket?.on('location_error', (data) {
      if (!mounted) return;
      final message = data is Map ? data['message']?.toString() : null;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message ?? 'Erreur du partage de localisation.'),
          backgroundColor: Colors.red,
        ),
      );
    });
  }

  void _handleLocationSnapshot(dynamic data) {
    if (data is! Map) return;
    final rawLocations = data['locations'];
    final rawSharingUsers = data['sharingUserIds'];
    final locations = rawLocations is List
        ? rawLocations
              .whereType<Map>()
              .map(
                (item) =>
                    LiveLocationModel.fromJson(Map<String, dynamic>.from(item)),
              )
              .toList()
        : <LiveLocationModel>[];
    if (!mounted) return;
    setState(() {
      _liveLocations = locations;
      _sharingUserIds
        ..clear()
        ..addAll(
          rawSharingUsers is List
              ? rawSharingUsers.map((id) => id.toString())
              : const [],
        );
      _isSharingLocation = _sharingUserIds.contains(ApiService.currentUser?.id);
    });
  }

  void _handleLiveLocationUpdate(dynamic data) {
    if (data is! Map) return;
    final location = LiveLocationModel.fromJson(
      Map<String, dynamic>.from(data),
    );
    if (!mounted) return;
    setState(() {
      _liveLocations.removeWhere((item) => item.userId == location.userId);
      _liveLocations.add(location);
    });
  }

  void _handleSharingState(dynamic data) {
    if (data is! Map) return;
    final userId = data['userId']?.toString();
    if (userId == null) return;
    final sharing = data['sharing'] == true;
    if (!mounted) return;
    setState(() {
      if (sharing) {
        _sharingUserIds.add(userId);
      } else {
        _sharingUserIds.remove(userId);
        _liveLocations.removeWhere((location) => location.userId == userId);
      }
      if (userId == ApiService.currentUser?.id) _isSharingLocation = sharing;
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _socket?.emit('location_share_stop');
    _positionSubscription?.cancel();
    _socket?.disconnect();
    _socket?.dispose();
    _msgController.dispose();
    _scrollController.dispose();
    _audioRecorder.dispose();
    _spatialAnalysisPollTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && _isSharingLocation) {
      unawaited(_stopLocationSharing());
    }
  }

  Future<void> _loadDetail() async {
    try {
      final detail = await ApiService.getRequestDetail(req.id);
      if (!mounted) return;
      setState(() {
        req = detail.request;
        provider = detail.provider;
        latestQuote = detail.latestQuote;
        messages = detail.messages;
        clientName = detail.clientName;
        isLoading = false;
      });
      _startSpatialAnalysisPolling();
      if (req.tripEstimate == null && provider != null) {
        try {
          final est = await ApiService.estimateTrip(
            originLat: req.latitude,
            originLon: req.longitude,
            destLat: provider!.latitude,
            destLon: provider!.longitude,
            displacementMode: req.displacementMode,
            providerId: req.providerId,
          );
          if (mounted) {
            setState(
              () => _fallbackTripEstimate = TripEstimateModel.fromJson(est),
            );
          }
        } catch (_) {}
      }
    } catch (e) {
      if (mounted) setState(() => isLoading = false);
    }
  }

  void _startSpatialAnalysisPolling() {
    _spatialAnalysisPollTimer?.cancel();
    _spatialAnalysisPollAttempts = 0;
    unawaited(_loadSpatialAnalysis());
    _spatialAnalysisPollTimer = Timer.periodic(const Duration(seconds: 5), (timer) {
      if (_spatialAnalysis != null || _spatialAnalysisPollAttempts >= 24) {
        timer.cancel();
        return;
      }
      _spatialAnalysisPollAttempts++;
      unawaited(_loadSpatialAnalysis());
    });
  }

  Future<void> _loadSpatialAnalysis() async {
    if (_isLoadingSpatialAnalysis || _spatialAnalysis != null) return;
    _isLoadingSpatialAnalysis = true;
    try {
      final analysis = await ApiService.getRequestSpatialAnalysis(req.id);
      if (!mounted) return;
      if (analysis != null) _spatialAnalysisPollTimer?.cancel();
      setState(() {
        _spatialAnalysis = analysis;
        _spatialAnalysisError = null;
      });
    } catch (error) {
      if (!mounted) return;
      _spatialAnalysisPollTimer?.cancel();
      setState(() => _spatialAnalysisError = error.toString().replaceFirst('Exception: ', ''));
    } finally {
      _isLoadingSpatialAnalysis = false;
    }
  }

  Future<void> _acceptQuote() async {
    try {
      await ApiService.acceptQuote(req.id);
      await _loadDetail();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppI18n.isArabic
                ? 'تم قبول الدوفي! السعر ثابت وتم كشف العنوان.'
                : 'Devis accepté ! Prix figé et adresse exacte débloquée.',
          ),
          backgroundColor: AppColors.emerald,
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _changeStatus(String newStatus, {String? disputeReason}) async {
    try {
      await ApiService.updateRequestStatus(
        req.id,
        newStatus,
        disputeReason: disputeReason,
      );
      await _loadDetail();
      if (newStatus == 'CLOSED_BY_CLIENT' && mounted) {
        _openReviewDialog();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<io.Socket?> _ensureSocketConnected() async {
    var socket = _socket;
    if (socket == null) {
      _initSocket();
      socket = _socket;
    } else if (!socket.connected) {
      socket.connect();
    }
    if (socket == null) return null;
    if (socket.connected) return socket;
    for (var i = 0; i < 10; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 250));
      if (socket.connected) return socket;
    }
    return socket.connected ? socket : null;
  }

  Future<void> _startLocationSharing() async {
    try {
      await LocationService.ensureLocationPermission();
      final current = await LocationService.getCurrentPosition(
        throwOnError: true,
      );
      if (current == null) {
        throw StateError('Impossible de récupérer votre position GPS.');
      }
      final socket = await _ensureSocketConnected();
      if (socket == null) {
        throw StateError(
          'La connexion temps réel n’est pas disponible. Vérifiez que le serveur API est accessible.',
        );
      }

      final me = ApiService.currentUser;
      if (me != null && mounted) {
        setState(() {
          _isSharingLocation = true;
          _sharingUserIds.add(me.id);
          _liveLocations.removeWhere((l) => l.userId == me.id);
          _liveLocations.add(
            LiveLocationModel(
              userId: me.id,
              role: me.role == UserRole.provider ? 'PROVIDER' : 'CLIENT',
              latitude: current.latitude,
              longitude: current.longitude,
              updatedAt: DateTime.now().toIso8601String(),
            ),
          );
        });
      }

      socket.emit('location_share_start', {
        'latitude': current.latitude,
        'longitude': current.longitude,
      });
      socket.emit('location_update', {
        'latitude': current.latitude,
        'longitude': current.longitude,
      });
      await _positionSubscription?.cancel();
      _positionSubscription = LocationService.watchPosition().listen(
        (position) {
          socket.emit('location_update', {
            'latitude': position.latitude,
            'longitude': position.longitude,
          });
        },
        onError: (Object error) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Erreur GPS : $error'),
              backgroundColor: Colors.red,
            ),
          );
        },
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
    }
  }

  Future<void> _stopLocationSharing() async {
    await _positionSubscription?.cancel();
    _positionSubscription = null;
    _socket?.emit('location_share_stop');
    if (mounted) {
      setState(() {
        _isSharingLocation = false;
        _liveLocations.removeWhere(
          (location) => location.userId == ApiService.currentUser?.id,
        );
        _sharingUserIds.remove(ApiService.currentUser?.id);
      });
    }
  }

  Future<bool> _askForTravelOutcome() async {
    final priceRequired = req.displacementMode == 'MODE_B_PROVIDER_MOVES';
    return await showDialog<bool>(
      context: context,
      builder: (_) => _TravelOutcomeDialog(
        priceRequired: priceRequired,
        onSave: (price, minutes) => ApiService.submitTravelOutcome(
          requestId: req.id,
          actualTravelPrice: price,
          actualTravelMinutes: minutes,
        ),
      ),
    ) ?? false;
  }

  Future<void> _finishWork() async {
    if (req.displacementMode == 'MODE_B_PROVIDER_MOVES' &&
        req.travelOutcome == null) {
      if (!await _askForTravelOutcome()) return;
    }
    await _changeStatus('COMPLETED_BY_PROVIDER');
  }

  Future<void> _closeWork() async {
    if (req.displacementMode == 'MODE_A_CLIENT_MOVES' &&
        req.travelOutcome == null) {
      if (!await _askForTravelOutcome()) return;
    }
    await _changeStatus('CLOSED_BY_CLIENT');
  }

  Future<void> _reportDispute() async {
    final reason = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Signaler un litige'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Un litige signale un désaccord sur la demande ou la prestation et demande un examen par l’équipe.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: reason,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Expliquez le problème',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Envoyer le signalement'),
          ),
        ],
      ),
    );
    if (confirmed == true && reason.text.trim().isNotEmpty) {
      await _changeStatus('DISPUTE', disputeReason: reason.text.trim());
    }
    reason.dispose();
  }

  Future<void> _sendMessage({
    String? attachmentUrl,
    String? attachmentText,
  }) async {
    final text = _msgController.text.trim();
    final content = text.isNotEmpty ? text : (attachmentText ?? '');
    if ((content.isEmpty && attachmentUrl == null) || isSendingMsg) return;
    if (text.isNotEmpty) _msgController.clear();
    setState(() => isSendingMsg = true);
    try {
      final sent = await ApiService.sendMessage(
        req.id,
        content,
        attachmentUrl: attachmentUrl,
      );
      if (!mounted) return;
      if (!messages.any((m) => m.id == sent.id)) {
        setState(() => messages.add(sent));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => isSendingMsg = false);
    }
  }

  Future<void> _pickAndSendPhoto() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (context) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Prendre une photo'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choisir dans la galerie'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;
    XFile? image;
    try {
      image = await _imagePicker.pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 80,
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Impossible d’ouvrir la caméra ou la galerie sur cet appareil.',
            ),
          ),
        );
      }
      return;
    }
    if (image == null) return;
    try {
      final rawName = image.name.isNotEmpty ? image.name : 'photo.jpg';
      final filename = rawName.contains('.') ? rawName : '$rawName.jpg';
      final ext = filename.split('.').last.toLowerCase();
      final mimeType =
          (image.mimeType != null && image.mimeType!.startsWith('image/'))
          ? image.mimeType!
          : (ext == 'png'
                ? 'image/png'
                : (ext == 'webp' ? 'image/webp' : 'image/jpeg'));
      final url = await ApiService.uploadMedia(
        bytes: await image.readAsBytes(),
        filename: filename,
        mimeType: mimeType,
      );
      await _sendMessage(
        attachmentUrl: url,
        attachmentText: 'Photo du problème',
      );
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Future<void> _toggleRecording() async {
    if (_isRecording) {
      final path = await _audioRecorder.stop();
      if (mounted) setState(() => _isRecording = false);
      if (path == null) return;
      try {
        final file = File(path);
        final url = await ApiService.uploadMedia(
          bytes: await file.readAsBytes(),
          filename: 'message-${DateTime.now().millisecondsSinceEpoch}.m4a',
          mimeType: 'audio/mp4',
        );
        await _sendMessage(attachmentUrl: url, attachmentText: 'Message vocal');
      } catch (e) {
        if (mounted)
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(e.toString())));
      }
      return;
    }
    try {
      if (!await _audioRecorder.hasPermission()) {
        throw Exception(
          'Autorisez l’accès au microphone pour enregistrer un message vocal.',
        );
      }
      final path =
          '${Directory.systemTemp.path}${Platform.pathSeparator}lmaw9af-${DateTime.now().millisecondsSinceEpoch}.m4a';
      await _audioRecorder.start(
        const RecordConfig(encoder: AudioEncoder.aacLc),
        path: path,
      );
      if (mounted) setState(() => _isRecording = true);
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  // Modal Artisan : Émettre un Devis avec justification détaillée des achats
  Future<void> _openQuoteBuilderDialog() async {
    final bool travelAllowed = req.displacementMode == 'MODE_B_PROVIDER_MOVES';
    Map<String, dynamic> recommendation = {};
    try {
      await _captureProviderLocationForEstimate();
      recommendation = await ApiService.getQuoteRecommendation(req.id);
    } catch (e) {
      if (mounted && travelAllowed) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Recommandation indisponible : $e'),
            backgroundColor: Colors.orange,
          ),
        );
      }
    }
    if (!mounted) return;
    final recommendedTravelPrice =
        (recommendation['travelPrice'] as num?)?.toDouble() ?? 0;
    final recommendedTravelMinutes =
        (recommendation['estimatedTravelMinutes'] as num?)?.toInt() ?? 0;
    final recommendedWorkDuration =
        recommendation['estimatedDuration']?.toString() ?? '1 h 30';
    final drivingDistanceKm =
        (recommendation['drivingDistanceKm'] as num?)?.toDouble() ?? 0;
    final laborCtrl = TextEditingController(
      text: latestQuote?.laborPrice.toStringAsFixed(0) ?? '',
    );
    final travelCtrl = TextEditingController(
      text: travelAllowed
          ? (latestQuote != null && !latestQuote!.travelPriceRecommended
                ? latestQuote!.travelPrice.toStringAsFixed(0)
                : recommendedTravelPrice.round().toString())
          : '0',
    );
    final travelMinutesCtrl = TextEditingController(
      text:
          latestQuote != null && !latestQuote!.estimatedTravelMinutesRecommended
          ? latestQuote!.estimatedTravelMinutes.toString()
          : recommendedTravelMinutes.toString(),
    );
    final durationCtrl = TextEditingController(
      text: latestQuote != null && !latestQuote!.estimatedDurationRecommended
          ? latestQuote!.estimatedDuration
          : recommendedWorkDuration,
    );
    final notesCtrl = TextEditingController(text: latestQuote?.notes ?? '');
    final justifCtrl = TextEditingController(
      text: latestQuote?.materialJustification ?? '',
    );

    final List<MaterialItemModel> items = List.from(
      latestQuote?.materialItems ?? [],
    );
    final itemNameCtrl = TextEditingController();
    final itemQtyCtrl = TextEditingController(text: '1');
    final itemPriceCtrl = TextEditingController();
    final itemReceiptCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final matTotal = items.fold<double>(0, (s, e) => s + e.total);
          final laborVal = double.tryParse(laborCtrl.text) ?? 0;
          final travelVal = travelAllowed
              ? (double.tryParse(travelCtrl.text) ?? recommendedTravelPrice)
              : 0.0;
          final grandTotal = laborVal + travelVal + matTotal;

          return AlertDialog(
            title: Text(
              AppI18n.isArabic
                  ? 'إعداد الدوفي وتبرير المشتريات'
                  : 'Émettre le Devis & Justifier les Achats',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
            content: SizedBox(
              width: double.maxFinite,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (recommendation.isNotEmpty) ...[
                      Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.emeraldBg,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: AppColors.emerald.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Estimation trajet : ${drivingDistanceKm.toStringAsFixed(1)} km • ~$recommendedTravelMinutes min',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.bold,
                                color: AppColors.emeraldText,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Dépl. suggéré : ${recommendedTravelPrice.toInt()} MAD • Intervention : $recommendedWorkDuration',
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.emeraldText,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                  foregroundColor: AppColors.emeraldText,
                                ),
                                icon: const Icon(Icons.auto_fix_high, size: 14),
                                label: const Text(
                                  'Appliquer les recommandations',
                                  style: TextStyle(fontSize: 11),
                                ),
                                onPressed: () {
                                  setDialogState(() {
                                    if (travelAllowed) {
                                      travelCtrl.text = recommendedTravelPrice
                                          .round()
                                          .toString();
                                    }
                                    if (req.displacementMode != 'NO_TRAVEL') {
                                      travelMinutesCtrl.text =
                                          recommendedTravelMinutes.toString();
                                    }
                                    durationCtrl.text = recommendedWorkDuration;
                                  });
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    TextField(
                      controller: laborCtrl,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setDialogState(() {}),
                      decoration: InputDecoration(
                        labelText: '${AppI18n.laborCost} (MAD)',
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: travelCtrl,
                      enabled: travelAllowed,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setDialogState(() {}),
                      decoration: InputDecoration(
                        labelText: '${AppI18n.travelCost} (MAD)',
                        helperText: travelAllowed
                            ? AppI18n.travelPriceRecommendationHint(
                                recommendedTravelPrice.round(),
                              )
                            : AppI18n.isArabic
                            ? '0 درهم إلزامي (الخيار أ / بدون تنقل)'
                            : '0 MAD imposé (Mode A / Sans déplacement)',
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: travelMinutesCtrl,
                      enabled: req.displacementMode != 'NO_TRAVEL',
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setDialogState(() {}),
                      decoration: InputDecoration(
                        labelText: AppI18n.estimatedTravelDuration,
                        helperText: req.displacementMode == 'NO_TRAVEL'
                            ? AppI18n.noTravelDurationHint
                            : AppI18n.travelTimeRecommendationHint(
                                recommendedTravelMinutes,
                              ),
                        isDense: true,
                      ),
                    ),
                    const Divider(height: 20),

                    Text(
                      AppI18n.materialJustificationTitle,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                        color: AppColors.emeraldText,
                      ),
                    ),
                    const SizedBox(height: 6),

                    // Liste des achats déjà ajoutés
                    ...items.asMap().entries.map((entry) {
                      final idx = entry.key;
                      final it = entry.value;
                      return Container(
                        margin: const EdgeInsets.only(bottom: 4),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.slate50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppColors.slate200),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${it.name} (x${it.quantity})',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  if (it.receiptNote.isNotEmpty)
                                    Text(
                                      it.receiptNote,
                                      style: const TextStyle(
                                        fontSize: 10,
                                        color: AppColors.slate500,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            Text(
                              '${it.total.toInt()} MAD',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: AppColors.emerald,
                              ),
                            ),
                            IconButton(
                              icon: const Icon(
                                Icons.delete_outline,
                                size: 16,
                                color: Colors.red,
                              ),
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(),
                              onPressed: () {
                                setDialogState(() => items.removeAt(idx));
                              },
                            ),
                          ],
                        ),
                      );
                    }),

                    // Ajouter un achat/fourniture
                    Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: TextField(
                            controller: itemNameCtrl,
                            decoration: const InputDecoration(
                              hintText: 'Pièce / Achat',
                              isDense: true,
                            ),
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: TextField(
                            controller: itemQtyCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              hintText: 'Qté',
                              isDense: true,
                            ),
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: TextField(
                            controller: itemPriceCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              hintText: 'MAD',
                              isDense: true,
                            ),
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: itemReceiptCtrl,
                            decoration: const InputDecoration(
                              hintText:
                                  'Justificatif (ex: Quincaillerie, facture)',
                              isDense: true,
                            ),
                            style: const TextStyle(fontSize: 11),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(
                            Icons.add_circle,
                            color: AppColors.emerald,
                          ),
                          onPressed: () {
                            final name = itemNameCtrl.text.trim();
                            final qty = int.tryParse(itemQtyCtrl.text) ?? 1;
                            final price =
                                double.tryParse(itemPriceCtrl.text) ?? 0;
                            if (name.isEmpty) return;
                            setDialogState(() {
                              items.add(
                                MaterialItemModel(
                                  id: 'mat_${DateTime.now().millisecondsSinceEpoch}',
                                  name: name,
                                  quantity: qty,
                                  unitPrice: price,
                                  total: qty * price,
                                  receiptNote: itemReceiptCtrl.text.trim(),
                                ),
                              );
                              itemNameCtrl.clear();
                              itemPriceCtrl.clear();
                              itemReceiptCtrl.clear();
                              itemQtyCtrl.text = '1';
                            });
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: justifCtrl,
                      decoration: const InputDecoration(
                        labelText:
                            'Note justification achats (ticket, garantie...)',
                        isDense: true,
                      ),
                      style: const TextStyle(fontSize: 12),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: durationCtrl,
                      decoration: InputDecoration(
                        labelText: AppI18n.estimatedWorkDuration,
                        helperText: durationCtrl.text.trim().isEmpty
                            ? AppI18n.estimatedWorkDurationHint
                            : null,
                        isDense: true,
                      ),
                      style: const TextStyle(fontSize: 12),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: notesCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Notes générales',
                        isDense: true,
                      ),
                      style: const TextStyle(fontSize: 12),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.emeraldBg,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'TOTAL FIGÉ :',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                          Text(
                            '${grandTotal.toInt()} MAD',
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 16,
                              color: AppColors.emerald,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(AppI18n.isArabic ? 'إلغاء' : 'Annuler'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.emerald,
                  foregroundColor: Colors.white,
                ),
                onPressed: () async {
                  Navigator.pop(ctx);
                  try {
                    await ApiService.submitQuote(
                      requestId: req.id,
                      laborPrice: laborVal,
                      travelPrice: travelAllowed
                          ? double.tryParse(travelCtrl.text.trim())
                          : 0,
                      estimatedTravelMinutes: int.tryParse(
                        travelMinutesCtrl.text.trim(),
                      ),
                      materialCost: matTotal,
                      materialItems: items,
                      materialJustification: justifCtrl.text.trim(),
                      duration: durationCtrl.text.trim(),
                      notes: notesCtrl.text.trim(),
                    );
                    await _loadDetail();
                  } catch (e) {
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(e.toString()),
                          backgroundColor: Colors.red,
                        ),
                      );
                    }
                  }
                },
                child: Text(
                  AppI18n.isArabic ? 'إرسال الدوفي' : 'Envoyer le devis',
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _captureProviderLocationForEstimate() async {
    if (!isProvider || req.displacementMode != 'MODE_B_PROVIDER_MOVES') return;
    try {
      final current = await LocationService.getCurrentPosition();
      if (current == null) return;
      await ApiService.updateProviderLocation(
        latitude: current.latitude,
        longitude: current.longitude,
      );
    } catch (_) {
      // L'API utilisera la dernière position connue, puis le domicile du profil.
    }
  }

  // Modal Artisan : Déclarer un retard
  void _openDeclareDelayDialog() {
    int selectedMinutes = 30;
    final reasonCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(
            AppI18n.declareDelayBtn,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppI18n.isArabic
                    ? 'مدة التأخير المتوقعة :'
                    : 'Durée estimée du retard :',
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [15, 30, 45, 60].map((m) {
                  return ChoiceChip(
                    label: Text('+$m min'),
                    selected: selectedMinutes == m,
                    selectedColor: AppColors.amberBg,
                    onSelected: (_) =>
                        setDialogState(() => selectedMinutes = m),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: reasonCtrl,
                decoration: InputDecoration(
                  labelText: AppI18n.isArabic
                      ? 'سبب التأخير'
                      : 'Motif du retard',
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Annuler'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.amber,
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                Navigator.pop(ctx);
                try {
                  await ApiService.declareDelay(
                    requestId: req.id,
                    delayMinutes: selectedMinutes,
                    reason: reasonCtrl.text.trim(),
                  );
                  await _loadDetail();
                } catch (e) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(e.toString()),
                        backgroundColor: Colors.red,
                      ),
                    );
                  }
                }
              },
              child: Text(
                AppI18n.isArabic ? 'إرسال التنبيه' : 'Prévenir le client',
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Modal Client : Laisser un avis après clôture
  void _openReviewDialog() {
    int stars = 5;
    final commentCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(
            AppI18n.isArabic ? 'تقييم المعلم' : 'Évaluer la prestation',
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(5, (i) {
                  final val = i + 1;
                  return IconButton(
                    icon: Icon(
                      val <= stars ? Icons.star : Icons.star_border,
                      color: AppColors.amber,
                      size: 32,
                    ),
                    onPressed: () => setDialogState(() => stars = val),
                  );
                }),
              ),
              TextField(
                controller: commentCtrl,
                maxLines: 3,
                decoration: InputDecoration(
                  hintText: AppI18n.isArabic
                      ? 'شاركنا تجربتك...'
                      : 'Votre avis sur le travail réalisé...',
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Plus tard'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.emerald,
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                Navigator.pop(ctx);
                await ApiService.submitReview(
                  requestId: req.id,
                  rating: stars,
                  comment: commentCtrl.text.trim(),
                );
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Merci pour votre avis !'),
                      backgroundColor: AppColors.emerald,
                    ),
                  );
                }
              },
              child: const Text('Publier'),
            ),
          ],
        ),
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
          title: Text(
            req.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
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
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh, color: AppColors.emerald),
              onPressed: _loadDetail,
            ),
          ],
        ),
        body: isLoading
            ? const Center(
                child: CircularProgressIndicator(color: AppColors.emerald),
              )
            : Column(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Bannière Retard si déclaré par l'artisan
                          if (req.delayInfo != null) ...[
                            Container(
                              padding: const EdgeInsets.all(12),
                              margin: const EdgeInsets.only(bottom: 12),
                              decoration: BoxDecoration(
                                color: AppColors.amberBg,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: AppColors.amber,
                                  width: 1.3,
                                ),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.access_time_filled,
                                    color: AppColors.amber,
                                    size: 24,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '${AppI18n.delayAlertTitle} (+${req.delayInfo!.delayMinutes} min)',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13,
                                            color: AppColors.amberText,
                                          ),
                                        ),
                                        Text(
                                          req.delayInfo!.reason,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: AppColors.amberText,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],

                          // Carte Statut & Confidentialité Adresse
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: req.isClosed
                                  ? const Color(0xFFF1F5F9)
                                  : Colors.white,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: req.isClosed
                                    ? AppColors.slate300
                                    : AppColors.slate200,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  alignment: WrapAlignment.spaceBetween,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  spacing: 8,
                                  runSpacing: 6,
                                  children: [
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          AppI18n.isArabic
                                              ? 'الحالة الحالية'
                                              : 'Statut actuel',
                                          style: const TextStyle(
                                            color: AppColors.slate500,
                                            fontSize: 11,
                                          ),
                                        ),
                                        Text(
                                          req.isClosed
                                              ? '${AppI18n.closedBadgeLabel} • ${AppI18n.translateStatus(req.status)}'
                                              : AppI18n.translateStatus(
                                                  req.status,
                                                ),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 14,
                                            color: req.isClosed
                                                ? AppColors.slate600
                                                : AppColors.emerald,
                                          ),
                                        ),
                                      ],
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: req.isAddressUnlocked
                                            ? AppColors.emeraldBg
                                            : AppColors.amberBg,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(
                                            req.isAddressUnlocked
                                                ? Icons.lock_open
                                                : Icons.lock,
                                            color: req.isAddressUnlocked
                                                ? AppColors.emerald
                                                : AppColors.amber,
                                            size: 14,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            req.isAddressUnlocked
                                                ? AppI18n.addressUnlocked
                                                : 'Adresse masquée',
                                            style: TextStyle(
                                              color: req.isAddressUnlocked
                                                  ? AppColors.emeraldText
                                                  : AppColors.amberText,
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 12,
                                  runSpacing: 4,
                                  children: [
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Icons.event_available_outlined,
                                          size: 14,
                                          color: AppColors.slate500,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          '${AppI18n.openedAtLabel} : ${AppI18n.formatDateTime(req.createdAt)}',
                                          style: const TextStyle(
                                            color: AppColors.slate600,
                                            fontSize: 11.5,
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (req.isClosed && req.closingDate != null)
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(
                                            Icons.event_busy_outlined,
                                            size: 14,
                                            color: AppColors.slate600,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            '${AppI18n.closedAtLabel} : ${AppI18n.formatDateTime(req.closingDate)}',
                                            style: const TextStyle(
                                              color: AppColors.slate700,
                                              fontWeight: FontWeight.bold,
                                              fontSize: 11.5,
                                            ),
                                          ),
                                        ],
                                      ),
                                  ],
                                ),
                                const Divider(height: 18),
                                ExpansionTile(
                                  tilePadding: EdgeInsets.zero,
                                  childrenPadding: const EdgeInsets.only(
                                    bottom: 8,
                                  ),
                                  initiallyExpanded: _requestDetailsExpanded,
                                  onExpansionChanged: (expanded) => setState(
                                    () => _requestDetailsExpanded = expanded,
                                  ),
                                  leading: const Icon(
                                    Icons.description_outlined,
                                    color: AppColors.emerald,
                                  ),
                                  title: const Text(
                                    'Détails de la demande',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  subtitle: Text(
                                    req.description,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: AppColors.slate700,
                                      fontSize: 12,
                                    ),
                                  ),
                                  children: [
                                    Align(
                                      alignment: Alignment.centerLeft,
                                      child: Text(
                                        req.description,
                                        style: const TextStyle(
                                          color: AppColors.slate700,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ),
                                    if (req.materialsNeeded
                                        .trim()
                                        .isNotEmpty) ...[
                                      const SizedBox(height: 10),
                                      const Align(
                                        alignment: Alignment.centerLeft,
                                        child: Text(
                                          'Fournitures ou pièces nécessaires',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                            color: AppColors.slate600,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Align(
                                        alignment: Alignment.centerLeft,
                                        child: Text(
                                          req.materialsNeeded,
                                          style: const TextStyle(
                                            color: AppColors.slate700,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ),
                                    ],
                                    if (req.casablancaDistrict.isNotEmpty) ...[
                                      const SizedBox(height: 10),
                                      Align(
                                        alignment: Alignment.centerLeft,
                                        child: Text(
                                          'Quartier : ${req.casablancaDistrict}',
                                          style: const TextStyle(
                                            color: AppColors.slate700,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ],
                                    if (req.incidentAddress.isNotEmpty) ...[
                                      const SizedBox(height: 6),
                                      Align(
                                        alignment: Alignment.centerLeft,
                                        child: Text(
                                          'Lieu d’intervention : ${req.incidentAddress}',
                                          style: const TextStyle(
                                            color: AppColors.slate700,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: req.urgency == 'EMERGENCY' ? AppColors.amberBg : AppColors.emeraldBg,
                                    borderRadius: BorderRadius.circular(9),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(req.urgency == 'EMERGENCY' ? Icons.priority_high : Icons.schedule, size: 16, color: req.urgency == 'EMERGENCY' ? AppColors.amberText : AppColors.emerald),
                                      const SizedBox(width: 6),
                                      Text(
                                        '${AppI18n.isArabic ? 'الموعد المطلوب' : 'Délai souhaité'} : ${AppI18n.translateUrgency(req.urgency)}',
                                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: req.urgency == 'EMERGENCY' ? AppColors.amberText : AppColors.emeraldText),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: req.isClosed
                                        ? Colors.white.withValues(alpha: 0.7)
                                        : AppColors.slate50,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    AppI18n.getDisplacementExplanation(
                                      req.displacementMode,
                                    ),
                                    style: const TextStyle(
                                      color: AppColors.slate700,
                                      fontSize: 11,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),

                          // Photos de la demande (côté client & côté artisan)
                          if (req.photos.isNotEmpty) ...[
                            Container(
                              padding: const EdgeInsets.all(14),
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
                                      const Icon(
                                        Icons.photo_library_outlined,
                                        color: AppColors.emerald,
                                        size: 18,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        '${AppI18n.requestPhotosTitle} (${req.photos.length})',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  SizedBox(
                                    height: 106,
                                    child: ListView.builder(
                                      scrollDirection: Axis.horizontal,
                                      itemCount: req.photos.length,
                                      itemBuilder: (ctx, i) {
                                        final url = ApiService.mediaUrl(
                                          req.photos[i],
                                        );
                                        return GestureDetector(
                                          onTap: () => _openImagePreview(url),
                                          child: Container(
                                            width: 126,
                                            margin: const EdgeInsets.only(
                                              right: 10,
                                            ),
                                            decoration: BoxDecoration(
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                              border: Border.all(
                                                color: AppColors.slate200,
                                              ),
                                            ),
                                            child: ClipRRect(
                                              borderRadius:
                                                  BorderRadius.circular(11),
                                              child: Image.network(
                                                url,
                                                fit: BoxFit.cover,
                                                errorBuilder:
                                                    (
                                                      context,
                                                      error,
                                                      stackTrace,
                                                    ) => const Center(
                                                      child: Icon(
                                                        Icons
                                                            .image_not_supported_outlined,
                                                      ),
                                                    ),
                                              ),
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                          ],

                          // Estimation trajet, durée & frais de déplacement
                          if ((req.tripEstimate ?? _fallbackTripEstimate) !=
                              null) ...[
                            _buildTripEstimateCard(
                              (req.tripEstimate ?? _fallbackTripEstimate)!,
                            ),
                            const SizedBox(height: 14),
                          ],

                          if (isClient || isProvider) ...[
                            _buildSpatialAnalysisCard(),
                            const SizedBox(height: 14),
                          ],

                          // CARTE DU DEVIS + JUSTIFICATION DES ACHATS
                          if (latestQuote != null) ...[
                            Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: AppColors.emerald.withValues(
                                    alpha: 0.4,
                                  ),
                                  width: 1.5,
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Row(
                                          children: [
                                            const Icon(
                                              Icons.receipt_long,
                                              color: AppColors.emerald,
                                              size: 20,
                                            ),
                                            const SizedBox(width: 6),
                                            Expanded(
                                              child: Text(
                                                '${AppI18n.quoteTitle} (v${latestQuote!.version})',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 14,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppColors.emeraldBg,
                                          borderRadius: BorderRadius.circular(
                                            6,
                                          ),
                                        ),
                                        child: Text(
                                          AppI18n.translateQuoteStatus(
                                            latestQuote!.status,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: AppColors.emeraldText,
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const Divider(height: 20),

                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceAround,
                                    children: [
                                      _buildPriceCol(
                                        AppI18n.laborCost,
                                        '${latestQuote!.laborPrice.toInt()} MAD',
                                      ),
                                      _buildPriceCol(
                                        AppI18n.travelCost,
                                        '${latestQuote!.travelPrice.toInt()} MAD',
                                      ),
                                      _buildPriceCol(
                                        AppI18n.materialsCost,
                                        '${latestQuote!.materialCost.toInt()} MAD',
                                      ),
                                    ],
                                  ),

                                  // Détail justifié des achats de pièces
                                  if (latestQuote!
                                      .materialItems
                                      .isNotEmpty) ...[
                                    const SizedBox(height: 12),
                                    Text(
                                      AppI18n.materialJustificationTitle,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                        color: AppColors.slate800,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    ...latestQuote!.materialItems.map(
                                      (item) => Container(
                                        margin: const EdgeInsets.only(
                                          bottom: 4,
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 6,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppColors.slate50,
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: [
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    '${item.name} × ${item.quantity}',
                                                    style: const TextStyle(
                                                      fontSize: 12,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                                  ),
                                                  if (item
                                                      .receiptNote
                                                      .isNotEmpty)
                                                    Text(
                                                      '🧾 ${item.receiptNote}',
                                                      style: const TextStyle(
                                                        fontSize: 10,
                                                        color:
                                                            AppColors.slate500,
                                                      ),
                                                    ),
                                                ],
                                              ),
                                            ),
                                            Text(
                                              '${item.total.toInt()} MAD',
                                              style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 12,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    if (latestQuote!
                                        .materialJustification
                                        .isNotEmpty)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 4),
                                        child: Text(
                                          'ℹ️ ${latestQuote!.materialJustification}',
                                          style: const TextStyle(
                                            fontSize: 11,
                                            color: AppColors.emeraldText,
                                          ),
                                        ),
                                      ),
                                  ],
                                  const SizedBox(height: 12),

                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: AppColors.emeraldBg,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            AppI18n.totalCash,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 13,
                                              color: AppColors.emeraldText,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Flexible(
                                          child: FittedBox(
                                            fit: BoxFit.scaleDown,
                                            child: Text(
                                              '${latestQuote!.totalPrice.toInt()} MAD',
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w900,
                                                fontSize: 18,
                                                color: AppColors.emerald,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 8),

                                  Text(
                                    'Intervention : ${latestQuote!.estimatedDuration}'
                                    '${req.displacementMode == 'NO_TRAVEL' ? '' : ' • Trajet estimé : ${latestQuote!.estimatedTravelMinutes} min'}'
                                    '${latestQuote!.notes.isEmpty ? '' : ' • ${latestQuote!.notes}'}',
                                    style: const TextStyle(
                                      color: AppColors.slate600,
                                      fontSize: 11,
                                      fontStyle: FontStyle.italic,
                                    ),
                                  ),
                                  if (latestQuote!.travelPriceRecommended ||
                                      latestQuote!
                                          .estimatedTravelMinutesRecommended ||
                                      latestQuote!.estimatedDurationRecommended)
                                    Padding(
                                      padding: EdgeInsets.only(top: 5),
                                      child: Text(
                                        AppI18n.systemRecommendationHint,
                                        style: TextStyle(
                                          color: AppColors.emeraldText,
                                          fontSize: 10,
                                        ),
                                      ),
                                    ),

                                  if (isClient &&
                                      latestQuote!.status == 'OFFERED') ...[
                                    const SizedBox(height: 12),
                                    SizedBox(
                                      width: double.infinity,
                                      child: ElevatedButton.icon(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: AppColors.emerald,
                                          foregroundColor: Colors.white,
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                          ),
                                        ),
                                        icon: const Icon(
                                          Icons.check_circle,
                                          size: 16,
                                        ),
                                        label: Text(
                                          AppI18n.acceptQuote,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13,
                                          ),
                                        ),
                                        onPressed: _acceptQuote,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                          ],

                          // Boutons d'actions métier selon le rôle (Client vs Artisan)
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              if (isProvider &&
                                  ['DRAFT_SENT', 'DISCUSSION', 'QUOTE_OFFERED'].contains(req.status))
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.emerald,
                                    foregroundColor: Colors.white,
                                  ),
                                  icon: const Icon(
                                    Icons.calculate_outlined,
                                    size: 16,
                                  ),
                                  label: Text(
                                    AppI18n.isArabic
                                        ? 'تقديم / تعديل الدوفي'
                                        : 'Émettre / Modifier Devis',
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                  onPressed: _openQuoteBuilderDialog,
                                ),
                              if (isProvider &&
                                  [
                                    'ACCEPTED',
                                    'IN_PROGRESS',
                                  ].contains(req.status))
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.amber,
                                    foregroundColor: Colors.white,
                                  ),
                                  icon: const Icon(Icons.access_time, size: 16),
                                  label: Text(
                                    AppI18n.declareDelayBtn,
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                  onPressed: _openDeclareDelayDialog,
                                ),
                              if (isProvider && req.status == 'ACCEPTED')
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.blue,
                                    foregroundColor: Colors.white,
                                  ),
                                  icon: const Icon(Icons.play_arrow, size: 16),
                                  label: Text(
                                    AppI18n.startWorkBtn,
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                  onPressed: () => _changeStatus('IN_PROGRESS'),
                                ),
                              if (isProvider && req.status == 'IN_PROGRESS')
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.emerald,
                                    foregroundColor: Colors.white,
                                  ),
                                  icon: const Icon(Icons.done_all, size: 16),
                                  label: Text(
                                    AppI18n.finishWorkBtn,
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                  onPressed: _finishWork,
                                ),
                              if (isClient &&
                                  req.status == 'COMPLETED_BY_PROVIDER')
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.emerald,
                                    foregroundColor: Colors.white,
                                  ),
                                  icon: const Icon(Icons.verified, size: 16),
                                  label: Text(
                                    AppI18n.closeWorkBtn,
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                  onPressed: _closeWork,
                                ),
                              if (![
                                'CLOSED_BY_CLIENT',
                                'CANCELLED',
                                'DISPUTE',
                              ].contains(req.status))
                                OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: Colors.red,
                                    side: const BorderSide(color: Colors.red),
                                  ),
                                  icon: const Icon(
                                    Icons.report_problem_outlined,
                                    size: 16,
                                  ),
                                  label: Text(
                                    AppI18n.disputeBtn,
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                  onPressed: _reportDispute,
                                ),
                            ],
                          ),
                          const SizedBox(height: 14),

                          // Adresse exacte
                          Container(
                            padding: const EdgeInsets.all(14),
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
                                    Icon(
                                      Icons.place,
                                      color: req.isAddressUnlocked
                                          ? AppColors.emerald
                                          : AppColors.slate400,
                                      size: 18,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      AppI18n.isArabic
                                          ? 'مكان الخدمة'
                                          : 'Lieu d\'intervention',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  req.exactAddress,
                                  style: TextStyle(
                                    color: req.isAddressUnlocked
                                        ? AppColors.slate800
                                        : AppColors.amberText,
                                    fontSize: 12,
                                    fontWeight: req.isAddressUnlocked
                                        ? FontWeight.w600
                                        : FontWeight.normal,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),

                          if (req.isAddressUnlocked &&
                              req.displacementMode == 'MODE_B_PROVIDER_MOVES' &&
                              [
                                'ACCEPTED',
                                'IN_PROGRESS',
                              ].contains(req.status)) ...[
                            Container(
                              padding: const EdgeInsets.all(14),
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
                                      const Icon(
                                        Icons.radar,
                                        color: AppColors.emerald,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          AppI18n.trackingTitle,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ),
                                      if (isProvider)
                                        FilledButton.icon(
                                          style: FilledButton.styleFrom(
                                            backgroundColor: _isSharingLocation
                                                ? Colors.red.shade600
                                                : AppColors.emerald,
                                            visualDensity:
                                                VisualDensity.compact,
                                          ),
                                          onPressed: _isSharingLocation
                                              ? _stopLocationSharing
                                              : _startLocationSharing,
                                          icon: Icon(
                                            _isSharingLocation
                                                ? Icons.stop_circle_outlined
                                                : Icons.my_location,
                                            size: 16,
                                          ),
                                          label: Text(
                                            _isSharingLocation
                                                ? AppI18n.stopSharing
                                                : 'Actualiser ma position',
                                            style: const TextStyle(
                                              fontSize: 12,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    isProvider
                                        ? 'Votre position GPS est suivie pendant le déplacement vers le lieu d’intervention.'
                                        : 'La carte suit le déplacement de l’artisan vers le lieu d’intervention.',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: AppColors.slate500,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  CasablancaMapView(
                                    height: 260,
                                    providers: provider != null
                                        ? [provider!]
                                        : const [],
                                    onProviderSelected: (_) {},
                                    isTrackingMode: true,
                                    destinationLat: req.latitude,
                                    destinationLon: req.longitude,
                                    destinationLabel: 'Lieu d\'intervention',
                                    liveLocations: _liveLocations
                                        .where(
                                          (location) =>
                                              location.role == 'PROVIDER',
                                        )
                                        .toList(),
                                    routePoints:
                                        (req.tripEstimate ??
                                                _fallbackTripEstimate)
                                            ?.routePoints ??
                                        const [],
                                  ),
                                  if (_liveLocations.isEmpty)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 8),
                                      child: Text(
                                        AppI18n.trackingWaiting,
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: AppColors.slate500,
                                        ),
                                      ),
                                    )
                                  else
                                    Padding(
                                      padding: const EdgeInsets.only(top: 8),
                                      child: Wrap(
                                        spacing: 8,
                                        runSpacing: 4,
                                        children: _liveLocations
                                            .map(
                                              (loc) => Chip(
                                                visualDensity:
                                                    VisualDensity.compact,
                                                avatar: Icon(
                                                  loc.role == 'PROVIDER'
                                                      ? Icons.handyman
                                                      : Icons.person_pin,
                                                  size: 14,
                                                  color: loc.role == 'PROVIDER'
                                                      ? AppColors.emerald
                                                      : Colors.blueAccent,
                                                ),
                                                label: Text(
                                                  '${loc.role == 'PROVIDER' ? AppI18n.trackingProviderLabel : AppI18n.trackingClientLabel} : ${loc.latitude.toStringAsFixed(4)}, ${loc.longitude.toStringAsFixed(4)}',
                                                  style: const TextStyle(
                                                    fontSize: 10.5,
                                                  ),
                                                ),
                                              ),
                                            )
                                            .toList(),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                          ],

                          // Messagerie Temps Réel
                          Text(
                            AppI18n.isArabic
                                ? 'المحادثة المباشرة (في الوقت الحقيقي)'
                                : 'Messagerie en direct',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 8),

                          if (messages.isEmpty)
                            Text(
                              AppI18n.isArabic
                                  ? 'ابدأ المحادثة الآن...'
                                  : 'Aucun message pour l\'instant.',
                              style: const TextStyle(
                                color: AppColors.slate400,
                                fontSize: 12,
                              ),
                            )
                          else
                            ...messages.map((m) {
                              if (m.senderRole == 'SYSTEM') {
                                return Center(
                                  child: Container(
                                    margin: const EdgeInsets.only(bottom: 10),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.emeraldBg,
                                      borderRadius: BorderRadius.circular(18),
                                      border: Border.all(
                                        color: AppColors.emerald.withValues(
                                          alpha: 0.35,
                                        ),
                                      ),
                                    ),
                                    child: Text(
                                      m.content,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        color: AppColors.emeraldText,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                );
                              }
                              final isMe =
                                  m.senderId == ApiService.currentUser?.id;
                              return Align(
                                alignment: isMe
                                    ? Alignment.centerRight
                                    : Alignment.centerLeft,
                                child: Container(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  constraints: BoxConstraints(
                                    maxWidth:
                                        MediaQuery.of(context).size.width *
                                        0.78,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isMe
                                        ? AppColors.emerald
                                        : Colors.white,
                                    borderRadius: BorderRadius.circular(14),
                                    border: isMe
                                        ? null
                                        : Border.all(color: AppColors.slate300),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: isMe
                                        ? CrossAxisAlignment.end
                                        : CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        m.senderName,
                                        style: TextStyle(
                                          color: isMe
                                              ? Colors.white70
                                              : AppColors.slate500,
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        m.content,
                                        style: TextStyle(
                                          color: isMe
                                              ? Colors.white
                                              : AppColors.slate800,
                                          fontSize: 13,
                                        ),
                                      ),
                                      if (m.attachmentUrl != null &&
                                          m.attachmentUrl!.isNotEmpty)
                                        _RequestAttachment(
                                          url: m.attachmentUrl!,
                                        ),
                                    ],
                                  ),
                                ),
                              );
                            }),
                        ],
                      ),
                    ),
                  ),

                  // Barre d'envoi message
                  Container(
                    padding: const EdgeInsets.all(8),
                    color: Colors.white,
                    child: SafeArea(
                      child: Row(
                        children: [
                          IconButton(
                            tooltip: 'Ajouter une photo',
                            onPressed: isSendingMsg ? null : _pickAndSendPhoto,
                            icon: const Icon(
                              Icons.photo_camera_outlined,
                              color: AppColors.emerald,
                            ),
                          ),
                          IconButton(
                            tooltip: _isRecording
                                ? 'Arrêter et envoyer le vocal'
                                : 'Enregistrer un vocal',
                            onPressed: isSendingMsg ? null : _toggleRecording,
                            icon: Icon(
                              _isRecording
                                  ? Icons.stop_circle_outlined
                                  : Icons.mic_none_outlined,
                              color: _isRecording
                                  ? Colors.red
                                  : AppColors.emerald,
                            ),
                          ),
                          Expanded(
                            child: TextField(
                              controller: _msgController,
                              decoration: InputDecoration(
                                hintText: AppI18n.writeMessageHint,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 8,
                                ),
                                filled: true,
                                fillColor: AppColors.slate100,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(20),
                                  borderSide: BorderSide.none,
                                ),
                              ),
                              onSubmitted: (_) => _sendMessage(),
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton.filled(
                            style: IconButton.styleFrom(
                              backgroundColor: AppColors.emerald,
                            ),
                            icon: isSendingMsg
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      color: Colors.white,
                                      strokeWidth: 2,
                                    ),
                                  )
                                : Icon(
                                    _isRecording
                                        ? Icons.fiber_manual_record
                                        : Icons.send,
                                    size: 18,
                                  ),
                            onPressed: () => _sendMessage(),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  void _openImagePreview(String url) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: const EdgeInsets.all(12),
        child: Stack(
          children: [
            InteractiveViewer(
              child: Center(
                child: Image.network(
                  url,
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) => const Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'Impossible d’afficher la photo',
                      style: TextStyle(color: Colors.white),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: IconButton(
                icon: const Icon(Icons.close, color: Colors.white),
                onPressed: () => Navigator.pop(ctx),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSpatialAnalysisCard() {
    final analysis = _spatialAnalysis;
    final district = analysis?['matched_district_name']?.toString() ?? req.casablancaDistrict;
    final requestCount = int.tryParse('${analysis?['active_requests_count'] ?? 0}') ?? 0;
    final nearest = (analysis?['nearest_providers'] as List<dynamic>? ?? const [])
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
    Map<String, dynamic>? assignedProvider;
    for (final provider in nearest) {
      if (provider['provider_id']?.toString() == req.providerId) {
        assignedProvider = provider;
        break;
      }
    }
    final isArabic = AppI18n.isArabic;

    return Container(
      width: double.infinity,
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
              const Icon(Icons.travel_explore, color: AppColors.emerald, size: 19),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  isArabic ? 'التحليل الجغرافي' : 'Analyse géographique Sedona',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: isArabic ? 'تحديث' : 'Actualiser',
                onPressed: _loadSpatialAnalysis,
                icon: const Icon(Icons.refresh, size: 18),
              ),
            ],
          ),
          if (analysis == null) ...[
            Row(
              children: [
                if (_spatialAnalysisError == null)
                  const SizedBox(
                    width: 15,
                    height: 15,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                else
                  const Icon(Icons.info_outline, size: 16, color: AppColors.slate500),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _spatialAnalysisError ??
                        (isArabic
                            ? 'يجري تحليل الحي والطلب.'
                            : 'Analyse du quartier et des demandes en cours.'),
                    style: const TextStyle(color: AppColors.slate600, fontSize: 12),
                  ),
                ),
              ],
            ),
          ] else ...[
            Text(
              isArabic ? 'الحي: $district' : 'Quartier détecté : $district',
              style: const TextStyle(color: AppColors.slate700, fontSize: 12),
            ),
            const SizedBox(height: 5),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                Chip(
                  visualDensity: VisualDensity.compact,
                  avatar: Icon(
                    analysis['is_hotspot'] == true ? Icons.local_fire_department : Icons.location_city,
                    size: 16,
                    color: analysis['is_hotspot'] == true ? Colors.deepOrange : AppColors.emerald,
                  ),
                  label: Text(
                    isArabic
                        ? '$requestCount طلب نشط في الحي'
                        : '$requestCount demande(s) active(s) dans le quartier',
                    style: const TextStyle(fontSize: 11),
                  ),
                  backgroundColor: analysis['is_hotspot'] == true
                      ? const Color(0xFFFFF1E8)
                      : AppColors.emeraldBg,
                  side: BorderSide.none,
                ),
                if (analysis['is_hotspot'] == true)
                  Chip(
                    visualDensity: VisualDensity.compact,
                    label: Text(isArabic ? 'طلب قوي' : 'Forte demande', style: const TextStyle(fontSize: 11)),
                    backgroundColor: const Color(0xFFFFF1E8),
                    side: BorderSide.none,
                  ),
              ],
            ),
            if (isClient && nearest.isNotEmpty) ...[
              const SizedBox(height: 5),
              Text(
                isArabic ? 'أقرب الحرفيين حسب سيدونا:' : 'Artisans proches repérés par Sedona :',
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 11),
              ),
              const SizedBox(height: 3),
              ...nearest.take(3).map((item) {
                final meters = (item['distance_meters'] as num?)?.toDouble();
                final name = item['provider_name']?.toString() ?? 'Artisan';
                final rank = item['knn_rank']?.toString() ?? '';
                return Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text(
                    '$rank. $name${meters == null ? '' : ' • ${(meters / 1000).toStringAsFixed(2)} km'}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: AppColors.slate600, fontSize: 11),
                  ),
                );
              }),
            ],
            if (isProvider)
              Padding(
                padding: const EdgeInsets.only(top: 5),
                child: Text(
                  assignedProvider == null
                      ? (isArabic
                          ? 'لم يظهر ملفك ضمن أقرب 3 حرفيين متاحين لهذا الموقع.'
                          : 'Votre profil ne figure pas parmi les 3 artisans disponibles les plus proches.')
                      : (isArabic
                          ? 'ترتيبك في الموقع: #${assignedProvider['knn_rank']}'
                          : 'Votre rang pour ce lieu : #${assignedProvider['knn_rank']}'),
                  style: const TextStyle(color: AppColors.slate600, fontSize: 11),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildTripEstimateCard(TripEstimateModel est) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.emerald.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.route, color: AppColors.emerald, size: 18),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  AppI18n.estimatedTripTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildPriceCol('Trajet estimé', '${est.drivingDistanceKm} km'),
              _buildPriceCol('Durée trajet', '${est.durationMinutes} min'),
              _buildPriceCol(
                'Dépl. indicatif',
                '${est.suggestedTravelCostMad.toInt()} MAD',
              ),
            ],
          ),
          if (est.recommendedWorkDuration != null &&
              est.recommendedWorkDuration!.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Durée intervention estimée : ${est.recommendedWorkDuration}',
              style: const TextStyle(color: AppColors.slate600, fontSize: 11),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPriceCol(String label, String value) {
    return Expanded(
      child: Column(
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.slate500, fontSize: 11),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

class _TravelOutcomeDialog extends StatefulWidget {
  final bool priceRequired;
  final Future<void> Function(double price, int minutes) onSave;

  const _TravelOutcomeDialog({
    required this.priceRequired,
    required this.onSave,
  });

  @override
  State<_TravelOutcomeDialog> createState() => _TravelOutcomeDialogState();
}

class _TravelOutcomeDialogState extends State<_TravelOutcomeDialog> {
  final _priceController = TextEditingController();
  final _minutesController = TextEditingController();
  bool _isSaving = false;
  String? _error;

  @override
  void dispose() {
    _priceController.dispose();
    _minutesController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final minutes = int.tryParse(_minutesController.text.trim());
    final price = widget.priceRequired
        ? double.tryParse(_priceController.text.trim())
        : 0.0;
    if (minutes == null ||
        minutes < 1 ||
        (widget.priceRequired && (price == null || price < 0))) {
      setState(() => _error = AppI18n.invalidTravelOutcome);
      return;
    }

    setState(() {
      _isSaving = true;
      _error = null;
    });
    try {
      await widget.onSave(price ?? 0, minutes);
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _isSaving = false;
          _error = error.toString().replaceFirst('Exception: ', '');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(AppI18n.travelOutcomeTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(AppI18n.travelOutcomeDescription),
            if (widget.priceRequired)
              TextField(
                controller: _priceController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: AppI18n.actualTravelPrice,
                ),
              ),
            TextField(
              controller: _minutesController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: AppI18n.actualTravelMinutes,
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: const TextStyle(color: Colors.red, fontSize: 12),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.pop(context, false),
          child: const Text('Annuler'),
        ),
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.pop(context, true),
          child: Text(AppI18n.continueWithoutOutcome),
        ),
        FilledButton(
          onPressed: _isSaving ? null : _save,
          child: _isSaving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(AppI18n.saveOutcome),
        ),
      ],
    );
  }
}

class _RequestAttachment extends StatefulWidget {
  const _RequestAttachment({required this.url});
  final String url;

  @override
  State<_RequestAttachment> createState() => _RequestAttachmentState();
}

class _RequestAttachmentState extends State<_RequestAttachment> {
  final AudioPlayer _player = AudioPlayer();
  bool _playing = false;

  bool get _isImage => RegExp(
    r'\.(jpg|jpeg|png|webp)(\?|$)',
    caseSensitive: false,
  ).hasMatch(widget.url);

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final url = ApiService.mediaUrl(widget.url);
    if (_isImage) {
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Image.network(
            url,
            width: 220,
            height: 160,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => const Text('Photo non disponible'),
          ),
        ),
      );
    }
    return TextButton.icon(
      onPressed: () async {
        try {
          if (_playing) {
            await _player.stop();
          } else {
            await _player.play(UrlSource(url));
          }
          if (mounted) setState(() => _playing = !_playing);
        } catch (_) {
          if (mounted)
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Impossible de lire le message vocal.'),
              ),
            );
        }
      },
      icon: Icon(_playing ? Icons.stop : Icons.play_arrow),
      label: Text(_playing ? 'Arrêter le vocal' : 'Écouter le vocal'),
      style: TextButton.styleFrom(foregroundColor: AppColors.emerald),
    );
  }
}
