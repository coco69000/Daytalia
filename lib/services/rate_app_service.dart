import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/app_localizations.dart';
import '../theme_manager.dart';
import 'feedback_service.dart';

/// Gère l'affichage stratégique de la popup de notation sur Google Play
/// via l'API officielle Google Play In-App Review (avec repli vers le Play Store),
/// backoff progressif sur "Noter plus tard" et arrêt définitif sur "Ne plus voir" ou notation.
class RateAppService {
  static const String playStorePackageId = 'com.parrel.daytalia';
  static const String _marketUrl = 'market://details?id=$playStorePackageId';
  static const String webPlayStoreUrl =
      'https://play.google.com/store/apps/details?id=$playStorePackageId';

  static final InAppReview _inAppReview = InAppReview.instance;

  static const String _prefNeverShow = 'rate_app_never_show';
  static const String _prefDeferCount = 'rate_app_defer_count';
  static const String _prefNextPromptAt = 'rate_app_next_prompt_at';
  static const String _prefLaunchCount = 'rate_app_launch_count';

  static const List<int> _deferCooldownDays = [3, 7, 14, 30];
  static const int _minLaunchesBeforeAutoPrompt = 3;

  static bool _hasPromptedThisSession = false;
  static bool _isDialogOpen = false;

  /// À appeler à l'ouverture de la page principale pour suivre le nombre de sessions
  /// et afficher la popup si l'utilisateur utilise régulièrement l'app.
  static Future<void> onAppOpened(
    BuildContext context, {
    required bool Function() isMounted,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final launchCount = (prefs.getInt(_prefLaunchCount) ?? 0) + 1;
    await prefs.setInt(_prefLaunchCount, launchCount);

    if (launchCount < _minLaunchesBeforeAutoPrompt) return;

    await Future.delayed(const Duration(milliseconds: 2500));
    if (!isMounted() || !context.mounted) return;

    await _maybeShowDialog(context, prefs: prefs);
  }

  /// À appeler après une action positive accomplie (ex: publication d'une journée ou d'un souvenir).
  static Future<void> onPositiveActionCompleted(
    BuildContext context, {
    required bool Function() isMounted,
  }) async {
    await Future.delayed(const Duration(milliseconds: 600));
    if (!isMounted() || !context.mounted) return;

    await _maybeShowDialog(context);
  }

  static Future<void> _maybeShowDialog(
    BuildContext context, {
    SharedPreferences? prefs,
  }) async {
    if (_hasPromptedThisSession || _isDialogOpen) return;

    final storage = prefs ?? await SharedPreferences.getInstance();
    if (storage.getBool(_prefNeverShow) ?? false) return;

    final nextPromptAt = storage.getInt(_prefNextPromptAt) ?? 0;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    if (nowMs < nextPromptAt) return;

    if (!context.mounted) return;
    _hasPromptedThisSession = true;
    _isDialogOpen = true;

    try {
      bool actionHandled = false;
      await showDialog<void>(
        context: context,
        barrierDismissible: true,
        builder: (dialogContext) => _RateAppDialog(
          onStarSelected: (rating) async {
            actionHandled = true;
            await storage.setBool(_prefNeverShow, true);
            if (dialogContext.mounted) {
              Navigator.of(dialogContext).pop();
            }
            if (rating <= 3) {
              if (context.mounted) {
                await FeedbackService.showFeedbackSheet(context);
              }
            } else {
              await requestInAppReview();
            }
          },
          onLater: () async {
            actionHandled = true;
            await _scheduleDeferCooldown(storage);
            if (dialogContext.mounted) {
              Navigator.of(dialogContext).pop();
            }
          },
          onNeverShow: () async {
            actionHandled = true;
            await storage.setBool(_prefNeverShow, true);
            if (dialogContext.mounted) {
              Navigator.of(dialogContext).pop();
            }
          },
        ),
      );
      if (!actionHandled) {
        await _scheduleDeferCooldown(storage);
      }
    } finally {
      _isDialogOpen = false;
    }
  }

  static Future<void> _scheduleDeferCooldown(SharedPreferences storage) async {
    final deferCount = (storage.getInt(_prefDeferCount) ?? 0) + 1;
    final cooldownIndex = (deferCount - 1).clamp(
      0,
      _deferCooldownDays.length - 1,
    );
    final cooldownDays = _deferCooldownDays[cooldownIndex];
    final nextAt = DateTime.now()
        .add(Duration(days: cooldownDays))
        .millisecondsSinceEpoch;

    await storage.setInt(_prefDeferCount, deferCount);
    await storage.setInt(_prefNextPromptAt, nextAt);
  }

  /// Déclenche le flux natif Google Play In-App Review si disponible,
  /// sinon redirige vers la fiche Play Store.
  static Future<void> requestInAppReview() async {
    try {
      if (!kIsWeb && await _inAppReview.isAvailable()) {
        await _inAppReview.requestReview();
        return;
      }
    } catch (e) {
      debugPrint('[RateAppService] In-App Review indisponible: $e');
    }
    await _openPlayStore();
  }

  /// Action manuelle depuis le bouton "Noter l'application" dans les paramètres.
  /// Ouvre directement la fiche Play Store / App Store (recommandé par Google Play
  /// pour les boutons manuels car requestReview() est soumis à des quotas stricts).
  static Future<void> rateFromSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefNeverShow, true);
    } catch (_) {}

    try {
      if (!kIsWeb && !Platform.isIOS) {
        await _inAppReview.openStoreListing();
        return;
      }
    } catch (e) {
      debugPrint('[RateAppService] openStoreListing error: $e');
    }
    await _openStoreUrl();
  }

  static Future<void> _openStoreUrl() async {
    if (!kIsWeb && Platform.isAndroid) {
      final marketUri = Uri.parse(_marketUrl);
      if (await canLaunchUrl(marketUri)) {
        final launched = await launchUrl(
          marketUri,
          mode: LaunchMode.externalApplication,
        );
        if (launched) return;
      }
    }

    final webUri = Uri.parse(webPlayStoreUrl);
    if (await canLaunchUrl(webUri)) {
      await launchUrl(webUri, mode: LaunchMode.externalApplication);
    }
  }

  static Future<void> _openPlayStore() => _openStoreUrl();
}

class _RateAppDialog extends StatefulWidget {
  final Future<void> Function(int rating) onStarSelected;
  final Future<void> Function() onLater;
  final Future<void> Function() onNeverShow;

  const _RateAppDialog({
    required this.onStarSelected,
    required this.onLater,
    required this.onNeverShow,
  });

  @override
  State<_RateAppDialog> createState() => _RateAppDialogState();
}

class _RateAppDialogState extends State<_RateAppDialog> {
  int _selectedStars = 0;
  bool _isSubmitting = false;

  Future<void> _handleStarTap(int star) async {
    if (_isSubmitting) return;
    setState(() {
      _selectedStars = star;
      _isSubmitting = true;
    });
    await Future.delayed(const Duration(milliseconds: 220));
    await widget.onStarSelected(star);
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final isDark = appBrightnessNotifier.value == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF18181B) : Colors.white;
    final textColor = isDark ? Colors.white : Colors.black87;
    final subTextColor = isDark ? Colors.white70 : Colors.black54;

    return Dialog(
      backgroundColor: bgColor,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.amber.withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.star_rounded,
                color: Colors.amber,
                size: 40,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              loc?.rateAppTitle ?? 'Vous aimez Daytalia ?',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: textColor,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              loc?.rateAppMessage ??
                  'Votre avis compte énormément ! Notez l\'application sur Google Play pour nous soutenir.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                height: 1.4,
                color: subTextColor,
              ),
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(5, (index) {
                final starNumber = index + 1;
                final isFilled = starNumber <= _selectedStars;
                return IconButton(
                  onPressed:
                      _isSubmitting ? null : () => _handleStarTap(starNumber),
                  iconSize: 36,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  constraints: const BoxConstraints(),
                  icon: Icon(
                    isFilled ? Icons.star_rounded : Icons.star_border_rounded,
                    color: isFilled ? Colors.amber : Colors.amber.shade400,
                  ),
                );
              }),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: _isSubmitting ? null : widget.onNeverShow,
                    child: Text(
                      loc?.rateAppNever ?? 'Ne plus voir',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: subTextColor,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton(
                    onPressed: _isSubmitting ? null : widget.onLater,
                    style: ElevatedButton.styleFrom(
                      backgroundColor:
                          isDark
                              ? const Color(0xFF27272A)
                              : Theme.of(context).colorScheme.primary.withValues(alpha: 0.1),
                      foregroundColor:
                          isDark
                              ? Colors.white
                              : Theme.of(context).colorScheme.primary,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    child: Text(
                      loc?.rateAppLater ?? 'Noter plus tard',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
