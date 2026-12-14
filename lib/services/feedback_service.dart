import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/app_localizations.dart';
import 'legal_service.dart';

/// Service permettant aux utilisateurs d'envoyer facilement un avis,
/// signaler un bug ou contacter l'équipe Daytalia depuis les paramètres.
class FeedbackService {
  static Future<void> showFeedbackSheet(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = Theme.of(context).colorScheme.primary;

    final categories = <Map<String, String>>[
      {
        'id': 'suggestion',
        'label': l10n?.feedbackCategorySuggestion ?? 'Suggestion',
      },
      {
        'id': 'bug',
        'label': l10n?.feedbackCategoryBug ?? 'Bug / Problème',
      },
      {
        'id': 'question',
        'label': l10n?.feedbackCategoryQuestion ?? 'Question',
      },
    ];

    String selectedCategory = 'suggestion';
    final TextEditingController messageController = TextEditingController();
    bool isSending = false;
    String? errorText;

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
                              Icons.feedback_outlined,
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
                                  l10n?.feedbackTitle ?? 'Envoyer un retour',
                                  style: TextStyle(
                                    fontSize: 19,
                                    fontWeight: FontWeight.bold,
                                    color: textColor,
                                  ),
                                ),
                                Text(
                                  l10n?.feedbackSubtitle ??
                                      'Aidez-nous à améliorer Daytalia',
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
                        children: categories.map((cat) {
                          final isSelected = selectedCategory == cat['id'];
                          return ChoiceChip(
                            label: Text(cat['label']!),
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
                                selectedCategory = cat['id']!;
                              });
                            },
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: messageController,
                        maxLines: 4,
                        onChanged: (_) {
                          if (errorText != null) {
                            setSheetState(() => errorText = null);
                          }
                        },
                        style: TextStyle(color: textColor, fontSize: 14),
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: cardBg,
                          hintText:
                              l10n?.feedbackHint ??
                              'Décrivez votre idée, remarque ou problème...',
                          hintStyle: TextStyle(color: subTextColor),
                          errorText: errorText,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide.none,
                          ),
                          contentPadding: const EdgeInsets.all(14),
                        ),
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton.icon(
                        onPressed:
                            isSending
                                ? null
                                : () async {
                                  final text = messageController.text.trim();
                                  if (text.isEmpty) {
                                    setSheetState(() {
                                      errorText =
                                          l10n?.feedbackEmptyError ??
                                          'Veuillez saisir votre message avant d\'envoyer.';
                                    });
                                    return;
                                  }

                                  setSheetState(() {
                                    errorText = null;
                                    isSending = true;
                                  });
                                  final result = await _submitFeedback(
                                    category: selectedCategory,
                                    message: text,
                                  );

                                  if (ctx.mounted) {
                                    Navigator.pop(ctx);
                                  }
                                  if (context.mounted) {
                                    final String feedbackMsg;
                                    final Color snackColor;
                                    if (result == _FeedbackSubmitResult.firestoreSaved) {
                                      feedbackMsg =
                                          l10n?.feedbackSuccess ??
                                          'Merci pour votre retour !';
                                      snackColor = Colors.green;
                                    } else if (result == _FeedbackSubmitResult.emailOpened) {
                                      feedbackMsg =
                                          l10n?.feedbackEmailOpened ??
                                          'Ouverture de votre application e-mail...';
                                      snackColor = primary;
                                    } else {
                                      feedbackMsg =
                                          'Impossible d\'envoyer le retour. Écrivez-nous à ${LegalService.contactEmail}';
                                      snackColor = Colors.orange;
                                    }
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(feedbackMsg),
                                        backgroundColor: snackColor,
                                      ),
                                    );
                                  }
                                },
                        icon:
                            isSending
                                ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                                : const Icon(Icons.send_rounded),
                        label: Text(
                          l10n?.feedbackSendButton ?? 'Envoyer le retour',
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
                      const SizedBox(height: 8),
                      TextButton.icon(
                        onPressed: () async {
                          final text = messageController.text.trim();
                          Navigator.pop(ctx);
                          await _openEmailClient(
                            category: selectedCategory,
                            message: text,
                          );
                        },
                        icon: Icon(Icons.mail_outline, color: primary, size: 18),
                        label: Text(
                          l10n?.feedbackContactEmail ??
                              'Ou nous écrire à ${LegalService.contactEmail}',
                          style: TextStyle(color: primary, fontSize: 13),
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

  static Future<_FeedbackSubmitResult> _submitFeedback({
    required String category,
    required String message,
  }) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        await FirebaseFirestore.instance.collection('feedbacks').add({
          'userId': user.uid,
          'category': category,
          'message': message,
          'platform': kIsWeb ? 'web' : Platform.operatingSystem,
          'createdAt': FieldValue.serverTimestamp(),
        });
        return _FeedbackSubmitResult.firestoreSaved;
      }
    } catch (e) {
      debugPrint('[FeedbackService] Firestore fallback to email: $e');
    }

    final emailOpened = await _openEmailClient(
      category: category,
      message: message,
    );
    return emailOpened
        ? _FeedbackSubmitResult.emailOpened
        : _FeedbackSubmitResult.failed;
  }

  static Future<bool> _openEmailClient({
    required String category,
    required String message,
  }) async {
    final subject = Uri.encodeComponent('[Daytalia Feedback - $category]');
    final body = Uri.encodeComponent(message);
    final mailUri = Uri.parse(
      'mailto:${LegalService.contactEmail}?subject=$subject&body=$body',
    );
    try {
      return await launchUrl(mailUri, mode: LaunchMode.externalApplication);
    } catch (e) {
      debugPrint('[FeedbackService] Erreur mailto: $e');
      return false;
    }
  }
}

enum _FeedbackSubmitResult { firestoreSaved, emailOpened, failed }
