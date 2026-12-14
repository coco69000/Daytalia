import 'l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'journee_page.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'journee_model.dart';
import 'souvenir_model.dart';
import 'souvenir_page.dart';
import 'dart:ui'; // Ajout nécessaire pour le filtre de flou
import 'theme_manager.dart'; // Ajoutez cette ligne si elle n'y est pas
import 'services/ai_service.dart';
import 'home_page.dart' show showVipPromotionPopup;

class MemoriesPage extends StatefulWidget {
  // MODIFIÉ: Propriété pour savoir si on est en mode sélection.
  final bool isPinningMode;
  // MODIFIÉ: Nouveau paramètre pour savoir QUEL type d'élément on épingle.
  final String? pinItemType;

  const MemoriesPage({super.key, this.isPinningMode = false, this.pinItemType});

  @override
  _MemoriesPageState createState() => _MemoriesPageState();
}

class _MemoriesPageState extends State<MemoriesPage>
    with AutomaticKeepAliveClientMixin {
  DateTime _currentDisplayedMonth = DateTime.now();
  final List<String> _daysOfWeek = [
    'LUN',
    'MAR',
    'MER',
    'JEU',
    'VEN',
    'SAM',
    'DIM',
  ];
  Set<DateTime> _datesWithMemories = {};
  String _averageRatingMessage = '';
  bool _isIAActive = false;
  bool _isGeneratingAI = false;
  bool _isVip = false;
  bool _isFirstLoad = true;
  bool _isLoading = false;
  Map<DateTime, String> _dayNotes = {};
  // Theme colors
  Color _backgroundColor = Colors.black;
  Color _textColor = Colors.white;
  Color _cardBackgroundColor = Colors.grey.shade900;
  Color _cardTextColor = Colors.white;

  // Controller for smooth scrolling
  final ScrollController _scrollController = ScrollController();

  // Map to store average ratings and local AI analyses for different months
  final Map<String, String> _monthlyAverageRatings = {};
  final Map<String, String> _monthlyAiAnalyses = {};

  // List of months to display + precomputed exact Y offsets for deterministic scroll tracking
  List<DateTime> _monthsToDisplay = [];
  List<double> _monthStartOffsets = [];

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _initializeMonthsList();
    _scrollController.addListener(_onScroll);
    _loadThemePreferences();
    _loadVipStatus();
    _initializeData();
  }

  double _heightForMonth(DateTime monthDate) {
    final int daysInMonth = DateTime(monthDate.year, monthDate.month + 1, 0).day;
    final int firstDayOfMonth = DateTime(monthDate.year, monthDate.month, 1).weekday;
    final int firstDayAdjusted = (firstDayOfMonth == 1) ? 0 : firstDayOfMonth - 1;
    final int totalDays = firstDayAdjusted + daysInMonth;
    final int numberOfWeeks = (totalDays / 7).ceil();
    // 16px vertical padding (8 top + 8 bottom) + 16px bottom SizedBox + 30px title (when not pinning)
    final double overhead = widget.isPinningMode ? 32.0 : 62.0;
    return overhead + (numberOfWeeks * 56.0);
  }

  void _initializeMonthsList() {
    DateTime now = DateTime.now();
    _currentDisplayedMonth = DateTime(now.year, now.month, 1);
    _monthsToDisplay = List.generate(120, (index) {
      return DateTime(now.year, now.month - index, 1);
    });
    _monthStartOffsets = [];
    double cumulative = 0.0;
    for (final month in _monthsToDisplay) {
      _monthStartOffsets.add(cumulative);
      cumulative += _heightForMonth(month);
    }
  }

  void _onScroll() {
    if (!mounted || widget.isPinningMode || !_scrollController.hasClients) return;
    if (_monthsToDisplay.isEmpty || _monthStartOffsets.isEmpty) return;

    final double offset = _scrollController.offset;
    // Focus line slightly below the top of the list so the header updates naturally
    final double targetY = offset <= 0 ? 0.0 : offset + 48.0;

    int activeIndex = 0;
    for (int i = 0; i < _monthStartOffsets.length; i++) {
      if (_monthStartOffsets[i] <= targetY) {
        activeIndex = i;
      } else {
        break;
      }
    }

    final DateTime monthDate = _monthsToDisplay[activeIndex];
    _onMonthVisibilityChanged(monthDate);
  }

  Future<void> _loadVipStatus() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();
      final bool isVip = doc.data()?['isVip'] == true;
      if (mounted) {
        setState(() => _isVip = isVip);
      }
    } catch (e) {
      debugPrint('[MEMORIES] Erreur chargement statut VIP: $e');
    }
  }

  String _aiCacheKey(String userId, DateTime monthDate) {
    return 'memories_ai_analysis_${userId}_${monthDate.year}-${monthDate.month}';
  }

  Future<String?> _loadLocalAiAnalysis(DateTime monthDate) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return null;
    final monthKey = '${monthDate.year}-${monthDate.month}';
    if (_monthlyAiAnalyses.containsKey(monthKey)) {
      return _monthlyAiAnalyses[monthKey];
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_aiCacheKey(user.uid, monthDate));
      if (saved != null && saved.trim().isNotEmpty) {
        _monthlyAiAnalyses[monthKey] = saved;
        return saved;
      }
    } catch (e) {
      debugPrint('[MEMORIES] Erreur lecture cache IA local: $e');
    }
    return null;
  }

  Future<void> _saveLocalAiAnalysis(DateTime monthDate, String analysis) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    final monthKey = '${monthDate.year}-${monthDate.month}';
    _monthlyAiAnalyses[monthKey] = analysis;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_aiCacheKey(user.uid, monthDate), analysis);
    } catch (e) {
      debugPrint('[MEMORIES] Erreur sauvegarde cache IA local: $e');
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _updateAverageRatingDisplay() {
    String monthKey =
        '${_currentDisplayedMonth.year}-${_currentDisplayedMonth.month}';
    if (_monthlyAverageRatings.containsKey(monthKey)) {
      setState(() {
        _averageRatingMessage = _monthlyAverageRatings[monthKey]!;
      });
    } else {
      _updateAverageRatingForMonth(_currentDisplayedMonth);
    }
  }

  Future<void> _loadThemePreferences() async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      String themeMode = prefs.getString('themeMode') ?? 'system';

      Brightness finalBrightness;

      if (themeMode == 'dark') {
        finalBrightness = Brightness.dark;
      } else if (themeMode == 'light') {
        finalBrightness = Brightness.light;
      } else {
        finalBrightness =
            WidgetsBinding.instance.platformDispatcher.platformBrightness;
      }

      if (mounted) {
        setState(() {
          if (finalBrightness == Brightness.dark) {
            _backgroundColor = Colors.black;
            _textColor = Colors.white;
            _cardBackgroundColor = Colors.grey.shade800;
            _cardTextColor = Colors.white;
          } else {
            // Light mode
            _backgroundColor = Colors.white;
            _textColor = Colors.black;
            _cardBackgroundColor = Colors.white;
            _cardTextColor = Colors.black;
          }
        });
      }
    } catch (e) {
      print('Erreur de chargement des préférences de thème : $e');
    }
  }

  Future<void> _initializeData() async {
    if (_isFirstLoad) {
      _isFirstLoad = false;
      await initializeDateFormatting();
      if (mounted) {
        await _loadAllMemories();
        if (!widget.isPinningMode) {
          await _updateAverageRatingForMonth(_currentDisplayedMonth);
        }
      }
    }
  }

  Future<void> _loadAllMemories() async {
    if (_isLoading || !mounted) return;
    setState(() {
      _isLoading = true;
    });
    User? currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) {
      setState(() {
        _isLoading = false;
      });
      return;
    }
    try {
      Set<DateTime> datesWithMemories = {};
      Map<DateTime, String> dayNotes = {}; // Map temporaire pour les notes

      // Charger les journées
      if (!widget.isPinningMode || widget.pinItemType == 'journee') {
        final journeesSnapshot =
            await FirebaseFirestore.instance
                .collection('journees')
                .where('userId', isEqualTo: currentUser.uid)
                .get();

        for (var doc in journeesSnapshot.docs) {
          var data = doc.data();
          try {
            DateTime docDate = (data['date'] as Timestamp).toDate();
            DateTime cleanDate = DateTime(
              docDate.year,
              docDate.month,
              docDate.day,
            );

            datesWithMemories.add(cleanDate);

            // Récupérer la note si elle existe
            if (data['note'] != null) {
              dayNotes[cleanDate] = data['note'].toString();
            }
          } catch (e) {
            print('Erreur lors de la conversion de la date de la journée : $e');
          }
        }
      }

      // Charger les souvenirs
      if (!widget.isPinningMode || widget.pinItemType == 'souvenir') {
        final souvenirsSnapshot =
            await FirebaseFirestore.instance
                .collection('souvenirs')
                .where('userId', isEqualTo: currentUser.uid)
                .get();

        for (var doc in souvenirsSnapshot.docs) {
          var data = doc.data();
          try {
            DateTime docDate = (data['date'] as Timestamp).toDate();
            DateTime cleanDate = DateTime(
              docDate.year,
              docDate.month,
              docDate.day,
            );

            datesWithMemories.add(cleanDate);

            // Si pas de note de journée, on prend la noteQualite du souvenir
            if (!dayNotes.containsKey(cleanDate) &&
                data['noteQualite'] != null) {
              dayNotes[cleanDate] = "${data['noteQualite']}";
            }
          } catch (e) {
            print('Erreur lors de la conversion de la date du souvenir : $e');
          }
        }
      }

      if (mounted) {
        setState(() {
          _datesWithMemories = datesWithMemories;
          _dayNotes = dayNotes; // Sauvegarder les notes dans l'état
          _isLoading = false;
        });
      }
    } catch (e) {
      print('Erreur lors du chargement des dates avec mémoires : $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _updateAverageRatingForMonth(
    DateTime monthDate, {
    bool forceRefresh = false,
  }) async {
    User? currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return;

    final String monthKey = '${monthDate.year}-${monthDate.month}';
    if (!forceRefresh && _monthlyAverageRatings.containsKey(monthKey)) {
      setState(() {
        if (_currentDisplayedMonth.year == monthDate.year &&
            _currentDisplayedMonth.month == monthDate.month) {
          _averageRatingMessage = _monthlyAverageRatings[monthKey]!;
        }
      });
      return;
    }

    try {
      final startOfMonth = DateTime(monthDate.year, monthDate.month, 1);
      final endOfMonth = DateTime(
        monthDate.year,
        monthDate.month + 1,
        0,
        23,
        59,
        59,
        999,
      );

      final journeesSnapshot =
          await FirebaseFirestore.instance
              .collection('journees')
              .where('userId', isEqualTo: currentUser.uid)
              .where(
                'date',
                isGreaterThanOrEqualTo: Timestamp.fromDate(startOfMonth),
              )
              .where(
                'date',
                isLessThanOrEqualTo: Timestamp.fromDate(endOfMonth),
              )
              .get();

      final souvenirsSnapshot =
          await FirebaseFirestore.instance
              .collection('souvenirs')
              .where('userId', isEqualTo: currentUser.uid)
              .where(
                'date',
                isGreaterThanOrEqualTo: Timestamp.fromDate(startOfMonth),
              )
              .where(
                'date',
                isLessThanOrEqualTo: Timestamp.fromDate(endOfMonth),
              )
              .get();

      if (!mounted) return;

      List<int> notes = [];

      int parseNote(dynamic note) {
        if (note == null) return 0;
        if (note is int) return note;
        if (note is String) {
          final clean =
              note.contains('/') ? note.split('/').first.trim() : note.trim();
          return int.tryParse(clean) ?? 0;
        }
        return 0;
      }

      for (var doc in journeesSnapshot.docs) {
        if (doc.data()['note'] != null) {
          final val = parseNote(doc.data()['note']);
          notes.add(val);
        }
      }

      for (var doc in souvenirsSnapshot.docs) {
        if (doc.data()['noteQualite'] != null) {
          final val = parseNote(doc.data()['noteQualite']);
          notes.add(val);
        }
      }

      String message;
      final localeTag = mounted
          ? Localizations.localeOf(context).toLanguageTag()
          : 'fr';
      final l10n = mounted ? AppLocalizations.of(context) : null;
      final monthLabel = DateFormat('MMMM yyyy', localeTag).format(monthDate);
      if (notes.isNotEmpty) {
        final double average = notes.reduce((a, b) => a + b) / notes.length;
        final String qualification =
            average <= 30
                ? (l10n?.ratingNotGreat ?? "Pas super")
                : average <= 60
                ? (l10n?.ratingGood ?? "Bien")
                : (l10n?.ratingVeryGood ?? "Très bien");
        message =
            l10n?.monthlyAverageMsg(
              monthLabel,
              average.toStringAsFixed(1),
              qualification,
            ) ??
            "Moyenne pour $monthLabel : ${average.toStringAsFixed(1)}/100 - $qualification";
      } else {
        message =
            l10n?.noRatingForMonth(monthLabel) ??
            "Aucune note pour $monthLabel.";
      }

      setState(() {
        _monthlyAverageRatings[monthKey] = message;
        if (monthDate.year == _currentDisplayedMonth.year &&
            monthDate.month == _currentDisplayedMonth.month) {
          _averageRatingMessage = message;
        }
      });
    } catch (e) {
      debugPrint('Erreur calcul moyenne mois: $e');
    }
  }

  void _onMonthVisibilityChanged(DateTime monthDate) {
    if (_currentDisplayedMonth.year != monthDate.year ||
        _currentDisplayedMonth.month != monthDate.month) {
      setState(() {
        _currentDisplayedMonth = monthDate;
      });
      if (_isIAActive && _isVip) {
        _loadLocalAiAnalysis(monthDate).then((cached) {
          if (!mounted) return;
          if (_currentDisplayedMonth.year != monthDate.year ||
              _currentDisplayedMonth.month != monthDate.month) {
            return;
          }
          if (cached != null && cached.isNotEmpty) {
            setState(() {
              _averageRatingMessage = cached;
            });
          } else {
            setState(() {
              _isIAActive = false;
            });
            _updateAverageRatingForMonth(monthDate);
          }
        });
      } else {
        if (_isIAActive) {
          setState(() => _isIAActive = false);
        }
        _updateAverageRatingForMonth(monthDate);
      }
    }
  }

  Future<void> _onAiButtonPressed() async {
    // Vérifier le statut VIP en temps réel si besoin
    if (!_isVip) {
      await _loadVipStatus();
    }
    if (!mounted) return;

    if (!_isVip) {
      showVipPromotionPopup(
        context,
        AppLocalizations.of(context)?.monthlyAiAnalysis ?? 'Analyse IA du mois',
      );
      return;
    }

    if (_isIAActive) {
      setState(() => _isIAActive = false);
      _updateAverageRatingDisplay();
      return;
    }

    final targetMonth = _currentDisplayedMonth;
    final cached = await _loadLocalAiAnalysis(targetMonth);
    if (!mounted) return;

    if (cached != null && cached.isNotEmpty) {
      setState(() {
        _isIAActive = true;
        _averageRatingMessage = cached;
      });
      return;
    }

    await _analyzeMonthWithIA(forceRefresh: false);
  }

  Future<void> _analyzeMonthWithIA({bool forceRefresh = false}) async {
    User? currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return;

    if (!_isVip) {
      await _loadVipStatus();
      if (!mounted) return;
      if (!_isVip) {
        showVipPromotionPopup(
          context,
          AppLocalizations.of(context)?.monthlyAiAnalysis ?? 'Analyse IA du mois',
        );
        return;
      }
    }

    final DateTime targetMonth = _currentDisplayedMonth;

    if (!forceRefresh) {
      final cached = await _loadLocalAiAnalysis(targetMonth);
      if (cached != null && cached.isNotEmpty && mounted) {
        setState(() {
          _isIAActive = true;
          _averageRatingMessage = cached;
        });
        return;
      }
    }

    if (_isGeneratingAI) return;
    setState(() {
      _isIAActive = true;
      _isGeneratingAI = true;
    });

    try {
      final analysisRequest = await _prepareAnalysisRequestForMonth(targetMonth);
      if (analysisRequest.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                AppLocalizations.of(context)?.noDataToAnalyzeMonth ??
                    'Aucune donnée à analyser pour ce mois.',
              ),
            ),
          );
          setState(() {
            _isIAActive = false;
            _isGeneratingAI = false;
          });
          _updateAverageRatingDisplay();
        }
        return;
      }

      final localeTag = mounted
          ? Localizations.localeOf(context).toLanguageTag()
          : 'fr';
      final monthLabel = DateFormat('MMMM yyyy', localeTag).format(targetMonth);

      final analysis = await AiService.generateCompletion(
        maxTokens: 500,
        messages: [
          {
            'role': 'system',
            'content':
                'Tu es un psychologue bienveillant. Fais un résumé court, structuré et chaleureux (3 à 5 phrases maximum).',
          },
          {
            'role': 'user',
            'content':
                "Analyse les journées et souvenirs suivants pour le mois de $monthLabel. Fournis un résumé des tendances émotionnelles et une perspective générale sur la qualité de vie du mois. Termine par une petite phrase encourageante. Voici les données:\n$analysisRequest",
          },
        ],
      );

      final cleanAnalysis = analysis.trim();
      await _saveLocalAiAnalysis(targetMonth, cleanAnalysis);

      if (mounted) {
        final isStillSameMonth =
            _currentDisplayedMonth.year == targetMonth.year &&
            _currentDisplayedMonth.month == targetMonth.month;
        setState(() {
          _isGeneratingAI = false;
          if (isStillSameMonth) {
            _isIAActive = true;
            _averageRatingMessage = cleanAnalysis;
          }
        });
      }
    } catch (e) {
      debugPrint('[MEMORIES] Erreur analyse IA : $e');
      if (mounted) {
        setState(() {
          _isIAActive = false;
          _isGeneratingAI = false;
        });
        _updateAverageRatingDisplay();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${AppLocalizations.of(context)?.errorPrefix ?? "Erreur : "}$e',
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<String> _prepareAnalysisRequestForMonth(DateTime monthDate) async {
    User? currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return '';

    final startOfMonth = DateTime(
      monthDate.year,
      monthDate.month,
      1,
    );
    final endOfMonth = DateTime(
      monthDate.year,
      monthDate.month + 1,
      0,
      23,
      59,
      59,
      999,
    );

    final journeesSnapshot =
        await FirebaseFirestore.instance
            .collection('journees')
            .where('userId', isEqualTo: currentUser.uid)
            .where(
              'date',
              isGreaterThanOrEqualTo: Timestamp.fromDate(startOfMonth),
            )
            .where('date', isLessThanOrEqualTo: Timestamp.fromDate(endOfMonth))
            .orderBy('date')
            .get();

    final souvenirsSnapshot =
        await FirebaseFirestore.instance
            .collection('souvenirs')
            .where('userId', isEqualTo: currentUser.uid)
            .where(
              'date',
              isGreaterThanOrEqualTo: Timestamp.fromDate(startOfMonth),
            )
            .where('date', isLessThanOrEqualTo: Timestamp.fromDate(endOfMonth))
            .orderBy('date')
            .get();

    final List<String> entries = [];
    for (var doc in journeesSnapshot.docs) {
      final data = doc.data();
      final date = DateFormat(
        'dd/MM',
      ).format((data['date'] as Timestamp).toDate());
      final note = data['note'] ?? 'N/A';
      final text = data['texte1'] ?? data['commentaire'] ?? 'Aucun texte';
      entries.add("Journée du $date (Note: $note): $text");
    }

    for (var doc in souvenirsSnapshot.docs) {
      final data = doc.data();
      final date = DateFormat(
        'dd/MM',
      ).format((data['date'] as Timestamp).toDate());
      final qualite = data['qualite'] ?? 'N/A';
      final noteQualite = data['noteQualite'] ?? 'N/A';
      final text = data['texte'] ?? 'Aucun texte';
      entries.add(
        "Souvenir du $date (Qualité: $qualite, Note: $noteQualite): $text",
      );
    }

    if (entries.isEmpty) {
      return '';
    }
    return entries.join('\n');
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);

    // Écoute le changement de thème en temps réel
    return ValueListenableBuilder<Brightness>(
      valueListenable: appBrightnessNotifier,
      builder: (context, brightness, child) {
        final isDark = brightness == Brightness.dark;

        // Couleurs dynamiques mises à jour instantanément
        final backgroundColor = isDark ? Colors.black : Colors.white;
        final textColor = isDark ? Colors.white : Colors.black;
        final cardBackgroundColor =
            isDark ? Colors.grey.shade800 : Colors.white;
        final cardTextColor = isDark ? Colors.white : Colors.black;

        return Scaffold(
          backgroundColor: backgroundColor,
          appBar:
              widget.isPinningMode
                  ? AppBar(
                    title: Text(
                      '${AppLocalizations.of(context)?.selectItemToPin ?? 'Sélectionnez un élément à épingler'} (${widget.pinItemType})',
                      style: TextStyle(color: textColor),
                    ),
                    backgroundColor: backgroundColor,
                    elevation: 0,
                    iconTheme: IconThemeData(color: textColor),
                  )
                  : null,
          body: SafeArea(
            child:
                _isLoading
                    ? Center(child: CircularProgressIndicator(color: textColor))
                    : Column(
                      children: <Widget>[
                        if (!widget.isPinningMode)
                          Container(
                            color: backgroundColor,
                            child: Column(
                              children: [
                                const SizedBox(height: 8),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      DateFormat(
                                        'MMMM yyyy',
                                        Localizations.localeOf(context).toLanguageTag(),
                                      ).format(_currentDisplayedMonth),
                                      style: TextStyle(
                                        fontSize: 20,
                                        fontWeight: FontWeight.bold,
                                        color: textColor,
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: _isVip
                                          ? (AppLocalizations.of(context)?.monthlyAiAnalysis ?? 'Analyse IA du mois')
                                          : (AppLocalizations.of(context)?.monthlyAiAnalysisPremium ?? 'Analyse IA du mois (Premium)'),
                                      icon: Stack(
                                        clipBehavior: Clip.none,
                                        children: [
                                          Icon(
                                            _isIAActive
                                                ? Icons.analytics
                                                : Icons.analytics_outlined,
                                            color: _isIAActive
                                                ? Theme.of(context).colorScheme.primary
                                                : textColor,
                                          ),
                                          if (!_isVip)
                                            Positioned(
                                              right: -4,
                                              top: -4,
                                              child: Container(
                                                padding: const EdgeInsets.all(2),
                                                decoration: BoxDecoration(
                                                  color: Colors.amber.shade700,
                                                  shape: BoxShape.circle,
                                                ),
                                                child: const Icon(
                                                  Icons.lock_rounded,
                                                  size: 9,
                                                  color: Colors.white,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                      onPressed: _onAiButtonPressed,
                                    ),
                                  ],
                                ),
                                if (_isGeneratingAI)
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 20,
                                      vertical: 8,
                                    ),
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Theme.of(context).colorScheme.primary,
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Text(
                                          AppLocalizations.of(context)?.aiAnalysisInProgress ??
                                              'Analyse IA en cours...',
                                          style: TextStyle(
                                            fontSize: 14,
                                            color: textColor,
                                          ),
                                        ),
                                      ],
                                    ),
                                  )
                                else if (_isIAActive && _averageRatingMessage.isNotEmpty)
                                  Container(
                                    margin: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 6,
                                    ),
                                    padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
                                    constraints: const BoxConstraints(maxHeight: 150),
                                    decoration: BoxDecoration(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .primary
                                          .withValues(alpha: isDark ? 0.14 : 0.08),
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .primary
                                            .withValues(alpha: 0.3),
                                      ),
                                    ),
                                    child: Row(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Expanded(
                                          child: SingleChildScrollView(
                                            child: Text(
                                              _averageRatingMessage,
                                              style: TextStyle(
                                                fontSize: 13.5,
                                                height: 1.4,
                                                color: textColor,
                                              ),
                                            ),
                                          ),
                                        ),
                                        IconButton(
                                          icon: Icon(
                                            Icons.refresh_rounded,
                                            size: 18,
                                            color: Theme.of(context).colorScheme.primary,
                                          ),
                                          tooltip: AppLocalizations.of(context)?.refreshAiAnalysis ?? 'Actualiser l\'analyse IA',
                                          padding: EdgeInsets.zero,
                                          constraints: const BoxConstraints(
                                            minWidth: 32,
                                            minHeight: 32,
                                          ),
                                          onPressed: () => _analyzeMonthWithIA(
                                            forceRefresh: true,
                                          ),
                                        ),
                                      ],
                                    ),
                                  )
                                else if (_averageRatingMessage.isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.all(8.0),
                                    child: Text(
                                      _averageRatingMessage,
                                      style: TextStyle(
                                        fontSize: 15,
                                        color: textColor,
                                      ),
                                      textAlign: TextAlign.center,
                                    ),
                                  ),
                                _buildDaysOfWeek(textColor),
                              ],
                            ),
                          ),
                        if (widget.isPinningMode) _buildDaysOfWeek(textColor),
                        Expanded(
                          child: ListView.builder(
                            controller: _scrollController,
                            itemCount: _monthsToDisplay.length,
                            itemBuilder: (context, index) {
                              return _buildMonthCalendar(
                                _monthsToDisplay[index],
                                isDark,
                                textColor,
                                cardBackgroundColor,
                                cardTextColor,
                              );
                            },
                            physics: const BouncingScrollPhysics(),
                          ),
                        ),
                      ],
                    ),
          ),
        );
      },
    );
  }

  Widget _buildDaysOfWeek(Color textColor) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children:
            _daysOfWeek.map((day) {
              return Text(
                day,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: textColor,
                  fontSize: 12,
                ),
              );
            }).toList(),
      ),
    );
  }

  Widget _buildMonthCalendar(
    DateTime monthDate,
    bool isDark,
    Color textColor,
    Color cardBackgroundColor,
    Color cardTextColor,
  ) {
    int daysInMonth = DateTime(monthDate.year, monthDate.month + 1, 0).day;
    int firstDayOfMonth = DateTime(monthDate.year, monthDate.month, 1).weekday;
    int firstDayAdjusted = (firstDayOfMonth == 1) ? 0 : firstDayOfMonth - 1;
    int totalDays = firstDayAdjusted + daysInMonth;
    int numberOfWeeks = (totalDays / 7).ceil();
    List<Widget> weekRows = [];

    for (int week = 0; week < numberOfWeeks; week++) {
      List<Widget> dayWidgets = [];
      for (int weekday = 0; weekday < 7; weekday++) {
        int dayNumber = week * 7 + weekday - firstDayAdjusted + 1;

        if (dayNumber <= 0 || dayNumber > daysInMonth) {
          dayWidgets.add(Expanded(child: const SizedBox(height: 48.0)));
          continue;
        }

        DateTime currentDay = DateTime(
          monthDate.year,
          monthDate.month,
          dayNumber,
        );
        bool isToday =
            currentDay.year == DateTime.now().year &&
            currentDay.month == DateTime.now().month &&
            currentDay.day == DateTime.now().day;
        bool hasMemories = _datesWithMemories.contains(currentDay);

        // Récupérer la note pour ce jour spécifique
        String? noteForDay = _dayNotes[currentDay];

        dayWidgets.add(
          Expanded(
            child: GestureDetector(
              onTap: () async {
                if (!hasMemories) {
                  if (widget.isPinningMode) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          AppLocalizations.of(context)?.nothingToPinForDate ??
                              "Il n'y a rien à épingler pour cette date.",
                        ),
                      ),
                    );
                  }
                  return;
                }
                if (widget.isPinningMode) {
                  final selectedItem =
                      await Navigator.push<Map<String, dynamic>>(
                        context,
                        MaterialPageRoute(
                          builder:
                              (context) => DayDetailsPage(
                                selectedDay: currentDay,
                                isPinningMode: true,
                                pinItemType: widget.pinItemType,
                              ),
                        ),
                      );
                  if (selectedItem != null && mounted) {
                    Navigator.of(context).pop(selectedItem);
                  }
                } else {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder:
                          (context) => DayDetailsPage(selectedDay: currentDay),
                    ),
                  ).then((_) async {
                    if (mounted) {
                      await _loadAllMemories();
                      if (!widget.isPinningMode) {
                        await _updateAverageRatingForMonth(
                          _currentDisplayedMonth,
                          forceRefresh: true,
                        );
                      }
                    }
                  });
                }
              },
              child: Container(
                margin: const EdgeInsets.all(4.0),
                height: 48.0,
                // Utilisation d'un Stack pour superposer le badge de note
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    // Le fond du jour
                    Container(
                      width: double.infinity,
                      height: double.infinity,
                      decoration: BoxDecoration(
                        color:
                            hasMemories
                                ? Theme.of(context).colorScheme.primary
                                : (isToday
                                    ? (isDark
                                        ? Colors.grey.shade700
                                        : Colors.white)
                                    : Colors.transparent),
                        borderRadius: BorderRadius.circular(
                          isToday ? 24.0 : 8.0,
                        ),
                        border:
                            isToday && !hasMemories
                                ? Border.all(
                                  color: Theme.of(context).colorScheme.primary,
                                  width: 2,
                                )
                                : null,
                      ),
                    ),

                    // Le numéro du jour
                    Text(
                      '$dayNumber',
                      style: TextStyle(
                        fontSize: 18,
                        color:
                            hasMemories
                                ? Colors.white
                                : isToday
                                ? (isDark ? Colors.white : Colors.black)
                                : textColor,
                        fontWeight:
                            isToday ? FontWeight.bold : FontWeight.normal,
                      ),
                    ),

                    // LE CERCLE DE NOTE (Affiché seulement si une note existe)
                    if (noteForDay != null && noteForDay.isNotEmpty)
                      Positioned(
                        top: 2,
                        right: 2,
                        child: Container(
                          padding: const EdgeInsets.all(2),
                          constraints: const BoxConstraints(
                            minWidth: 16,
                            minHeight: 16,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.amber, // Couleur du cercle
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 1),
                          ),
                          child: Center(
                            child: Text(
                              // On affiche juste le nombre avant le "/" si présent (ex: "80/100" -> "80")
                              noteForDay.split('/').first,
                              style: const TextStyle(
                                color: Colors.black,
                                fontSize: 8,
                                fontWeight: FontWeight.bold,
                              ),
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
      weekRows.add(
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: dayWidgets,
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Column(
        children: [
          if (!widget.isPinningMode)
            SizedBox(
              height: 30,
              child: Center(
                child: Text(
                  DateFormat(
                    'MMMM yyyy',
                    Localizations.localeOf(context).toLanguageTag(),
                  ).format(monthDate),
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: textColor,
                  ),
                ),
              ),
            ),
          ...weekRows,
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}

// MODIFIÉ: DayDetailsPage a été mis à jour pour gérer le mode épinglage.
class DayDetailsPage extends StatefulWidget {
  final DateTime selectedDay;
  final bool isPinningMode;
  final String? pinItemType;

  const DayDetailsPage({
    super.key,
    required this.selectedDay,
    this.isPinningMode = false,
    this.pinItemType,
  });

  @override
  _DayDetailsPageState createState() => _DayDetailsPageState();
}

class _DayDetailsPageState extends State<DayDetailsPage> {
  List<Map<String, dynamic>> _dayMemories = [];
  bool isIAAnalysisActive = false;
  Color _backgroundColor = Colors.black;
  Color _textColor = Colors.white;
  Color _cardBackgroundColor = Colors.grey.shade900;
  Color _cardTextColor = Colors.white;

  @override
  void initState() {
    super.initState();
    _loadThemePreferences();
    _loadDayMemories();
  }

  Future<void> _loadThemePreferences() async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      String themeMode = prefs.getString('themeMode') ?? 'system';
      Brightness finalBrightness;

      if (themeMode == 'dark') {
        finalBrightness = Brightness.dark;
      } else if (themeMode == 'light') {
        finalBrightness = Brightness.light;
      } else {
        finalBrightness =
            WidgetsBinding.instance.platformDispatcher.platformBrightness;
      }

      if (mounted) {
        setState(() {
          if (finalBrightness == Brightness.dark) {
            _backgroundColor = Colors.black;
            _textColor = Colors.white;
            _cardBackgroundColor = Colors.grey.shade800;
            _cardTextColor = Colors.white;
          } else {
            _backgroundColor = Colors.white;
            _textColor = Colors.black;
            _cardBackgroundColor = Colors.white;
            _cardTextColor = Colors.black;
          }
        });
      }
    } catch (e) {
      print('Erreur de chargement des préférences de thème : $e');
    }
  }

  Future<void> _loadDayMemories() async {
    User? currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return;
    try {
      DateTime startOfDay = DateTime(
        widget.selectedDay.year,
        widget.selectedDay.month,
        widget.selectedDay.day,
      );
      DateTime endOfDay = startOfDay.add(const Duration(days: 1));
      List<Map<String, dynamic>> memories = [];

      // --- CHARGEMENT DES JOURNÉES ---
      if (!widget.isPinningMode || widget.pinItemType == 'journee') {
        QuerySnapshot journeesSnapshot =
            await FirebaseFirestore.instance
                .collection('journees')
                .where('userId', isEqualTo: currentUser.uid)
                .where(
                  'date',
                  isGreaterThanOrEqualTo: Timestamp.fromDate(startOfDay),
                )
                .where('date', isLessThan: Timestamp.fromDate(endOfDay))
                .get();

        for (var doc in journeesSnapshot.docs) {
          var data = doc.data() as Map<String, dynamic>;

          // Parsing sécurisé de la note en int?
          int? parsedNote;
          final rawNote = data['note'];
          if (rawNote is int) {
            parsedNote = rawNote;
          } else if (rawNote is String) {
            parsedNote = int.tryParse(rawNote.split('/').first.trim());
          }

          String? emojiValue = data['emoji']?.toString();
          String qualiteValue = data['qualite']?.toString() ?? 'normale';

          List<String> motsClesList = [];
          if (data['motsCles'] != null) {
            try {
              motsClesList = List<String>.from(data['motsCles']);
            } catch (_) {}
          }

          memories.add({
            'type': 'journee',
            'id': doc.id,
            'texte': data['texte1'] ?? data['texte'] ?? '',
            'date': (data['date'] as Timestamp).toDate(),
            'estPublic': data['estPublic'] ?? false,
            'emoji': emojiValue,
            'note': parsedNote, // Stocké en int?
            'motsCles': motsClesList,
            'qualite': qualiteValue,
            'cardColor': data['cardColor']?.toString(),
          });
        }
      }

      // --- CHARGEMENT DES SOUVENIRS ---
      if (!widget.isPinningMode || widget.pinItemType == 'souvenir') {
        QuerySnapshot souvenirsSnapshot =
            await FirebaseFirestore.instance
                .collection('souvenirs')
                .where('userId', isEqualTo: currentUser.uid)
                .where(
                  'date',
                  isGreaterThanOrEqualTo: Timestamp.fromDate(startOfDay),
                )
                .where('date', isLessThan: Timestamp.fromDate(endOfDay))
                .get();

        for (var doc in souvenirsSnapshot.docs) {
          var data = doc.data() as Map<String, dynamic>;

          String? qualiteStr = data['qualite']?.toString();
          int noteQualiteInt =
              data['noteQualite'] is int
                  ? data['noteQualite']
                  : int.tryParse(data['noteQualite']?.toString() ?? '0') ?? 0;

          memories.add({
            'type': 'souvenir',
            'id': doc.id,
            'texte': data['texte'] ?? '',
            'date': (data['date'] as Timestamp).toDate(),
            'estPublic': data['estPublic'] ?? false,
            'qualite': qualiteStr,
            'noteQualite': noteQualiteInt,
            'cardColor': data['cardColor']?.toString(),
            'photoUrls':
                data['photoUrls'] != null
                    ? List<String>.from(data['photoUrls'])
                    : [],
            'isRepost': data['isRepost'] ?? false,
            'repostedFromUserId': data['repostedFromUserId'],
            'repostedFromUserName': data['repostedFromUserName'],
          });
        }
      }

      memories.sort(
        (a, b) => (b['date'] as DateTime).compareTo(a['date'] as DateTime),
      );

      if (mounted) {
        setState(() {
          _dayMemories = memories;
        });
      }
    } catch (e) {
      debugPrint('Erreur détaillée lors du chargement des mémoires : $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur de chargement : ${e.toString()}')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Brightness>(
      valueListenable: appBrightnessNotifier,
      builder: (context, brightness, child) {
        final isDark = brightness == Brightness.dark;
        final backgroundColor = isDark ? Colors.black : Colors.white;
        final textColor = isDark ? Colors.white : Colors.black;

        return Scaffold(
          backgroundColor: backgroundColor,
          appBar: AppBar(
            title: Text(
              widget.isPinningMode
                  ? (AppLocalizations.of(context)?.selectItemToPin ??
                      'Sélectionnez un élément')
                  : '${AppLocalizations.of(context)?.memoriesForDate ?? 'Souvenirs du'} ${DateFormat('dd/MM/yyyy').format(widget.selectedDay)}',
              style: TextStyle(color: textColor),
            ),
            centerTitle: true,
            backgroundColor: backgroundColor,
            iconTheme: IconThemeData(color: textColor),
          ),
          body:
              _dayMemories.isEmpty
                  ? _buildEmptyState(textColor)
                  : ListView.builder(
                    itemCount: _dayMemories.length,
                    itemBuilder: (context, index) {
                      return _buildMemoryCard(
                        _dayMemories[index],
                        isDark,
                        textColor,
                      );
                    },
                  ),
        );
      },
    );
  }

  Widget _buildEmptyState(Color textColor) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.memory,
            size: 100,
            color: textColor.withValues(alpha: 0.5),
          ),
          const SizedBox(height: 20),
          Text(
            AppLocalizations.of(context)?.noMemoriesForDate ??
                'Aucun souvenir pour cette date',
            style: TextStyle(
              color: textColor.withValues(alpha: 0.7),
              fontSize: 18,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMemoryCard(
    Map<String, dynamic> memory,
    bool isDark,
    Color textColor,
  ) {
    return FutureBuilder<Map<String, String>>(
      future: _getCardColors(memory['type'], localCardColor: memory['cardColor'] as String?),
      builder: (context, snapshot) {
        final colors = snapshot.data ?? {};
        final String colorPref = colors['color'] ?? 'bleu';
        final bool isDark = appBrightnessNotifier.value == Brightness.dark;

        Color cardColor;
        switch (colorPref) {
          case 'noir':
            cardColor = isDark ? Colors.grey.shade900 : Colors.black87;
            break;
          case 'rouge':
            cardColor = isDark ? Colors.red.shade900 : Colors.red.shade400;
            break;
          case 'vert':
            cardColor = isDark ? Colors.green.shade900 : Colors.green.shade400;
            break;
          case 'orange':
            cardColor =
                isDark ? Colors.orange.shade900 : Colors.orange.shade400;
            break;
          case 'jaune':
            cardColor =
                isDark ? Colors.yellow.shade900 : Colors.yellow.shade600;
            break;
          case 'violet':
            cardColor =
                isDark ? Colors.purple.shade900 : Colors.purple.shade300;
            break;
          case 'rose':
            cardColor = isDark ? Colors.pink.shade900 : Colors.pink.shade300;
            break;
          case 'blanc':
            cardColor = isDark ? Colors.grey.shade300 : Colors.white;
            break;
          case 'bleu':
          default:
            cardColor = isDark ? Colors.blue.shade900 : Colors.blue.shade300;
            break;
        }

        final Color cardEnd = isDark ? Colors.grey.shade900 : Colors.white;
        final Color textCol =
            cardColor.computeLuminance() > 0.5 ? Colors.black87 : Colors.white;

        return GestureDetector(
          onTap: () {
            if (widget.isPinningMode) {
              Navigator.of(context).pop(memory);
            } else if (memory['type'] == 'journee') {
              final journee = JourneeModel(
                id: memory['id'],
                texte: memory['texte'],
                date: memory['date'],
                estPublic: memory['estPublic'],
                emoji: memory['emoji'],
                note: memory['note'] as int?,
                motsCles: List<String>.from(memory['motsCles'] ?? []),
                userId: FirebaseAuth.instance.currentUser?.uid,
                qualite: memory['qualite'] ?? 'normale',
              );
              _showPopupCard(context, journee);
            } else if (memory['type'] == 'souvenir') {
              showDialog(
                context: context,
                builder:
                    (ctx) => AlertDialog(
                      title: Text(
                        'Souvenir (${DateFormat('dd/MM/yyyy').format(memory['date'] as DateTime)})',
                      ),
                      content: SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(memory['texte']?.toString() ?? ''),
                            if (memory['photoUrls'] is List &&
                                (memory['photoUrls'] as List).isNotEmpty) ...[
                              const SizedBox(height: 12),
                              ...((memory['photoUrls'] as List).map(
                                (url) => Padding(
                                  padding: const EdgeInsets.only(bottom: 8.0),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: Image.network(
                                      url.toString(),
                                      fit: BoxFit.cover,
                                      errorBuilder:
                                          (_, __, ___) =>
                                              const SizedBox.shrink(),
                                    ),
                                  ),
                                ),
                              )),
                            ],
                          ],
                        ),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: Text(AppLocalizations.of(context)?.close ?? 'Fermer'),
                        ),
                      ],
                    ),
              );
            }
          },
          child: Card(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            elevation: 4,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(15),
              side:
                  widget.isPinningMode
                      ? BorderSide(
                        color: Theme.of(context).colorScheme.primary,
                        width: 2,
                      )
                      : BorderSide.none,
            ),
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(15),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [cardColor, cardEnd],
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          memory['type'] == 'journee'
                              ? (AppLocalizations.of(context)?.journeeLabel ??
                                  'Journée')
                              : (AppLocalizations.of(context)?.souvenirLabel ??
                                  'Souvenir'),
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: textCol,
                          ),
                        ),
                        if (!widget.isPinningMode)
                          PopupMenuButton<String>(
                            icon: Icon(Icons.more_vert, color: textCol),
                            onSelected:
                                (action) => _handleMemoryAction(memory, action),
                            itemBuilder:
                                (context) => [
                                  PopupMenuItem(
                                    value: 'modifier',
                                    child: Text(
                                      AppLocalizations.of(context)?.modifyBtn ??
                                          'Modifier',
                                    ),
                                  ),
                                  PopupMenuItem(
                                    value: 'supprimer',
                                    child: Text(
                                      AppLocalizations.of(context)?.deleteBtn ??
                                          'Supprimer',
                                    ),
                                  ),
                                ],
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      memory['texte'],
                      style: TextStyle(fontSize: 15, color: textCol),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      DateFormat(
                        'dd MMMM yyyy HH:mm',
                        Localizations.localeOf(context).toLanguageTag(),
                      ).format(memory['date']),
                      style: TextStyle(
                        fontSize: 12,
                        color: textCol.withValues(alpha: 0.7),
                      ),
                    ),
                    const SizedBox(height: 8),

                    if (memory['type'] == 'journee' && memory['note'] != null)
                      Row(
                        children: [
                          Icon(
                            Icons.star,
                            size: 16,
                            color: _getNoteColor(memory['note']),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            'Note: ${memory['note']}',
                            style: TextStyle(
                              color: _getNoteColor(memory['note']),
                            ),
                          ),
                          if (memory['emoji'] != null) ...[
                            const SizedBox(width: 10),
                            Text(
                              memory['emoji'],
                              style: const TextStyle(fontSize: 20),
                            ),
                          ],
                        ],
                      )
                    else if (memory['type'] == 'souvenir' &&
                        memory['qualite'] != null)
                      Row(children: [_getQualiteChip(memory['qualite'])]),

                    const Divider(height: 20),

                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Icon(
                              memory['estPublic']
                                  ? Icons.public
                                  : Icons.lock_outline,
                              size: 16,
                              color:
                                  memory['estPublic']
                                      ? Colors.green
                                      : Colors.red,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              memory['estPublic']
                                  ? (AppLocalizations.of(
                                        context,
                                      )?.publicLabel ??
                                      'Public')
                                  : (AppLocalizations.of(
                                        context,
                                      )?.privateLabel ??
                                      'Privé'),
                              style: TextStyle(
                                color:
                                    memory['estPublic']
                                        ? Colors.green
                                        : Colors.red,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  void _showPopupCard(BuildContext context, JourneeModel journee) {
    final isDark = appBrightnessNotifier.value == Brightness.dark;

    bool isSearching = false;
    String? searchError;
    List<MapEntry<JourneeModel, double>>? displayedSimilarities;
    DateTime? lastSearchDate;
    bool hasResultsInCache = false;

    Future<void> loadCache() async {
      if (journee.id == null) return;
      final doc =
          await FirebaseFirestore.instance
              .collection('journees')
              .doc(journee.id)
              .get();
      if (!doc.exists) return;
      final data = doc.data();
      final cache = data?['similarJourneesCache'] as Map<String, dynamic>?;
      final ts = data?['lastSimilaritySearchDate'] as Timestamp?;
      if (ts != null) lastSearchDate = ts.toDate();
      if (cache != null && cache.isNotEmpty) {
        hasResultsInCache = true;
        final futures =
            cache.entries.map((entry) async {
              final d =
                  await FirebaseFirestore.instance
                      .collection('journees')
                      .doc(entry.key)
                      .get();
              if (d.exists) {
                return MapEntry(
                  JourneeModel.fromFirestore(d),
                  (entry.value as num).toDouble(),
                );
              }
              return null;
            }).toList();
        final results =
            (await Future.wait(futures))
                .whereType<MapEntry<JourneeModel, double>>()
                .toList();
        results.sort((a, b) => b.value.compareTo(a.value));
        displayedSimilarities = results;
      }
    }

    final Future<void> cacheFuture = loadCache();

    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: '',
      barrierColor: Colors.transparent,
      transitionDuration: const Duration(milliseconds: 280),
      transitionBuilder: (ctx, anim1, anim2, child) {
        return FadeTransition(
          opacity: CurvedAnimation(parent: anim1, curve: Curves.easeOut),
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.90, end: 1.0).animate(
              CurvedAnimation(parent: anim1, curve: Curves.easeOutBack),
            ),
            child: child,
          ),
        );
      },
      pageBuilder: (ctx, anim1, anim2) {
        return BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 14.0, sigmaY: 14.0),
          child: Material(
            color: Colors.black.withValues(alpha: 0.55),
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 24,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: MediaQuery.of(context).size.height * 0.85,
                      maxWidth: MediaQuery.of(context).size.width,
                    ),
                    child: Container(
                      decoration: BoxDecoration(
                        color: isDark ? Colors.grey.shade900 : Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: const [
                          BoxShadow(
                            color: Colors.black38,
                            blurRadius: 24,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // Header
                          Padding(
                            padding: const EdgeInsets.fromLTRB(20, 16, 8, 0),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    DateFormat(
                                      'dd/MM/yyyy',
                                    ).format(journee.date),
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color:
                                          isDark
                                              ? Colors.white
                                              : Colors.black87,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  icon: Icon(
                                    Icons.close,
                                    color:
                                        isDark
                                            ? Colors.grey.shade400
                                            : Colors.grey.shade600,
                                  ),
                                  onPressed: () => Navigator.of(ctx).pop(),
                                ),
                              ],
                            ),
                          ),
                          // Content + Similarités
                          Flexible(
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.fromLTRB(
                                20,
                                10,
                                20,
                                20,
                              ),
                              child: StatefulBuilder(
                                builder: (dialogCtx, setStateDialog) {
                                  Future<void> handleSearch() async {
                                    final uid =
                                        FirebaseAuth.instance.currentUser?.uid;
                                    if (uid == null) return;
                                    final userDoc =
                                        await FirebaseFirestore.instance
                                            .collection('users')
                                            .doc(uid)
                                            .get();
                                    final bool isVip =
                                        userDoc.data()?['isVip'] == true;

                                    if (!isVip) {
                                      if (dialogCtx.mounted) {
                                        showVipPromotionPopup(
                                          dialogCtx,
                                          AppLocalizations.of(
                                                dialogCtx,
                                              )?.similarJourneesTitle ??
                                              "Journées Similaires",
                                        );
                                      }
                                      return;
                                    }

                                    if (!dialogCtx.mounted) return;
                                    setStateDialog(() {
                                      isSearching = true;
                                      searchError = null;
                                    });
                                    try {
                                      final newResults =
                                          await _findSimilarJournees(
                                            journee,
                                            searchAfter: lastSearchDate,
                                          );
                                      final Map<String, MapEntry<JourneeModel, double>> mergedById = {};
                                      for (final entry in displayedSimilarities ?? const <MapEntry<JourneeModel, double>>[]) {
                                        if (entry.key.id != null) {
                                          mergedById[entry.key.id!] = entry;
                                        }
                                      }
                                      for (final entry in newResults.entries) {
                                        if (entry.key.id != null) {
                                          mergedById[entry.key.id!] = entry;
                                        }
                                      }
                                      final mergedList = mergedById.values.toList()
                                        ..sort((a, b) => b.value.compareTo(a.value));

                                      if (journee.id != null) {
                                        await FirebaseFirestore.instance
                                            .collection('journees')
                                            .doc(journee.id)
                                            .set({
                                              'similarJourneesCache': {
                                                for (final e in mergedList)
                                                  if (e.key.id != null)
                                                    e.key.id!: e.value,
                                              },
                                              'lastSimilaritySearchDate':
                                                  FieldValue.serverTimestamp(),
                                            }, SetOptions(merge: true));
                                      }
                                      if (dialogCtx.mounted) {
                                        setStateDialog(() {
                                          displayedSimilarities = mergedList;
                                          hasResultsInCache = mergedList.isNotEmpty;
                                          lastSearchDate = DateTime.now();
                                        });
                                      }
                                    } catch (e) {
                                      if (dialogCtx.mounted) {
                                        setStateDialog(() {
                                          searchError = "Erreur: ${e.toString()}";
                                        });
                                      }
                                    } finally {
                                      if (dialogCtx.mounted) {
                                        setStateDialog(() {
                                          isSearching = false;
                                        });
                                      }
                                    }
                                  }

                                  return FutureBuilder(
                                    future: cacheFuture,
                                    builder: (context, snapshot) {
                                      if (snapshot.connectionState ==
                                          ConnectionState.waiting) {
                                        return const Center(
                                          child: CircularProgressIndicator(),
                                        );
                                      }
                                      return Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          if (journee.emoji != null) ...[
                                            Text(
                                              journee.emoji!,
                                              style: const TextStyle(
                                                fontSize: 36,
                                              ),
                                            ),
                                            const SizedBox(height: 8),
                                          ],
                                          Text(
                                            journee.texte1 ?? '',
                                            style: TextStyle(
                                              fontSize: 15,
                                              height: 1.65,
                                              color:
                                                  isDark
                                                      ? Colors.grey.shade100
                                                      : Colors.black87,
                                            ),
                                          ),
                                          if (journee.note != null) ...[
                                            const SizedBox(height: 14),
                                            Row(
                                              children: [
                                                const Icon(
                                                  Icons.star_rounded,
                                                  color: Colors.amber,
                                                  size: 20,
                                                ),
                                                const SizedBox(width: 6),
                                                Text(
                                                  'Note : ${journee.note}',
                                                  style: TextStyle(
                                                    fontWeight: FontWeight.bold,
                                                    color:
                                                        Colors
                                                            .blueGrey
                                                            .shade700,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                          if (searchError != null) ...[
                                            const SizedBox(height: 12),
                                            Text(
                                              searchError!,
                                              style: const TextStyle(
                                                color: Colors.red,
                                              ),
                                            ),
                                          ] else if (displayedSimilarities !=
                                                  null &&
                                              displayedSimilarities!
                                                  .isNotEmpty) ...[
                                            const SizedBox(height: 16),
                                            Text(
                                              AppLocalizations.of(
                                                    context,
                                                  )?.similarJourneesTitle ??
                                                  'Journées similaires',
                                              style: TextStyle(
                                                fontSize: 16,
                                                fontWeight: FontWeight.bold,
                                                color: Theme.of(context).colorScheme.primary,
                                              ),
                                            ),
                                            const SizedBox(height: 8),
                                            ...displayedSimilarities!.map(
                                              (entry) => Card(
                                                margin:
                                                    const EdgeInsets.symmetric(
                                                      vertical: 4,
                                                    ),
                                                child: ListTile(
                                                  title: Text(
                                                    DateFormat(
                                                      'd MMMM yyyy',
                                                      Localizations.localeOf(context).toLanguageTag(),
                                                    ).format(entry.key.date),
                                                  ),
                                                  subtitle: Text(
                                                    entry.key.texte1 ?? '',
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                  trailing: Text(
                                                    '${entry.value.toStringAsFixed(0)}%',
                                                    style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.bold,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ] else if (lastSearchDate != null &&
                                              !hasResultsInCache) ...[
                                            const SizedBox(height: 12),
                                            Text(
                                              AppLocalizations.of(
                                                    context,
                                                  )?.noSimilarJourneesFound ??
                                                  'Aucune journée similaire trouvée.',
                                              style: TextStyle(
                                                fontStyle: FontStyle.italic,
                                                color:
                                                    isDark
                                                        ? Colors.white54
                                                        : Colors.grey,
                                              ),
                                            ),
                                          ],
                                          const SizedBox(height: 20),
                                          Center(
                                            child:
                                                isSearching
                                                    ? const CircularProgressIndicator()
                                                    : ElevatedButton.icon(
                                                      icon: Icon(
                                                        hasResultsInCache
                                                            ? Icons.sync
                                                            : Icons.search,
                                                      ),
                                                      label: Text(
                                                        hasResultsInCache
                                                            ? (AppLocalizations.of(
                                                                  context,
                                                                )?.updateSimilarJourneesBtn ??
                                                                'Mettre à jour')
                                                            : (AppLocalizations.of(
                                                                  context,
                                                                )?.searchSimilarJourneesBtn ??
                                                                'Rechercher des journées similaires'),
                                                      ),
                                                      onPressed: handleSearch,
                                                      style: ElevatedButton.styleFrom(
                                                        backgroundColor:
                                                            Colors
                                                                .blue
                                                                .shade700,
                                                        foregroundColor:
                                                            Colors.white,
                                                        shape: RoundedRectangleBorder(
                                                          borderRadius:
                                                              BorderRadius.circular(
                                                                20,
                                                              ),
                                                        ),
                                                      ),
                                                    ),
                                          ),
                                        ],
                                      );
                                    },
                                  );
                                },
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Future<Map<JourneeModel, double>> _findSimilarJournees(
    JourneeModel selectedJournee, {
    DateTime? searchAfter,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return {};

    final selectedText =
        selectedJournee.texte1 ?? selectedJournee.commentaire ?? '';
    if (selectedText.trim().isEmpty) return {};

    Query journeesQuery = FirebaseFirestore.instance
        .collection('journees')
        .where('userId', isEqualTo: user.uid);

    if (searchAfter != null) {
      journeesQuery = journeesQuery.where(
        'date',
        isGreaterThan: Timestamp.fromDate(searchAfter),
      );
    }

    final allJourneesSnapshot = await journeesQuery.limit(30).get();
    final similarJourneesFutures = <Future<MapEntry<JourneeModel, double>?>>[];

    // 🛡️ CORRECTION : Filtrer la journée courante en mémoire (car 'id' est FieldPath.documentId)
    final docsToCompare = allJourneesSnapshot.docs
        .where((doc) => doc.id != selectedJournee.id)
        .take(5);

    for (var doc in docsToCompare) {
      final journee = JourneeModel.fromFirestore(doc);
      final journeeText = journee.texte1 ?? journee.commentaire ?? '';
      if (journeeText.isEmpty) continue;

      similarJourneesFutures.add(
        _calculateSimilarity(selectedText, journeeText).then((similarity) {
          if (similarity > 30) {
            return MapEntry(journee, similarity);
          }
          return null;
        }),
      );
    }

    final results = await Future.wait(similarJourneesFutures);
    final similarJournees = <JourneeModel, double>{};
    for (var result in results) {
      if (result != null) {
        similarJournees[result.key] = result.value;
      }
    }

    final sortedEntries =
        similarJournees.entries.toList()
          ..sort((a, b) => b.value.compareTo(a.value));

    return Map.fromEntries(sortedEntries.take(5));
  }

  Future<double> _calculateSimilarity(String text1, String text2) async {
    if (text1.isEmpty || text2.isEmpty) {
      return 0.0;
    }
    try {
      final content = await AiService.generateCompletion(
        maxTokens: 10,
        temperature: 0.1,
        messages: [
          {
            'role': 'user',
            'content':
                '''Compare sémantiquement les deux textes suivants. Donne un pourcentage de similarité basé sur le contenu, le ton et les thèmes.
                Réponds UNIQUEMENT avec un nombre entier entre 0 et 100 suivi de "/100". Exemple : "75/100".

                Texte 1: "$text1"
                Texte 2: "$text2"''',
          },
        ],
      );

      final match = RegExp(r'(\d+)').firstMatch(content);
      if (match != null) {
        return double.tryParse(match.group(1)!) ?? 0.0;
      }
      return 0.0;
    } catch (e) {
      print('Exception during similarity calculation: $e');
      return 0.0;
    }
  }

  void _modifierJournee(JourneeModel journee) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => JourneePage(journeeToEdit: journee),
      ),
    );
  }

  bool _isSameDay(DateTime date1, DateTime date2) {
    return date1.year == date2.year &&
        date1.month == date2.month &&
        date1.day == date2.day;
  }

  Future<bool> _canModify(String collection, String? docId) async {
    if (docId == null) return false;

    final docRef = FirebaseFirestore.instance.collection(collection).doc(docId);
    final docSnapshot = await docRef.get();

    if (!docSnapshot.exists) return true;

    final data = docSnapshot.data();
    final lastModifiedTimestamp = data?['dateDerniereModif'] as Timestamp?;

    if (lastModifiedTimestamp == null) {
      return true; // Jamais modifié
    }

    final lastModifiedDate = lastModifiedTimestamp.toDate();
    final now = DateTime.now();

    return !_isSameDay(lastModifiedDate, now);
  }

  void _handleMemoryAction(Map<String, dynamic> memory, String action) async {
    final String docId = memory['id'];
    final String collection =
        memory['type'] == 'journee' ? 'journees' : 'souvenirs';
    final currentUser = FirebaseAuth.instance.currentUser;

    if (action == 'modifier') {
      bool canModify = await _canModify(collection, docId);
      if (!mounted) return;

      if (canModify) {
        bool? wasModified;
        final fullDoc =
            await FirebaseFirestore.instance
                .collection(collection)
                .doc(docId)
                .get();
        if (!mounted) return;

        if (memory['type'] == 'journee') {
          JourneeModel journee =
              fullDoc.exists
                  ? JourneeModel.fromFirestore(fullDoc)
                  : JourneeModel(
                    id: docId,
                    texte: memory['texte'],
                    estPublic: memory['estPublic'],
                    date: memory['date'],
                    emoji: memory['emoji'],
                    note: memory['note'] as int?,
                    userId: currentUser?.uid,
                    qualite: memory['qualite'] ?? 'normale',
                  );
          wasModified = await Navigator.push<bool>(
            context,
            MaterialPageRoute(
              builder: (context) => JourneePage(journeeToEdit: journee),
            ),
          );
        } else if (memory['type'] == 'souvenir') {
          SouvenirQualite qualiteEnum = SouvenirQualite.values.firstWhere(
            (e) => e.name == (memory['qualite'] as String?),
            orElse: () => SouvenirQualite.nostalgie,
          );

          SouvenirModel souvenir =
              fullDoc.exists
                  ? SouvenirModel.fromFirestore(fullDoc)
                  : SouvenirModel(
                    id: docId,
                    userId: currentUser?.uid ?? '',
                    texte: memory['texte'] ?? '',
                    date: memory['date'] as DateTime,
                    estPublic: memory['estPublic'] ?? false,
                    qualite: qualiteEnum,
                    noteQualite: memory['noteQualite'] ?? 0,
                    photoUrls: List<String>.from(memory['photoUrls'] ?? []),
                    isRepost: memory['isRepost'] ?? false,
                    repostedFromUserId: memory['repostedFromUserId'],
                    repostedFromUserName: memory['repostedFromUserName'],
                  );

          wasModified = await Navigator.push<bool>(
            context,
            MaterialPageRoute(
              builder: (context) => SouvenirPage(souvenirToEdit: souvenir),
            ),
          );
        }

        if (wasModified == true) {
          await FirebaseFirestore.instance
              .collection(collection)
              .doc(docId)
              .set({
                'dateDerniereModif': FieldValue.serverTimestamp(),
              }, SetOptions(merge: true));
          _loadDayMemories();
        }
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context)?.alreadyModifiedTodayMessage ??
                  'Vous avez déjà modifié cet élément aujourd\'hui.',
            ),
            backgroundColor: Colors.orange,
          ),
        );
      }
    } else if (action == 'supprimer') {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (confirmCtx) => AlertDialog(
          title: Text(AppLocalizations.of(context)?.delete ?? 'Supprimer ?'),
          content: const Text('Voulez-vous vraiment supprimer cet élément ? Cette action est irréversible.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(confirmCtx, false),
              child: Text(AppLocalizations.of(context)?.cancel ?? 'Annuler'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(confirmCtx, true),
              style: TextButton.styleFrom(foregroundColor: Colors.red),
              child: Text(AppLocalizations.of(context)?.delete ?? 'Supprimer'),
            ),
          ],
        ),
      );
      if (confirm != true || !mounted) return;
      try {
        await FirebaseFirestore.instance
            .collection(collection)
            .doc(docId)
            .delete();
        if (!mounted) return;
        _loadDayMemories();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context)?.memoryDeletedSuccess ??
                  'Mémoire supprimée avec succès',
            ),
          ),
        );
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur lors de la suppression : $e')),
        );
      }
    }
  }

  Color _getNoteColor(dynamic note) {
    try {
      int noteValue;
      if (note is String) {
        if (note.contains('/')) {
          noteValue = int.parse(note.split('/').first);
        } else {
          noteValue = int.parse(note);
        }
      } else if (note is int) {
        noteValue = note;
      } else {
        return Colors.grey;
      }

      if (noteValue <= 20) return Colors.red.shade700;
      if (noteValue <= 40) return Colors.orange.shade700;
      if (noteValue <= 60) return Colors.amber.shade700;
      if (noteValue <= 80) return Colors.green.shade500;
      return Colors.green.shade700;
    } catch (e) {
      return Colors.grey;
    }
  }

  Future<Map<String, String>> _getCardColors(String type, {String? localCardColor}) async {
    final prefs = await SharedPreferences.getInstance();
    final bool forceGlobal = type == 'journee'
        ? (prefs.getBool('forceGlobalJourneeColor') ?? false)
        : (prefs.getBool('forceGlobalSouvenirColor') ?? false);
    final String globalColor = type == 'journee'
        ? (prefs.getString('journeeCardColor') ?? 'bleu')
        : (prefs.getString('cardColor') ?? 'bleu');
    final color = (forceGlobal || localCardColor == null || localCardColor.isEmpty)
        ? globalColor
        : localCardColor;
    return {'color': color};
  }

  Widget _getQualiteChip(String qualite) {
    Color chipColor;
    final l10n = AppLocalizations.of(context);
    String qualiteLabel;
    switch (qualite) {
      case 'nostalgie':
        chipColor = Colors.purple;
        qualiteLabel = l10n?.qualiteNostalgie ?? 'Nostalgie';
        break;
      case 'jamaisOublie':
        chipColor = Colors.blue;
        qualiteLabel = l10n?.qualiteJamaisOublie ?? 'Jamais Oublié';
        break;
      case 'bonheur':
        chipColor = Colors.green;
        qualiteLabel = l10n?.qualiteBonheur ?? 'Bonheur';
        break;
      default:
        chipColor = Colors.grey;
        qualiteLabel = 'Inconnu';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: chipColor.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        qualiteLabel,
        style: TextStyle(color: chipColor, fontSize: 12),
      ),
    );
  }
}
