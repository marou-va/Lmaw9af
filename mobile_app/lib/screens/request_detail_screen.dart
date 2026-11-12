import 'package:flutter/material.dart';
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
  final _msgController = TextEditingController();

  @override
  void initState() {
    super.initState();
    req = widget.request;
  }

  void _acceptQuote() async {
    final success = await ApiService.acceptQuote(req.id);
    if (success) {
      setState(() {
        req = ApiService.mockRequests.firstWhere((r) => r.id == req.id);
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Devis accepté ! Conditions tarifaires figées et adresse exacte débloquée.'),
            backgroundColor: AppColors.emerald,
          ),
        );
      }
    }
  }

  void _sendMessage() async {
    final text = _msgController.text.trim();
    if (text.isEmpty) return;
    _msgController.clear();
    await ApiService.sendMessage(req.id, text, 'CLIENT');
    setState(() {});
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
        ),
        body: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.slate200),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Statut actuel', style: TextStyle(color: AppColors.slate500, fontSize: 11)),
                              const SizedBox(height: 2),
                              Text(
                                req.status,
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
                                  req.isAddressUnlocked ? 'Adresse débloquée' : 'Adresse masquée',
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
                    ),
                    const SizedBox(height: 14),

                    // CARTE DU DEVIS (RÈGLE MÉTIER INVIOLABLE)
                    if (req.latestQuote != null) ...[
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
                                      '${AppI18n.quoteTitle} (v${req.latestQuote!.version})',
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
                                    req.latestQuote!.status,
                                    style: const TextStyle(color: AppColors.emeraldText, fontSize: 11, fontWeight: FontWeight.bold),
                                  ),
                                ),
                              ],
                            ),
                            const Divider(height: 20),

                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceAround,
                              children: [
                                _buildPriceCol(AppI18n.laborCost, '${req.latestQuote!.laborPrice.toInt()} MAD'),
                                _buildPriceCol(AppI18n.travelCost, '${req.latestQuote!.travelPrice.toInt()} MAD'),
                                _buildPriceCol(AppI18n.materialsCost, '${req.latestQuote!.materialCost.toInt()} MAD'),
                              ],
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
                                    'Total à régler en espèces',
                                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.emeraldText),
                                  ),
                                  Text(
                                    '${req.latestQuote!.totalPrice.toInt()} MAD',
                                    style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: AppColors.emerald),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 8),

                            Text(
                              'Durée estimée : ${req.latestQuote!.estimatedDuration} • ${req.latestQuote!.notes}',
                              style: const TextStyle(color: AppColors.slate600, fontSize: 11, fontStyle: FontStyle.italic),
                            ),
                            const SizedBox(height: 12),

                            if (req.latestQuote!.status == 'OFFERED')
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
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],

                    // CARTE ADRESSE D'INTERVENTION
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
                              const Text('Lieu d\'intervention', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            req.isAddressUnlocked
                                ? req.exactAddress
                                : '[Adresse masquée - Révélée dès accord du devis. Secteur : ${req.casablancaDistrict}]',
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

                    const Text('Messages & Discussion', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    const SizedBox(height: 8),

                    ...ApiService.mockMessages.map((m) {
                      final isMe = m.senderRole == 'CLIENT';
                      return Align(
                        alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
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
                              const SizedBox(height: 2),
                              Text(
                                m.createdAt,
                                style: TextStyle(color: isMe ? Colors.white60 : AppColors.slate400, fontSize: 9),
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

            Container(
              padding: const EdgeInsets.all(8),
              color: Colors.white,
              child: SafeArea(
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _msgController,
                        decoration: InputDecoration(
                          hintText: 'Écrire un message...',
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          filled: true,
                          fillColor: AppColors.slate100,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide.none),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      style: IconButton.styleFrom(backgroundColor: AppColors.emerald),
                      icon: const Icon(Icons.send, size: 18),
                      onPressed: _sendMessage,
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
