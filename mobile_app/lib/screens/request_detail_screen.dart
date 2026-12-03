import 'package:flutter/material.dart';
import 'dart:io';
import 'package:audioplayers/audioplayers.dart';
import 'package:image_picker/image_picker.dart';
import 'package:record/record.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;
import '../models/models.dart';
import '../services/api_service.dart';
import '../i18n/app_localizations.dart';
import '../theme/app_colors.dart';

class RequestDetailScreen extends StatefulWidget {
  final ServiceRequestModel request;

  const RequestDetailScreen({super.key, required this.request});

  @override
  State<RequestDetailScreen> createState() => _RequestDetailScreenState();
}

class _RequestDetailScreenState extends State<RequestDetailScreen> {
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
  bool _isRecording = false;

  bool get isProvider => ApiService.currentUser?.role == UserRole.provider;
  bool get isClient => ApiService.currentUser?.role == UserRole.client;

  @override
  void initState() {
    super.initState();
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
  }

  @override
  void dispose() {
    _socket?.disconnect();
    _socket?.dispose();
    _msgController.dispose();
    _scrollController.dispose();
    _audioRecorder.dispose();
    super.dispose();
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
    } catch (e) {
      if (mounted) setState(() => isLoading = false);
    }
  }

  Future<void> _acceptQuote() async {
    try {
      await ApiService.acceptQuote(req.id);
      await _loadDetail();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppI18n.isArabic
              ? 'تم قبول الدوفي! السعر ثابت وتم كشف العنوان.'
              : 'Devis accepté ! Prix figé et adresse exacte débloquée.'),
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
      await ApiService.updateRequestStatus(req.id, newStatus, disputeReason: disputeReason);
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
            const Text('Un litige signale un désaccord sur la demande ou la prestation et demande un examen par l’équipe.'),
            const SizedBox(height: 12),
            TextField(controller: reason, maxLines: 3, decoration: const InputDecoration(labelText: 'Expliquez le problème')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Envoyer le signalement')),
        ],
      ),
    );
    if (confirmed == true && reason.text.trim().isNotEmpty) {
      await _changeStatus('DISPUTE', disputeReason: reason.text.trim());
    }
    reason.dispose();
  }

  Future<void> _sendMessage({String? attachmentUrl, String? attachmentText}) async {
    final text = _msgController.text.trim();
    final content = text.isNotEmpty ? text : (attachmentText ?? '');
    if ((content.isEmpty && attachmentUrl == null) || isSendingMsg) return;
    if (text.isNotEmpty) _msgController.clear();
    setState(() => isSendingMsg = true);
    try {
      final sent = await ApiService.sendMessage(req.id, content, attachmentUrl: attachmentUrl);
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
        child: Wrap(children: [
          ListTile(leading: const Icon(Icons.photo_camera_outlined), title: const Text('Prendre une photo'), onTap: () => Navigator.pop(context, ImageSource.camera)),
          ListTile(leading: const Icon(Icons.photo_library_outlined), title: const Text('Choisir dans la galerie'), onTap: () => Navigator.pop(context, ImageSource.gallery)),
        ]),
      ),
    );
    if (source == null) return;
    final image = await _imagePicker.pickImage(source: source, imageQuality: 82);
    if (image == null) return;
    try {
      final ext = image.name.split('.').last.toLowerCase();
      final url = await ApiService.uploadMedia(
        bytes: await image.readAsBytes(),
        filename: image.name,
        mimeType: ext == 'png' ? 'image/png' : (ext == 'webp' ? 'image/webp' : 'image/jpeg'),
      );
      await _sendMessage(attachmentUrl: url, attachmentText: 'Photo du problème');
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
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
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
      return;
    }
    try {
      if (!await _audioRecorder.hasPermission()) {
        throw Exception('Autorisez l’accès au microphone pour enregistrer un message vocal.');
      }
      final path = '${Directory.systemTemp.path}${Platform.pathSeparator}lmaw9af-${DateTime.now().millisecondsSinceEpoch}.m4a';
      await _audioRecorder.start(const RecordConfig(encoder: AudioEncoder.aacLc), path: path);
      if (mounted) setState(() => _isRecording = true);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  // Modal Artisan : Émettre un Devis avec justification détaillée des achats
  void _openQuoteBuilderDialog() {
    final laborCtrl = TextEditingController(text: latestQuote?.laborPrice.toStringAsFixed(0) ?? '');
    final bool travelAllowed = req.displacementMode == 'MODE_B_PROVIDER_MOVES';
    final travelCtrl = TextEditingController(
      text: travelAllowed ? (latestQuote?.travelPrice.toStringAsFixed(0) ?? '') : '0',
    );
    final durationCtrl = TextEditingController(text: latestQuote?.estimatedDuration ?? '');
    final notesCtrl = TextEditingController(text: latestQuote?.notes ?? '');
    final justifCtrl = TextEditingController(text: latestQuote?.materialJustification ?? '');

    final List<MaterialItemModel> items = List.from(latestQuote?.materialItems ?? []);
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
          final travelVal = travelAllowed ? (double.tryParse(travelCtrl.text) ?? 0) : 0.0;
          final grandTotal = laborVal + travelVal + matTotal;

          return AlertDialog(
            title: Text(
              AppI18n.isArabic ? 'إعداد الدوفي وتبرير المشتريات' : 'Émettre le Devis & Justifier les Achats',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
            content: SizedBox(
              width: double.maxFinite,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: laborCtrl,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setDialogState(() {}),
                      decoration: InputDecoration(labelText: '${AppI18n.laborCost} (MAD)', isDense: true),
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
                            ? 'Mode B : Déplacement chez le client'
                            : '0 MAD imposé (Mode A / Sans déplacement)',
                        isDense: true,
                      ),
                    ),
                    const Divider(height: 20),

                    Text(
                      AppI18n.materialJustificationTitle,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.emeraldText),
                    ),
                    const SizedBox(height: 6),

                    // Liste des achats déjà ajoutés
                    ...items.asMap().entries.map((entry) {
                      final idx = entry.key;
                      final it = entry.value;
                      return Container(
                        margin: const EdgeInsets.only(bottom: 4),
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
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
                                  Text('${it.name} (x${it.quantity})', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                                  if (it.receiptNote.isNotEmpty)
                                    Text(it.receiptNote, style: const TextStyle(fontSize: 10, color: AppColors.slate500)),
                                ],
                              ),
                            ),
                            Text('${it.total.toInt()} MAD', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.emerald)),
                            IconButton(
                              icon: const Icon(Icons.delete_outline, size: 16, color: Colors.red),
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
                            decoration: const InputDecoration(hintText: 'Pièce / Achat', isDense: true),
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: TextField(
                            controller: itemQtyCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(hintText: 'Qté', isDense: true),
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: TextField(
                            controller: itemPriceCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(hintText: 'MAD', isDense: true),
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
                            decoration: const InputDecoration(hintText: 'Justificatif (ex: Quincaillerie, facture)', isDense: true),
                            style: const TextStyle(fontSize: 11),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.add_circle, color: AppColors.emerald),
                          onPressed: () {
                            final name = itemNameCtrl.text.trim();
                            final qty = int.tryParse(itemQtyCtrl.text) ?? 1;
                            final price = double.tryParse(itemPriceCtrl.text) ?? 0;
                            if (name.isEmpty) return;
                            setDialogState(() {
                              items.add(MaterialItemModel(
                                id: 'mat_${DateTime.now().millisecondsSinceEpoch}',
                                name: name,
                                quantity: qty,
                                unitPrice: price,
                                total: qty * price,
                                receiptNote: itemReceiptCtrl.text.trim(),
                              ));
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
                      decoration: const InputDecoration(labelText: 'Note justification achats (ticket, garantie...)', isDense: true),
                      style: const TextStyle(fontSize: 12),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: durationCtrl,
                      decoration: const InputDecoration(labelText: 'Durée estimée', isDense: true),
                      style: const TextStyle(fontSize: 12),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: notesCtrl,
                      decoration: const InputDecoration(labelText: 'Notes générales', isDense: true),
                      style: const TextStyle(fontSize: 12),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(color: AppColors.emeraldBg, borderRadius: BorderRadius.circular(10)),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('TOTAL FIGÉ :', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                          Text('${grandTotal.toInt()} MAD', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: AppColors.emerald)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: Text(AppI18n.isArabic ? 'إلغاء' : 'Annuler')),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.emerald, foregroundColor: Colors.white),
                onPressed: () async {
                  Navigator.pop(ctx);
                  try {
                    await ApiService.submitQuote(
                      requestId: req.id,
                      laborPrice: laborVal,
                      travelPrice: travelVal,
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
                        SnackBar(content: Text(e.toString()), backgroundColor: Colors.red),
                      );
                    }
                  }
                },
                child: Text(AppI18n.isArabic ? 'إرسال الدوفي' : 'Envoyer le devis'),
              ),
            ],
          );
        },
      ),
    );
  }

  // Modal Artisan : Déclarer un retard
  void _openDeclareDelayDialog() {
    int selectedMinutes = 30;
    final reasonCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(AppI18n.declareDelayBtn, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(AppI18n.isArabic ? 'مدة التأخير المتوقعة :' : 'Durée estimée du retard :'),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [15, 30, 45, 60].map((m) {
                  return ChoiceChip(
                    label: Text('+$m min'),
                    selected: selectedMinutes == m,
                    selectedColor: AppColors.amberBg,
                    onSelected: (_) => setDialogState(() => selectedMinutes = m),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: reasonCtrl,
                decoration: InputDecoration(
                  labelText: AppI18n.isArabic ? 'سبب التأخير' : 'Motif du retard',
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.amber, foregroundColor: Colors.white),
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
                      SnackBar(content: Text(e.toString()), backgroundColor: Colors.red),
                    );
                  }
                }
              },
              child: Text(AppI18n.isArabic ? 'إرسال التنبيه' : 'Prévenir le client'),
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
          title: Text(AppI18n.isArabic ? 'تقييم المعلم' : 'Évaluer la prestation'),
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
                  hintText: AppI18n.isArabic ? 'شاركنا تجربتك...' : 'Votre avis sur le travail réalisé...',
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Plus tard')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.emerald, foregroundColor: Colors.white),
              onPressed: () async {
                Navigator.pop(ctx);
                await ApiService.submitReview(
                  requestId: req.id,
                  rating: stars,
                  comment: commentCtrl.text.trim(),
                );
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Merci pour votre avis !'), backgroundColor: AppColors.emerald),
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
            style: const TextStyle(color: AppColors.slate900, fontSize: 15, fontWeight: FontWeight.bold),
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
            ? const Center(child: CircularProgressIndicator(color: AppColors.emerald))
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
                                border: Border.all(color: AppColors.amber, width: 1.3),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.access_time_filled, color: AppColors.amber, size: 24),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '${AppI18n.delayAlertTitle} (+${req.delayInfo!.delayMinutes} min)',
                                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.amberText),
                                        ),
                                        Text(
                                          req.delayInfo!.reason,
                                          style: const TextStyle(fontSize: 12, color: AppColors.amberText),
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
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: AppColors.slate200),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          AppI18n.isArabic ? 'الحالة الحالية' : 'Statut actuel',
                                          style: const TextStyle(color: AppColors.slate500, fontSize: 11),
                                        ),
                                        Text(
                                          AppI18n.translateStatus(req.status),
                                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.emerald),
                                        ),
                                      ],
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: req.isAddressUnlocked ? AppColors.emeraldBg : AppColors.amberBg,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(
                                            req.isAddressUnlocked ? Icons.lock_open : Icons.lock,
                                            color: req.isAddressUnlocked ? AppColors.emerald : AppColors.amber,
                                            size: 14,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            req.isAddressUnlocked ? AppI18n.addressUnlocked : 'Adresse masquée',
                                            style: TextStyle(
                                              color: req.isAddressUnlocked ? AppColors.emeraldText : AppColors.amberText,
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const Divider(height: 18),
                                Text(
                                  req.description,
                                  style: const TextStyle(color: AppColors.slate700, fontSize: 12),
                                ),
                                const SizedBox(height: 8),
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: AppColors.slate50,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    AppI18n.getDisplacementExplanation(req.displacementMode),
                                    style: const TextStyle(color: AppColors.slate700, fontSize: 11),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),

                          // CARTE DU DEVIS + JUSTIFICATION DES ACHATS
                          if (latestQuote != null) ...[
                            Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: AppColors.emerald.withValues(alpha: 0.4), width: 1.5),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Row(
                                        children: [
                                          const Icon(Icons.receipt_long, color: AppColors.emerald, size: 20),
                                          const SizedBox(width: 6),
                                          Text(
                                            '${AppI18n.quoteTitle} (v${latestQuote!.version})',
                                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                          ),
                                        ],
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: AppColors.emeraldBg,
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          AppI18n.translateQuoteStatus(latestQuote!.status),
                                          style: const TextStyle(color: AppColors.emeraldText, fontSize: 11, fontWeight: FontWeight.bold),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const Divider(height: 20),

                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                                    children: [
                                      _buildPriceCol(AppI18n.laborCost, '${latestQuote!.laborPrice.toInt()} MAD'),
                                      _buildPriceCol(AppI18n.travelCost, '${latestQuote!.travelPrice.toInt()} MAD'),
                                      _buildPriceCol(AppI18n.materialsCost, '${latestQuote!.materialCost.toInt()} MAD'),
                                    ],
                                  ),

                                  // Détail justifié des achats de pièces
                                  if (latestQuote!.materialItems.isNotEmpty) ...[
                                    const SizedBox(height: 12),
                                    Text(
                                      AppI18n.materialJustificationTitle,
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.slate800),
                                    ),
                                    const SizedBox(height: 6),
                                    ...latestQuote!.materialItems.map((item) => Container(
                                          margin: const EdgeInsets.only(bottom: 4),
                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                          decoration: BoxDecoration(
                                            color: AppColors.slate50,
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: Row(
                                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                            children: [
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      '${item.name} × ${item.quantity}',
                                                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                                                    ),
                                                    if (item.receiptNote.isNotEmpty)
                                                      Text(
                                                        '🧾 ${item.receiptNote}',
                                                        style: const TextStyle(fontSize: 10, color: AppColors.slate500),
                                                      ),
                                                  ],
                                                ),
                                              ),
                                              Text(
                                                '${item.total.toInt()} MAD',
                                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                                              ),
                                            ],
                                          ),
                                        )),
                                    if (latestQuote!.materialJustification.isNotEmpty)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 4),
                                        child: Text(
                                          'ℹ️ ${latestQuote!.materialJustification}',
                                          style: const TextStyle(fontSize: 11, color: AppColors.emeraldText),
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
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          AppI18n.totalCash,
                                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.emeraldText),
                                        ),
                                        Text(
                                          '${latestQuote!.totalPrice.toInt()} MAD',
                                          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: AppColors.emerald),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 8),

                                  Text(
                                    'Durée : ${latestQuote!.estimatedDuration} • ${latestQuote!.notes}',
                                    style: const TextStyle(color: AppColors.slate600, fontSize: 11, fontStyle: FontStyle.italic),
                                  ),

                                  if (isClient && latestQuote!.status == 'OFFERED') ...[
                                    const SizedBox(height: 12),
                                    SizedBox(
                                      width: double.infinity,
                                      child: ElevatedButton.icon(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: AppColors.emerald,
                                          foregroundColor: Colors.white,
                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                        ),
                                        icon: const Icon(Icons.check_circle, size: 16),
                                        label: Text(
                                          AppI18n.acceptQuote,
                                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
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
                              if (isProvider && !['CLOSED_BY_CLIENT', 'CANCELLED'].contains(req.status))
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.emerald, foregroundColor: Colors.white),
                                  icon: const Icon(Icons.calculate_outlined, size: 16),
                                  label: Text(AppI18n.isArabic ? 'تقديم / تعديل الدوفي' : 'Émettre / Modifier Devis', style: const TextStyle(fontSize: 12)),
                                  onPressed: _openQuoteBuilderDialog,
                                ),
                              if (isProvider && ['ACCEPTED', 'IN_PROGRESS'].contains(req.status))
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.amber, foregroundColor: Colors.white),
                                  icon: const Icon(Icons.access_time, size: 16),
                                  label: Text(AppI18n.declareDelayBtn, style: const TextStyle(fontSize: 12)),
                                  onPressed: _openDeclareDelayDialog,
                                ),
                              if (isProvider && req.status == 'ACCEPTED')
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(backgroundColor: Colors.blue, foregroundColor: Colors.white),
                                  icon: const Icon(Icons.play_arrow, size: 16),
                                  label: Text(AppI18n.startWorkBtn, style: const TextStyle(fontSize: 12)),
                                  onPressed: () => _changeStatus('IN_PROGRESS'),
                                ),
                              if (isProvider && req.status == 'IN_PROGRESS')
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.emerald, foregroundColor: Colors.white),
                                  icon: const Icon(Icons.done_all, size: 16),
                                  label: Text(AppI18n.finishWorkBtn, style: const TextStyle(fontSize: 12)),
                                  onPressed: () => _changeStatus('COMPLETED_BY_PROVIDER'),
                                ),
                              if (isClient && req.status == 'COMPLETED_BY_PROVIDER')
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.emerald, foregroundColor: Colors.white),
                                  icon: const Icon(Icons.verified, size: 16),
                                  label: Text(AppI18n.closeWorkBtn, style: const TextStyle(fontSize: 12)),
                                  onPressed: () => _changeStatus('CLOSED_BY_CLIENT'),
                                ),
                              if (!['CLOSED_BY_CLIENT', 'CANCELLED', 'DISPUTE'].contains(req.status))
                                OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(foregroundColor: Colors.red, side: const BorderSide(color: Colors.red)),
                                  icon: const Icon(Icons.report_problem_outlined, size: 16),
                                  label: Text(AppI18n.disputeBtn, style: const TextStyle(fontSize: 12)),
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
                                    Icon(Icons.place, color: req.isAddressUnlocked ? AppColors.emerald : AppColors.slate400, size: 18),
                                    const SizedBox(width: 6),
                                    Text(
                                      AppI18n.isArabic ? 'مكان الخدمة' : 'Lieu d\'intervention',
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  req.exactAddress,
                                  style: TextStyle(
                                    color: req.isAddressUnlocked ? AppColors.slate800 : AppColors.amberText,
                                    fontSize: 12,
                                    fontWeight: req.isAddressUnlocked ? FontWeight.w600 : FontWeight.normal,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),

                          // Messagerie Temps Réel
                          Text(
                            AppI18n.isArabic ? 'المحادثة المباشرة (في الوقت الحقيقي)' : 'Messagerie en direct',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                          const SizedBox(height: 8),

                          if (messages.isEmpty)
                            Text(
                              AppI18n.isArabic ? 'ابدأ المحادثة الآن...' : 'Aucun message pour l\'instant.',
                              style: const TextStyle(color: AppColors.slate400, fontSize: 12),
                            )
                          else
                            ...messages.map((m) {
                              final isMe = m.senderId == ApiService.currentUser?.id;
                              return Align(
                                alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
                                child: Container(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                  constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
                                  decoration: BoxDecoration(
                                    color: isMe ? AppColors.emerald : Colors.white,
                                    borderRadius: BorderRadius.circular(14),
                                    border: isMe ? null : Border.all(color: AppColors.slate300),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        m.senderName,
                                        style: TextStyle(
                                          color: isMe ? Colors.white70 : AppColors.slate500,
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        m.content,
                                        style: TextStyle(color: isMe ? Colors.white : AppColors.slate800, fontSize: 13),
                                      ),
                                      if (m.attachmentUrl != null && m.attachmentUrl!.isNotEmpty)
                                        _RequestAttachment(url: m.attachmentUrl!),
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
                            icon: const Icon(Icons.photo_camera_outlined, color: AppColors.emerald),
                          ),
                          IconButton(
                            tooltip: _isRecording ? 'Arrêter et envoyer le vocal' : 'Enregistrer un vocal',
                            onPressed: isSendingMsg ? null : _toggleRecording,
                            icon: Icon(_isRecording ? Icons.stop_circle_outlined : Icons.mic_none_outlined,
                                color: _isRecording ? Colors.red : AppColors.emerald),
                          ),
                          Expanded(
                            child: TextField(
                              controller: _msgController,
                              decoration: InputDecoration(
                                hintText: AppI18n.writeMessageHint,
                                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                filled: true,
                                fillColor: AppColors.slate100,
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide.none),
                              ),
                              onSubmitted: (_) => _sendMessage(),
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton.filled(
                            style: IconButton.styleFrom(backgroundColor: AppColors.emerald),
                            icon: isSendingMsg
                                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                                : Icon(_isRecording ? Icons.fiber_manual_record : Icons.send, size: 18),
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

  Widget _buildPriceCol(String label, String value) {
    return Column(
      children: [
        Text(label, style: const TextStyle(color: AppColors.slate500, fontSize: 11)),
        const SizedBox(height: 2),
        Text(value, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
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

  bool get _isImage => RegExp(r'\.(jpg|jpeg|png|webp)(\?|$)', caseSensitive: false).hasMatch(widget.url);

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
          child: Image.network(url, width: 220, height: 160, fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const Text('Photo non disponible')),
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
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Impossible de lire le message vocal.')));
        }
      },
      icon: Icon(_playing ? Icons.stop : Icons.play_arrow),
      label: Text(_playing ? 'Arrêter le vocal' : 'Écouter le vocal'),
      style: TextButton.styleFrom(foregroundColor: AppColors.emerald),
    );
  }
}
