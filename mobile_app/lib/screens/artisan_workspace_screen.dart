import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../i18n/app_localizations.dart';
import '../theme/app_colors.dart';

class ArtisanWorkspaceScreen extends StatefulWidget {
  const ArtisanWorkspaceScreen({super.key});

  @override
  State<ArtisanWorkspaceScreen> createState() => _ArtisanWorkspaceScreenState();
}

class _ArtisanWorkspaceScreenState extends State<ArtisanWorkspaceScreen> {
  final _laborController = TextEditingController(text: '150');
  final _travelController = TextEditingController(text: '40');
  final _materialController = TextEditingController(text: '60');
  final _durationController = TextEditingController(text: '1 heure');
  final _notesController = TextEditingController(text: 'Comprend déplacement et pièces');

  void _openQuoteDialog(ServiceRequestModel r) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Émettre un Devis Chiffré', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _laborController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Main d\'œuvre (MAD)'),
              ),
              TextField(
                controller: _travelController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Frais de Déplacement (MAD)'),
              ),
              TextField(
                controller: _materialController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Fournitures / Pièces (MAD)'),
              ),
              TextField(
                controller: _durationController,
                decoration: const InputDecoration(labelText: 'Durée estimée (ex: 2h)'),
              ),
              TextField(
                controller: _notesController,
                decoration: const InputDecoration(labelText: 'Notes pour le client'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.emerald, foregroundColor: Colors.white),
            onPressed: () async {
              final labor = double.tryParse(_laborController.text) ?? 150;
              final travel = double.tryParse(_travelController.text) ?? 40;
              final mat = double.tryParse(_materialController.text) ?? 50;

              await ApiService.submitQuote(
                requestId: r.id,
                laborPrice: labor,
                travelPrice: travel,
                materialCost: mat,
                duration: _durationController.text,
                notes: _notesController.text,
              );

              if (!mounted) return;
              Navigator.pop(ctx);
              setState(() {});
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Devis émis et transmis au client !'),
                  backgroundColor: AppColors.emerald,
                ),
              );
            },
            child: const Text('Envoyer le Devis'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final brahim = ApiService.mockProviders.first;

    return Directionality(
      textDirection: AppI18n.textDirection,
      child: Scaffold(
        backgroundColor: AppColors.slate50,
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0.5,
          title: Text(
            AppI18n.navArtisan,
            style: const TextStyle(color: AppColors.slate900, fontWeight: FontWeight.bold, fontSize: 16),
          ),
        ),
        body: SingleChildScrollView(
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
                            brahim.publicName,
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
                                  AppI18n.verifiedBadge,
                                  style: const TextStyle(color: AppColors.emerald, fontSize: 10, fontWeight: FontWeight.bold),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'CIN vérifiée : ${brahim.cinNumber} • Casablanca, ${brahim.casablancaDistrict}',
                            style: const TextStyle(color: AppColors.slate500, fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              const Text(
                'Demandes d\'intervention reçues',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppColors.slate900),
              ),
              const SizedBox(height: 10),

              ...ApiService.mockRequests.map((r) {
                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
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
                          Text(
                            r.serviceCategory,
                            style: const TextStyle(color: AppColors.emerald, fontWeight: FontWeight.bold, fontSize: 12),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppColors.slate100,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              r.status,
                              style: const TextStyle(color: AppColors.slate800, fontSize: 10, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        r.title,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        r.description,
                        style: const TextStyle(color: AppColors.slate600, fontSize: 12),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Quartier : ${r.casablancaDistrict} • Mode : ${r.displacementMode}',
                        style: const TextStyle(color: AppColors.slate500, fontSize: 11),
                      ),
                      const SizedBox(height: 10),

                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.emerald,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                              icon: const Icon(Icons.calculate_outlined, size: 16),
                              label: const Text('Émettre / Modifier le Devis', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                              onPressed: () => _openQuoteDialog(r),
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
    );
  }
}
