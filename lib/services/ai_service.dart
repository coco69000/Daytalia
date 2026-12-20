import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

class AiService {
  static final FirebaseFunctions _functions = FirebaseFunctions.instance;

  /// Envoie une requête de complétion à la Cloud Function sécurisée `generateAiCompletion`.
  /// La clé API est stockée dans Secret Manager côté serveur et n'est jamais exposée au client.
  static Future<String> generateCompletion({
    required List<Map<String, String>> messages,
    String actionType = 'general',
    double temperature = 0.7,
    int maxTokens = 1000,
    Map<String, dynamic>? responseFormat,
    String? model,
    bool deferCooldown = false,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      debugPrint('[AiService] Utilisateur non authentifié.');
      return '';
    }

    try {
      final callable = _functions.httpsCallable(
        'generateAiCompletion',
        options: HttpsCallableOptions(timeout: const Duration(seconds: 60)),
      );

      final payload = <String, dynamic>{
        'actionType': actionType,
        'messages': messages,
        'temperature': temperature,
        'max_tokens': maxTokens,
        if (responseFormat != null) 'response_format': responseFormat,
        if (model != null) 'model': model,
        if (deferCooldown) 'deferCooldown': true,
      };

      final result = await callable.call(payload);
      final data = result.data;

      if (data is Map) {
        final content = data['content'] as String?;
        if (content != null) {
          return content;
        }
        // Format standard OpenAI
        final choices = data['choices'] as List?;
        if (choices != null && choices.isNotEmpty) {
          final firstChoice = choices.first as Map?;
          final msg = firstChoice?['message'] as Map?;
          return msg?['content'] as String? ?? '';
        }
      }

      return data?.toString() ?? '';
    } catch (e) {
      debugPrint('[AiService] Erreur lors de l\'appel IA : $e');
      rethrow;
    }
  }

  /// Helper simple pour un prompt texte unique (avec ou sans system prompt)
  static Future<String> generateSimple({
    required String prompt,
    String? systemPrompt,
    String actionType = 'general',
    double temperature = 0.7,
    int maxTokens = 1000,
    Map<String, dynamic>? responseFormat,
    String? model,
  }) async {
    final messages = <Map<String, String>>[];
    if (systemPrompt != null && systemPrompt.isNotEmpty) {
      messages.add({'role': 'system', 'content': systemPrompt});
    }
    messages.add({'role': 'user', 'content': prompt});

    return generateCompletion(
      messages: messages,
      actionType: actionType,
      temperature: temperature,
      maxTokens: maxTokens,
      responseFormat: responseFormat,
      model: model,
    );
  }

  /// Confirme la mise à jour du cooldown d'autobiographie côté serveur (uniquement après acceptation par l'utilisateur)
  static Future<bool> confirmAutobiographyUpdate() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return false;
    try {
      final callable = _functions.httpsCallable('confirmAutobiographyUpdate');
      await callable.call();
      return true;
    } catch (e) {
      debugPrint('[AiService] Erreur confirmAutobiographyUpdate : $e');
      rethrow;
    }
  }

  /// Streaming des réponses IA avec cadence mot à mot fluide
  static Stream<String> streamCompletion({
    required List<Map<String, String>> messages,
    String actionType = 'general',
    int maxTokens = 1500,
    double temperature = 0.7,
    Map<String, dynamic>? responseFormat,
    String? model,
  }) async* {
    final fullText = await generateCompletion(
      messages: messages,
      actionType: actionType,
      maxTokens: maxTokens,
      temperature: temperature,
      responseFormat: responseFormat,
      model: model,
    );

    final words = fullText.split(' ');
    String accumulated = '';

    for (final word in words) {
      accumulated += (accumulated.isEmpty ? '' : ' ') + word;
      yield accumulated;
      await Future.delayed(const Duration(milliseconds: 35));
    }
  }
}

