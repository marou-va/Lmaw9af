import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../i18n/app_localizations.dart';
import '../theme/app_colors.dart';
import 'home_screen.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool _isLogin = true;
  bool _isLoading = false;
  String? _errorMsg;
  String _selectedRole = 'CLIENT'; // 'CLIENT' ou 'PROVIDER'
  String _selectedDistrict = 'Maârif';
  String _selectedTrade = 'Plomberie';

  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController(text: '+212 6');
  final _serverCtrl = TextEditingController(text: ApiService.serverOrigin);
  bool _showServerConfig = false;

  void _navigateToHome() {
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const HomeScreen()),
    );
  }

  Future<void> _submit() async {
    setState(() {
      _isLoading = true;
      _errorMsg = null;
    });

    try {
      if (_isLogin) {
        await ApiService.loginWithPassword(
          _emailCtrl.text.trim(),
          _passwordCtrl.text,
        );
      } else {
        await ApiService.registerWithPassword(
          email: _emailCtrl.text.trim(),
          password: _passwordCtrl.text,
          fullName: _nameCtrl.text.trim(),
          phone: _phoneCtrl.text.trim(),
          chosenRole: _selectedRole,
          casablancaDistrict: _selectedDistrict,
          trades: [_selectedTrade],
        );
      }
      _navigateToHome();
    } catch (e) {
      setState(() {
        _errorMsg = e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _handleDemoLogin(String userType) async {
    setState(() {
      _isLoading = true;
      _errorMsg = null;
    });
    try {
      await ApiService.demoLogin(userType);
      _navigateToHome();
    } catch (e) {
      setState(() {
        _errorMsg = e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _handleGoogleQuickAuth() async {
    final email = _emailCtrl.text.trim().isNotEmpty
        ? _emailCtrl.text.trim()
        : (_selectedRole == 'PROVIDER' ? 'artisan.google@gmail.com' : 'client.google@gmail.com');
    final name = _nameCtrl.text.trim().isNotEmpty
        ? _nameCtrl.text.trim()
        : (_selectedRole == 'PROVIDER' ? 'Artisan Google Casa' : 'Client Google Casa');

    setState(() {
      _isLoading = true;
      _errorMsg = null;
    });
    try {
      await ApiService.googleAuth(
        email: email,
        fullName: name,
        chosenRole: _selectedRole,
      );
      _navigateToHome();
    } catch (e) {
      setState(() {
        _errorMsg = e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: AppI18n.textDirection,
      child: Scaffold(
        backgroundColor: AppColors.slate50,
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Top bar: Language & Server Config
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.dns_outlined, color: AppColors.slate500),
                      tooltip: AppI18n.serverConfigTitle,
                      onPressed: () => setState(() => _showServerConfig = !_showServerConfig),
                    ),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.language, size: 16, color: AppColors.emerald),
                      label: Text(
                        AppI18n.isArabic ? 'Français' : 'العربية',
                        style: const TextStyle(color: AppColors.slate800, fontWeight: FontWeight.bold, fontSize: 12),
                      ),
                      onPressed: () => setState(() => AppI18n.isArabic = !AppI18n.isArabic),
                    ),
                  ],
                ),

                if (_showServerConfig) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.slate300),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _serverCtrl,
                            decoration: InputDecoration(
                              labelText: AppI18n.serverConfigTitle,
                              isDense: true,
                              border: const OutlineInputBorder(),
                            ),
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(backgroundColor: AppColors.emerald, foregroundColor: Colors.white),
                          onPressed: () async {
                            await ApiService.setServerOrigin(_serverCtrl.text);
                            if (mounted) {
                              setState(() => _showServerConfig = false);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('API: ${ApiService.serverOrigin}')),
                              );
                            }
                          },
                          child: const Text('OK', style: TextStyle(fontSize: 12)),
                        ),
                      ],
                    ),
                  ),
                ],

                // Logo & Branding
                const SizedBox(height: 8),
                Center(
                  child: Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: AppColors.emerald,
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.emerald.withValues(alpha: 0.3),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: const Center(
                      child: Text(
                        'LW',
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 24),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  AppI18n.authTitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: AppColors.slate900),
                ),
                const SizedBox(height: 4),
                Text(
                  AppI18n.authSubtitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12, color: AppColors.slate500),
                ),
                const SizedBox(height: 20),

                // Tabs Connexion / Inscription
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: AppColors.slate200,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() {
                            _isLogin = true;
                            _errorMsg = null;
                          }),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(
                              color: _isLogin ? Colors.white : Colors.transparent,
                              borderRadius: BorderRadius.circular(9),
                            ),
                            child: Text(
                              AppI18n.loginTab,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                                color: _isLogin ? AppColors.emerald : AppColors.slate600,
                              ),
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() {
                            _isLogin = false;
                            _errorMsg = null;
                          }),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(
                              color: !_isLogin ? Colors.white : Colors.transparent,
                              borderRadius: BorderRadius.circular(9),
                            ),
                            child: Text(
                              AppI18n.registerTab,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                                color: !_isLogin ? AppColors.emerald : AppColors.slate600,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                if (_errorMsg != null)
                  Container(
                    padding: const EdgeInsets.all(10),
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.red.shade200),
                    ),
                    child: Text(_errorMsg!, style: TextStyle(color: Colors.red.shade800, fontSize: 12)),
                  ),

                // Form Card
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.slate200),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (!_isLogin) ...[
                        Text(
                          AppI18n.chooseRoleLabel,
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.slate800),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: ChoiceChip(
                                label: Text(AppI18n.roleClient, style: const TextStyle(fontSize: 11)),
                                selected: _selectedRole == 'CLIENT',
                                selectedColor: AppColors.emeraldBg,
                                onSelected: (_) => setState(() => _selectedRole = 'CLIENT'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: ChoiceChip(
                                label: Text(AppI18n.roleProvider, style: const TextStyle(fontSize: 11)),
                                selected: _selectedRole == 'PROVIDER',
                                selectedColor: AppColors.emeraldBg,
                                onSelected: (_) => setState(() => _selectedRole = 'PROVIDER'),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _nameCtrl,
                          decoration: InputDecoration(
                            labelText: AppI18n.fullNameLabel,
                            prefixIcon: const Icon(Icons.person_outline, size: 18),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                            isDense: true,
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _phoneCtrl,
                          keyboardType: TextInputType.phone,
                          decoration: InputDecoration(
                            labelText: AppI18n.phoneLabel,
                            prefixIcon: const Icon(Icons.phone_outlined, size: 18),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                            isDense: true,
                          ),
                        ),
                        const SizedBox(height: 10),
                        if (_selectedRole == 'PROVIDER') ...[
                          Row(
                            children: [
                              Expanded(
                                child: DropdownButtonFormField<String>(
                                  value: _selectedTrade,
                                  decoration: InputDecoration(
                                    labelText: AppI18n.isArabic ? 'الحرفة' : 'Métier',
                                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                                    isDense: true,
                                  ),
                                  items: ['Plomberie', 'Électricité', 'Ménage', 'Menuiserie', 'Peinture', 'Serrurerie', 'Climatisation']
                                      .map((t) => DropdownMenuItem(value: t, child: Text(t, style: const TextStyle(fontSize: 12))))
                                      .toList(),
                                  onChanged: (v) {
                                    if (v != null) setState(() => _selectedTrade = v);
                                  },
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: DropdownButtonFormField<String>(
                                  value: _selectedDistrict,
                                  decoration: InputDecoration(
                                    labelText: AppI18n.isArabic ? 'الحي' : 'Quartier',
                                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                                    isDense: true,
                                  ),
                                  items: ['Maârif', 'Bourgogne', 'Derb Sultan', 'Gauthier', 'Anfa Supérieur', 'Hay Hassani', 'Oulfa', 'Sidi Maârouf']
                                      .map((d) => DropdownMenuItem(value: d, child: Text(d, style: const TextStyle(fontSize: 12))))
                                      .toList(),
                                  onChanged: (v) {
                                    if (v != null) setState(() => _selectedDistrict = v);
                                  },
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                        ],
                      ],

                      TextField(
                        controller: _emailCtrl,
                        keyboardType: TextInputType.emailAddress,
                        decoration: InputDecoration(
                          labelText: AppI18n.emailLabel,
                          prefixIcon: const Icon(Icons.email_outlined, size: 18),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _passwordCtrl,
                        obscureText: true,
                        decoration: InputDecoration(
                          labelText: AppI18n.passwordLabel,
                          prefixIcon: const Icon(Icons.lock_outline, size: 18),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 14),

                      SizedBox(
                        height: 46,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.emerald,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          onPressed: _isLoading ? null : _submit,
                          child: _isLoading
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                                )
                              : Text(
                                  _isLogin ? AppI18n.loginBtn : AppI18n.registerBtn,
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                ),
                        ),
                      ),
                      const SizedBox(height: 10),

                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        icon: const Icon(Icons.g_mobiledata, size: 24, color: Colors.redAccent),
                        label: Text(
                          AppI18n.googleLoginBtn,
                          style: const TextStyle(color: AppColors.slate800, fontWeight: FontWeight.w600, fontSize: 13),
                        ),
                        onPressed: _isLoading ? null : _handleGoogleQuickAuth,
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 18),

                // Accès rapide comptes BDD pour tester les deux interfaces séparées
                Text(
                  AppI18n.demoQuickLogin,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.slate600),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.person, size: 16, color: AppColors.emerald),
                        label: const Text('Fatima (Client)', style: TextStyle(fontSize: 11, color: AppColors.slate800)),
                        onPressed: _isLoading ? null : () => _handleDemoLogin('client'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.handyman, size: 16, color: AppColors.emerald),
                        label: const Text('Si Brahim (Artisan)', style: TextStyle(fontSize: 11, color: AppColors.slate800)),
                        onPressed: _isLoading ? null : () => _handleDemoLogin('provider'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
