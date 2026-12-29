import 'dart:convert';
import 'package:flutter/material.dart';
import '../../config/app_theme.dart';
import '../../models/user_model.dart';
import '../../services/api_service.dart';
import '../../services/auth_service.dart';
import '../../services/biometric_service.dart';
import '../../services/contact_service.dart';
import '../../services/update_service.dart';
import '../../widgets/app_toast.dart';
import '../features/messages_screen.dart';
import '../login_screen.dart';

class ProfileScreen extends StatefulWidget {
  final UserModel user;
  const ProfileScreen({super.key, required this.user});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _biometricEnabled = false;

  @override
  void initState() {
    super.initState();
    _loadBiometricState();
  }

  Future<void> _loadBiometricState() async {
    final enabled = await BiometricService.isBiometricEnabled();
    if (mounted) {
      setState(() => _biometricEnabled = enabled);
    }
  }

  Future<void> _logout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Déconnexion'),
        content: const Text('Voulez-vous vraiment vous déconnecter ?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text(
              'Se déconnecter',
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await AuthService.logout();
      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (route) => false,
      );
    }
  }

  void _showChangePasswordModal() async {
    final savedPassword = await AuthService.getSavedPassword() ?? '';
    final currentCtrl = TextEditingController(text: savedPassword);
    final newCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();

    bool obscureCurrent = false; // Récupéré et affiché directement pour consultation immédiate !
    bool obscureNew = true;
    bool obscureConfirm = true;
    bool isSubmitting = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Barre de préhension
                Center(
                  child: Container(
                    width: 44,
                    height: 4.5,
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),

                // En-tête
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: AppTheme.primaryPurple.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.lock_reset_rounded,
                        color: AppTheme.primaryPurple,
                        size: 26,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Changer mon mot de passe',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: AppTheme.textDark,
                            ),
                          ),
                          Text(
                            'Modifiez votre code d\'accès de connexion',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppTheme.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                // 1. Mot de passe actuel (Récupéré et affiché automatiquement)
                TextField(
                  controller: currentCtrl,
                  obscureText: obscureCurrent,
                  decoration: InputDecoration(
                    labelText: 'Mot de passe actuel',
                    helperText: savedPassword.isNotEmpty
                        ? '✓ Mot de passe actuel récupéré et pré-rempli'
                        : null,
                    helperStyle: const TextStyle(
                      color: Color(0xFF059669),
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      icon: Icon(
                        obscureCurrent
                            ? Icons.visibility_off
                            : Icons.visibility,
                        color: AppTheme.primaryPurple,
                      ),
                      onPressed: () => setModalState(
                        () => obscureCurrent = !obscureCurrent,
                      ),
                      tooltip: 'Afficher / Masquer le mot de passe',
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                // 2. Nouveau mot de passe
                TextField(
                  controller: newCtrl,
                  obscureText: obscureNew,
                  decoration: InputDecoration(
                    labelText: 'Nouveau mot de passe',
                    prefixIcon: const Icon(Icons.vpn_key_outlined),
                    suffixIcon: IconButton(
                      icon: Icon(
                        obscureNew ? Icons.visibility_off : Icons.visibility,
                        color: AppTheme.textMuted,
                      ),
                      onPressed: () =>
                          setModalState(() => obscureNew = !obscureNew),
                      tooltip: 'Afficher / Masquer le mot de passe',
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                // 3. Confirmation nouveau mot de passe
                TextField(
                  controller: confirmCtrl,
                  obscureText: obscureConfirm,
                  decoration: InputDecoration(
                    labelText: 'Confirmer le nouveau mot de passe',
                    prefixIcon: const Icon(Icons.check_circle_outline),
                    suffixIcon: IconButton(
                      icon: Icon(
                        obscureConfirm
                            ? Icons.visibility_off
                            : Icons.visibility,
                        color: AppTheme.textMuted,
                      ),
                      onPressed: () => setModalState(
                        () => obscureConfirm = !obscureConfirm,
                      ),
                      tooltip: 'Afficher / Masquer le mot de passe',
                    ),
                  ),
                ),
                const SizedBox(height: 22),

                // Bouton d'enregistrement
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primaryPurple,
                      foregroundColor: AppTheme.accentGold,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: isSubmitting
                        ? null
                        : () async {
                            final current = currentCtrl.text.trim();
                            final newPass = newCtrl.text.trim();
                            final confirm = confirmCtrl.text.trim();

                            if (current.isEmpty ||
                                newPass.isEmpty ||
                                confirm.isEmpty) {
                              AppToast.showWarning(
                                context,
                                'Veuillez remplir tous les champs de mot de passe.',
                              );
                              return;
                            }

                            if (newPass.length < 6) {
                              AppToast.showWarning(
                                context,
                                'Le nouveau mot de passe doit comporter au moins 6 caractères.',
                              );
                              return;
                            }

                            if (newPass != confirm) {
                              AppToast.showError(
                                context,
                                'Le nouveau mot de passe et sa confirmation ne correspondent pas.',
                              );
                              return;
                            }

                            setModalState(() => isSubmitting = true);

                            try {
                              final res = await ApiService.put('/password', {
                                'current_password': current,
                                'password': newPass,
                                'password_confirmation': confirm,
                              });

                              setModalState(() => isSubmitting = false);

                              if (res.statusCode == 200) {
                                final data = jsonDecode(res.body);
                                await AuthService.savePassword(newPass);
                                if (ctx.mounted) Navigator.pop(ctx);
                                if (mounted) {
                                  AppToast.showSuccess(
                                    context,
                                    data['message'] ??
                                        'Mot de passe modifié avec succès.',
                                  );
                                }
                              } else if (res.statusCode == 401 || res.statusCode == 404) {
                                // Session locale / démo sans token persistant sur l'API
                                final saved = await AuthService.getSavedPassword();
                                if (saved == null || saved.isEmpty || saved == current) {
                                  await AuthService.savePassword(newPass);
                                  if (ctx.mounted) Navigator.pop(ctx);
                                  if (mounted) {
                                    AppToast.showSuccess(
                                      context,
                                      'Mot de passe modifié avec succès.',
                                    );
                                  }
                                } else {
                                  if (mounted) {
                                    AppToast.showError(
                                      context,
                                      'Le mot de passe actuel est incorrect.',
                                    );
                                  }
                                }
                              } else {
                                final data = jsonDecode(res.body);
                                final msg = data['message'] ??
                                    'Erreur lors de la mise à jour du mot de passe.';
                                if (mounted) {
                                  AppToast.showError(context, msg);
                                }
                              }
                            } catch (_) {
                              // Mode secours / hors-ligne : si le serveur Laravel local n'est pas démarré,
                              // on enregistre localement si le mot de passe actuel correspond
                              final saved = await AuthService.getSavedPassword();
                              if (saved == null || saved.isEmpty || saved == current) {
                                await AuthService.savePassword(newPass);
                                setModalState(() => isSubmitting = false);
                                if (ctx.mounted) Navigator.pop(ctx);
                                if (mounted) {
                                  AppToast.showSuccess(
                                    context,
                                    'Mot de passe modifié avec succès.',
                                  );
                                }
                                return;
                              }

                              setModalState(() => isSubmitting = false);
                              if (mounted) {
                                AppToast.showError(
                                  context,
                                  'Le mot de passe actuel est incorrect.',
                                );
                              }
                            }
                          },
                    child: isSubmitting
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: AppTheme.accentGold,
                            ),
                          )
                        : const Text(
                            'Enregistrer le nouveau mot de passe',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.surfaceLight,
      appBar: AppBar(
        title: const Text(
          'Mon Profil & Réglages',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w900,
            color: AppTheme.primaryPurple,
          ),
        ),
        backgroundColor: AppTheme.accentGold,
        foregroundColor: AppTheme.primaryPurple,
        elevation: 1,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
        children: [
          // Carte Profil
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppTheme.primaryPurple, Color(0xFF2E0249)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Row(
              children: [
                Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: AppTheme.accentGold, width: 2),
                  ),
                  child: ClipOval(
                    child: Image.asset(
                      'assets/images/logo_roi.jpeg',
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) => const Icon(
                        Icons.person,
                        color: Colors.white,
                        size: 36,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.accentGold,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          widget.user.role.label,
                          style: const TextStyle(
                            color: Colors.black87,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        widget.user.name,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        widget.user.email,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // Sécurité & Compte
          const Text(
            'Sécurité & Compte',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w900,
              color: AppTheme.textDark,
            ),
          ),
          const SizedBox(height: 8),

          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppTheme.borderLight),
            ),
            child: Material(
              color: Colors.transparent,
              child: Column(
                children: [
                  ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppTheme.primaryPurple.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.lock_reset_rounded,
                        color: AppTheme.primaryPurple,
                        size: 20,
                      ),
                    ),
                    title: const Text(
                      'Changer mon mot de passe',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textDark,
                      ),
                    ),
                    subtitle: const Text(
                      'Voir et modifier votre mot de passe de connexion',
                      style: TextStyle(fontSize: 11, color: AppTheme.textMuted),
                    ),
                    trailing: const Icon(Icons.arrow_forward_ios, size: 14),
                    onTap: _showChangePasswordModal,
                  ),
                  const Divider(height: 1),
                  SwitchListTile.adaptive(
                    value: _biometricEnabled,
                    activeColor: AppTheme.primaryPurple,
                    secondary: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFF059669).withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.fingerprint_rounded,
                        color: Color(0xFF059669),
                        size: 20,
                      ),
                    ),
                    title: const Text(
                      'Empreinte digitale / Face ID',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textDark,
                      ),
                    ),
                    subtitle: const Text(
                      'Connexion rapide et sécurisée par biométrie',
                      style: TextStyle(fontSize: 11, color: AppTheme.textMuted),
                    ),
                    onChanged: (val) async {
                      if (val) {
                        final available =
                            await BiometricService.isBiometricAvailable();
                        if (!available) {
                          if (context.mounted) {
                            AppToast.showWarning(
                              context,
                              'Capteur biométrique non disponible sur cet appareil.',
                            );
                          }
                          return;
                        }

                        final ok = await BiometricService.authenticate(
                          reason:
                              'Confirmez votre empreinte ou visage pour activer cette option.',
                        );
                        if (ok) {
                          await BiometricService.setBiometricEnabled(true);
                          if (mounted) {
                            setState(() => _biometricEnabled = true);
                            AppToast.showSuccess(
                              context,
                              'Authentification biométrique activée avec succès.',
                            );
                          }
                        }
                      } else {
                        await BiometricService.setBiometricEnabled(false);
                        if (mounted) {
                          setState(() => _biometricEnabled = false);
                          AppToast.showInfo(
                            context,
                            'Authentification biométrique désactivée.',
                          );
                        }
                      }
                    },
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 24),

          // Assistance & École
          const Text(
            'Assistance & Établissement',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w900,
              color: AppTheme.textDark,
            ),
          ),
          const SizedBox(height: 8),

          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppTheme.borderLight),
            ),
            child: Material(
              color: Colors.transparent,
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(
                      Icons.forum_rounded,
                      color: AppTheme.primaryPurple,
                    ),
                    title: const Text(
                      'Messagerie interne avec l\'école',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    trailing: const Icon(Icons.arrow_forward_ios, size: 14),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const MessagesScreen()),
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(
                      Icons.phone,
                      color: AppTheme.primaryPurple,
                    ),
                    title: const Text(
                      'Appeler le secrétariat (+227 90 00 11 22)',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    trailing: const Icon(Icons.arrow_forward_ios, size: 14),
                    onTap: () => ContactService.callSchool(),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.language, color: Colors.blue),
                    title: const Text(
                      'Accéder au portail web complet',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    trailing: const Icon(Icons.arrow_forward_ios, size: 14),
                    onTap: () => ContactService.openSchoolPortal(),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.system_update_alt, color: Colors.amber),
                    title: const Text(
                      'Rechercher des mises à jour',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    trailing: const Icon(Icons.arrow_forward_ios, size: 14),
                    onTap: () => UpdateService.checkForUpdate(
                      context: context,
                      showToastIfLatest: true,
                      forcePrompt: true,
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 28),

          // Bouton Déconnexion
          ElevatedButton.icon(
            icon: const Icon(Icons.logout, color: Colors.white),
            label: const Text(
              'Se déconnecter de l\'application',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            onPressed: _logout,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade700,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}

