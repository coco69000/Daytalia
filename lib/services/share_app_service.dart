import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../l10n/app_localizations.dart';
import 'rate_app_service.dart';

/// Service permettant de partager l'application Daytalia avec des messages
/// personnalisables et le lien direct vers le Google Play Store.
class ShareAppService {
  static const String appStoreUrl = RateAppService.webPlayStoreUrl;

  /// Partage directement avec le message par défaut.
  static Future<void> shareQuick(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final defaultMsg =
        l10n?.shareAppDefaultMessage ??
        'Découvre Daytalia, mon journal de vie personnel avec souvenirs, capsules temporelles et autobiographie IA !';
    final box = context.findRenderObject() as RenderBox?;
    final origin = box != null ? (box.localToGlobal(Offset.zero) & box.size) : null;
    await Share.share(
      '$defaultMsg\n$appStoreUrl',
      subject: l10n?.shareAppSubject ?? 'Découvre Daytalia',
      sharePositionOrigin: origin,
    );
  }

  /// Ouvre une feuille modale permettant de choisir un modèle de message,
  /// de le personnaliser librement, ou de copier le lien avant de partager.
  static Future<void> showShareAppSheet(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = Theme.of(context).colorScheme.primary;

    final presets = <Map<String, String>>[
      {
        'label': l10n?.sharePresetGeneral ?? 'Général',
        'text':
            l10n?.shareAppDefaultMessage ??
            'Découvre Daytalia, mon journal de vie personnel avec souvenirs, capsules temporelles et autobiographie IA !',
      },
      {
        'label': l10n?.sharePresetAi ?? 'IA & Souvenirs',
        'text':
            l10n?.shareAppAiMessage ??
            'J\'utilise Daytalia pour garder mes souvenirs et transformer mes journées en autobiographie grâce à l\'IA. Essaie-la !',
      },
      {
        'label': l10n?.sharePresetFriends ?? 'Entre amis',
        'text':
            l10n?.shareAppFriendsMessage ??
            'Rejoins-moi sur Daytalia pour partager nos meilleurs moments et créer des capsules temporelles ensemble !',
      },
    ];

    int selectedPresetIndex = 0;
    bool linkCopied = false;
    final TextEditingController messageController = TextEditingController(
      text: presets[0]['text'],
    );

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final bgColor = isDark ? const Color(0xFF18181B) : Colors.white;
            final textColor = isDark ? Colors.white : Colors.black87;
            final subTextColor = isDark ? Colors.white70 : Colors.black54;
            final cardBg =
                isDark ? const Color(0xFF27272A) : Colors.grey.shade100;

            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(ctx).viewInsets.bottom,
              ),
              child: Container(
                decoration: BoxDecoration(
                  color: bgColor,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(24),
                  ),
                ),
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          margin: const EdgeInsets.only(bottom: 16),
                          decoration: BoxDecoration(
                            color:
                                isDark ? Colors.grey[700] : Colors.grey[300],
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: primary.withValues(alpha: 0.14),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.share_rounded,
                              color: primary,
                              size: 24,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l10n?.shareAppTitle ?? 'Partager Daytalia',
                                  style: TextStyle(
                                    fontSize: 19,
                                    fontWeight: FontWeight.bold,
                                    color: textColor,
                                  ),
                                ),
                                Text(
                                  l10n?.shareAppSubtitle ??
                                      'Personnalisez votre message avant de l\'envoyer',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: subTextColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: Icon(Icons.close, color: subTextColor),
                            onPressed: () => Navigator.pop(ctx),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: List.generate(presets.length, (i) {
                          final isSelected = selectedPresetIndex == i;
                          return ChoiceChip(
                            label: Text(presets[i]['label']!),
                            selected: isSelected,
                            selectedColor: primary.withValues(alpha: 0.2),
                            labelStyle: TextStyle(
                              color: isSelected ? primary : textColor,
                              fontWeight:
                                  isSelected
                                      ? FontWeight.w600
                                      : FontWeight.normal,
                            ),
                            onSelected: (_) {
                              setSheetState(() {
                                selectedPresetIndex = i;
                                messageController.text = presets[i]['text']!;
                              });
                            },
                          );
                        }),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: messageController,
                        maxLines: 3,
                        style: TextStyle(color: textColor, fontSize: 14),
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: cardBg,
                          hintText:
                              l10n?.shareAppHint ??
                              'Écrivez votre message d\'invitation...',
                          hintStyle: TextStyle(color: subTextColor),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide.none,
                          ),
                          contentPadding: const EdgeInsets.all(14),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.link, size: 18, color: primary),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                appStoreUrl,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: subTextColor,
                                ),
                              ),
                            ),
                            TextButton.icon(
                              onPressed: () async {
                                await Clipboard.setData(
                                  const ClipboardData(text: appStoreUrl),
                                );
                                if (ctx.mounted) {
                                  setSheetState(() => linkCopied = true);
                                  Future.delayed(const Duration(seconds: 2), () {
                                    if (ctx.mounted) {
                                      setSheetState(() => linkCopied = false);
                                    }
                                  });
                                }
                              },
                              icon: Icon(
                                linkCopied ? Icons.check_rounded : Icons.copy,
                                size: 16,
                                color: linkCopied ? Colors.green : null,
                              ),
                              label: Text(
                                linkCopied
                                    ? 'Copié !'
                                    : (l10n?.copyLink ?? 'Copier'),
                                style: TextStyle(
                                  color: linkCopied ? Colors.green : null,
                                ),
                              ),
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                ),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      ElevatedButton.icon(
                        onPressed: () async {
                          final customText = messageController.text.trim();
                          final sharePayload =
                              customText.isEmpty
                                  ? appStoreUrl
                                  : '$customText\n$appStoreUrl';
                          final box = ctx.findRenderObject() as RenderBox?;
                          final origin =
                              box != null
                                  ? (box.localToGlobal(Offset.zero) & box.size)
                                  : null;
                          Navigator.pop(ctx);
                          await Share.share(
                            sharePayload,
                            subject:
                                l10n?.shareAppSubject ?? 'Découvre Daytalia',
                            sharePositionOrigin: origin,
                          );
                        },
                        icon: const Icon(Icons.send_rounded),
                        label: Text(
                          l10n?.shareAppButton ?? 'Partager maintenant',
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 15,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    messageController.dispose();
  }
}
