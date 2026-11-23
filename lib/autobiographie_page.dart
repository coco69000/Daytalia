import 'l10n/app_localizations.dart';
// File: autobiographie_page.dart
import 'dart:convert';
import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'services/ai_service.dart';
import 'services/export_service.dart';
import 'home_page.dart' show showVipPromotionPopup;

const int _kNonVipAutobiographyCooldownDays = 14;

enum _ContentMode { allThemes, specificThemes, custom }

class _ChapterDiff {
  final String originalContent;
  final String newContent;
  final int? insertOffset;
  final String insertedText;
  final String replacedText;
  final String replacementText;
  final List<DocumentReference> usedRefs;

  const _ChapterDiff({
    required this.originalContent,
    required this.newContent,
    this.insertOffset,
    this.insertedText = '',
    this.replacedText = '',
    this.replacementText = '',
    this.usedRefs = const [],
  });
}

class _FetchResult {
  final List<Map<String, dynamic>> elements;
  final List<DocumentReference> refs;
  const _FetchResult(this.elements, this.refs);
}

class AutobiographiePage extends StatefulWidget {
  const AutobiographiePage({super.key});

  @override
  State<AutobiographiePage> createState() => _AutobiographiePageState();
}

class _AutobiographiePageState extends State<AutobiographiePage> {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final User? _user = FirebaseAuth.instance.currentUser;

  bool _isLoadingChapters = true;
  bool _isLoadingCategories = true;
  bool _isLoadingUpdates = true;
  bool _isLoadingVisibility = true;
  // Visibilité & Thèmes
  bool _isAutobiographiePublic = true;
  bool _showThemesView = false;
  Map<int, Map<String, dynamic>> _chaptersData = {};
  final Map<String, String> _categoryNames = {};
  List<Map<String, dynamic>> _availableCategories = [];
  Map<String, List<Map<String, dynamic>>> _sousThemesParTheme = {};
  Map<String, bool> _themeHasUpdates = {};
  Map<String, bool> _sousThemeHasUpdates = {};

  // États de génération & Diff
  int? _generatingChapter;
  int? _completingChapter;
  int? _rewritingChapter;
  final Map<int, _ChapterDiff> _pendingDiffs = {};

  // Édition manuelle & Sélections
  final Map<int, bool> _editModes = {};
  final Map<int, TextEditingController> _editControllers = {};
  final Map<int, List<String>> _editImages = {};
  final Map<int, String> _selectedTextByChapter = {};
  String _authorName = 'Auteur Daytalia';

  bool _isVip = false;
  bool _canUpdate = false;
  DateTime? _lastAutobioUpdate;

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    for (final c in _editControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _init() async {
    if (_user == null) {
      setState(() {
        _isLoadingChapters = false;
        _isLoadingCategories = false;
        _isLoadingUpdates = false;
        _isLoadingVisibility = false;
      });
      return;
    }
    await Future.wait([_loadVipData(), _loadUserData()]);
    await _loadCategories();
    await Future.wait([_loadChapters(), _checkThemesForUpdates()]);
  }

  Future<void> _loadVipData() async {
    if (_user == null) return;
    try {
      final doc = await _db.collection('users').doc(_user!.uid).get();
      final data = doc.data() ?? {};
      if (!mounted) return;
      setState(() {
        _isVip = data['isVip'] ?? false;
        final ts = data['lastAutobiographyUpdate'] as Timestamp?;
        _lastAutobioUpdate = ts?.toDate();
        _canUpdate =
            _isVip ||
            _lastAutobioUpdate == null ||
            DateTime.now().difference(_lastAutobioUpdate!).inDays >=
                _kNonVipAutobiographyCooldownDays;
      });
    } catch (e) {
      debugPrint('[AUTOBIO] _loadVipData erreur: $e');
    }
  }

  Future<void> _loadUserData() async {
    if (_user == null) return;
    try {
      final doc = await _db.collection('users').doc(_user!.uid).get();
      if (!doc.exists) return;
      final data = doc.data()!;
      if (mounted) {
        setState(() {
          _authorName =
              data['username'] ?? data['name'] ?? _user?.displayName ?? 'Moi';
          _isAutobiographiePublic = data['isAutobiographiePublic'] ?? true;
          _isLoadingVisibility = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoadingVisibility = false);
    }
  }

  Future<void> _toggleVisibility(bool v) async {
  if (_user == null) return;
  setState(() => _isAutobiographiePublic = v);
  await _db.collection('users').doc(_user!.uid).set({
    'isAutobiographiePublic': v,
  }, SetOptions(merge: true));
}

  Future<void> _loadCategories() async {
    if (_user == null) return;
    try {
      final snap =
          await _db
              .collection('users')
              .doc(_user!.uid)
              .collection('themes_biographiques')
              .get();
      final cats = <Map<String, dynamic>>[];
      final stMap = <String, List<Map<String, dynamic>>>{};

      for (final doc in snap.docs) {
        final data = doc.data();
        final nom = data['nom'] as String? ?? doc.id;
        _categoryNames[doc.id] = nom;
        cats.add({'id': doc.id, 'nom': nom});

        try {
          final stSnap = await doc.reference.collection('sous_themes').get();
          stMap[doc.id] =
              stSnap.docs
                  .map(
                    (st) => {
                      'id': st.id,
                      'nom': st.data()['nom'] as String? ?? st.id,
                    },
                  )
                  .toList();
        } catch (_) {
          stMap[doc.id] = [];
        }
      }

      if (mounted) {
        setState(() {
          _availableCategories = cats;
          _sousThemesParTheme = stMap;
          _isLoadingCategories = false;
        });
      }
    } catch (e) {
      debugPrint('[AUTOBIO] _loadCategories erreur: $e');
      if (mounted) setState(() => _isLoadingCategories = false);
    }
  }

  Future<void> _checkThemesForUpdates() async {
    if (_user == null || _availableCategories.isEmpty) {
      if (mounted) setState(() => _isLoadingUpdates = false);
      return;
    }
    final themeUpd = <String, bool>{};
    final stUpd = <String, bool>{};

    for (final cat in _availableCategories) {
      final themeId = cat['id'] as String;
      bool hasNew = false;
      try {
        final stSnap =
            await _db
                .collection('users')
                .doc(_user!.uid)
                .collection('themes_biographiques')
                .doc(themeId)
                .collection('sous_themes')
                .get();

        for (final st in stSnap.docs) {
          final extraits =
              await st.reference.collection('extraits').get();
          final has = extraits.docs.any((d) {
            final data = d.data();
            return !data.containsKey('lastAnalyzedAutobiographie') ||
                data['lastAnalyzedAutobiographie'] == null;
          });
          stUpd['$themeId||${st.id}'] = has;
          if (has) hasNew = true;
        }
      } catch (_) {}
      themeUpd[themeId] = hasNew;
    }

    if (mounted) {
      setState(() {
        _themeHasUpdates = themeUpd;
        _sousThemeHasUpdates = stUpd;
        _isLoadingUpdates = false;
      });
    }
  }

  Future<void> _loadChapters() async {
    if (_user == null) return;
    try {
      final snap =
          await _db
              .collection('users')
              .doc(_user!.uid)
              .collection('chapters')
              .get();
      final loaded = <int, Map<String, dynamic>>{};
      for (final doc in snap.docs) {
        final data = doc.data();
        if (data.containsKey('number')) {
          loaded[data['number'] as int] = data;
        }
      }
      if (mounted) {
        setState(() {
          _chaptersData = loaded;
          _isLoadingChapters = false;
        });
      }
    } catch (e) {
      debugPrint('[AUTOBIO] _loadChapters erreur: $e');
      if (mounted) setState(() => _isLoadingChapters = false);
    }
  }

  // --- SÉLECTION IA & RÉCUPÉRATION DES ÉLÉMENTS ---

  Future<Set<String>?> _smartSelectSousThemes(String instruction) async {
    if (_sousThemesParTheme.isEmpty) return null;
    final lines = <String>[];
    _sousThemesParTheme.forEach((themeId, sousThemes) {
      final themeName = _categoryNames[themeId] ?? themeId;
      for (final st in sousThemes) {
        lines.add('"$themeId||${st['id']}": "$themeName > ${st['nom']}"');
      }
    });
    if (lines.isEmpty) return null;
    try {
      final raw =
          (await AiService.generateCompletion(
            maxTokens: 400,
            messages: [
              {
                'role': 'system',
                'content':
                    'Réponds UNIQUEMENT avec du JSON valide. Format: {"ids": ["themeId1||sousThemeId1", ...]}',
              },
              {
                'role': 'user',
                'content':
                    'Instruction: "$instruction"\n\nThèmes:\n${lines.join('\n')}\n\nSélectionne les plus pertinents. Réponds: {"ids": [...]}',
              },
            ],
          )).trim();

      Map<String, dynamic>? parsed;
      try {
        parsed = jsonDecode(raw) as Map<String, dynamic>;
      } catch (_) {
        final m = RegExp(r'\{[\s\S]*\}', dotAll: true).firstMatch(raw);
        if (m != null) {
          try {
            parsed = jsonDecode(m.group(0)!) as Map<String, dynamic>;
          } catch (_) {}
        }
      }

      if (parsed != null && parsed['ids'] is List) {
        final ids =
            (parsed['ids'] as List)
                .cast<String>()
                .where((k) => k.contains('||'))
                .toSet();
        if (ids.isNotEmpty) return ids;
      }
    } catch (e) {
      debugPrint('[AUTOBIO] _smartSelectSousThemes erreur: $e');
    }
    return null;
  }

  Future<Set<String>?> _resolveEffectiveKeys({
    required _ContentMode mode,
    required Set<String> sousThemeKeys,
    required String customPrompt,
  }) async {
    switch (mode) {
      case _ContentMode.allThemes:
        return null;
      case _ContentMode.specificThemes:
        return sousThemeKeys.isEmpty ? null : sousThemeKeys;
      case _ContentMode.custom:
        if (customPrompt.isEmpty) return null;
        return await _smartSelectSousThemes(customPrompt);
    }
  }

  Future<_FetchResult> _fetchElements({
    required Set<String>? effectiveKeys,
    required bool onlyNew,
  }) async {
    if (_user == null) return const _FetchResult([], []);
    final elements = <Map<String, dynamic>>[];
    final refs = <DocumentReference>[];

    final themesRef = _db.collection('users').doc(_user!.uid).collection('themes_biographiques');
    final themeDocs = (await themesRef.get()).docs;

    for (final themeDoc in themeDocs) {
      final themeData = themeDoc.data();
      final themeNom = themeData['nom'] ?? themeDoc.id;
      final stSnap = await themeDoc.reference.collection('sous_themes').get();

      for (final stDoc in stSnap.docs) {
        final stNom = stDoc.data()['nom'] ?? stDoc.id;
        final stKey = '${themeDoc.id}||${stDoc.id}';
        if (effectiveKeys != null && !effectiveKeys.contains(stKey)) continue;

        final extraitsSnap =
            await stDoc.reference.collection('extraits').get();

        int addedForSub = 0;
        for (final doc in extraitsSnap.docs) {
          if (addedForSub >= 15) break;
          final data = doc.data() as Map<String, dynamic>?;
          if (onlyNew &&
              data != null &&
              data.containsKey('lastAnalyzedAutobiographie') &&
              data['lastAnalyzedAutobiographie'] != null) {
            continue;
          }
          final text = data?['texte'] as String? ?? '';
          if (text.isEmpty) continue;
          elements.add({
            'texte': text,
            'label': '[$themeNom — $stNom]',
            'date': (data?['date'] as Timestamp?)?.toDate() ?? DateTime.now(),
          });
          refs.add(doc.reference);
          addedForSub++;
        }
      }
    }

    // Récupération des Souvenirs si tous les thèmes sont sélectionnés
    if (effectiveKeys == null) {
      try {
        final souvenirSnap = await _db
            .collection('souvenirs')
            .where('userId', isEqualTo: _user!.uid)
            .get();
        for (final doc in souvenirSnap.docs) {
          final data = doc.data();
          final text = data['texte'] as String? ?? '';
          if (text.isEmpty) continue;
          String qualLabel = data['qualite']?.toString() ?? 'Souvenir';
          elements.add({
            'texte': text,
            'label': '[Souvenir — $qualLabel]',
            'date': (data['date'] is Timestamp) ? (data['date'] as Timestamp).toDate() : DateTime.now(),
          });
        }
      } catch (e) {
        debugPrint('[AUTOBIO] Erreur souvenirs: $e');
      }
    }

    elements.sort((a, b) => (a['date'] as DateTime).compareTo(b['date'] as DateTime));
    // Plafond global de 60 éléments max pour ne pas dépasser le contexte IA
    final safeElements = elements.length > 60 ? elements.sublist(elements.length - 60) : elements;
    return _FetchResult(safeElements, refs);
  }

  String _formatElementsForPrompt(List<Map<String, dynamic>> elements) {
    return elements
        .map((e) {
          final dateStr = DateFormat(
            'dd/MM/yyyy',
          ).format(e['date'] as DateTime);
          return '- [$dateStr] ${e['texte']} ${e['label']}';
        })
        .join('\n');
  }

  // --- ACTIONS IA : GÉNÉRATION, COMPLÉTION, RÉÉCRITURE ---

  Future<void> _generateChapter({
    required int chapterNumber,
    required _ContentMode mode,
    required Set<String> sousThemeKeys,
    required String customPrompt,
    required bool isUpdate,
  }) async {
    if (_user == null) return;
    setState(() => _generatingChapter = chapterNumber);

    try {
      final effectiveKeys = await _resolveEffectiveKeys(
        mode: mode,
        sousThemeKeys: sousThemeKeys,
        customPrompt: customPrompt,
      );
      final fetch = await _fetchElements(
        effectiveKeys: effectiveKeys,
        onlyNew: isUpdate,
      );
      if (fetch.elements.isEmpty && customPrompt.trim().isEmpty && !isUpdate) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                AppLocalizations.of(context)?.addContentBeforeGenerating ??
                    'Ajoutez d\'abord des journées ou souvenirs (ou une consigne) avant de générer ce chapitre.',
              ),
              backgroundColor: Colors.orange,
            ),
          );
        }
        return;
      }

      final formatted = _formatElementsForPrompt(fetch.elements);
      final existing = isUpdate ? (_chaptersData[chapterNumber]?['content']) : null;
      final previousContent = _chaptersData[chapterNumber - 1]?['content'] as String? ?? '';
      final maxPromptChars = _isVip ? 60000 : 22000;

      String buildPrompt(String prev, String elem, String? ex) => '''
Tu es un écrivain biographe talentueux de langue maternelle FRANÇAISE.
Rédige le **Chapitre $chapterNumber** de mon autobiographie en français, à la première personne ("je"), en texte narratif pur (sans balises, sans titre).

**Éléments de vie à intégrer :**
$elem

**Contexte du chapitre précédent (Chapitre ${chapterNumber - 1}) :**
${prev.isEmpty ? "Premier chapitre." : prev}
${ex != null ? "\n**Version actuelle à enrichir :**\n$ex" : ""}
${customPrompt.isNotEmpty ? "\n**Consigne spécifique :**\n$customPrompt" : ""}
''';

      String safePrev = previousContent.length > 6000 ? previousContent.substring(previousContent.length - 6000) : previousContent;
      String safeElem = formatted;
      String prompt = buildPrompt(safePrev, safeElem, existing as String?);
      if (prompt.length > maxPromptChars) {
        final excess = prompt.length - maxPromptChars;
        if (safeElem.length > excess + 500) {
          safeElem = safeElem.substring(0, safeElem.length - excess - 100);
        } else {
          safePrev = '';
        }
        prompt = buildPrompt(safePrev, safeElem, existing);
      }

      final result = await AiService.generateCompletion(
        actionType: 'autobiographie',
        maxTokens: 2500,
        messages: [{'role': 'user', 'content': prompt}],
      );

      if (result.trim().isEmpty) {
        throw Exception(
          mounted
              ? (AppLocalizations.of(context)?.aiEmptyResponse ?? "La réponse générée par l'IA est vide.")
              : "La réponse générée par l'IA est vide.",
        );
      }

      await _db.collection('users').doc(_user!.uid).collection('chapters').doc('chapter_$chapterNumber').set({
        'number': chapterNumber,
        'content': result.trim(),
        'themesUsed': effectiveKeys?.toList() ?? ['all'],
        'lastUpdated': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      // Découpe par paquets de 450 opérations (limite Firestore = 500 par batch)
      for (var i = 0; i < fetch.refs.length; i += 450) {
        final chunk = fetch.refs.skip(i).take(450);
        final batch = _db.batch();
        for (final ref in chunk) {
          batch.update(ref, {'lastAnalyzedAutobiographie': Timestamp.now()});
        }
        await batch.commit();
      }

      if (!_isVip) await _loadVipData();
      await Future.wait([_loadChapters(), _checkThemesForUpdates()]);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${AppLocalizations.of(context)?.chapterTitle ?? 'Chapitre'} $chapterNumber ${AppLocalizations.of(context)?.chapterGeneratedSuccess ?? 'rédigé avec succès !'}'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      debugPrint('[AUTOBIO] Erreur génération : $e');
      if (mounted) {
        final errText = e.toString().replaceAll('Exception: ', '').replaceAll('FirebaseFunctionsException: ', '');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erreur IA : $errText'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 5),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _generatingChapter = null);
    }
  }

  Future<void> _completeChapter({
    required int chapterNumber,
    required _ContentMode mode,
    required Set<String> sousThemeKeys,
    required String customPrompt,
  }) async {
    if (_user == null) return;
    setState(() => _completingChapter = chapterNumber);

    try {
      final existingContent = _chaptersData[chapterNumber]?['content'] as String? ?? '';
      final effectiveKeys = await _resolveEffectiveKeys(
        mode: mode,
        sousThemeKeys: sousThemeKeys,
        customPrompt: customPrompt,
      );
      final fetch = await _fetchElements(effectiveKeys: effectiveKeys, onlyNew: false);
      final formatted = _formatElementsForPrompt(fetch.elements);

      final prompt = '''
Tu es un écrivain biographe.
Voici le Chapitre $chapterNumber actuel :
"""
$existingContent
"""

**MISSION :** Écris un ajout de 2 à 5 paragraphes en FRANÇAIS, à la première personne ("je") pour enrichir le chapitre.
${formatted.isNotEmpty ? "Éléments à intégrer :\n$formatted" : ""}
${customPrompt.isNotEmpty ? "Consigne : $customPrompt" : ""}

RÉPONDS STRICTEMENT AVEC CE FORMAT EXACT :
[ANCRAGE]
Copie-colle ici EXACTEMENT 5 à 10 mots du texte original juste APRÈS lesquels insérer le texte (ou "FIN" pour la fin).
[NOUVEAU_TEXTE]
(Rédige ton nouveau texte ici).
''';

      final raw = (await AiService.generateCompletion(
        actionType: 'autobiographie',
        maxTokens: 2000,
        deferCooldown: true,
        messages: [{'role': 'user', 'content': prompt}],
      )).trim();

      if (raw.isEmpty) {
        throw Exception("Réponse vide de l'IA.");
      }

      String anchor = "FIN";
      String newText = raw;

      if (raw.contains('[ANCRAGE]') && raw.contains('[NOUVEAU_TEXTE]')) {
        anchor = raw.substring(raw.indexOf('[ANCRAGE]') + 9, raw.indexOf('[NOUVEAU_TEXTE]')).replaceAll('\n', ' ').trim();
        newText = raw.substring(raw.indexOf('[NOUVEAU_TEXTE]') + 15).trim();
      }

      // Algorithme Fuzzy Match tolérant
      int findInsertionIndex(String text, String searchAnchor) {
        if (searchAnchor == 'FIN') return text.length;
        String clean = searchAnchor.trim();
        if (text.contains(clean)) return text.indexOf(clean) + clean.length;

        List<String> words = clean.split(RegExp(r'\s+'));
        for (int i = 0; i <= words.length - 3; i++) {
          String sub = words.sublist(i).join(' ');
          if (text.contains(sub)) return text.indexOf(sub) + sub.length;
          String lower = sub[0].toLowerCase() + sub.substring(1);
          if (text.contains(lower)) return text.indexOf(lower) + lower.length;
        }
        return -1;
      }

      int insertPos = findInsertionIndex(existingContent, anchor);
      String newContent;

      if (insertPos == -1 || insertPos >= existingContent.length) {
        insertPos = existingContent.length;
        newContent = existingContent.isEmpty ? newText : '$existingContent\n\n$newText';
      } else {
        final before = existingContent.substring(0, insertPos).trimRight();
        final after = existingContent.substring(insertPos).trimLeft();
        newContent = '$before\n\n$newText\n\n$after';
      }

      setState(() {
        _pendingDiffs[chapterNumber] = _ChapterDiff(
          originalContent: existingContent,
          newContent: newContent,
          insertOffset: insertPos,
          insertedText: newText,
          usedRefs: fetch.refs,
        );
      });
    } catch (e) {
      debugPrint('[AUTOBIO] Erreur complétion : $e');
      if (mounted) {
        final errText = e.toString().replaceAll('Exception: ', '').replaceAll('FirebaseFunctionsException: ', '');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erreur IA : $errText'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 5),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _completingChapter = null);
    }
  }

  Future<void> _rewriteSelection({
    required int chapterNumber,
    required String selectedText,
    required _ContentMode mode,
    required Set<String> sousThemeKeys,
    required String customPrompt,
  }) async {
    if (_user == null || _rewritingChapter != null) return;
    setState(() => _rewritingChapter = chapterNumber);

    try {
      final existingContent = _chaptersData[chapterNumber]?['content'] as String? ?? '';
      final rawIdx = existingContent.indexOf(selectedText);
      if (rawIdx == -1) return;

      final effectiveKeys = await _resolveEffectiveKeys(
        mode: mode,
        sousThemeKeys: sousThemeKeys,
        customPrompt: customPrompt,
      );
      final fetch = await _fetchElements(effectiveKeys: effectiveKeys, onlyNew: false);
      final elemCtx = fetch.elements.isNotEmpty ? '\nÉléments : ${_formatElementsForPrompt(fetch.elements)}' : '';

      final ctxStart = (rawIdx - 300).clamp(0, existingContent.length);
      final ctxEnd = (rawIdx + selectedText.length + 300).clamp(0, existingContent.length);
      final ctxBefore = existingContent.substring(ctxStart, rawIdx).trim();
      final ctxAfter = existingContent.substring(rawIdx + selectedText.length, ctxEnd).trim();

      final systemMsg = 'Tu es un écrivain biographe. Réécris et enrichis UNIQUEMENT le passage indiqué à la 1ère personne ("je") en français. Texte pur. Propose obligatoirement une formulation nouvelle et distincte.';
      final userMsg = 'Réécris et enrichis ce passage :\n"$selectedText"\n\nContexte avant :\n$ctxBefore\n\nContexte après :\n$ctxAfter\n${customPrompt.isNotEmpty ? "Consigne : $customPrompt" : ""}$elemCtx';

      final replacement = (await AiService.generateCompletion(
        actionType: 'autobiographie',
        maxTokens: 1500,
        temperature: 0.7,
        deferCooldown: true,
        messages: [
          {'role': 'system', 'content': systemMsg},
          {'role': 'user', 'content': userMsg},
        ],
      )).trim();

      if (replacement.isEmpty) throw Exception("Réponse vide de l'IA.");

      final newContent = existingContent.substring(0, rawIdx) + replacement + existingContent.substring(rawIdx + selectedText.length);

      setState(() {
        _pendingDiffs[chapterNumber] = _ChapterDiff(
          originalContent: existingContent,
          newContent: newContent,
          replacedText: selectedText,
          replacementText: replacement,
          usedRefs: fetch.refs,
        );
        _selectedTextByChapter.remove(chapterNumber);
      });
    } catch (e) {
      debugPrint('[AUTOBIO] Erreur réécriture : $e');
      if (mounted) {
        final errText = e.toString().replaceAll('Exception: ', '').replaceAll('FirebaseFunctionsException: ', '');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erreur IA : $errText'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 5),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _rewritingChapter = null);
    }
  }

  Future<void> _acceptDiff(int chapterNumber) async {
    final diff = _pendingDiffs[chapterNumber];
    if (diff == null || _user == null) return;
    try {
      await _db
          .collection('users')
          .doc(_user!.uid)
          .collection('chapters')
          .doc('chapter_$chapterNumber')
          .set({
            'content': diff.newContent,
            'lastUpdated': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));

      if (diff.usedRefs.isNotEmpty) {
        for (var i = 0; i < diff.usedRefs.length; i += 450) {
          final chunk = diff.usedRefs.skip(i).take(450);
          final batch = _db.batch();
          for (final ref in chunk) {
            batch.update(ref, {'lastAnalyzedAutobiographie': Timestamp.now()});
          }
          await batch.commit();
        }
        await _checkThemesForUpdates();
      }

      if (!_isVip) {
        await AiService.confirmAutobiographyUpdate();
        await _loadVipData();
      }

      if (mounted) {
        setState(() {
          _chaptersData[chapterNumber] = {
            ...(_chaptersData[chapterNumber] ?? {}),
            'content': diff.newContent,
          };
          _pendingDiffs.remove(chapterNumber);
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context)?.diffAcceptedSuccess ?? 'Modification acceptée !'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  void _rejectDiff(int chapterNumber) {
    setState(() => _pendingDiffs.remove(chapterNumber));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppLocalizations.of(context)?.cancel ?? 'Modification annulée.'),
        backgroundColor: Colors.orange,
      ),
    );
  }

  void _openThemeDialog(int chapterNumber, {String? selectedText}) {
    if (!_canUpdate) {
      final daysLeft = _lastAutobioUpdate != null
          ? _kNonVipAutobiographyCooldownDays - DateTime.now().difference(_lastAutobioUpdate!).inDays
          : _kNonVipAutobiographyCooldownDays;
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Row(
            children: [
              const Icon(Icons.timer, color: Colors.orange),
              const SizedBox(width: 8),
              Text(AppLocalizations.of(context)?.cooldownInProgress ?? "Période d'attente en cours"),
            ],
          ),
          content: Text(
            "${AppLocalizations.of(context)?.cooldownExplanation ?? 'Veuillez patienter avant une nouvelle génération.'}\n\n$daysLeft j",
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(AppLocalizations.of(context)?.cancel ?? "Attendre"),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(ctx);
                showVipPromotionPopup(
                  context,
                  AppLocalizations.of(context)?.unlimitedAutobiography ?? "Autobiographie illimitée",
                );
              },
              child: Text(AppLocalizations.of(context)?.becomeVip ?? "Devenir VIP"),
            ),
          ],
        ),
      );
      return;
    }

    showDialog(
      context: context,
      builder:
          (ctx) => _ThemeSelectionDialog(
            chapterNumber: chapterNumber,
            chapterExists: _chaptersData.containsKey(chapterNumber),
            isDarkMode: Theme.of(context).brightness == Brightness.dark,
            availableCategories: _availableCategories,
            themeHasUpdates: _themeHasUpdates,
            sousThemesParTheme: _sousThemesParTheme,
            sousThemeHasUpdates: _sousThemeHasUpdates,
            selectedText: selectedText,
            messenger: ScaffoldMessenger.of(context),
            onGenerate:
                ({
                  required mode,
                  required sousThemeKeys,
                  required customPrompt,
                  required isUpdate,
                }) => _generateChapter(
                  chapterNumber: chapterNumber,
                  mode: mode,
                  sousThemeKeys: sousThemeKeys,
                  customPrompt: customPrompt,
                  isUpdate: isUpdate,
                ),
            onComplete:
                ({
                  required mode,
                  required sousThemeKeys,
                  required customPrompt,
                }) => _completeChapter(
                  chapterNumber: chapterNumber,
                  mode: mode,
                  sousThemeKeys: sousThemeKeys,
                  customPrompt: customPrompt,
                ),
            onRewrite:
                ({
                  required selectedText,
                  required mode,
                  required sousThemeKeys,
                  required customPrompt,
                }) => _rewriteSelection(
                  chapterNumber: chapterNumber,
                  selectedText: selectedText,
                  mode: mode,
                  sousThemeKeys: sousThemeKeys,
                  customPrompt: customPrompt,
                ),
          ),
    );
  }

  // --- GESTION DES IMAGES & ÉDITION MANUELLE ---

  Future<void> _pickAndUploadImage(int chapterNumber) async {
    final picker = ImagePicker();
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Galerie'),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt),
              title: const Text('Appareil photo'),
              onTap: () => Navigator.pop(ctx, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.cloud),
              title: Text(
                AppLocalizations.of(context)?.fromMyPostsOption ??
                    'Depuis mes publications (souvenirs/journées)',
              ),
              onTap: () async {
                Navigator.pop(ctx);
                await _pickFirebaseImage(chapterNumber);
              },
            ),
          ],
        ),
      ),
    );

    if (source == null || _user == null) return;
    final file = await picker.pickImage(source: source, imageQuality: 85);
    if (file == null || !mounted) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );

    try {
      final bytes = await file.readAsBytes();
      final ref = FirebaseStorage.instance
          .ref()
          .child('autobio_images/${_user!.uid}/${DateTime.now().millisecondsSinceEpoch}.jpg');
      await ref.putData(bytes, SettableMetadata(contentType: 'image/jpeg'));
      final url = await ref.getDownloadURL();
      if (mounted) Navigator.pop(context);
      _insertImageTagInText(chapterNumber, url);
    } catch (e) {
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur lors de l\'envoi de l\'image : $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Widget _buildChapterContentWithImages(String content) {
    final imgRegex = RegExp(r'\[IMAGE:(.*?)\]');
    final matches = imgRegex.allMatches(content);

    if (matches.isEmpty) {
      return Text(content, style: const TextStyle(fontSize: 15, height: 1.6));
    }

    List<Widget> widgets = [];
    int last = 0;
    for (final m in matches) {
      if (m.start > last) {
        widgets.add(Text(content.substring(last, m.start).trim(), style: const TextStyle(fontSize: 15, height: 1.6)));
      }
      final url = m.group(1);
      if (url != null) {
        widgets.add(Padding(
          padding: const EdgeInsets.symmetric(vertical: 8.0),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.network(url, fit: BoxFit.cover),
          ),
        ));
      }
      last = m.end;
    }
    if (last < content.length) {
      widgets.add(Text(content.substring(last).trim(), style: const TextStyle(fontSize: 15, height: 1.6)));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: widgets);
  }


  void _insertImageTagInText(int chapterNumber, String url) {
    final controller = _editControllers[chapterNumber];
    if (controller == null) return;
    final tag = '\n\n[IMAGE:$url]\n\n';
    final text = controller.text;
    final selection = controller.selection;

    if (selection.isValid && selection.start >= 0) {
      final newText = text.replaceRange(selection.start, selection.end, tag);
      controller.value = TextEditingValue(
        text: newText,
        selection: TextSelection.collapsed(
          offset: selection.start + tag.length,
        ),
      );
    } else {
      controller.text = text + tag;
    }
  }



  Future<void> _pickFirebaseImage(int chapterNumber) async {
    if (_user == null) return;
    final List<String> allUrls = [];
    try {
      final jSnap =
          await _db
              .collection('journees')
              .where('userId', isEqualTo: _user!.uid)
              .get();
      for (final doc in jSnap.docs) {
        final urls = doc.data()['photoUrls'];
        if (urls is List) allUrls.addAll(List<String>.from(urls));
      }
      final sSnap =
          await _db
              .collection('souvenirs')
              .where('userId', isEqualTo: _user!.uid)
              .get();
      for (final doc in sSnap.docs) {
        final urls = doc.data()['photoUrls'];
        if (urls is List) allUrls.addAll(List<String>.from(urls));
      }
    } catch (_) {}

    if (!mounted) return;
    if (allUrls.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context)?.noPhotosFoundInPosts ?? 'Aucune photo trouvée dans vos publications.'),
        ),
      );
      return;
    }

    final String? selected = await showDialog<String>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: const Text('Choisir une photo'),
            content: SizedBox(
              width: double.maxFinite,
              height: 400,
              child: GridView.builder(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  crossAxisSpacing: 4,
                  mainAxisSpacing: 4,
                ),
                itemCount: allUrls.length,
                itemBuilder:
                    (_, i) => GestureDetector(
                      onTap: () => Navigator.pop(ctx, allUrls[i]),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.network(allUrls[i], fit: BoxFit.cover),
                      ),
                    ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(AppLocalizations.of(context)?.cancel ?? 'Annuler'),
              ),
            ],
          ),
    );

    if (selected != null && mounted) {
      _insertImageTagInText(chapterNumber, selected);
    }
  }

  // --- EXPORTATIONS (PDF / DOCX) ---

  List<Map<String, dynamic>> _getSortedChaptersList() {
    final sortedKeys = _chaptersData.keys.toList()..sort();
    return sortedKeys.map((k) => _chaptersData[k]!).toList();
  }

  void _showExportOptions() {
    final chaptersList = _getSortedChaptersList();
    if (chaptersList.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)?.noChaptersToExport ?? 'Aucun chapitre rédigé à exporter.')),
      );
      return;
    }

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder:
          (ctx) => SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Padding(
                  padding: EdgeInsets.all(16.0),
                  child: Text(
                    'Exporter mon autobiographie',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
                ListTile(
                  leading: const Icon(
                    Icons.picture_as_pdf_rounded,
                    color: Colors.red,
                  ),
                  title: Text(AppLocalizations.of(context)?.exportPdfOption ?? 'Format PDF (Imprimable / Livre)'),
                  subtitle: const Text('Mise en page livre avec page de garde'),
                  onTap: () async {
                    Navigator.pop(ctx);
                    await ExportService.exportToPdf(authorName: _authorName, chapters: chaptersList);
                  },
                ),
                ListTile(
                  leading: const Icon(
                    Icons.description_rounded,
                    color: Colors.blue,
                  ),
                  title: Text(AppLocalizations.of(context)?.exportDocxOption ?? 'Format Microsoft Word (.docx)'),
                  subtitle: const Text(
                    'Modifiable dans Word, Google Docs ou Pages',
                  ),
                  onTap: () async {
                    Navigator.pop(ctx);
                    await ExportService.exportToDocx(authorName: _authorName, chapters: chaptersList);
                  },
                ),
              ],
            ),
          ),
    );
  }

  void _showFullScreen(int initialChapterNum, bool isDark) {
    final chapters = _chaptersData.keys.toList()..sort();
    final initialIndex = chapters.indexOf(initialChapterNum);
    if (initialIndex == -1) return;

    Navigator.of(context).push(
      MaterialPageRoute(
        builder:
            (ctx) => _ChapterReaderScreen(
              initialIndex: initialIndex,
              chapters: chapters,
              chaptersData: _chaptersData,
            ),
      ),
    );
  }

  // --- CONSTRUCTION UI PRINCIPALE ---

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? Colors.black : Colors.white,
      appBar: AppBar(
        backgroundColor: isDark ? Colors.black : null,
        title: Text(AppLocalizations.of(context)?.myAutobiographyTitle ?? 'Mon Autobiographie'),
        actions: [
          IconButton(
            icon: const Icon(Icons.download_rounded),
            tooltip: AppLocalizations.of(context)?.exportAutobiographyTooltip ?? 'Exporter (PDF / Word)',
            onPressed: _chaptersData.isEmpty ? null : _showExportOptions,
          ),
          IconButton(
            icon: Icon(
              _showThemesView
                  ? Icons.auto_stories
                  : Icons.account_tree_outlined,
            ),
            tooltip: _showThemesView ? (AppLocalizations.of(context)?.viewChaptersTooltip ?? 'Voir les chapitres') : (AppLocalizations.of(context)?.viewThemesTooltip ?? 'Voir les thèmes'),
            onPressed: () => setState(() => _showThemesView = !_showThemesView),
          ),
        ],
      ),
      body:
          (_isLoadingChapters || _isLoadingCategories)
              ? const Center(child: CircularProgressIndicator())
              : Column(
                children: [
                  _buildSubHeader(isDark),
                  const Divider(height: 1),
                  Expanded(
                    child:
                        _showThemesView
                            ? _buildThemesView(isDark)
                            : _buildChapterList(isDark),
                  ),
                ],
              ),
    );
  }

  Widget _buildSubHeader(bool isDark) {
    final secondary = isDark ? Colors.grey[400] : Colors.grey[700];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Text(
                AppLocalizations.of(context)?.visibilityLabel ?? 'Visibilité : ',
                style: TextStyle(fontWeight: FontWeight.w600, color: secondary),
              ),
              Text(
                _isAutobiographiePublic ? (AppLocalizations.of(context)?.publicPost ?? 'Public') : (AppLocalizations.of(context)?.privatePost ?? 'Privé'),
                style: TextStyle(
                  color: _isAutobiographiePublic ? Colors.green : Colors.red,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(width: 6),
              Switch(
                value: _isAutobiographiePublic,
                onChanged: _toggleVisibility,
                activeColor: Colors.green,
                inactiveThumbColor: Colors.red,
              ),
            ],
          ),
          Text(
            '${_chaptersData.length} chapitre(s)',
            style: TextStyle(
              fontSize: 13,
              color: secondary,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildThemesView(bool isDark) {
    if (_availableCategories.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.account_tree_outlined,
                size: 56,
                color: Colors.grey[400],
              ),
              const SizedBox(height: 12),
              Text(
                AppLocalizations.of(context)?.themeTreeEmptyTitle ?? 'Aucun thème biographique',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 8),
              Text(
                AppLocalizations.of(context)?.themeTreeEmptySubtitle ?? "Écris des journées pour que l'IA crée automatiquement ton arborescence.",
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: _availableCategories.length,
      itemBuilder: (context, i) {
        final theme = _availableCategories[i];
        final themeId = theme['id'] as String;
        final themeNom = theme['nom'] as String;
        final sousThemes = _sousThemesParTheme[themeId] ?? [];
        final hasUpdates = _themeHasUpdates[themeId] ?? false;

        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          color: isDark ? const Color(0xFF121212) : Colors.white,
          elevation: isDark ? 0 : 2,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: isDark ? BorderSide(color: Colors.grey.shade900) : BorderSide.none,
          ),
          child: ExpansionTile(
            title: Row(
              children: [
                Expanded(
                  child: Text(
                    themeNom,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                if (hasUpdates)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.green,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      'Nouveau',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
              ],
            ),
            subtitle: Text(
              AppLocalizations.of(context)?.subthemesCount(sousThemes.length.toString()) ??
                  '${sousThemes.length} sous-thème(s)',
              style: const TextStyle(fontSize: 12),
            ),
            children:
                sousThemes.map((st) {
                  final stKey = '$themeId||${st['id']}';
                  final stHasUpd = _sousThemeHasUpdates[stKey] ?? false;
                  return ListTile(
                    dense: true,
                    leading: const Icon(Icons.label_outline, size: 16),
                    title: Row(
                      children: [
                        Expanded(
                          child: Text(
                            st['nom'] as String,
                            style: const TextStyle(fontSize: 13),
                          ),
                        ),
                        if (stHasUpd)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.green.shade400,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Text(
                              'Nouveau',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 9,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                      ],
                    ),
                  );
                }).toList(),
          ),
        );
      },
    );
  }

  Widget _buildChapterList(bool isDark) {
    final chapterCount =
        _chaptersData.keys.isNotEmpty
            ? (_chaptersData.keys.reduce((a, b) => a > b ? a : b)) + 1
            : 1;
    return ListView.builder(
      padding: const EdgeInsets.all(14),
      itemCount: chapterCount,
      itemBuilder: (_, i) => _buildChapterCard(i + 1, isDark),
    );
  }

  Widget _buildChapterCard(int num, bool isDark) {
    final data = _chaptersData[num];
    final chapterExists = data != null;
    final content = data?['content'] as String? ?? '';
    final isBusy =
        _generatingChapter == num ||
        _completingChapter == num ||
        _rewritingChapter == num;
    final isEditMode = _editModes[num] == true;
    final selectedText = _selectedTextByChapter[num];
    final themesUsed = data?['themesUsed'] as List<dynamic>?;
    final pendingDiff = _pendingDiffs[num];
    final hasPending = pendingDiff != null;

    final theme = Theme.of(context);
    final titleColor = isDark ? Colors.blue.shade300 : Colors.blue.shade700;
    final textColor = isDark ? Colors.grey[300] : Colors.grey[800];

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      color: isDark ? const Color(0xFF121212) : Colors.white, // Remplacer Colors.grey[900]
      elevation: isDark ? 0 : 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: isDark ? BorderSide(color: Colors.grey.shade900) : BorderSide.none,
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${AppLocalizations.of(context)?.chapterTitle ?? 'Chapitre'} $num',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: titleColor,
                    ),
                  ),
                ),
                if (chapterExists) ...[
                  IconButton(
                    icon: Icon(
                      isEditMode ? Icons.check_circle : Icons.edit,
                      color: isEditMode ? Colors.green : titleColor,
                    ),
                    tooltip: isEditMode ? (AppLocalizations.of(context)?.saveChapterTooltip ?? 'Sauvegarder') : (AppLocalizations.of(context)?.editManuallyTooltip ?? 'Éditer manuellement'),
                    onPressed: () async {
                      if (isEditMode) {
                        final newText = _editControllers[num]?.text ?? content;
                        try {
                          await _db
                              .collection('users')
                              .doc(_user!.uid)
                              .collection('chapters')
                              .doc('chapter_$num')
                              .update({'content': newText});
                          setState(() {
                            _chaptersData[num] = {
                              ..._chaptersData[num]!,
                              'content': newText,
                            };
                            _editModes[num] = false;
                            _editControllers[num]?.dispose();
                            _editControllers.remove(num);
                            _editImages.remove(num);
                          });
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                AppLocalizations.of(context)?.chapterSavedSuccess(num.toString()) ??
                                    'Chapitre $num sauvegardé !',
                              ),
                              backgroundColor: Colors.green,
                            ),
                          );
                        } catch (e) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Erreur: $e'),
                              backgroundColor: Colors.red,
                            ),
                          );
                        }
                      } else {
                        _editControllers[num] = TextEditingController(
                          text: content,
                        );
                        setState(() => _editModes[num] = true);
                      }
                    },
                  ),
                  if (isEditMode)
                    IconButton(
                      icon: const Icon(Icons.cancel, color: Colors.red),
                      tooltip: AppLocalizations.of(context)?.cancelBtn ?? 'Annuler',
                      onPressed: () {
                        _editControllers[num]?.dispose();
                        _editControllers.remove(num);
                        setState(() {
                          _editModes[num] = false;
                          _editImages.remove(num);
                        });
                      },
                    ),
                  if (!isEditMode)
                    IconButton(
                      icon: Icon(Icons.visibility, color: titleColor),
                      tooltip: AppLocalizations.of(context)?.readFullScreenTooltip ?? 'Lire en plein écran',
                      onPressed: () => _showFullScreen(num, isDark),
                    ),
                ],
              ],
            ),
            const SizedBox(height: 8),
            if (themesUsed != null && themesUsed.isNotEmpty) ...[
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children:
                    themesUsed.contains('all')
                        ? [
                          Chip(
                            label: Text(
                              AppLocalizations.of(context)?.allThemesRadio ?? 'Tous les thèmes',
                              style: TextStyle(fontSize: 11),
                            ),
                          ),
                        ]
                        : themesUsed.map((rawId) {
                            final idStr = rawId.toString();
                            String label = _categoryNames[idStr] ?? idStr;
                            if (idStr.contains('||')) {
                              final parts = idStr.split('||');
                              final tId = parts[0];
                              final stId = parts.length > 1 ? parts[1] : '';
                              final tName = _categoryNames[tId] ?? tId;
                              final stList = _sousThemesParTheme[tId] ?? [];
                              final stMatch = stList.cast<Map<String, dynamic>>().firstWhere(
                                (st) => st['id'] == stId,
                                orElse: () => <String, dynamic>{},
                              );
                              final stName = stMatch['nom'] as String? ?? stId;
                              label = stName.isNotEmpty ? '$tName — $stName' : tName;
                            }
                            return Chip(
                              label: Text(
                                label,
                                style: const TextStyle(fontSize: 11),
                              ),
                            );
                          }).toList(),
              ),
              const SizedBox(height: 10),
            ],
            if (isBusy)
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(24.0),
                  child: Column(
                    children: [
                      const CircularProgressIndicator(),
                      const SizedBox(height: 12),
                      Text(
                        _generatingChapter == num
                            ? (AppLocalizations.of(context)?.generatingInProgress ?? 'Génération en cours…')
                            : _completingChapter == num
                            ? (AppLocalizations.of(context)?.completingInProgress ?? 'Complétion en cours…')
                            : (AppLocalizations.of(context)?.rewritingInProgress ?? 'Réécriture en cours…'),
                        style: const TextStyle(fontSize: 13),
                      ),
                    ],
                  ),
                ),
              )
            else if (isEditMode)
              _buildEditModeWidget(num, isDark, textColor)
            else if (hasPending)
              _buildDiffWidget(num, pendingDiff!, isDark, textColor)
            else if (chapterExists)
              _buildReadWidget(num, content, isDark, textColor)
            else
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Center(
                  child: Text(
                    AppLocalizations.of(context)?.chapterNotGeneratedYet ?? "Ce chapitre n'a pas encore été généré.",
                    style: const TextStyle(
                      fontStyle: FontStyle.italic,
                      color: Colors.grey,
                    ),
                  ),
                ),
              ),
            if (selectedText != null &&
                !isEditMode &&
                chapterExists &&
                !hasPending) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: Colors.amber.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: Colors.amber.withValues(alpha: 0.5),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.text_fields,
                      color: Colors.amber,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        AppLocalizations.of(context)?.selectionPrefix(
                              selectedText.length > 50 ? '${selectedText.substring(0, 50)}…' : selectedText,
                            ) ??
                            'Sélection : "${selectedText.length > 50 ? '${selectedText.substring(0, 50)}…' : selectedText}"',
                        style: TextStyle(
                          fontSize: 12,
                          color:
                              isDark
                                  ? Colors.amber.shade200
                                  : Colors.amber.shade800,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, size: 16),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      onPressed:
                          () => setState(
                            () => _selectedTextByChapter.remove(num),
                          ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
            if (!hasPending)
              Align(
                alignment: Alignment.centerRight,
                child: ElevatedButton.icon(
                  icon: Icon(
                    chapterExists ? Icons.edit_note : Icons.auto_fix_high,
                  ),
                  label: Text(
                    chapterExists
                        ? (AppLocalizations.of(context)?.manageAiBtn ?? 'Gérer / IA')
                        : (AppLocalizations.of(context)?.generateChapterBtn ?? 'Générer'),
                  ),
                  onPressed:
                      isBusy
                          ? null
                          : () =>
                              _openThemeDialog(num, selectedText: selectedText),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildReadWidget(
    int num,
    String content,
    bool isDark,
    Color? textColor,
  ) {
    final RegExp imgRegExp = RegExp(r'\[IMAGE:(.*?)\]');
    final matches = imgRegExp.allMatches(content);

    if (matches.isEmpty) {
      return SelectableText(
        content,
        style: TextStyle(height: 1.6, fontSize: 15, color: textColor),
        onSelectionChanged: (sel, _) {
          if (sel.start == -1 || sel.end == -1) return;
          final s = content.substring(
            sel.start.clamp(0, content.length),
            sel.end.clamp(0, content.length),
          );
          setState(() {
            if (s.isNotEmpty) {
              _selectedTextByChapter[num] = s;
            } else {
              _selectedTextByChapter.remove(num);
            }
          });
        },
      );
    }

    List<Widget> children = [];
    int lastIndex = 0;

    for (final match in matches) {
      final textBefore = content.substring(lastIndex, match.start).trim();
      if (textBefore.isNotEmpty) {
        children.add(
          SelectableText(
            textBefore,
            style: TextStyle(height: 1.6, fontSize: 15, color: textColor),
            onSelectionChanged: (sel, _) {
              if (sel.start == -1 || sel.end == -1) return;
              final s = textBefore.substring(
                sel.start.clamp(0, textBefore.length),
                sel.end.clamp(0, textBefore.length),
              );
              setState(() {
                if (s.isNotEmpty) {
                  _selectedTextByChapter[num] = s;
                } else {
                  _selectedTextByChapter.remove(num);
                }
              });
            },
          ),
        );
        children.add(const SizedBox(height: 14));
      }

      final url = match.group(1);
      if (url != null && url.isNotEmpty) {
        children.add(
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.network(
              url,
              width: double.infinity,
              fit: BoxFit.cover,
              errorBuilder:
                  (_, __, ___) => Container(
                    height: 150,
                    color: Colors.grey.shade300,
                    child: const Icon(Icons.broken_image, color: Colors.grey),
                  ),
            ),
          ),
        );
        children.add(const SizedBox(height: 14));
      }
      lastIndex = match.end;
    }

    final textAfter = content.substring(lastIndex).trim();
    if (textAfter.isNotEmpty) {
      children.add(
        SelectableText(
          textAfter,
          style: TextStyle(height: 1.6, fontSize: 15, color: textColor),
          onSelectionChanged: (sel, _) {
            if (sel.start == -1 || sel.end == -1) return;
            final s = textAfter.substring(
              sel.start.clamp(0, textAfter.length),
              sel.end.clamp(0, textAfter.length),
            );
            setState(() {
              if (s.isNotEmpty) {
                _selectedTextByChapter[num] = s;
              } else {
                _selectedTextByChapter.remove(num);
              }
            });
          },
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    );
  }

  Widget _buildEditModeWidget(int num, bool isDark, Color? textColor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _editControllers[num],
          maxLines: null,
          keyboardType: TextInputType.multiline,
          style: TextStyle(fontSize: 15, height: 1.6, color: textColor),
          decoration: InputDecoration(
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            hintText: AppLocalizations.of(context)?.editYourChapterHint ?? 'Éditez votre chapitre…',
          ),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          icon: const Icon(Icons.add_photo_alternate),
          label: Text(AppLocalizations.of(context)?.insertImageAtCursor ?? 'Insérer une image au curseur'),
          onPressed: () => _pickAndUploadImage(num),
        ),
      ],
    );
  }

  Widget _buildDiffWidget(int num, _ChapterDiff diff, bool isDark, Color? textColor) {
    final isComplete = diff.insertedText.isNotEmpty;
    final isRewrite = diff.replacedText.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _legendChip(AppLocalizations.of(context)?.diffDeleted ?? 'Supprimé', const Color(0xFFFF4444), const Color(0x22FF4444)),
            const SizedBox(width: 8),
            _legendChip(AppLocalizations.of(context)?.diffAdded ?? 'Ajouté', const Color(0xFFE6A817), const Color(0x22E6A817)),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: isDark ? Colors.grey.shade900 : Colors.grey.shade50,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: isDark ? Colors.grey.shade700 : Colors.grey.shade300),
          ),
          child: _buildDiffRichText(diff, isComplete, isRewrite, isDark, textColor),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                icon: const Icon(Icons.check),
                label: Text(AppLocalizations.of(context)?.diffAccept ?? 'Accepter'),
                style: ElevatedButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white),
                onPressed: () => _acceptDiff(num),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(Icons.close),
                label: Text(AppLocalizations.of(context)?.diffReject ?? 'Refuser'),
                style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
                onPressed: () => _rejectDiff(num),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _legendChip(String label, Color fg, Color bg) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12), border: Border.all(color: fg.withValues(alpha: 0.4))),
    child: Text(label, style: TextStyle(color: fg, fontSize: 11, fontWeight: FontWeight.bold)),
  );

  Widget _buildDiffRichText(
    _ChapterDiff diff,
    bool isComplete,
    bool isRewrite,
    bool isDark,
    Color? textColor,
  ) {
    final spans = <InlineSpan>[];
    final baseStyle = TextStyle(height: 1.65, fontSize: 15, color: textColor);

    if (isComplete) {
      final int offset = (diff.insertOffset ?? diff.originalContent.length)
          .clamp(0, diff.originalContent.length);
      final before = diff.originalContent.substring(0, offset);
      final after = diff.originalContent.substring(offset);

      if (before.isNotEmpty)
        spans.add(TextSpan(text: before, style: baseStyle));
      if (diff.insertedText.isNotEmpty) {
        spans.add(
          TextSpan(
            text: '\n\n${diff.insertedText}\n\n',
            style: baseStyle.copyWith(
              backgroundColor: const Color(0x55E6A817),
              color: isDark ? Colors.amber.shade100 : Colors.brown.shade800,
            ),
          ),
        );
      }
      if (after.isNotEmpty) spans.add(TextSpan(text: after, style: baseStyle));
    } else if (isRewrite) {
      final original = diff.originalContent;
      final removedText = diff.replacedText;
      final replacedWith = diff.replacementText;
      final idx = original.indexOf(removedText);

      if (idx != -1) {
        if (idx > 0)
          spans.add(
            TextSpan(text: original.substring(0, idx), style: baseStyle),
          );
        spans.add(
          TextSpan(
            text: removedText,
            style: baseStyle.copyWith(
              backgroundColor: const Color(0x33FF4444),
              color: const Color(0xFFFF4444),
              decoration: TextDecoration.lineThrough,
            ),
          ),
        );
        spans.add(const TextSpan(text: '\n'));
        spans.add(
          TextSpan(
            text: replacedWith,
            style: baseStyle.copyWith(
              backgroundColor: const Color(0x55E6A817),
              color: isDark ? Colors.amber.shade100 : Colors.brown.shade800,
            ),
          ),
        );
        final afterStart = idx + removedText.length;
        if (afterStart < original.length) {
          spans.add(
            TextSpan(text: original.substring(afterStart), style: baseStyle),
          );
        }
      } else {
        spans.add(TextSpan(text: diff.newContent, style: baseStyle));
      }
    } else {
      spans.add(TextSpan(text: diff.newContent, style: baseStyle));
    }

    return RichText(text: TextSpan(children: spans));
  }
}

// --- DIALOG DE CONFIGURATION DES THÈMES & ACTIONS IA ---

class _ThemeSelectionDialog extends StatefulWidget {
  final int chapterNumber;
  final bool chapterExists;
  final bool isDarkMode;
  final List<Map<String, dynamic>> availableCategories;
  final Map<String, bool> themeHasUpdates;
  final Map<String, List<Map<String, dynamic>>> sousThemesParTheme;
  final Map<String, bool> sousThemeHasUpdates;
  final String? selectedText;
  final ScaffoldMessengerState messenger;

  final void Function({
    required _ContentMode mode,
    required Set<String> sousThemeKeys,
    required String customPrompt,
    required bool isUpdate,
  })
  onGenerate;
  final void Function({
    required _ContentMode mode,
    required Set<String> sousThemeKeys,
    required String customPrompt,
  })
  onComplete;
  final void Function({
    required String selectedText,
    required _ContentMode mode,
    required Set<String> sousThemeKeys,
    required String customPrompt,
  })
  onRewrite;

  const _ThemeSelectionDialog({
    required this.chapterNumber,
    required this.chapterExists,
    required this.isDarkMode,
    required this.availableCategories,
    required this.themeHasUpdates,
    required this.sousThemesParTheme,
    required this.sousThemeHasUpdates,
    required this.selectedText,
    required this.messenger,
    required this.onGenerate,
    required this.onComplete,
    required this.onRewrite,
  });

  @override
  State<_ThemeSelectionDialog> createState() => _ThemeSelectionDialogState();
}

class _ThemeSelectionDialogState extends State<_ThemeSelectionDialog> {
  final TextEditingController _promptCtrl = TextEditingController();
  _ContentMode _mode = _ContentMode.allThemes;
  final Set<String> _selectedSousThemes = {};
  final Set<String> _expandedThemes = {};

  @override
  void dispose() {
    _promptCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Chapitre ${widget.chapterNumber} - IA'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            RadioListTile<_ContentMode>(
              title: Text(AppLocalizations.of(context)?.allThemesRadio ?? 'Tous les thèmes'),
              subtitle: Text(AppLocalizations.of(context)?.allThemesSubtitle ?? 'Utilise l\'ensemble des récits'),
              value: _ContentMode.allThemes,
              groupValue: _mode,
              onChanged: (v) => setState(() => _mode = v!),
            ),
            RadioListTile<_ContentMode>(
              title: Text(AppLocalizations.of(context)?.specificThemesRadio ?? 'Thèmes spécifiques'),
              subtitle: Text(AppLocalizations.of(context)?.specificThemesSubtitle ?? 'Cochez les thèmes à inclure'),
              value: _ContentMode.specificThemes,
              groupValue: _mode,
              onChanged: (v) => setState(() => _mode = v!),
            ),
            RadioListTile<_ContentMode>(
              title: Text(AppLocalizations.of(context)?.customInstructionRadio ?? 'Instruction libre / personnalisée'),
              subtitle: Text(AppLocalizations.of(context)?.customInstructionSubtitle ?? 'Sélection intelligente par IA'),
              value: _ContentMode.custom,
              groupValue: _mode,
              onChanged: (v) => setState(() => _mode = v!),
            ),
            if (_mode == _ContentMode.specificThemes) ...[
              const SizedBox(height: 8),
              ..._buildThemeCheckboxes(),
            ],
            const SizedBox(height: 12),
            TextField(
              controller: _promptCtrl,
              maxLines: 3,
              decoration: InputDecoration(
                labelText: AppLocalizations.of(context)?.customInstructionOptional ?? 'Instruction personnalisée (optionnel)',
                hintText: AppLocalizations.of(context)?.customInstructionHint ?? 'Ex: Insiste sur mes années d\'études...',
                border: const OutlineInputBorder(),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(AppLocalizations.of(context)?.cancel ?? 'Annuler'),
        ),
        if (widget.chapterExists && widget.selectedText != null)
          OutlinedButton(
            child: Text(AppLocalizations.of(context)?.rewriteSelectionBtn ?? 'Réécrire sélection'),
            onPressed: () {
              Navigator.pop(context);
              widget.onRewrite(
                selectedText: widget.selectedText!,
                mode: _mode,
                sousThemeKeys: _selectedSousThemes,
                customPrompt: _promptCtrl.text.trim(),
              );
            },
          ),
        if (widget.chapterExists)
          OutlinedButton(
            child: Text(AppLocalizations.of(context)?.completeChapterBtn ?? 'Compléter'),
            onPressed: () {
              Navigator.pop(context);
              widget.onComplete(
                mode: _mode,
                sousThemeKeys: _selectedSousThemes,
                customPrompt: _promptCtrl.text.trim(),
              );
            },
          ),
        ElevatedButton(
          child: Text(widget.chapterExists ? (AppLocalizations.of(context)?.regenerateChapterBtn ?? 'Régénérer') : (AppLocalizations.of(context)?.generateChapterBtn ?? 'Générer')),
          onPressed: () {
            Navigator.pop(context);
            widget.onGenerate(
              mode: _mode,
              sousThemeKeys: _selectedSousThemes,
              customPrompt: _promptCtrl.text.trim(),
              isUpdate: widget.chapterExists,
            );
          },
        ),
      ],
    );
  }

  List<Widget> _buildThemeCheckboxes() {
    final widgets = <Widget>[];
    for (final cat in widget.availableCategories) {
      final themeId = cat['id'] as String;
      final themeNom = cat['nom'] as String;
      final sousThemes = widget.sousThemesParTheme[themeId] ?? [];
      final isExpanded = _expandedThemes.contains(themeId);
      final allKeys = sousThemes.map((st) => '$themeId||${st['id']}').toSet();
      final selectedCount = allKeys.intersection(_selectedSousThemes).length;
      final isChecked = selectedCount == allKeys.length && allKeys.isNotEmpty;

      widgets.add(
        Card(
          margin: const EdgeInsets.only(bottom: 4),
          child: Column(
            children: [
              CheckboxListTile(
                dense: true,
                secondary: sousThemes.isNotEmpty
                    ? IconButton(
                        icon: Icon(
                          isExpanded ? Icons.expand_less : Icons.expand_more,
                          size: 20,
                        ),
                        onPressed: () {
                          setState(() {
                            if (isExpanded) {
                              _expandedThemes.remove(themeId);
                            } else {
                              _expandedThemes.add(themeId);
                            }
                          });
                        },
                      )
                    : null,
                title: Text(
                  themeNom,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
                value: selectedCount > 0 && !isChecked ? null : isChecked,
                tristate: true,
                onChanged: (v) {
                  setState(() {
                    if (v == true || v == null) {
                      _selectedSousThemes.addAll(allKeys);
                      _expandedThemes.add(themeId);
                    } else {
                      _selectedSousThemes.removeAll(allKeys);
                    }
                  });
                },
              ),
              if (isExpanded)
                ...sousThemes.map((st) {
                  final key = '$themeId||${st['id']}';
                  return CheckboxListTile(
                    dense: true,
                    title: Text(
                      st['nom'] as String,
                      style: const TextStyle(fontSize: 12),
                    ),
                    value: _selectedSousThemes.contains(key),
                    onChanged: (v) {
                      setState(() {
                        if (v == true) {
                          _selectedSousThemes.add(key);
                        } else {
                          _selectedSousThemes.remove(key);
                        }
                      });
                    },
                  );
                }),
            ],
          ),
        ),
      );
    }
    return widgets;
  }
}

// --- ÉCRAN LECTEUR PLEIN ÉCRAN (SWIPE HORIZONTAL) ---

class _ChapterReaderScreen extends StatefulWidget {
  final int initialIndex;
  final List<int> chapters;
  final Map<int, Map<String, dynamic>> chaptersData;

  const _ChapterReaderScreen({
    required this.initialIndex,
    required this.chapters,
    required this.chaptersData,
  });

  @override
  State<_ChapterReaderScreen> createState() => _ChapterReaderScreenState();
}

class _ChapterReaderScreenState extends State<_ChapterReaderScreen> {
  late PageController _controller;

  @override
  void initState() {
    super.initState();
    _controller = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(AppLocalizations.of(context)?.readingModeTitle ?? 'Mode Lecture')),
      body: PageView.builder(
        controller: _controller,
        itemCount: widget.chapters.length,
        itemBuilder: (context, i) {
          final num = widget.chapters[i];
          final text = widget.chaptersData[num]?['content'] ?? '';
          return SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${AppLocalizations.of(context)?.chapterTitle ?? 'Chapitre'} $num', style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold)),
                const SizedBox(height: 16),
                ..._buildReaderContentWidgets(text),
              ],
            ),
          );
        },
      ),
    );
  }

  List<Widget> _buildReaderContentWidgets(String text) {
    final widgets = <Widget>[];
    final imageRegex = RegExp(r'\[IMAGE:(.*?)\]');
    int lastEnd = 0;

    for (final match in imageRegex.allMatches(text)) {
      if (match.start > lastEnd) {
        final chunk = text.substring(lastEnd, match.start).trim();
        if (chunk.isNotEmpty) {
          widgets.add(
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(chunk, style: const TextStyle(fontSize: 16, height: 1.7)),
            ),
          );
        }
      }
      final url = match.group(1)?.trim() ?? '';
      if (url.isNotEmpty) {
        widgets.add(
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.network(
                url,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
            ),
          ),
        );
      }
      lastEnd = match.end;
    }

    if (lastEnd < text.length) {
      final remaining = text.substring(lastEnd).trim();
      if (remaining.isNotEmpty) {
        widgets.add(Text(remaining, style: const TextStyle(fontSize: 16, height: 1.7)));
      }
    }

    if (widgets.isEmpty) {
      widgets.add(Text(text, style: const TextStyle(fontSize: 16, height: 1.7)));
    }
    return widgets;
  }
}
