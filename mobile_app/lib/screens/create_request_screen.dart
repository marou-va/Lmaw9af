import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../i18n/app_localizations.dart';
import '../theme/app_colors.dart';

class CreateRequestScreen extends StatefulWidget {
  final ProviderProfileModel provider;

  const CreateRequestScreen({super.key, required this.provider});

  @override
  State<CreateRequestScreen> createState() => _CreateRequestScreenState();
}

class _CreateRequestScreenState extends State<CreateRequestScreen> {
  final _titleController = TextEditingController(text: 'Réparation fuite lavabo cuisine');
  final _descController = TextEditingController(text: 'Fuite d\'eau sous l\'évier avec besoin de changer les joints ou le siphon.');
  final _addressController = TextEditingController(text: '14 Rue Taha Houceine, Résidence Al Manar, Casablanca');

  String _displacementMode = 'MODE_B_PROVIDER_MOVES';
  String _district = 'Bourgogne';
  bool _isSubmitting = false;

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
            'Demande à ${widget.provider.publicName}',
            style: const TextStyle(color: AppColors.slate900, fontSize: 16, fontWeight: FontWeight.bold),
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
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.slate200),
                ),
                child: Row(
                  children: [
                    const CircleAvatar(
                      backgroundColor: AppColors.emerald,
                      child: Icon(Icons.handyman, color: Colors.white),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.provider.publicName,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                          ),
                          Text(
                            'Casablanca, ${widget.provider.casablancaDistrict}',
                            style: const TextStyle(color: AppColors.slate500, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.emeraldBg,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '~${widget.provider.indicativeHourlyRate.toInt()} MAD/h',
                        style: const TextStyle(color: AppColors.emerald, fontWeight: FontWeight.bold, fontSize: 11),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              _buildLabel('Titre du besoin'),
              TextField(
                controller: _titleController,
                decoration: InputDecoration(
                  hintText: 'ex: Fuite d\'eau sous évier',
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.slate300)),
                ),
              ),
              const SizedBox(height: 14),

              _buildLabel('Description détaillée'),
              TextField(
                controller: _descController,
                maxLines: 3,
                decoration: InputDecoration(
                  hintText: 'Précisez l\'urgence, les symptômes constatés...',
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.slate300)),
                ),
              ),
              const SizedBox(height: 14),

              _buildLabel('Mode de déplacement'),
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
                        child: Text(AppI18n.modeBProviderMoves, style: const TextStyle(fontSize: 13)),
                      ),
                      DropdownMenuItem(
                        value: 'MODE_A_CLIENT_MOVES',
                        child: Text(AppI18n.modeAClientMoves, style: const TextStyle(fontSize: 13)),
                      ),
                      DropdownMenuItem(
                        value: 'NO_TRAVEL',
                        child: Text(AppI18n.modeNoTravel, style: const TextStyle(fontSize: 13)),
                      ),
                    ],
                    onChanged: (val) {
                      if (val != null) setState(() => _displacementMode = val);
                    },
                  ),
                ),
              ),
              const SizedBox(height: 14),

              _buildLabel('Quartier d\'intervention (Casablanca)'),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.slate300),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _district,
                    isExpanded: true,
                    items: ApiService.mockDistricts
                        .map((d) => DropdownMenuItem(
                              value: d.nameFr,
                              child: Text(d.nameFr, style: const TextStyle(fontSize: 13)),
                            ))
                        .toList(),
                    onChanged: (val) {
                      if (val != null) setState(() => _district = val);
                    },
                  ),
                ),
              ),
              const SizedBox(height: 14),

              _buildLabel('Adresse exacte (Appartement, Bâtiment, Étage)'),
              TextField(
                controller: _addressController,
                decoration: InputDecoration(
                  hintText: 'ex: 14 Rue Taha Houceine, Casablanca',
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.slate300)),
                ),
              ),
              const SizedBox(height: 10),

              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.amberBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.amber.withValues(alpha: 0.3)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.shield_outlined, color: AppColors.amber, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        AppI18n.addressLockedAlert,
                        style: const TextStyle(color: AppColors.amberText, fontSize: 11, height: 1.3),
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
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    elevation: 1,
                  ),
                  onPressed: _isSubmitting
                      ? null
                      : () async {
                          final currentContext = context;
                          setState(() => _isSubmitting = true);
                          await ApiService.createRequest(
                            providerId: widget.provider.id,
                            title: _titleController.text,
                            description: _descController.text,
                            serviceCategory: widget.provider.trades.first,
                            displacementMode: _displacementMode,
                            casablancaDistrict: _district,
                            exactAddress: _addressController.text,
                          );
                          if (!mounted) return;
                          setState(() => _isSubmitting = false);
                          ScaffoldMessenger.of(currentContext).showSnackBar(
                            const SnackBar(
                              content: Text('Demande envoyée avec succès ! L\'artisan va vous proposer un devis.'),
                              backgroundColor: AppColors.emerald,
                            ),
                          );
                          Navigator.pop(currentContext);
                        },
                  child: _isSubmitting
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Text('Envoyer la demande', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.slate800),
      ),
    );
  }
}
