import 'package:flutter/material.dart';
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
        ),
        body: ApiService.mockRequests.isEmpty
            ? const Center(child: Text('Aucune demande en cours.'))
            : ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: ApiService.mockRequests.length,
                itemBuilder: (ctx, idx) {
                  final req = ApiService.mockRequests[idx];
                  return Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.slate200),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.03),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: ListTile(
                      contentPadding: const EdgeInsets.all(14),
                      title: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            req.serviceCategory,
                            style: const TextStyle(color: AppColors.emerald, fontWeight: FontWeight.bold, fontSize: 12),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: req.status == 'ACCEPTED' ? AppColors.emeraldBg : AppColors.slate100,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              req.status,
                              style: TextStyle(
                                color: req.status == 'ACCEPTED' ? AppColors.emeraldText : AppColors.slate700,
                                fontWeight: FontWeight.bold,
                                fontSize: 10,
                              ),
                            ),
                          ),
                        ],
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 4),
                          Text(
                            req.title,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.slate900),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Quartier : ${req.casablancaDistrict}',
                            style: const TextStyle(color: AppColors.slate500, fontSize: 12),
                          ),
                          if (req.latestQuote != null) ...[
                            const SizedBox(height: 6),
                            Text(
                              'Devis : ${req.latestQuote!.totalPrice.toInt()} MAD (${req.latestQuote!.status})',
                              style: const TextStyle(color: AppColors.emerald, fontWeight: FontWeight.bold, fontSize: 12),
                            ),
                          ],
                        ],
                      ),
                      trailing: const Icon(Icons.chevron_right, color: AppColors.slate400),
                      onTap: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => RequestDetailScreen(request: req),
                          ),
                        );
                        setState(() {});
                      },
                    ),
                  );
                },
              ),
      ),
    );
  }
}
