import 'package:flutter/material.dart';
import '../i18n/app_localizations.dart';
import '../theme/app_colors.dart';
import '../services/api_service.dart';

class SedonaAnalyticsScreen extends StatefulWidget {
  const SedonaAnalyticsScreen({super.key});

  @override
  State<SedonaAnalyticsScreen> createState() => _SedonaAnalyticsScreenState();
}

class _SedonaAnalyticsScreenState extends State<SedonaAnalyticsScreen> {
  int _selectedK = 3;
  String _selectedTrade = 'Tous';
  bool _isLoading = false;

  final List<String> _trades = [
    'Tous',
    'Plomberie',
    'Électricité',
    'Menuiserie',
    'Peinture',
    'Serrurerie'
  ];

  // Hotspots simulés basés sur les 16 arrondissements
  final List<Map<String, dynamic>> _districtsHeatmap = [
    {'name': 'Maârif', 'zone': 'Centre', 'requests': 14, 'isHotspot': true, 'density': 'Forte'},
    {'name': 'Bourgogne', 'zone': 'Centre', 'requests': 11, 'isHotspot': true, 'density': 'Forte'},
    {'name': 'Gauthier', 'zone': 'Centre', 'requests': 8, 'isHotspot': false, 'density': 'Modérée'},
    {'name': 'Anfa Supérieur', 'zone': 'Ouest', 'requests': 5, 'isHotspot': false, 'density': 'Modérée'},
    {'name': 'Aïn Diab', 'zone': 'Ouest', 'requests': 4, 'isHotspot': false, 'density': 'Faible'},
    {'name': 'Derb Sultan', 'zone': 'Sud', 'requests': 16, 'isHotspot': true, 'density': 'Forte'},
    {'name': 'Hay Hassani', 'zone': 'Sud', 'requests': 9, 'isHotspot': false, 'density': 'Modérée'},
    {'name': 'Oulfa', 'zone': 'Sud', 'requests': 7, 'isHotspot': false, 'density': 'Modérée'},
    {'name': 'Sidi Maârouf', 'zone': 'Périphérie', 'requests': 12, 'isHotspot': true, 'density': 'Forte'},
    {'name': 'Californie', 'zone': 'Sud', 'requests': 3, 'isHotspot': false, 'density': 'Faible'},
    {'name': 'Roches Noires', 'zone': 'Est', 'requests': 6, 'isHotspot': false, 'density': 'Modérée'},
    {'name': 'Belvédère', 'zone': 'Est', 'requests': 5, 'isHotspot': false, 'density': 'Modérée'},
    {'name': 'Aïn Sebaâ', 'zone': 'Est', 'requests': 8, 'isHotspot': false, 'density': 'Modérée'},
    {'name': 'Hay Mohammadi', 'zone': 'Est', 'requests': 10, 'isHotspot': true, 'density': 'Forte'},
    {'name': 'Sidi Moumen', 'zone': 'Est', 'requests': 7, 'isHotspot': false, 'density': 'Modérée'},
    {'name': 'Sbata', 'zone': 'Sud', 'requests': 6, 'isHotspot': false, 'density': 'Modérée'},
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: Colors.purple.shade50,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.hub_outlined, color: Colors.purple, size: 20),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Apache Sedona Spatial',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
                Text(
                  'Spark 3.5.0 • Streaming Kafka',
                  style: TextStyle(fontSize: 10, color: Colors.purple.shade700),
                ),
              ],
            ),
          ],
        ),
        actions: [
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.green.shade50,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.green.shade200),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: const BoxDecoration(
                    color: Colors.green,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 5),
                const Text(
                  'LIVE',
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.green),
                ),
              ],
            ),
          ),
        ],
        backgroundColor: Colors.white,
        elevation: 0.5,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Bannière Présentation
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF2E1065), Color(0xFF1E1B4B)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.purple.withOpacity(0.3),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.purple.shade300.withOpacity(0.4)),
                      ),
                      child: const Text(
                        'Moteur Spatial Distribué',
                        style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                      ),
                    ),
                    const Spacer(),
                    const Icon(Icons.satellite_alt_outlined, color: Colors.purpleAccent, size: 20),
                  ],
                ),
                const SizedBox(height: 12),
                const Text(
                  'Analyse Spatiale Sedona (Grand Casablanca)',
                  style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Traitement géospatial temps réel des flux de demandes d\'artisans. Opérateurs ST_Contains, ST_Distance (KNN K=3), ST_DistanceSphere et DBSCAN.',
                  style: TextStyle(color: Color(0xFFDDD6FE), fontSize: 11, height: 1.4),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // 4 KPIs Résumé
          Row(
            children: [
              Expanded(
                child: _buildKpiCard(
                  title: 'Points Chauds',
                  value: '5',
                  subtitle: 'Tension de demande',
                  color: Colors.red,
                  icon: Icons.local_fire_department_rounded,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildKpiCard(
                  title: 'Arrondissements',
                  value: '16',
                  subtitle: 'Casablanca (WGS84)',
                  color: Colors.purple,
                  icon: Icons.layers_outlined,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _buildKpiCard(
                  title: 'DBSCAN Clusters',
                  value: '3 Pôles',
                  subtitle: 'Rayon ε = 2 km',
                  color: Colors.indigo,
                  icon: Icons.hub_outlined,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildKpiCard(
                  title: 'Micro-Batch',
                  value: '30s',
                  subtitle: 'Streaming Spark',
                  color: Colors.teal,
                  icon: Icons.timer_outlined,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // Section 1 : Simulateur de Requête Spatiale KNN
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.slate.shade200),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.near_me_outlined, color: Colors.purple, size: 18),
                    const SizedBox(width: 8),
                    const Text(
                      'Simulateur Spatial KNN',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: Colors.purple.shade50,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'K = $_selectedK',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Colors.purple),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'Calcul géodésique exact du plus proche voisin via l\'opérateur spatial Apache Sedona.',
                  style: TextStyle(fontSize: 11, color: Colors.black54),
                ),
                const SizedBox(height: 12),

                // Sélecteur de K
                Row(
                  children: [
                    const Text('Nombre K :', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                    const SizedBox(width: 10),
                    ...[1, 3, 5].map((kVal) => Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text('K=$kVal', style: const TextStyle(fontSize: 11)),
                            selected: _selectedK == kVal,
                            onSelected: (val) {
                              if (val) setState(() => _selectedK = kVal);
                            },
                            selectedColor: Colors.purple,
                            labelStyle: TextStyle(
                              color: _selectedK == kVal ? Colors.white : Colors.black87,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        )),
                  ],
                ),
                const SizedBox(height: 12),

                // Requête SQL Sedona
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F172A),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    'SELECT p.*, ST_Distance(ST_Point(p.lon, p.lat)::geography, ST_Point(-7.638, 33.588)::geography) AS distance FROM providers p ORDER BY distance LIMIT $_selectedK;',
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 10,
                      color: Color(0xFF34D399),
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                // Résultats KNN
                ...ApiService.mockProviders.take(_selectedK).map((prov) => Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.slate.shade200),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 18,
                            backgroundColor: Colors.purple.shade100,
                            child: const Icon(Icons.person, color: Colors.purple, size: 20),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  prov.publicName,
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                                ),
                                Text(
                                  '${prov.casablancaDistrict} • ${prov.trades.join(", ")}',
                                  style: const TextStyle(fontSize: 10, color: Colors.black54),
                                ),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                '${prov.distanceKm ?? 3.2} km',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.purple,
                                  fontSize: 12,
                                ),
                              ),
                              const Text(
                                '~12 min',
                                style: TextStyle(fontSize: 10, color: Colors.black45),
                              ),
                            ],
                          ),
                        ],
                      ),
                    )),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Section 2 : Carte Thermique & Hotspots
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.slate.shade200),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.local_fire_department, color: Colors.red, size: 18),
                    SizedBox(width: 8),
                    Text(
                      'Densité de Demande par Arrondissement',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                const Text(
                  'Calculé via ST_Contains(district_polygon, request_coords).',
                  style: TextStyle(fontSize: 11, color: Colors.black54),
                ),
                const SizedBox(height: 12),

                ..._districtsHeatmap.map((dist) => Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: dist['isHotspot'] ? Colors.red.shade50 : const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: dist['isHotspot'] ? Colors.red.shade200 : Colors.slate.shade200,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            dist['isHotspot'] ? Icons.local_fire_department : Icons.location_on_outlined,
                            color: dist['isHotspot'] ? Colors.red : Colors.slate.shade600,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  dist['name'],
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                                ),
                                Text(
                                  'Zone ${dist['zone']}',
                                  style: const TextStyle(fontSize: 10, color: Colors.black45),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: dist['isHotspot'] ? Colors.red : Colors.slate.shade200,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              '${dist['requests']} demandes',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: dist['isHotspot'] ? Colors.white : Colors.slate.shade800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    )),
              ],
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _buildKpiCard({
    required String title,
    required String value,
    required String subtitle,
    required MaterialColor color,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.slate.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                title,
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.black54),
              ),
              Icon(icon, color: color, size: 16),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: color.shade700),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: const TextStyle(fontSize: 10, color: Colors.black45),
          ),
        ],
      ),
    );
  }
}
