import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../theme/app_colors.dart';
import 'auth_screen.dart';

class ProviderProfileScreen extends StatefulWidget {
  const ProviderProfileScreen({super.key});

  @override
  State<ProviderProfileScreen> createState() => _ProviderProfileScreenState();
}

class _ProviderProfileScreenState extends State<ProviderProfileScreen> {
  final _picker = ImagePicker();
  final _name = TextEditingController();
  final _bio = TextEditingController();
  final _trade = TextEditingController();
  final _district = TextEditingController();
  final _rate = TextEditingController();
  final _experience = TextEditingController();
  final _cin = TextEditingController();
  String? _frontUrl;
  String? _backUrl;
  bool _busy = false;
  bool _available = true;

  ProviderProfileModel? get _profile => ApiService.currentProviderProfile;

  @override
  void initState() {
    super.initState();
    _syncFields();
    _available = _profile?.isAvailable ?? true;
  }

  void _syncFields() {
    final profile = _profile;
    _name.text = profile?.publicName ?? ApiService.currentUser?.fullName ?? '';
    _bio.text = profile?.bio ?? '';
    _trade.text = profile?.trades.join(', ') ?? '';
    _district.text = profile?.casablancaDistrict ?? '';
    _rate.text = profile?.indicativeHourlyRate.toStringAsFixed(0) ?? '';
    _experience.text = profile?.experienceYears.toString() ?? '';
    _cin.text = profile?.cinNumber ?? '';
    _frontUrl = profile?.cinRectoUrl;
    _backUrl = profile?.cinVersoUrl;
  }

  @override
  void dispose() {
    _name.dispose();
    _bio.dispose();
    _trade.dispose();
    _district.dispose();
    _rate.dispose();
    _experience.dispose();
    _cin.dispose();
    super.dispose();
  }

  Future<String> _uploadImage(XFile image, {String purpose = 'portfolio'}) async {
    final bytes = await image.readAsBytes();
    final rawName = image.name.isNotEmpty ? image.name : 'photo.jpg';
    final filename = rawName.contains('.') ? rawName : '$rawName.jpg';
    final ext = filename.split('.').last.toLowerCase();
    final mime =
        (image.mimeType != null && image.mimeType!.startsWith('image/'))
        ? image.mimeType!
        : (ext == 'png'
              ? 'image/png'
              : (ext == 'webp'
                    ? 'image/webp'
                    : (ext == 'gif' ? 'image/gif' : 'image/jpeg')));
    return ApiService.uploadMedia(
      bytes: bytes,
      filename: filename,
      mimeType: mime,
      purpose: purpose,
    );
  }

  Future<XFile?> _chooseImage() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (context) => SafeArea(
        child: Wrap(children: [
          ListTile(leading: const Icon(Icons.photo_camera_outlined), title: const Text('Prendre une photo'), onTap: () => Navigator.pop(context, ImageSource.camera)),
          ListTile(leading: const Icon(Icons.photo_library_outlined), title: const Text('Choisir dans la galerie'), onTap: () => Navigator.pop(context, ImageSource.gallery)),
        ]),
      ),
    );
    if (source == null) return null;
    try {
      return await _picker.pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 80,
      );
    } catch (_) {
      if (source == ImageSource.camera) {
        _toast('Appareil photo indisponible, ouverture de la galerie...');
        try {
          return await _picker.pickImage(
            source: ImageSource.gallery,
            maxWidth: 1600,
            maxHeight: 1600,
            imageQuality: 80,
          );
        } catch (e) {
          _toast('Impossible de sélectionner la photo : $e');
          return null;
        }
      }
      _toast('Impossible de sélectionner la photo.');
      return null;
    }
  }

  Future<void> _pickVerificationImage(bool front) async {
    final image = await _chooseImage();
    if (image == null) return;
    setState(() => _busy = true);
    try {
      final url = await _uploadImage(image, purpose: 'verification');
      if (!mounted) return;
      setState(() => front ? _frontUrl = url : _backUrl = url);
      _toast(front ? 'Recto ajouté au dossier.' : 'Verso ajouté au dossier.');
    } catch (e) {
      _toast(e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveProfile() async {
    setState(() => _busy = true);
    try {
      final updated = await ApiService.updateProviderProfile(
        publicName: _name.text.trim(),
        bio: _bio.text.trim(),
        trades: _trade.text.split(',').map((value) => value.trim()).where((value) => value.isNotEmpty).toList(),
        casablancaDistrict: _district.text.trim(),
        indicativeHourlyRate: double.tryParse(_rate.text.trim()),
        experienceYears: int.tryParse(_experience.text.trim()),
        isAvailable: _available,
      );
      if (!mounted) return;
      setState(() => ApiService.currentProviderProfile = updated);
      _toast('Profil enregistré.');
    } catch (e) {
      _toast(e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submitVerification() async {
    if (_cin.text.trim().isEmpty || _frontUrl == null || _backUrl == null) {
      _toast('Ajoutez le numéro de CIN ainsi que les photos recto et verso.');
      return;
    }
    setState(() => _busy = true);
    try {
      final updated = await ApiService.submitVerification(
        cinNumber: _cin.text.trim(),
        casablancaDistrict: _district.text.trim(),
        trades: _trade.text.split(',').map((value) => value.trim()).where((value) => value.isNotEmpty).toList(),
        bio: _bio.text.trim(),
        hourlyRate: double.tryParse(_rate.text.trim()) ?? 0,
        cinRectoUrl: _frontUrl,
        cinVersoUrl: _backUrl,
      );
      if (!mounted) return;
      setState(() => ApiService.currentProviderProfile = updated);
      _toast('Dossier envoyé pour vérification.');
    } catch (e) {
      _toast(e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _addPortfolioItem() async {
    final title = TextEditingController();
    final description = TextEditingController();
    XFile? image;
    Uint8List? previewBytes;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, refresh) => AlertDialog(
          title: const Text('Ajouter une réalisation'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: title, onChanged: (_) => refresh(() {}), decoration: const InputDecoration(labelText: 'Titre du travail')),
                TextField(controller: description, decoration: const InputDecoration(labelText: 'Description')),
                const SizedBox(height: 12),
                if (previewBytes != null) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.memory(
                      previewBytes!,
                      height: 130,
                      width: double.infinity,
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                OutlinedButton.icon(
                  onPressed: () async {
                    final picked = await _chooseImage();
                    if (picked != null) {
                      final bytes = await picked.readAsBytes();
                      image = picked;
                      previewBytes = bytes;
                      refresh(() {});
                    }
                  },
                  icon: const Icon(Icons.add_a_photo_outlined),
                  label: Text(image == null ? 'Prendre / choisir une photo' : image!.name),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Annuler')),
            FilledButton(
              onPressed: title.text.trim().isEmpty || image == null ? null : () => Navigator.pop(dialogContext, true),
              child: const Text('Enregistrer'),
            ),
          ],
        ),
      ),
    );
    if (accepted != true || image == null) {
      title.dispose();
      description.dispose();
      return;
    }
    setState(() => _busy = true);
    try {
      final url = await _uploadImage(image!);
      final fallbackTrade = _trade.text
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .firstOrNull;
      final category = _profile?.trades.firstOrNull ?? fallbackTrade ?? 'Divers';
      final updated = await ApiService.addPortfolioItem(
        title: title.text.trim(),
        description: description.text.trim(),
        imageUrl: url,
        serviceCategory: category,
      );
      if (!mounted) return;
      setState(() => ApiService.currentProviderProfile = updated);
      _toast('Réalisation publiée sur votre profil.');
    } catch (e) {
      _toast(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      title.dispose();
      description.dispose();
      if (mounted) setState(() => _busy = false);
    }
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final profile = _profile;
    return Scaffold(
      backgroundColor: AppColors.slate50,
      appBar: AppBar(title: const Text('Mon profil professionnel'), backgroundColor: Colors.white),
      body: Stack(
        children: [
          ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _section(
                title: 'Profil public',
                subtitle: 'Ces informations alimentent votre fiche artisan.',
                children: [
                  TextField(controller: _name, decoration: const InputDecoration(labelText: 'Nom professionnel')),
                  TextField(controller: _bio, maxLines: 3, decoration: const InputDecoration(labelText: 'À propos de votre travail')),
                  TextField(controller: _trade, decoration: const InputDecoration(labelText: 'Métiers (séparés par des virgules)')),
                  TextField(controller: _district, decoration: const InputDecoration(labelText: 'Quartier à Casablanca')),
                  Row(children: [
                    Expanded(child: TextField(controller: _rate, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Tarif indicatif (MAD/h)'))),
                    const SizedBox(width: 12),
                    Expanded(child: TextField(controller: _experience, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Années d’expérience'))),
                  ]),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Disponible pour de nouvelles demandes'),
                    value: _available,
                    activeThumbColor: AppColors.emerald,
                    onChanged: (value) => setState(() => _available = value),
                  ),
                  const SizedBox(height: 14),
                  FilledButton.icon(onPressed: _busy ? null : _saveProfile, icon: const Icon(Icons.save_outlined), label: const Text('Enregistrer mon profil')),
                ],
              ),
              const SizedBox(height: 14),
              _section(
                title: 'Vérification du compte',
                subtitle: 'Statut : ${profile?.verificationStatus ?? 'DOSSIER À COMPLÉTER'}${profile?.verificationNotes == null ? '' : '\n${profile!.verificationNotes}'}',
                children: [
                  TextField(controller: _cin, decoration: const InputDecoration(labelText: 'Numéro de CIN')),
                  Wrap(spacing: 8, children: [
                    OutlinedButton.icon(onPressed: _busy ? null : () => _pickVerificationImage(true), icon: const Icon(Icons.credit_card), label: Text(_frontUrl == null ? 'Photo du recto' : 'Recto ajouté')),
                    OutlinedButton.icon(onPressed: _busy ? null : () => _pickVerificationImage(false), icon: const Icon(Icons.credit_card), label: Text(_backUrl == null ? 'Photo du verso' : 'Verso ajouté')),
                  ]),
                  const SizedBox(height: 12),
                  FilledButton.icon(onPressed: _busy ? null : _submitVerification, icon: const Icon(Icons.verified_user_outlined), label: const Text('Envoyer mon dossier')),
                ],
              ),
              const SizedBox(height: 14),
              _section(
                title: 'Mes réalisations',
                subtitle: 'Photos et descriptions enregistrées sur votre profil.',
                children: [
                  Align(alignment: Alignment.centerLeft, child: OutlinedButton.icon(onPressed: _busy ? null : _addPortfolioItem, icon: const Icon(Icons.add_a_photo_outlined), label: const Text('Ajouter une réalisation'))),
                  if (profile == null || profile.portfolio.isEmpty)
                    const Padding(padding: EdgeInsets.symmetric(vertical: 16), child: Text('Aucune réalisation ajoutée.'))
                  else
                    ...profile.portfolio.map((item) => ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.network(ApiService.mediaUrl(item.imageUrl), width: 54, height: 54, fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => const SizedBox(width: 54, height: 54, child: Icon(Icons.image_not_supported_outlined))),
                          ),
                          title: Text(item.title),
                          subtitle: Text(item.description, maxLines: 2, overflow: TextOverflow.ellipsis),
                        )),
                ],
              ),
              const SizedBox(height: 14),
              _section(
                title: 'Compte artisan',
                subtitle: '${ApiService.currentUser?.email ?? ''}\n${ApiService.currentUser?.phone ?? ''}',
                children: [
                  OutlinedButton.icon(
                    onPressed: () async {
                      await ApiService.logout();
                      if (!context.mounted) return;
                      Navigator.of(context).pushAndRemoveUntil(
                        MaterialPageRoute(builder: (_) => const AuthScreen()),
                        (_) => false,
                      );
                    },
                    icon: const Icon(Icons.logout),
                    label: const Text('Se déconnecter'),
                  ),
                ],
              ),
            ],
          ),
          if (_busy) const ColoredBox(color: Color(0x33000000), child: Center(child: CircularProgressIndicator())),
        ],
      ),
    );
  }

  Widget _section({required String title, required String subtitle, required List<Widget> children}) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: AppColors.slate200)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.slate900)),
          const SizedBox(height: 4),
          Text(subtitle, style: const TextStyle(fontSize: 12, color: AppColors.slate500)),
          const SizedBox(height: 10),
          ...children,
        ]),
      );
}
