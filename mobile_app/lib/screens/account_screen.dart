import 'package:flutter/material.dart';
import '../i18n/app_localizations.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../theme/app_colors.dart';
import 'auth_screen.dart';

class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = ApiService.currentUser;
    final profile = ApiService.currentProviderProfile;
    final isProvider = user?.role == UserRole.provider;
    final roleLabel = isProvider ? AppI18n.navArtisanProfile : 'Compte client';

    return Directionality(
      textDirection: AppI18n.textDirection,
      child: Scaffold(
        backgroundColor: AppColors.slate50,
        appBar: AppBar(
          title: Text(isProvider ? AppI18n.navArtisanProfile : AppI18n.navProfile),
          backgroundColor: Colors.white,
          elevation: 0.5,
        ),
        body: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF047857), Color(0xFF10B981)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(22),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 29,
                    backgroundColor: Colors.white.withValues(alpha: 0.2),
                    child: Icon(
                      isProvider ? Icons.handyman_outlined : Icons.person_outline,
                      color: Colors.white,
                      size: 30,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    user?.fullName ?? '—',
                    style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 5),
                  Text(roleLabel, style: const TextStyle(color: Colors.white70, fontSize: 14)),
                ],
              ),
            ),
            const SizedBox(height: 18),
            _AccountCard(
              title: 'Informations du compte',
              children: [
                _InfoRow(icon: Icons.email_outlined, label: 'E-mail', value: user?.email ?? '—'),
                _InfoRow(icon: Icons.phone_outlined, label: 'Téléphone', value: user?.phone ?? '—'),
                if (isProvider) ...[
                  _InfoRow(icon: Icons.location_on_outlined, label: 'Quartier', value: profile?.casablancaDistrict ?? 'À compléter'),
                  _InfoRow(
                    icon: Icons.work_outline,
                    label: 'Métiers',
                    value: profile == null || profile.trades.isEmpty ? 'À compléter' : profile.trades.join(', '),
                  ),
                  _InfoRow(
                    icon: Icons.verified_outlined,
                    label: 'Vérification',
                    value: profile?.verificationStatus ?? 'En attente',
                  ),
                ],
              ],
            ),
            const SizedBox(height: 18),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.red.shade700,
                backgroundColor: Colors.white,
                side: BorderSide(color: Colors.red.shade100),
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              icon: const Icon(Icons.logout),
              label: Text(AppI18n.logout),
              onPressed: () async {
                await ApiService.logout();
                if (!context.mounted) return;
                Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(builder: (_) => const AuthScreen()),
                  (_) => false,
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _AccountCard extends StatelessWidget {
  const _AccountCard({required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.slate200),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppColors.slate900)),
            const SizedBox(height: 8),
            ...children,
          ],
        ),
      );
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.label, required this.value});
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(
          children: [
            Icon(icon, size: 19, color: AppColors.emerald),
            const SizedBox(width: 11),
            SizedBox(width: 88, child: Text(label, style: const TextStyle(color: AppColors.slate500, fontSize: 12))),
            Expanded(child: Text(value, style: const TextStyle(color: AppColors.slate900, fontWeight: FontWeight.w600, fontSize: 13))),
          ],
        ),
      );
}
