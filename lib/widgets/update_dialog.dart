import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:ota_update/ota_update.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/app_update_info.dart';

class UpdateDialog extends StatefulWidget {
  final AppUpdateInfo info;

  const UpdateDialog({super.key, required this.info});

  static Future<void> show(BuildContext context, AppUpdateInfo info) async {
    return showDialog<void>(
      context: context,
      barrierDismissible: !info.forceUpdate,
      builder: (context) => UpdateDialog(info: info),
    );
  }

  @override
  State<UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<UpdateDialog> {
  bool _isDownloading = false;
  int _progress = 0;
  String _statusMessage = '';
  String? _errorMessage;

  Future<void> _startOtaUpdate() async {
    if (!kIsWeb && !Platform.isAndroid) {
      _fallbackToBrowser();
      return;
    }

    setState(() {
      _isDownloading = true;
      _progress = 0;
      _errorMessage = null;
      _statusMessage = 'Démarrage du téléchargement...';
    });

    try {
      OtaUpdate()
          .execute(
        widget.info.apkUrl,
        destinationFilename: 'lesroisdusahel_update.apk',
      )
          .listen(
        (OtaEvent event) {
          if (!mounted) return;
          switch (event.status) {
            case OtaStatus.DOWNLOADING:
              final parsed = int.tryParse(event.value ?? '0') ?? 0;
              setState(() {
                _progress = parsed;
                _statusMessage = 'Téléchargement de la mise à jour... ($parsed%)';
              });
              break;
            case OtaStatus.INSTALLING:
              setState(() {
                _progress = 100;
                _statusMessage = 'Lancement de l''installateur Android...';
              });
              break;
            case OtaStatus.ALREADY_RUNNING_ERROR:
              setState(() {
                _errorMessage = 'Un téléchargement est déjà en cours.';
                _isDownloading = false;
              });
              break;
            case OtaStatus.PERMISSION_NOT_GRANTED_ERROR:
              setState(() {
                _errorMessage = 'Autorisation d''installation refusée par le système.';
                _isDownloading = false;
              });
              break;
            case OtaStatus.DOWNLOAD_ERROR:
            case OtaStatus.INTERNAL_ERROR:
            case OtaStatus.CHECKSUM_ERROR:
            default:
              setState(() {
                _errorMessage = 'Échec du téléchargement direct.';
                _isDownloading = false;
              });
              break;
          }
        },
        onError: (e) {
          if (!mounted) return;
          setState(() {
            _errorMessage = 'Erreur réseau : $e';
            _isDownloading = false;
          });
        },
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Impossible d''exécuter la mise à jour : $e';
        _isDownloading = false;
      });
    }
  }

  Future<void> _fallbackToBrowser() async {
    final uri = Uri.parse(widget.info.apkUrl);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    const primaryColor = Color(0xFF3B0764);
    const accentColor = Color(0xFFD97706);

    return PopScope(
      canPop: !widget.info.forceUpdate && !_isDownloading,
      child: AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        contentPadding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: primaryColor.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.system_update, color: primaryColor, size: 28),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Mise à jour',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
                  ),
                  Text(
                    'Version ${widget.info.latestVersion}',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: primaryColor.withValues(alpha: 0.8),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (widget.info.forceUpdate)
              Container(
                margin: const EdgeInsets.only(bottom: 14),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.red.shade200),
                ),
                child: Row(
                  children: [
                    Icon(Icons.warning_amber_rounded, color: Colors.red.shade700, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Mise à jour obligatoire pour continuer.',
                        style: TextStyle(
                          color: Colors.red.shade800,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            const Text(
              'Nouveautés :',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
            ),
            const SizedBox(height: 6),
            Container(
              constraints: const BoxConstraints(maxHeight: 140),
              child: SingleChildScrollView(
                child: Text(
                  widget.info.changelog.isNotEmpty
                      ? widget.info.changelog
                      : 'Améliorations de performance et stabilité.',
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.grey.shade800,
                    height: 1.4,
                  ),
                ),
              ),
            ),
            if (widget.info.releaseDate.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                'Date : ${widget.info.releaseDate}',
                style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
              ),
            ],
            if (_isDownloading) ...[
              const SizedBox(height: 20),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: _progress > 0 ? _progress / 100 : null,
                  minHeight: 10,
                  backgroundColor: Colors.grey.shade200,
                  valueColor: const AlwaysStoppedAnimation<Color>(accentColor),
                ),
              ),
              const SizedBox(height: 10),
              Center(
                child: Text(
                  _statusMessage,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: primaryColor,
                  ),
                ),
              ),
            ],
            if (_errorMessage != null) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.orange.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.orange.shade200),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _errorMessage!,
                      style: TextStyle(color: Colors.orange.shade900, fontSize: 12),
                    ),
                    const SizedBox(height: 6),
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        visualDensity: VisualDensity.compact,
                      ),
                      onPressed: _fallbackToBrowser,
                      icon: const Icon(Icons.open_in_browser, size: 18),
                      label: const Text('Télécharger via le navigateur'),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
        actions: _isDownloading
            ? null
            : [
                if (!widget.info.forceUpdate)
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text('Plus tard', style: TextStyle(color: Colors.grey.shade700)),
                  ),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryColor,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: _startOtaUpdate,
                  icon: const Icon(Icons.download_rounded, size: 18),
                  label: const Text('Mettre à jour'),
                ),
              ],
      ),
    );
  }
}
