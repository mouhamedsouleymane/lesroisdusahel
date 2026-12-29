import 'package:flutter/material.dart';
import '../config/app_theme.dart';

enum ToastType { success, error, warning, info }

class AppToast {
  static void show(
    BuildContext context, {
    required String message,
    String? title,
    ToastType type = ToastType.success,
    Duration duration = const Duration(seconds: 4),
  }) {
    final defaultTitle = switch (type) {
      ToastType.success => 'Succès',
      ToastType.error => 'Erreur',
      ToastType.warning => 'Attention',
      ToastType.info => 'Information',
    };

    final iconColor = switch (type) {
      ToastType.success => const Color(0xFF059669),
      ToastType.error => const Color(0xFFDC2626),
      ToastType.warning => AppTheme.accentGold,
      ToastType.info => AppTheme.primaryPurple,
    };

    final iconData = switch (type) {
      ToastType.success => Icons.check_rounded,
      ToastType.error => Icons.close_rounded,
      ToastType.warning => Icons.priority_high_rounded,
      ToastType.info => Icons.info_outline_rounded,
    };

    final iconBg = switch (type) {
      ToastType.success => const Color(0xFF059669),
      ToastType.error => const Color(0xFFDC2626),
      ToastType.warning => AppTheme.accentGold,
      ToastType.info => AppTheme.primaryPurple,
    };

    final iconFg = switch (type) {
      ToastType.warning => AppTheme.primaryPurple,
      _ => Colors.white,
    };

    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: Colors.transparent,
        elevation: 0,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 20),
        duration: duration,
        padding: EdgeInsets.zero,
        content: _ToastCard(
          title: title ?? defaultTitle,
          message: message,
          iconBg: iconBg,
          iconFg: iconFg,
          iconData: iconData,
          progressColor: iconColor,
          duration: duration,
          onClose: () => ScaffoldMessenger.of(context).hideCurrentSnackBar(),
        ),
      ),
    );
  }

  static void showSuccess(BuildContext context, String message, {String? title}) {
    show(context, message: message, title: title, type: ToastType.success);
  }

  static void showError(BuildContext context, String message, {String? title}) {
    show(context, message: message, title: title, type: ToastType.error);
  }

  static void showWarning(BuildContext context, String message, {String? title}) {
    show(context, message: message, title: title, type: ToastType.warning);
  }

  static void showInfo(BuildContext context, String message, {String? title}) {
    show(context, message: message, title: title, type: ToastType.info);
  }
}

class _ToastCard extends StatefulWidget {
  final String title;
  final String message;
  final Color iconBg;
  final Color iconFg;
  final IconData iconData;
  final Color progressColor;
  final Duration duration;
  final VoidCallback onClose;

  const _ToastCard({
    required this.title,
    required this.message,
    required this.iconBg,
    required this.iconFg,
    required this.iconData,
    required this.progressColor,
    required this.duration,
    required this.onClose,
  });

  @override
  State<_ToastCard> createState() => _ToastCardState();
}

class _ToastCardState extends State<_ToastCard> with SingleTickerProviderStateMixin {
  late AnimationController _progressCtrl;

  @override
  void initState() {
    super.initState();
    _progressCtrl = AnimationController(vsync: this, duration: widget.duration)
      ..forward();
  }

  @override
  void dispose() {
    _progressCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.black.withValues(alpha: 0.08)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Carré arrondi (Squircle) avec icône
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: widget.iconBg,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Center(
                    child: Icon(widget.iconData, color: widget.iconFg, size: 22),
                  ),
                ),
                const SizedBox(width: 12),

                // Titre et Message
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        widget.title,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w900,
                          color: AppTheme.textDark,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        widget.message,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                          color: AppTheme.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),

                // Bouton Fermer (×)
                InkWell(
                  onTap: widget.onClose,
                  borderRadius: BorderRadius.circular(14),
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Icon(
                      Icons.close_rounded,
                      size: 18,
                      color: Colors.grey.shade400,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Barre de progression chronométrée
          AnimatedBuilder(
            animation: _progressCtrl,
            builder: (context, _) => LinearProgressIndicator(
              value: 1.0 - _progressCtrl.value,
              minHeight: 3.5,
              backgroundColor: Colors.grey.shade100,
              valueColor: AlwaysStoppedAnimation<Color>(widget.progressColor),
            ),
          ),
        ],
      ),
    );
  }
}

