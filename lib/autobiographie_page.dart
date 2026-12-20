// File: autobiographie_page.dart
import 'l10n/app_localizations.dart';
import 'dart:convert';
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

enum _DiffKind { unchanged, deleted, added }

class _DiffSegment {
  final String text;
  final _DiffKind kind;
  const _DiffSegment(this.text, this.kind);
}

class _ChapterDiff {
  final String originalContent;
  final String newContent;
  final List<DocumentReference> usedRefs;
  final List<String>? themesUsed;

  const _ChapterDiff({
    required this.originalContent,
    required this.newContent,
    this.usedRefs = const [],
    this.themesUsed,
  });
}

class _FetchResult {
  final List<Map<String, dynamic>> newElements;
  final List<Map<String, dynamic>> usedElements;
  final List<DocumentReference> newRefs;

  const _FetchResult({
    required this.newElements,
    required this.usedElements,
    required this.newRefs,
  });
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
  final Set<int> _acceptingDiffs = {};

  bool get _isAnyAiBusy =>
      _generatingChapter != null ||
      _completingChapter != null ||
      _rewritingChapter != null;

  // Édition manuelle & Sélections
  final Map<int, bool> _editModes = {};
  final Map<int, TextEditingController> _editControllers = {};
  final Map<int, List<String>> _editImages = {};
  final Map<int, String> _selectedTextByChapter = {};
  String _authorName = 'Auteur Daytalia';

  bool _isVip = false;
  bool _canUpdate = false;
  DateTime? _lastAutobioUpdate;

  static final RegExp _kImageTagRegex = RegExp(r'\[IMAGE:https?:\/\/[^\]]+\]');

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
    final previous = _isAutobiographiePublic;
    setState(() => _isAutobiographiePublic = v);
    try {
      await _db.collection('users').doc(_user!.uid).set({
        'isAutobiographiePublic': v,
      }, SetOptions(merge: true));
    } catch (e) {
      if (mounted) {
        setState(() => _isAutobiographiePublic = previous);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Impossible de modifier la visibilité : $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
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
          final extraits = await st.reference.collection('extraits').get();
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

  // --- NETTOYAGE & ANTI-DOUBLONS IA ---

  /// Supprime les crochets parasites ([...], […], [Date], [Thème], etc.) et le markdown,
  /// tout en préservant intacts les tags [IMAGE:https://...].
  String _sanitizeAiText(String raw) {
    final imageTags = <String>[];
    var text = raw.replaceAllMapped(
      RegExp(r'\[IMAGE:[^\]]+\]|PHOTO_FOR_PARAGRAPH_HERE'),
      (m) {
        imageTags.add(m.group(0)!);
        return '__IMG_TOKEN_${imageTags.length - 1}__';
      },
    );

    text = text.replaceAll(
      RegExp(r'<think>[\s\S]*?<\/think>', dotAll: true),
      '',
    );
    text = text.replaceAll(RegExp(r'```[\s\S]*?```'), '');
    text = text.replaceAll(RegExp(r'^\s*#{1,6}\s+.*$', multiLine: true), '');
    text = text.replaceAll('**', '');

    // Supprime les ellipses et annotations parasites entre crochets : [...], […], [12/04/2026], [Travail], etc.
    text = text.replaceAll(RegExp(r'\[\s*\.{2,}\s*\]'), '');
    text = text.replaceAll(RegExp(r'\[\s*…\s*\]'), '');
    text = text.replaceAll(RegExp(r'\[[^\]]{1,90}\]'), '');

    // Nettoie les espaces et sauts de ligne excessifs
    text = text.replaceAll(RegExp(r'[ \t]{2,}'), ' ');
    text = text.replaceAll(RegExp(r' +([,.;:!?])'), r'$1');
    text = text.replaceAll(RegExp(r'\n{3,}'), '\n\n');
    text = text.trim();

    for (var i = 0; i < imageTags.length; i++) {
      text = text.replaceAll('__IMG_TOKEN_${i}__', imageTags[i]);
    }
    return text;
  }

  String _normalizeForCompare(String s) {
    return s
        .toLowerCase()
        .replaceAll(RegExp(r'[^\p{L}\p{N}\s]', unicode: true), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  List<String> _splitSentences(String text) {
    if (text.trim().isEmpty) return [];
    final matches = RegExp(r'[^.!?…]+(?:[.!?…]+|$)').allMatches(text);
    return matches
        .map((m) => m.group(0)!.trim())
        .where((s) => s.isNotEmpty)
        .toList();
  }

  static const Set<String> _negationWords = {
    'ne',
    'pas',
    'non',
    'ni',
    'jamais',
    'rien',
    'plus',
    'aucun',
    'aucune',
    'personne',
    'sans',
    'not',
    'no',
    'never',
  };

  bool _isSimilarSentence(String normA, String normB) {
    if (normA.length < 18 || normB.length < 18) return false;
    if (normA == normB) return true;

    final tokensA = normA.split(' ').where((w) => w.isNotEmpty).toSet();
    final tokensB = normB.split(' ').where((w) => w.isNotEmpty).toSet();
    final negA = tokensA.intersection(_negationWords);
    final negB = tokensB.intersection(_negationWords);
    if (negA.length != negB.length || !negA.containsAll(negB)) {
      return false;
    }

    if (normA.length >= 30 && normB.contains(normA)) return true;
    if (normB.length >= 30 && normA.contains(normB)) return true;

    final wordsA = tokensA.where((w) => w.length >= 4).toSet();
    final wordsB = tokensB.where((w) => w.length >= 4).toSet();
    if (wordsA.length < 3 || wordsB.length < 3) return false;
    final inter = wordsA.intersection(wordsB).length;
    final union = wordsA.union(wordsB).length;
    return union > 0 && (inter / union) >= 0.78;
  }

  /// Supprime dans [candidate] les phrases déjà présentes dans [existingNormSentences].
  String _deduplicateAgainstExisting(
    String candidate,
    List<String> existingNormSentences,
  ) {
    if (candidate.trim().isEmpty) return '';
    final paragraphs = candidate.split(RegExp(r'\n\s*\n'));
    final keptParagraphs = <String>[];
    final seenInCandidate = <String>[];

    for (final p in paragraphs) {
      final trimmedP = p.trim();
      if (trimmedP.isEmpty) continue;
      final textWithoutImages =
          trimmedP.replaceAll(_kImageTagRegex, '').trim();
      if (textWithoutImages.isEmpty) {
        keptParagraphs.add(trimmedP);
        continue;
      }

      final sentences = _splitSentences(trimmedP);
      final keptSentences = <String>[];
      for (final s in sentences) {
        if (_kImageTagRegex.hasMatch(s) &&
            s.replaceAll(_kImageTagRegex, '').trim().isEmpty) {
          keptSentences.add(s);
          continue;
        }
        final norm = _normalizeForCompare(
          s.replaceAll(_kImageTagRegex, ' '),
        );
        final isDupExisting = existingNormSentences.any(
          (e) => _isSimilarSentence(norm, e),
        );
        final isDupInternal = seenInCandidate.any(
          (e) => _isSimilarSentence(norm, e),
        );
        if (!isDupExisting && !isDupInternal) {
          keptSentences.add(s);
          if (norm.length >= 18) seenInCandidate.add(norm);
        }
      }

      if (keptSentences.isNotEmpty) {
        keptParagraphs.add(keptSentences.join(' '));
      }
    }

    return keptParagraphs.join('\n\n').trim();
  }

  /// Supprime les phrases répétées à l'intérieur d'un même texte généré.
  String _deduplicateInternal(String text) {
    return _deduplicateAgainstExisting(text, const []);
  }

  /// Découpe le chapitre en paragraphes propres, en isolant chaque tag [IMAGE:...] sur sa propre entrée.
  List<String> _splitChapterParagraphs(String content) {
    if (content.trim().isEmpty) return [];
    final separated = content.replaceAllMapped(
      _kImageTagRegex,
      (m) => '\n\n${m.group(0)!}\n\n',
    );
    return separated
        .split(RegExp(r'\n\s*\n'))
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty)
        .toList();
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

  /// Récupère séparément les éléments NON ENCORE UTILISÉS (`newElements` + `newRefs`)
  /// et les éléments DÉJÀ UTILISÉS (`usedElements`, utiles si l'utilisateur veut s'en inspirer).
  Future<_FetchResult> _fetchElements({
    required Set<String>? effectiveKeys,
    required bool includeUsedForInspiration,
  }) async {
    if (_user == null) {
      return const _FetchResult(newElements: [], usedElements: [], newRefs: []);
    }

    final newElements = <Map<String, dynamic>>[];
    final usedElements = <Map<String, dynamic>>[];
    final coveredDayKeys = <String>{};

    final themesRef = _db
        .collection('users')
        .doc(_user!.uid)
        .collection('themes_biographiques');
    final themeDocs = (await themesRef.get()).docs;

    for (final themeDoc in themeDocs) {
      final themeData = themeDoc.data();
      final themeNom = themeData['nom'] ?? themeDoc.id;
      final stSnap = await themeDoc.reference.collection('sous_themes').get();

      for (final stDoc in stSnap.docs) {
        final stNom = stDoc.data()['nom'] ?? stDoc.id;
        final stKey = '${themeDoc.id}||${stDoc.id}';
        if (effectiveKeys != null && !effectiveKeys.contains(stKey)) continue;

        final extraitsSnap = await stDoc.reference.collection('extraits').get();
        final sortedExtraitDocs = extraitsSnap.docs.toList()
          ..sort((a, b) {
            final da =
                (a.data()['date'] is Timestamp)
                    ? (a.data()['date'] as Timestamp).toDate()
                    : DateTime(1970);
            final db =
                (b.data()['date'] is Timestamp)
                    ? (b.data()['date'] as Timestamp).toDate()
                    : DateTime(1970);
            return db.compareTo(da);
          });

        int addedForSub = 0;
        for (final doc in sortedExtraitDocs) {
          if (addedForSub >= 15) break;
          final data = doc.data();
          final text = (data['texte'] as String? ?? '').trim();
          if (text.isEmpty) continue;

          final date =
              (data['date'] is Timestamp)
                  ? (data['date'] as Timestamp).toDate()
                  : DateTime.now();
          coveredDayKeys.add('${date.year}-${date.month}-${date.day}');

          final bool isAlreadyUsed =
              data.containsKey('lastAnalyzedAutobiographie') &&
              data['lastAnalyzedAutobiographie'] != null;

          final entry = {
            'texte': text,
            'label': '$themeNom — $stNom',
            'date': date,
            'ref': doc.reference,
          };

          if (!isAlreadyUsed) {
            newElements.add(entry);
            addedForSub++;
          } else if (includeUsedForInspiration) {
            usedElements.add(entry);
            addedForSub++;
          }
        }
      }
    }

    // Souvenirs + Journées non classifiées lorsque tous les thèmes sont sélectionnés
    if (effectiveKeys == null) {
      // 1. Souvenirs (avec suivi réel de lastAnalyzedAutobiographie)
      try {
        final souvenirSnap =
            await _db
                .collection('souvenirs')
                .where('userId', isEqualTo: _user!.uid)
                .get();
        for (final doc in souvenirSnap.docs) {
          final data = doc.data();
          final text = (data['texte'] as String? ?? '').trim();
          if (text.isEmpty) continue;

          final qualLabel = data['qualite']?.toString() ?? 'Souvenir';
          final date =
              (data['date'] is Timestamp)
                  ? (data['date'] as Timestamp).toDate()
                  : DateTime.now();
          final bool isAlreadyUsed =
              data.containsKey('lastAnalyzedAutobiographie') &&
              data['lastAnalyzedAutobiographie'] != null;

          final entry = {
            'texte': text,
            'label': 'Souvenir ($qualLabel)',
            'date': date,
            'ref': doc.reference,
          };

          if (!isAlreadyUsed) {
            newElements.add(entry);
          } else if (includeUsedForInspiration) {
            usedElements.add(entry);
          }
        }
      } catch (e) {
        debugPrint('[AUTOBIO] Erreur souvenirs: $e');
      }

      // 2. Journées non couvertes par un extrait biographique
      try {
        final journeeSnap =
            await _db
                .collection('journees')
                .where('userId', isEqualTo: _user!.uid)
                .get();
        for (final doc in journeeSnap.docs) {
          final data = doc.data();
          final text =
              (data['texte1'] ?? data['texte'] ?? '').toString().trim();
          if (text.isEmpty) continue;

          final date =
              (data['date'] is Timestamp)
                  ? (data['date'] as Timestamp).toDate()
                  : DateTime.now();
          final dayKey = '${date.year}-${date.month}-${date.day}';
          // Si déjà couverte par un extrait biographique du même jour, on évite le doublon
          if (coveredDayKeys.contains(dayKey)) continue;

          final bool isAlreadyUsed =
              data.containsKey('lastAnalyzedAutobiographie') &&
              data['lastAnalyzedAutobiographie'] != null;

          final entry = {
            'texte': text,
            'label': 'Journée',
            'date': date,
            'ref': doc.reference,
          };

          if (!isAlreadyUsed) {
            newElements.add(entry);
          } else if (includeUsedForInspiration) {
            usedElements.add(entry);
          }
        }
      } catch (e) {
        debugPrint('[AUTOBIO] Erreur journées: $e');
      }
    }

    newElements.sort(
      (a, b) => (a['date'] as DateTime).compareTo(b['date'] as DateTime),
    );
    usedElements.sort(
      (a, b) => (a['date'] as DateTime).compareTo(b['date'] as DateTime),
    );

    final safeNew =
        newElements.length > 45
            ? newElements.sublist(newElements.length - 45)
            : newElements;
    final safeUsed =
        usedElements.length > 20
            ? usedElements.sublist(usedElements.length - 20)
            : usedElements;

    final safeNewRefs =
        safeNew.map((e) => e['ref']).whereType<DocumentReference>().toList();

    return _FetchResult(
      newElements: safeNew,
      usedElements: safeUsed,
      newRefs: safeNewRefs,
    );
  }

  /// Formatage SANS crochets [...] pour éviter que l'IA n'en recopie dans le récit.
  String _formatElementsForPrompt(List<Map<String, dynamic>> elements) {
    return elements
        .map((e) {
          final dateStr = DateFormat(
            'dd/MM/yyyy',
          ).format(e['date'] as DateTime);
          return '- Date : $dateStr | Thème : ${e['label']} | Récit : ${e['texte']}';
        })
        .join('\n');
  }

  // --- ACTIONS IA : GÉNÉRATION, COMPLÉTION CHIRURGICALE, RÉÉCRITURE ---

  Future<void> _generateChapter({
    required int chapterNumber,
    required _ContentMode mode,
    required Set<String> sousThemeKeys,
    required String customPrompt,
    required bool isUpdate,
    required bool onlyUnused,
  }) async {
    if (_user == null || _isAnyAiBusy) return;
    setState(() => _generatingChapter = chapterNumber);

    try {
      final effectiveKeys = await _resolveEffectiveKeys(
        mode: mode,
        sousThemeKeys: sousThemeKeys,
        customPrompt: customPrompt,
      );
      final fetch = await _fetchElements(
        effectiveKeys: effectiveKeys,
        includeUsedForInspiration: !onlyUnused,
      );

      final hasNew = fetch.newElements.isNotEmpty;
      final hasUsed = fetch.usedElements.isNotEmpty;

      if (!hasNew && !hasUsed && customPrompt.trim().isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                onlyUnused
                    ? 'Aucune nouvelle journée ou souvenir non utilisé. Décochez "Uniquement les récits non utilisés" ou ajoutez une consigne.'
                    : (AppLocalizations.of(
                          context,
                        )?.addContentBeforeGenerating ??
                        'Ajoutez d\'abord des journées ou souvenirs (ou une consigne) avant de générer ce chapitre.'),
              ),
              backgroundColor: Colors.orange,
            ),
          );
        }
        return;
      }

      final formattedNew = _formatElementsForPrompt(fetch.newElements);
      final formattedUsed = _formatElementsForPrompt(fetch.usedElements);
      final existing =
          isUpdate
              ? (_chaptersData[chapterNumber]?['content'] as String?)
              : null;
      final previousContent =
          _chaptersData[chapterNumber - 1]?['content'] as String? ?? '';
      final maxPromptChars = _isVip ? 60000 : 22000;

      String buildPrompt(
        String prev,
        String newElem,
        String usedElem,
        String? ex,
      ) => '''
Tu es un écrivain biographe talentueux de langue maternelle FRANÇAISE.
Rédige le Chapitre $chapterNumber de mon autobiographie en français, à la première personne ("je"), en prose narrative fluide et naturelle.

RÈGLES STRICTES :
- N'utilise JAMAIS de crochets [...] ni de balises markdown, ni de titre de chapitre, ni de dates entre crochets.
- Ne répète JAMAIS deux fois la même phrase, la même anecdote ou la même idée.
- Si une version actuelle est fournie : intègre les nouveaux événements aux endroits les plus cohérents (début, milieu ou fin), supprime les redondances, améliore les transitions, et préserve exactement les balises [IMAGE:https://...] si elles existent.
- N'invente pas de faits majeurs absents des récits.

${newElem.isNotEmpty ? "NOUVEAUX ÉLÉMENTS DE VIE À INTÉGRER :\n$newElem\n" : ""}
${usedElem.isNotEmpty ? "ÉLÉMENTS DÉJÀ UTILISÉS (pour contexte et inspiration uniquement, ne pas dupliquer) :\n$usedElem\n" : ""}
CONTEXTE DU CHAPITRE PRÉCÉDENT (Chapitre ${chapterNumber - 1}) :
${prev.isEmpty ? "Premier chapitre." : prev}
${ex != null && ex.isNotEmpty ? "\nVERSION ACTUELLE DU CHAPITRE À RÉVISER ET ENRICHIR :\n$ex" : ""}
${customPrompt.isNotEmpty ? "\nCONSIGNE SPÉCIFIQUE :\n$customPrompt" : ""}
''';

      String safePrev =
          previousContent.length > 6000
              ? previousContent.substring(previousContent.length - 6000)
              : previousContent;
      String safeNew = formattedNew;
      String safeUsed = formattedUsed;
      String prompt = buildPrompt(safePrev, safeNew, safeUsed, existing);

      if (prompt.length > maxPromptChars) {
        safeUsed = '';
        prompt = buildPrompt(safePrev, safeNew, safeUsed, existing);
      }
      if (prompt.length > maxPromptChars) {
        final excess = prompt.length - maxPromptChars;
        if (safeNew.length > excess + 500) {
          safeNew = safeNew.substring(0, safeNew.length - excess - 100);
        } else {
          safePrev = '';
        }
        prompt = buildPrompt(safePrev, safeNew, safeUsed, existing);
      }

      final rawResult = await AiService.generateCompletion(
        actionType: 'autobiographie',
        maxTokens: 2800,
        deferCooldown: true,
        messages: [
          {'role': 'user', 'content': prompt},
        ],
      );

      final cleaned = _deduplicateInternal(_sanitizeAiText(rawResult));
      if (cleaned.isEmpty) {
        throw Exception(
          mounted
              ? (AppLocalizations.of(context)?.aiEmptyResponse ??
                  "La réponse générée par l'IA est vide.")
              : "La réponse générée par l'IA est vide.",
        );
      }

      if (!isUpdate && !_isVip) {
        await AiService.confirmAutobiographyUpdate();
        await _loadVipData();
      }

      // Si le chapitre existe déjà : afficher le Diff pour validation avant d'écraser !
      if (isUpdate && existing != null && existing.trim().isNotEmpty) {
        // S'assurer qu'aucune balise [IMAGE:...] existante n'a été perdue
        var finalContent = cleaned;
        for (final match in _kImageTagRegex.allMatches(existing)) {
          final imgTag = match.group(0)!;
          if (!finalContent.contains(imgTag)) {
            finalContent = '$finalContent\n\n$imgTag';
          }
        }

        if (mounted) {
          setState(() {
            _pendingDiffs[chapterNumber] = _ChapterDiff(
              originalContent: existing,
              newContent: finalContent,
              usedRefs: fetch.newRefs,
              themesUsed: effectiveKeys?.toList() ?? ['all'],
            );
          });
        }
        return;
      }

      // Création d'un tout nouveau chapitre : sauvegarde directe
      await _db
          .collection('users')
          .doc(_user!.uid)
          .collection('chapters')
          .doc('chapter_$chapterNumber')
          .set({
            'number': chapterNumber,
            'content': cleaned,
            'themesUsed': effectiveKeys?.toList() ?? ['all'],
            'lastUpdated': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));

      await _markRefsAsAnalyzed(fetch.newRefs);
      if (!_isVip) await _loadVipData();
      await Future.wait([_loadChapters(), _checkThemesForUpdates()]);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${AppLocalizations.of(context)?.chapterTitle ?? 'Chapitre'} $chapterNumber ${AppLocalizations.of(context)?.chapterGeneratedSuccess ?? 'rédigé avec succès !'}',
            ),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      debugPrint('[AUTOBIO] Erreur génération : $e');
      if (mounted) {
        final errText = e
            .toString()
            .replaceAll('Exception: ', '')
            .replaceAll('FirebaseFunctionsException: ', '');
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

  /// Complétion intelligente : l'IA choisit les emplacements les plus cohérents
  /// (début, milieu ou fin), peut supprimer des passages redondants, reformuler des
  /// paragraphes pour les transitions, et ne duplique jamais le texte existant.
  Future<void> _completeChapter({
    required int chapterNumber,
    required _ContentMode mode,
    required Set<String> sousThemeKeys,
    required String customPrompt,
    required bool onlyUnused,
  }) async {
    if (_user == null || _isAnyAiBusy) return;
    setState(() => _completingChapter = chapterNumber);

    try {
      final existingContent =
          _chaptersData[chapterNumber]?['content'] as String? ?? '';
      final effectiveKeys = await _resolveEffectiveKeys(
        mode: mode,
        sousThemeKeys: sousThemeKeys,
        customPrompt: customPrompt,
      );
      final fetch = await _fetchElements(
        effectiveKeys: effectiveKeys,
        includeUsedForInspiration: !onlyUnused,
      );

      if (fetch.newElements.isEmpty &&
          fetch.usedElements.isEmpty &&
          customPrompt.trim().isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                onlyUnused
                    ? 'Aucune nouvelle journée ou souvenir non utilisé pour compléter ce chapitre. Décochez "Uniquement les récits non utilisés" pour vous inspirer d\'anciens récits, ou écrivez une consigne.'
                    : 'Aucun contenu disponible pour compléter ce chapitre.',
              ),
              backgroundColor: Colors.orange,
            ),
          );
        }
        return;
      }

      final paragraphs = _splitChapterParagraphs(existingContent);
      final numberedChapter = StringBuffer();
      for (var i = 0; i < paragraphs.length; i++) {
        final p = paragraphs[i];
        if (_kImageTagRegex.hasMatch(p)) {
          numberedChapter.writeln('P$i (IMAGE - NE PAS TOUCHER): $p');
        } else {
          numberedChapter.writeln('P$i: $p');
        }
      }

      final formattedNew = _formatElementsForPrompt(fetch.newElements);
      final formattedUsed = _formatElementsForPrompt(fetch.usedElements);

      final prompt = '''
Tu es un écrivain biographe éditeur expert en FRANÇAIS (première personne "je").
Voici les paragraphes numérotés (P0 à P${paragraphs.isEmpty ? 0 : paragraphs.length - 1}) du Chapitre $chapterNumber actuel :
"""
${numberedChapter.toString().trim()}
"""

${formattedNew.isNotEmpty ? "NOUVEAUX ÉLÉMENTS NON ENCORE UTILISÉS À INTÉGRER :\n$formattedNew\n" : ""}
${formattedUsed.isNotEmpty ? "ANCIENS ÉLÉMENTS (uniquement pour inspiration/contexte — ne répète JAMAIS ce qui est déjà écrit dans le chapitre) :\n$formattedUsed\n" : ""}
${customPrompt.isNotEmpty ? "CONSIGNE DE L'AUTEUR :\n$customPrompt\n" : ""}

MISSION :
Améliore et complète ce chapitre de façon chirurgicale et parfaitement cohérente :
1. Choisis L'ENDROIT LE PLUS COHÉRENT (chronologiquement ou thématiquement : début, milieu ou fin — PAS automatiquement à la fin) pour chaque ajout.
2. Tu PEUX et DOIS :
   - "insert_before" (insérer un nouveau paragraphe AVANT P{index}),
   - "insert_after" (insérer un nouveau paragraphe APRÈS P{index}),
   - "replace" (réécrire/enrichir le paragraphe P{index} pour intégrer un détail ou corriger une redondance/transition),
   - "delete" (supprimer le paragraphe P{index} s'il est redondant, contradictoire ou demandé par la consigne).
3. RÈGLES ABSOLUES :
   - Ne répète JAMAIS une phrase, un événement ou une idée déjà présente dans le chapitre.
   - Ne modifie et ne supprime JAMAIS un paragraphe marqué IMAGE.
   - N'écris JAMAIS de crochets [...], de balises, de titres ou de numéros P0/P1 dans le champ "text".
   - Rédige en français fluide à la première personne ("je").

RÉPONDS STRICTEMENT AVEC DU JSON VALIDE SANS AUCUN TEXTE AUTOUR :
{
  "operations": [
    {"type": "insert_after", "paragraphIndex": 0, "text": "..."},
    {"type": "replace", "paragraphIndex": 2, "text": "..."},
    {"type": "delete", "paragraphIndex": 3}
  ]
}
''';

      final raw =
          (await AiService.generateCompletion(
            actionType: 'autobiographie',
            maxTokens: 2500,
            temperature: 0.45,
            deferCooldown: true,
            messages: [
              {
                'role': 'system',
                'content':
                    'Tu es un éditeur littéraire biographe. Tu réponds UNIQUEMENT avec du JSON valide respectant le schéma {"operations": [...]}. Aucun texte avant ou après le JSON.',
              },
              {'role': 'user', 'content': prompt},
            ],
          )).trim();

      if (raw.isEmpty) {
        throw Exception("Réponse vide de l'IA.");
      }

      final existingNormSentences =
          paragraphs
              .where((p) => !_kImageTagRegex.hasMatch(p))
              .expand(_splitSentences)
              .map(_normalizeForCompare)
              .where((s) => s.length >= 18)
              .toList();

      String newContent = '';
      Map<String, dynamic>? parsedJson;

      try {
        final cleanedRaw =
            raw
                .replaceAll(
                  RegExp(r'<think>[\s\S]*?<\/think>', dotAll: true),
                  '',
                )
                .replaceAll(RegExp(r'^```(?:json)?\s*', multiLine: true), '')
                .replaceAll(RegExp(r'\s*```$', multiLine: true), '')
                .trim();
        final match = RegExp(
          r'\{[\s\S]*\}',
          dotAll: true,
        ).firstMatch(cleanedRaw);
        if (match != null) {
          parsedJson = jsonDecode(match.group(0)!) as Map<String, dynamic>;
        }
      } catch (e) {
        debugPrint('[AUTOBIO] Parse JSON _completeChapter fallback: $e');
      }

      if (parsedJson != null && parsedJson['operations'] is List) {
        final ops = parsedJson['operations'] as List;
        final before = <int, List<String>>{};
        final after = <int, List<String>>{};
        final replacements = <int, String>{};
        final deleted = <int>{};
        final appendEnd = <String>[];

        for (final op in ops) {
          if (op is! Map) continue;
          final type = (op['type']?.toString() ?? '').trim().toLowerCase();
          final idxRaw = op['paragraphIndex'];
          final int idx =
              idxRaw is int
                  ? idxRaw
                  : int.tryParse(idxRaw?.toString() ?? '') ?? paragraphs.length;
          final rawText = op['text']?.toString() ?? '';
          final cleanedOpText = _sanitizeAiText(rawText);

          final bool isValidIndex = idx >= 0 && idx < paragraphs.length;
          final bool isImageParagraph =
              isValidIndex && _kImageTagRegex.hasMatch(paragraphs[idx]);

          switch (type) {
            case 'delete':
              if (isValidIndex && !isImageParagraph) {
                deleted.add(idx);
                final removedNorms =
                    _splitSentences(
                      paragraphs[idx],
                    ).map(_normalizeForCompare).toSet();
                existingNormSentences.removeWhere(removedNorms.contains);
              }
              break;

            case 'replace':
              if (isValidIndex &&
                  !isImageParagraph &&
                  cleanedOpText.isNotEmpty) {
                // Pour un replace, on dédoublonne contre les AUTRES paragraphes (pas contre le paragraphe lui-même)
                final otherNormSentences = <String>[];
                for (var j = 0; j < paragraphs.length; j++) {
                  if (j == idx || _kImageTagRegex.hasMatch(paragraphs[j])) {
                    continue;
                  }
                  otherNormSentences.addAll(
                    _splitSentences(
                      paragraphs[j],
                    ).map(_normalizeForCompare).where((s) => s.length >= 18),
                  );
                }
                final deduped = _deduplicateAgainstExisting(
                  cleanedOpText,
                  otherNormSentences,
                );
                if (deduped.isNotEmpty) {
                  final oldNorms =
                      _splitSentences(
                        paragraphs[idx],
                      ).map(_normalizeForCompare).toSet();
                  existingNormSentences.removeWhere(oldNorms.contains);
                  existingNormSentences.addAll(
                    _splitSentences(
                      deduped,
                    ).map(_normalizeForCompare).where((s) => s.length >= 18),
                  );
                  replacements[idx] = deduped;
                }
              }
              break;

            case 'insert_before':
              if (cleanedOpText.isNotEmpty) {
                final deduped = _deduplicateAgainstExisting(
                  cleanedOpText,
                  existingNormSentences,
                );
                if (deduped.isNotEmpty) {
                  if (isValidIndex) {
                    before.putIfAbsent(idx, () => []).add(deduped);
                  } else {
                    appendEnd.add(deduped);
                  }
                  existingNormSentences.addAll(
                    _splitSentences(
                      deduped,
                    ).map(_normalizeForCompare).where((s) => s.length >= 18),
                  );
                }
              }
              break;

            case 'insert_after':
            case 'append':
              if (cleanedOpText.isNotEmpty) {
                final deduped = _deduplicateAgainstExisting(
                  cleanedOpText,
                  existingNormSentences,
                );
                if (deduped.isNotEmpty) {
                  if (type == 'insert_after' && isValidIndex) {
                    after.putIfAbsent(idx, () => []).add(deduped);
                  } else {
                    appendEnd.add(deduped);
                  }
                  existingNormSentences.addAll(
                    _splitSentences(
                      deduped,
                    ).map(_normalizeForCompare).where((s) => s.length >= 18),
                  );
                }
              }
              break;
          }
        }

        final rebuilt = <String>[];
        for (var i = 0; i < paragraphs.length; i++) {
          if (before.containsKey(i)) {
            rebuilt.addAll(before[i]!);
          }
          if (!deleted.contains(i)) {
            rebuilt.add(replacements[i] ?? paragraphs[i]);
          }
          if (after.containsKey(i)) {
            rebuilt.addAll(after[i]!);
          }
        }
        rebuilt.addAll(appendEnd);

        newContent = rebuilt.join('\n\n').trim();
      } else {
        // Fallback si l'IA n'a pas renvoyé du JSON valide
        final fallbackClean = _deduplicateAgainstExisting(
          _sanitizeAiText(raw),
          existingNormSentences,
        );
        newContent =
            fallbackClean.isEmpty
                ? existingContent
                : (existingContent.trim().isEmpty
                    ? fallbackClean
                    : '${existingContent.trim()}\n\n$fallbackClean');
      }

      if (newContent.trim() == existingContent.trim()) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Aucune nouvelle modification pertinente détectée (ces éléments semblent déjà présents dans le chapitre).',
              ),
              backgroundColor: Colors.orange,
            ),
          );
        }
        return;
      }

      if (!mounted) return;
      setState(() {
        _pendingDiffs[chapterNumber] = _ChapterDiff(
          originalContent: existingContent,
          newContent: newContent,
          usedRefs: fetch.newRefs,
        );
      });
    } catch (e) {
      debugPrint('[AUTOBIO] Erreur complétion : $e');
      if (mounted) {
        final errText = e
            .toString()
            .replaceAll('Exception: ', '')
            .replaceAll('FirebaseFunctionsException: ', '');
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
    required bool onlyUnused,
  }) async {
    if (_user == null || _isAnyAiBusy) return;
    setState(() => _rewritingChapter = chapterNumber);

    try {
      final existingContent =
          _chaptersData[chapterNumber]?['content'] as String? ?? '';
      final rawIdx = existingContent.indexOf(selectedText);
      if (rawIdx == -1) return;

      final effectiveKeys = await _resolveEffectiveKeys(
        mode: mode,
        sousThemeKeys: sousThemeKeys,
        customPrompt: customPrompt,
      );
      final fetch = await _fetchElements(
        effectiveKeys: effectiveKeys,
        includeUsedForInspiration: !onlyUnused,
      );
      final allElems = [...fetch.newElements, ...fetch.usedElements];
      final elemCtx =
          allElems.isNotEmpty
              ? '\nÉléments de contexte :\n${_formatElementsForPrompt(allElems)}'
              : '';

      final ctxStart = (rawIdx - 350).clamp(0, existingContent.length);
      final ctxEnd = (rawIdx + selectedText.length + 350).clamp(
        0,
        existingContent.length,
      );
      final ctxBefore = existingContent.substring(ctxStart, rawIdx).trim();
      final ctxAfter =
          existingContent
              .substring(rawIdx + selectedText.length, ctxEnd)
              .trim();

      const systemMsg =
          'Tu es un écrivain biographe. Réécris et améliore UNIQUEMENT le passage indiqué à la 1ère personne ("je") en français. Texte narratif pur, SANS crochets [...], SANS guillemets autour de la réponse, et SANS répéter les phrases du contexte avant ou après.';
      final userMsg =
          'Réécris ce passage de manière fluide et cohérente :\n"$selectedText"\n\nContexte avant (ne pas répéter) :\n$ctxBefore\n\nContexte après (ne pas répéter) :\n$ctxAfter\n${customPrompt.isNotEmpty ? "Consigne : $customPrompt" : ""}$elemCtx';

      final rawReplacement =
          (await AiService.generateCompletion(
            actionType: 'autobiographie',
            maxTokens: 1500,
            temperature: 0.65,
            deferCooldown: true,
            messages: [
              {'role': 'system', 'content': systemMsg},
              {'role': 'user', 'content': userMsg},
            ],
          )).trim();

      var replacement =
          _sanitizeAiText(
            rawReplacement,
          ).replaceAll(RegExp(r'^["«]\s*|\s*["»]$'), '').trim();

      // Dédoublonner par rapport au contexte avant/après
      final neighborSentences =
          [
            ..._splitSentences(ctxBefore),
            ..._splitSentences(ctxAfter),
          ].map(_normalizeForCompare).where((s) => s.length >= 18).toList();
      replacement = _deduplicateAgainstExisting(replacement, neighborSentences);

      if (replacement.isEmpty) throw Exception("Réponse vide de l'IA.");

      final newContent =
          existingContent.substring(0, rawIdx) +
          replacement +
          existingContent.substring(rawIdx + selectedText.length);

      if (!mounted) return;
      setState(() {
        _pendingDiffs[chapterNumber] = _ChapterDiff(
          originalContent: existingContent,
          newContent: newContent,
          usedRefs: fetch.newRefs,
        );
        _selectedTextByChapter.remove(chapterNumber);
      });
    } catch (e) {
      debugPrint('[AUTOBIO] Erreur réécriture : $e');
      if (mounted) {
        final errText = e
            .toString()
            .replaceAll('Exception: ', '')
            .replaceAll('FirebaseFunctionsException: ', '');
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

  Future<void> _markRefsAsAnalyzed(List<DocumentReference> refs) async {
    if (refs.isEmpty) return;
    final uniqueRefs = {for (final r in refs) r.path: r}.values.toList();
    for (var i = 0; i < uniqueRefs.length; i += 450) {
      final chunk = uniqueRefs.skip(i).take(450);
      final batch = _db.batch();
      for (final ref in chunk) {
        batch.set(ref, {
          'lastAnalyzedAutobiographie': Timestamp.now(),
        }, SetOptions(merge: true));
      }
      await batch.commit();
    }
  }

  Future<void> _acceptDiff(int chapterNumber) async {
    final diff = _pendingDiffs[chapterNumber];
    if (diff == null ||
        _user == null ||
        _acceptingDiffs.contains(chapterNumber)) {
      return;
    }
    _acceptingDiffs.add(chapterNumber);
    try {
      final updatePayload = <String, dynamic>{
        'number': chapterNumber,
        'content': diff.newContent,
        'lastUpdated': FieldValue.serverTimestamp(),
      };
      if (diff.themesUsed != null) {
        updatePayload['themesUsed'] = diff.themesUsed;
      }

      if (!_isVip) {
        await AiService.confirmAutobiographyUpdate();
        await _loadVipData();
      }

      await _db
          .collection('users')
          .doc(_user!.uid)
          .collection('chapters')
          .doc('chapter_$chapterNumber')
          .set(updatePayload, SetOptions(merge: true));

      if (diff.usedRefs.isNotEmpty) {
        try {
          await _markRefsAsAnalyzed(diff.usedRefs);
          await _checkThemesForUpdates();
        } catch (e) {
          debugPrint('[AUTOBIO] Erreur marquage références: $e');
        }
      }

      if (mounted) {
        setState(() {
          _chaptersData[chapterNumber] = {
            ...(_chaptersData[chapterNumber] ?? {}),
            'number': chapterNumber,
            'content': diff.newContent,
            if (diff.themesUsed != null) 'themesUsed': diff.themesUsed,
          };
          _pendingDiffs.remove(chapterNumber);
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context)?.diffAcceptedSuccess ??
                  'Modification acceptée !',
            ),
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
    } finally {
      _acceptingDiffs.remove(chapterNumber);
    }
  }

  void _rejectDiff(int chapterNumber) {
    setState(() => _pendingDiffs.remove(chapterNumber));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Modification refusée.'),
        backgroundColor: Colors.orange,
      ),
    );
  }

  // --- MOTEUR DE DIFF LCS (PARAGRAPHES + PHRASES) ---

  List<_DiffSegment> _computeLcsDiff(
    List<String> oldList,
    List<String> newList,
  ) {
    final m = oldList.length;
    final n = newList.length;
    final dp = List.generate(m + 1, (_) => List<int>.filled(n + 1, 0));

    for (var i = m - 1; i >= 0; i--) {
      for (var j = n - 1; j >= 0; j--) {
        if (oldList[i] == newList[j]) {
          dp[i][j] = dp[i + 1][j + 1] + 1;
        } else {
          dp[i][j] = dp[i + 1][j] >= dp[i][j + 1] ? dp[i + 1][j] : dp[i][j + 1];
        }
      }
    }

    final result = <_DiffSegment>[];
    var i = 0;
    var j = 0;
    while (i < m && j < n) {
      if (oldList[i] == newList[j]) {
        result.add(_DiffSegment(oldList[i], _DiffKind.unchanged));
        i++;
        j++;
      } else if (dp[i + 1][j] >= dp[i][j + 1]) {
        result.add(_DiffSegment(oldList[i], _DiffKind.deleted));
        i++;
      } else {
        result.add(_DiffSegment(newList[j], _DiffKind.added));
        j++;
      }
    }
    while (i < m) {
      result.add(_DiffSegment(oldList[i++], _DiffKind.deleted));
    }
    while (j < n) {
      result.add(_DiffSegment(newList[j++], _DiffKind.added));
    }
    return result;
  }

  List<_DiffSegment> _buildChapterDiffSegments(
    String original,
    String revised,
  ) {
    final oldParas = _splitChapterParagraphs(original);
    final newParas = _splitChapterParagraphs(revised);
    final paraDiff = _computeLcsDiff(oldParas, newParas);

    final segments = <_DiffSegment>[];
    var idx = 0;
    while (idx < paraDiff.length) {
      final current = paraDiff[idx];

      // Si un paragraphe supprimé est immédiatement suivi d'un paragraphe ajouté,
      // on fait un sous-diff au niveau des phrases pour un rendu ultra précis.
      if (current.kind == _DiffKind.deleted &&
          idx + 1 < paraDiff.length &&
          paraDiff[idx + 1].kind == _DiffKind.added &&
          !_kImageTagRegex.hasMatch(current.text) &&
          !_kImageTagRegex.hasMatch(paraDiff[idx + 1].text)) {
        final next = paraDiff[idx + 1];
        final oldSents = _splitSentences(current.text);
        final newSents = _splitSentences(next.text);
        final sentDiff = _computeLcsDiff(oldSents, newSents);

        for (var k = 0; k < sentDiff.length; k++) {
          final seg = sentDiff[k];
          final suffix = k < sentDiff.length - 1 ? ' ' : '\n\n';
          segments.add(_DiffSegment('${seg.text}$suffix', seg.kind));
        }
        idx += 2;
      } else {
        segments.add(_DiffSegment('${current.text}\n\n', current.kind));
        idx++;
      }
    }
    return segments;
  }

  void _openThemeDialog(int chapterNumber, {String? selectedText}) {
    if (!_canUpdate) {
      final daysLeft =
          _lastAutobioUpdate != null
              ? _kNonVipAutobiographyCooldownDays -
                  DateTime.now().difference(_lastAutobioUpdate!).inDays
              : _kNonVipAutobiographyCooldownDays;
      showDialog(
        context: context,
        builder:
            (ctx) => AlertDialog(
              title: Row(
                children: [
                  const Icon(Icons.timer, color: Colors.orange),
                  const SizedBox(width: 8),
                  Text(
                    AppLocalizations.of(context)?.cooldownInProgress ??
                        "Période d'attente en cours",
                  ),
                ],
              ),
              content: Text(
                "${AppLocalizations.of(context)?.cooldownExplanation ?? 'Veuillez patienter avant une nouvelle génération.'}\n\n$daysLeft j",
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: Text(
                    AppLocalizations.of(context)?.cancel ?? "Attendre",
                  ),
                ),
                ElevatedButton(
                  onPressed: () {
                    Navigator.pop(ctx);
                    showVipPromotionPopup(
                      context,
                      AppLocalizations.of(context)?.unlimitedAutobiography ??
                          "Autobiographie illimitée",
                    );
                  },
                  child: Text(
                    AppLocalizations.of(context)?.becomeVip ?? "Devenir VIP",
                  ),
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
                  required onlyUnused,
                }) => _generateChapter(
                  chapterNumber: chapterNumber,
                  mode: mode,
                  sousThemeKeys: sousThemeKeys,
                  customPrompt: customPrompt,
                  isUpdate: isUpdate,
                  onlyUnused: onlyUnused,
                ),
            onComplete:
                ({
                  required mode,
                  required sousThemeKeys,
                  required customPrompt,
                  required onlyUnused,
                }) => _completeChapter(
                  chapterNumber: chapterNumber,
                  mode: mode,
                  sousThemeKeys: sousThemeKeys,
                  customPrompt: customPrompt,
                  onlyUnused: onlyUnused,
                ),
            onRewrite:
                ({
                  required selectedText,
                  required mode,
                  required sousThemeKeys,
                  required customPrompt,
                  required onlyUnused,
                }) => _rewriteSelection(
                  chapterNumber: chapterNumber,
                  selectedText: selectedText,
                  mode: mode,
                  sousThemeKeys: sousThemeKeys,
                  customPrompt: customPrompt,
                  onlyUnused: onlyUnused,
                ),
          ),
    );
  }

  // --- GESTION DES IMAGES & ÉDITION MANUELLE ---

  Future<void> _pickAndUploadImage(int chapterNumber) async {
    final picker = ImagePicker();
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder:
          (ctx) => SafeArea(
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

    bool loaderOpen = true;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder:
          (_) => const PopScope(
            canPop: false,
            child: Center(child: CircularProgressIndicator()),
          ),
    ).whenComplete(() => loaderOpen = false);

    try {
      final bytes = await file.readAsBytes();
      final ref = FirebaseStorage.instance.ref().child(
        'autobio_images/${_user!.uid}/${DateTime.now().millisecondsSinceEpoch}.jpg',
      );
      await ref.putData(bytes, SettableMetadata(contentType: 'image/jpeg'));
      final url = await ref.getDownloadURL();
      if (mounted && loaderOpen) {
        loaderOpen = false;
        Navigator.pop(context);
      }
      if (mounted) _insertImageTagInText(chapterNumber, url);
    } catch (e) {
      if (mounted) {
        if (loaderOpen) {
          loaderOpen = false;
          Navigator.pop(context);
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erreur lors de l\'envoi de l\'image : $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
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
    final Set<String> urlSet = {};
    try {
      final jSnap =
          await _db
              .collection('journees')
              .where('userId', isEqualTo: _user!.uid)
              .get();
      for (final doc in jSnap.docs) {
        final urls = doc.data()['photoUrls'];
        if (urls is List) {
          for (final u in urls) {
            if (u is String && u.trim().isNotEmpty) urlSet.add(u.trim());
          }
        }
      }
      final sSnap =
          await _db
              .collection('souvenirs')
              .where('userId', isEqualTo: _user!.uid)
              .get();
      for (final doc in sSnap.docs) {
        final urls = doc.data()['photoUrls'];
        if (urls is List) {
          for (final u in urls) {
            if (u is String && u.trim().isNotEmpty) urlSet.add(u.trim());
          }
        }
      }
    } catch (e) {
      debugPrint('[AUTOBIO] Erreur chargement photos: $e');
    }
    final List<String> allUrls = urlSet.toList();

    if (!mounted) return;
    if (allUrls.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context)?.noPhotosFoundInPosts ??
                'Aucune photo trouvée dans vos publications.',
          ),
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
                        child: Image.network(
                          allUrls[i],
                          fit: BoxFit.cover,
                          loadingBuilder:
                              (_, child, progress) =>
                                  progress == null
                                      ? child
                                      : const Center(
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      ),
                          errorBuilder:
                              (_, __, ___) => const Center(
                                child: Icon(
                                  Icons.broken_image_outlined,
                                  color: Colors.grey,
                                ),
                              ),
                        ),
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
        SnackBar(
          content: Text(
            AppLocalizations.of(context)?.noChaptersToExport ??
                'Aucun chapitre rédigé à exporter.',
          ),
        ),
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
                  title: Text(
                    AppLocalizations.of(context)?.exportPdfOption ??
                        'Format PDF (Imprimable / Livre)',
                  ),
                  subtitle: const Text('Mise en page livre avec page de garde'),
                  onTap: () async {
                    Navigator.pop(ctx);
                    try {
                      await ExportService.exportToPdf(
                        authorName: _authorName,
                        chapters: chaptersList,
                      );
                    } catch (e) {
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Erreur export PDF : $e'),
                            backgroundColor: Colors.red,
                          ),
                        );
                      }
                    }
                  },
                ),
                ListTile(
                  leading: Icon(
                    Icons.description_rounded,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  title: Text(
                    AppLocalizations.of(context)?.exportDocxOption ??
                        'Format Microsoft Word (.docx)',
                  ),
                  subtitle: const Text(
                    'Modifiable dans Word, Google Docs ou Pages',
                  ),
                  onTap: () async {
                    Navigator.pop(ctx);
                    try {
                      await ExportService.exportToDocx(
                        authorName: _authorName,
                        chapters: chaptersList,
                      );
                    } catch (e) {
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Erreur export Word : $e'),
                            backgroundColor: Colors.red,
                          ),
                        );
                      }
                    }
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
        title: Text(
          AppLocalizations.of(context)?.myAutobiographyTitle ??
              'Mon Autobiographie',
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.download_rounded),
            tooltip:
                AppLocalizations.of(context)?.exportAutobiographyTooltip ??
                'Exporter (PDF / Word)',
            onPressed: _chaptersData.isEmpty ? null : _showExportOptions,
          ),
          IconButton(
            icon: Icon(
              _showThemesView
                  ? Icons.auto_stories
                  : Icons.account_tree_outlined,
            ),
            tooltip:
                _showThemesView
                    ? (AppLocalizations.of(context)?.viewChaptersTooltip ??
                        'Voir les chapitres')
                    : (AppLocalizations.of(context)?.viewThemesTooltip ??
                        'Voir les thèmes'),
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
    final primaryColor = Theme.of(context).colorScheme.primary;
    final rawVisibilityLabel =
        (AppLocalizations.of(context)?.visibilityLabel ?? 'Visibilité')
            .replaceAll(':', '')
            .trim();
    final statusColor =
        _isAutobiographiePublic ? primaryColor : Colors.red.shade400;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Text(
                rawVisibilityLabel,
                style: TextStyle(fontWeight: FontWeight.w600, color: secondary),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: isDark ? 0.18 : 0.12),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: statusColor.withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _isAutobiographiePublic
                          ? Icons.public_rounded
                          : Icons.lock_outline_rounded,
                      size: 14,
                      color: statusColor,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      _isAutobiographiePublic
                          ? (AppLocalizations.of(context)?.publicPost ??
                              'Public')
                          : (AppLocalizations.of(context)?.privatePost ??
                              'Privé'),
                      style: TextStyle(
                        color: statusColor,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              Switch(
                value: _isAutobiographiePublic,
                onChanged: _toggleVisibility,
                activeThumbColor: primaryColor,
                activeTrackColor: primaryColor.withValues(alpha: 0.35),
                inactiveThumbColor: Colors.red.shade400,
              ),
            ],
          ),
          Text(
            AppLocalizations.of(context)?.chaptersCount(_chaptersData.length) ??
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
                AppLocalizations.of(context)?.themeTreeEmptyTitle ??
                    'Aucun thème biographique',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                AppLocalizations.of(context)?.themeTreeEmptySubtitle ??
                    "Écris des journées pour que l'IA crée automatiquement ton arborescence.",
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
            side:
                isDark
                    ? BorderSide(color: Colors.grey.shade900)
                    : BorderSide.none,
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
              AppLocalizations.of(
                    context,
                  )?.subthemesCount(sousThemes.length.toString()) ??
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

    final titleColor = Theme.of(context).colorScheme.primary;
    final textColor = isDark ? Colors.grey[300] : Colors.grey[800];

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      color: isDark ? const Color(0xFF121212) : Colors.white,
      elevation: isDark ? 0 : 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side:
            isDark ? BorderSide(color: Colors.grey.shade900) : BorderSide.none,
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
                if (chapterExists && !hasPending) ...[
                  IconButton(
                    icon: Icon(
                      isEditMode ? Icons.check_circle : Icons.edit,
                      color: isEditMode ? Colors.green : titleColor,
                    ),
                    tooltip:
                        isEditMode
                            ? (AppLocalizations.of(
                                  context,
                                )?.saveChapterTooltip ??
                                'Sauvegarder')
                            : (AppLocalizations.of(
                                  context,
                                )?.editManuallyTooltip ??
                                'Éditer manuellement'),
                    onPressed: () async {
                      if (isEditMode) {
                        final newText = _editControllers[num]?.text ?? content;
                        try {
                          await _db
                              .collection('users')
                              .doc(_user!.uid)
                              .collection('chapters')
                              .doc('chapter_$num')
                              .update({
                                'content': newText,
                                'lastUpdated': FieldValue.serverTimestamp(),
                              });
                          if (!mounted) return;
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
                                AppLocalizations.of(
                                      context,
                                    )?.chapterSavedSuccess(num.toString()) ??
                                    'Chapitre $num sauvegardé !',
                              ),
                              backgroundColor: Colors.green,
                            ),
                          );
                        } catch (e) {
                          if (!mounted) return;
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
                      tooltip:
                          AppLocalizations.of(context)?.cancelBtn ?? 'Annuler',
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
                      tooltip:
                          AppLocalizations.of(context)?.readFullScreenTooltip ??
                          'Lire en plein écran',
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
                              AppLocalizations.of(context)?.allThemesRadio ??
                                  'Tous les thèmes',
                              style: const TextStyle(fontSize: 11),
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
                            final stMatch = stList
                                .cast<Map<String, dynamic>>()
                                .firstWhere(
                                  (st) => st['id'] == stId,
                                  orElse: () => <String, dynamic>{},
                                );
                            final stName = stMatch['nom'] as String? ?? stId;
                            label =
                                stName.isNotEmpty ? '$tName — $stName' : tName;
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
                            ? (AppLocalizations.of(
                                  context,
                                )?.generatingInProgress ??
                                'Génération en cours…')
                            : _completingChapter == num
                            ? (AppLocalizations.of(
                                  context,
                                )?.completingInProgress ??
                                'Complétion en cours…')
                            : (AppLocalizations.of(
                                  context,
                                )?.rewritingInProgress ??
                                'Réécriture en cours…'),
                        style: const TextStyle(fontSize: 13),
                      ),
                    ],
                  ),
                ),
              )
            else if (isEditMode)
              _buildEditModeWidget(num, isDark, textColor)
            else if (hasPending)
              _buildDiffWidget(num, pendingDiff, isDark, textColor)
            else if (chapterExists)
              _buildReadWidget(num, content, isDark, textColor)
            else
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Center(
                  child: Text(
                    AppLocalizations.of(context)?.chapterNotGeneratedYet ??
                        "Ce chapitre n'a pas encore été généré.",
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
                              selectedText.length > 50
                                  ? '${selectedText.substring(0, 50)}…'
                                  : selectedText,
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
                        ? (AppLocalizations.of(context)?.manageAiBtn ??
                            'Gérer / IA')
                        : (AppLocalizations.of(context)?.generateChapterBtn ??
                            'Générer'),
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
            hintText:
                AppLocalizations.of(context)?.editYourChapterHint ??
                'Éditez votre chapitre…',
          ),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          icon: const Icon(Icons.add_photo_alternate),
          label: Text(
            AppLocalizations.of(context)?.insertImageAtCursor ??
                'Insérer une image au curseur',
          ),
          onPressed: () => _pickAndUploadImage(num),
        ),
      ],
    );
  }

  Widget _buildDiffWidget(
    int num,
    _ChapterDiff diff,
    bool isDark,
    Color? textColor,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _legendChip(
              AppLocalizations.of(context)?.diffDeleted ?? 'Supprimé',
              const Color(0xFFFF4444),
              const Color(0x22FF4444),
            ),
            const SizedBox(width: 8),
            _legendChip(
              AppLocalizations.of(context)?.diffAdded ?? 'Ajouté',
              const Color(0xFF22C55E),
              const Color(0x2222C55E),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: isDark ? Colors.grey.shade900 : Colors.grey.shade50,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isDark ? Colors.grey.shade700 : Colors.grey.shade300,
            ),
          ),
          child: _buildDiffRichText(diff, isDark, textColor),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                icon: const Icon(Icons.check),
                label: Text(
                  AppLocalizations.of(context)?.diffAccept ?? 'Accepter',
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green,
                  foregroundColor: Colors.white,
                ),
                onPressed: () => _acceptDiff(num),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(Icons.close),
                label: Text(
                  AppLocalizations.of(context)?.diffReject ?? 'Refuser',
                ),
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
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: fg.withValues(alpha: 0.4)),
    ),
    child: Text(
      label,
      style: TextStyle(color: fg, fontSize: 11, fontWeight: FontWeight.bold),
    ),
  );

  Widget _buildDiffRichText(_ChapterDiff diff, bool isDark, Color? textColor) {
    final segments = _buildChapterDiffSegments(
      diff.originalContent,
      diff.newContent,
    );
    final baseStyle = TextStyle(height: 1.65, fontSize: 15, color: textColor);
    final spans = <InlineSpan>[];

    for (final seg in segments) {
      if (seg.text.trim().isEmpty) continue;
      switch (seg.kind) {
        case _DiffKind.unchanged:
          spans.add(TextSpan(text: seg.text, style: baseStyle));
          break;
        case _DiffKind.deleted:
          spans.add(
            TextSpan(
              text: seg.text,
              style: baseStyle.copyWith(
                backgroundColor: const Color(0x33FF4444),
                color: const Color(0xFFFF4444),
                decoration: TextDecoration.lineThrough,
              ),
            ),
          );
          break;
        case _DiffKind.added:
          spans.add(
            TextSpan(
              text: seg.text,
              style: baseStyle.copyWith(
                backgroundColor: const Color(0x3322C55E),
                color: isDark ? Colors.green.shade200 : Colors.green.shade900,
              ),
            ),
          );
          break;
      }
    }

    if (spans.isEmpty) {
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
    required bool onlyUnused,
  })
  onGenerate;
  final void Function({
    required _ContentMode mode,
    required Set<String> sousThemeKeys,
    required String customPrompt,
    required bool onlyUnused,
  })
  onComplete;
  final void Function({
    required String selectedText,
    required _ContentMode mode,
    required Set<String> sousThemeKeys,
    required String customPrompt,
    required bool onlyUnused,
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
  bool _onlyUnused = true;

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
              title: Text(
                AppLocalizations.of(context)?.allThemesRadio ??
                    'Tous les thèmes',
              ),
              subtitle: Text(
                AppLocalizations.of(context)?.allThemesSubtitle ??
                    'Utilise l\'ensemble des récits',
              ),
              value: _ContentMode.allThemes,
              groupValue: _mode,
              onChanged: (v) => setState(() => _mode = v!),
            ),
            RadioListTile<_ContentMode>(
              title: Text(
                AppLocalizations.of(context)?.specificThemesRadio ??
                    'Thèmes spécifiques',
              ),
              subtitle: Text(
                AppLocalizations.of(context)?.specificThemesSubtitle ??
                    'Cochez les thèmes à inclure',
              ),
              value: _ContentMode.specificThemes,
              groupValue: _mode,
              onChanged: (v) => setState(() => _mode = v!),
            ),
            RadioListTile<_ContentMode>(
              title: Text(
                AppLocalizations.of(context)?.customInstructionRadio ??
                    'Instruction libre / personnalisée',
              ),
              subtitle: Text(
                AppLocalizations.of(context)?.customInstructionSubtitle ??
                    'Sélection intelligente par IA',
              ),
              value: _ContentMode.custom,
              groupValue: _mode,
              onChanged: (v) => setState(() => _mode = v!),
            ),
            if (_mode == _ContentMode.specificThemes) ...[
              const SizedBox(height: 8),
              ..._buildThemeCheckboxes(),
            ],
            const Divider(height: 16),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: Text(
                AppLocalizations.of(context)?.onlyUnusedStories ??
                    'Uniquement les récits non encore utilisés',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: Text(
                AppLocalizations.of(context)?.onlyUnusedStoriesHint ??
                    'Décochez pour vous inspirer aussi d\'anciens récits (sans les répéter)',
                style: const TextStyle(fontSize: 11),
              ),
              value: _onlyUnused,
              onChanged: (v) => setState(() => _onlyUnused = v ?? true),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _promptCtrl,
              maxLines: 3,
              decoration: InputDecoration(
                labelText:
                    AppLocalizations.of(context)?.customInstructionOptional ??
                    'Instruction personnalisée (optionnel)',
                hintText:
                    AppLocalizations.of(context)?.customInstructionHint ??
                    'Ex: Insiste sur mes années d\'études...',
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
            child: Text(
              AppLocalizations.of(context)?.rewriteSelectionBtn ??
                  'Réécrire sélection',
            ),
            onPressed: () {
              Navigator.pop(context);
              widget.onRewrite(
                selectedText: widget.selectedText!,
                mode: _mode,
                sousThemeKeys: _selectedSousThemes,
                customPrompt: _promptCtrl.text.trim(),
                onlyUnused: _onlyUnused,
              );
            },
          ),
        if (widget.chapterExists)
          OutlinedButton(
            child: Text(
              AppLocalizations.of(context)?.completeChapterBtn ?? 'Compléter',
            ),
            onPressed: () {
              Navigator.pop(context);
              widget.onComplete(
                mode: _mode,
                sousThemeKeys: _selectedSousThemes,
                customPrompt: _promptCtrl.text.trim(),
                onlyUnused: _onlyUnused,
              );
            },
          ),
        ElevatedButton(
          child: Text(
            widget.chapterExists
                ? (AppLocalizations.of(context)?.regenerateChapterBtn ??
                    'Régénérer')
                : (AppLocalizations.of(context)?.generateChapterBtn ??
                    'Générer'),
          ),
          onPressed: () {
            Navigator.pop(context);
            widget.onGenerate(
              mode: _mode,
              sousThemeKeys: _selectedSousThemes,
              customPrompt: _promptCtrl.text.trim(),
              isUpdate: widget.chapterExists,
              onlyUnused: _onlyUnused,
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
                secondary:
                    sousThemes.isNotEmpty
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
      appBar: AppBar(
        title: Text(
          AppLocalizations.of(context)?.readingModeTitle ?? 'Mode Lecture',
        ),
      ),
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
                Text(
                  '${AppLocalizations.of(context)?.chapterTitle ?? 'Chapitre'} $num',
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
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
              child: Text(
                chunk,
                style: const TextStyle(fontSize: 16, height: 1.7),
              ),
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
                loadingBuilder:
                    (_, child, progress) =>
                        progress == null
                            ? child
                            : const Padding(
                              padding: EdgeInsets.all(24),
                              child: Center(
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                            ),
                errorBuilder:
                    (_, __, ___) => Container(
                      padding: const EdgeInsets.all(16),
                      color: Colors.grey.withValues(alpha: 0.15),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.broken_image_outlined,
                            color: Colors.grey,
                          ),
                          SizedBox(width: 8),
                          Text(
                            'Image indisponible',
                            style: TextStyle(color: Colors.grey),
                          ),
                        ],
                      ),
                    ),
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
        widgets.add(
          Text(remaining, style: const TextStyle(fontSize: 16, height: 1.7)),
        );
      }
    }

    if (widgets.isEmpty) {
      widgets.add(
        Text(text, style: const TextStyle(fontSize: 16, height: 1.7)),
      );
    }
    return widgets;
  }
}
