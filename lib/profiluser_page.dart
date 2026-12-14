import 'l10n/app_localizations.dart';
import 'dart:math';
import 'dart:ui';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shake/shake.dart';
import 'souvenir_model.dart';
import 'journee_model.dart';

// Modèles pour la clarté des pop-ups
class Souvenir {
  final String id;
  final String texte;
  final DateTime date;
  final List<String> photoUrls;
  final String shape;
  final String color;

  Souvenir({
    required this.id,
    required this.texte,
    required this.date,
    required this.photoUrls,
    this.shape = 'carrer',
    this.color = 'bleu',
  });

  factory Souvenir.fromFirestore(DocumentSnapshot doc) {
    final Map<String, dynamic> data =
        doc.data() as Map<String, dynamic>? ?? {};
    final Timestamp? dateTimestamp = data['date'] as Timestamp?;

    return Souvenir(
      id: doc.id,
      texte: data['texte']?.toString() ?? 'Souvenir sans texte',
      date: dateTimestamp?.toDate() ?? DateTime.now(),
      photoUrls: data['photoUrls'] is List
          ? (data['photoUrls'] as List).whereType<String>().toList()
          : const [],
    );
  }
}

class PinnedItemState {
  final Map<String, dynamic> data;
  final int originalIndex;
  bool isFloating;

  PinnedItemState({
    required this.data,
    required this.originalIndex,
    this.isFloating = false,
  });
}

class ProfileUserPage extends StatefulWidget {
  final String userId;
  const ProfileUserPage({super.key, required this.userId});

  @override
  _ProfileUserPageState createState() => _ProfileUserPageState();
}

class _ProfileUserPageState extends State<ProfileUserPage> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final User? currentUser = FirebaseAuth.instance.currentUser;

  late Future<Map<String, dynamic>> _profileDataFuture;
  late ShakeDetector _shakeDetector;

  List<Souvenir> _allSouvenirs = [];
  List<Souvenir> _displayedSouvenirs = [];
  List<Souvenir> _hiddenSouvenirs = [];
  final int _maxFloatingSouvenirs = 8;
  Map<String, double> _souvenirZOrders = {};

  List<PinnedItemState> _pinnedJourneesState = [];
  List<PinnedItemState> _pinnedSouvenirsState = [];
  bool _arePinsFloating = false;

  bool _isFideliteActive = false;
  bool _isAutobiographieVisible = false;
  bool _isDarkMode = false;
  bool _profileCardBlurEnabled = false;

  // --- DÉBUT : VARIABLES D'ÉTAT POUR LES LIKES ---
  final Random _random = Random();
  int _likeCount = 0;
  Offset _heartPosition = const Offset(50, 150);
  int _heartClickCount = 0;
  int _requiredHeartClicks = 1;
  int _spamWarningCount = 0;
  bool _likesBlocked = false;
  Color _heartColor = Colors.red;
  double _heartSize = 40.0;
  // --- FIN : VARIABLES D'ÉTAT POUR LES LIKES ---

  // --- DÉBUT : VARIABLES POUR LES AMIS ---
  int _friendCount = 0;
  int _mutualFriendsCount = 0;
  List<String> _currentUserFriends = [];
  Future<QuerySnapshot>? _chaptersFuture;
  // --- FIN : VARIABLES POUR LES AMIS ---

  @override
  void initState() {
    super.initState();
    _loadThemeAndPreferences();
    _profileDataFuture = _loadProfileData();

    // Initialise le nombre de clics requis pour le premier cœur
    _requiredHeartClicks = _random.nextInt(10) + 1;

    _shakeDetector = ShakeDetector.autoStart(
      onPhoneShake: _togglePinnedItemsState,
      shakeThresholdGravity: 1.9,
    );
  }

  @override
  void dispose() {
    _shakeDetector.stopListening();
    super.dispose();
  }

  void _togglePinnedItemsState(ShakeEvent event) {
    if (!mounted) return;
    setState(() {
      _arePinsFloating = !_arePinsFloating;
      for (var item in _pinnedJourneesState) {
        if (item.data.isNotEmpty) item.isFloating = _arePinsFloating;
      }
      for (var item in _pinnedSouvenirsState) {
        if (item.data.isNotEmpty) item.isFloating = _arePinsFloating;
      }
    });
  }

  Future<void> _loadThemeAndPreferences() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final themeMode = prefs.getString('themeMode') ?? 'system';
      if (mounted) {
        setState(() {
          if (themeMode == 'dark') {
            _isDarkMode = true;
          } else if (themeMode == 'light') {
            _isDarkMode = false;
          } else {
            _isDarkMode =
                WidgetsBinding.instance.platformDispatcher.platformBrightness ==
                Brightness.dark;
          }
          _profileCardBlurEnabled =
              prefs.getBool('profileCardBlurEnabled') ?? false;
        });
      }
    } catch (e) {
      print("Erreur de chargement du thème: $e");
    }
  }

  Future<Map<String, dynamic>> _loadProfileData() async {
    try {
      final userDataDoc =
          await _firestore.collection('users').doc(widget.userId).get();
      if (!userDataDoc.exists) {
        throw Exception("L'utilisateur n'existe pas.");
      }
      final data = userDataDoc.data() as Map<String, dynamic>;

      // CHARGEMENT RÉEL DES AMIS DEPUIS LA COLLECTION 'friends'
      final profileFriendsSnap =
          await _firestore
              .collection('friends')
              .where('users', arrayContains: widget.userId)
              .get();

      final Set<String> profileUserFriends = {};
      for (var doc in profileFriendsSnap.docs) {
        final users = List<String>.from(doc.data()['users'] ?? []);
        final friendId = users.firstWhere(
          (id) => id != widget.userId,
          orElse: () => '',
        );
        if (friendId.isNotEmpty) profileUserFriends.add(friendId);
      }

      // Amis de l'utilisateur connecté pour calculer les amis communs
      if (currentUser != null && currentUser!.uid != widget.userId) {
        final currentFriendsSnap =
            await _firestore
                .collection('friends')
                .where('users', arrayContains: currentUser!.uid)
                .get();

        final Set<String> myFriends = {};
        for (var doc in currentFriendsSnap.docs) {
          final users = List<String>.from(doc.data()['users'] ?? []);
          final friendId = users.firstWhere(
            (id) => id != currentUser!.uid,
            orElse: () => '',
          );
          if (friendId.isNotEmpty) myFriends.add(friendId);
        }
        _currentUserFriends = myFriends.toList();
      }

      final mutualFriends =
          profileUserFriends
              .where((friendId) => _currentUserFriends.contains(friendId))
              .toSet();

      final now = DateTime.now();
      final startOfToday = DateTime(now.year, now.month, now.day);
      final endOfToday = startOfToday.add(const Duration(days: 1));

      final bool isVisitingOther = widget.userId != currentUser?.uid;

      var todaysJourneeBaseQuery = _firestore
          .collection('journees')
          .where('userId', isEqualTo: widget.userId)
          .where('date', isGreaterThanOrEqualTo: startOfToday)
          .where('date', isLessThan: endOfToday);
      if (isVisitingOther) {
        todaysJourneeBaseQuery = todaysJourneeBaseQuery.where(
          'estPublic',
          isEqualTo: true,
        );
      }
      final todaysJourneeQuery = await todaysJourneeBaseQuery.limit(1).get();

      final souvenirsQuery =
          await _firestore
              .collection('souvenirs')
              .where('userId', isEqualTo: widget.userId)
              .where('estPublic', isEqualTo: true)
              .get();

      List<Souvenir> allSouvenirs =
          souvenirsQuery.docs
              .map((doc) => Souvenir.fromFirestore(doc))
              .toList();

      if (mounted) {
        _allSouvenirs = allSouvenirs;
        _allSouvenirs.shuffle();

        final int pinCount = (data['isVip'] ?? false) ? 7 : 3;

        final bool isVisitingOther = widget.userId != currentUser?.uid;
        final List<dynamic> pinnedJourneesRaw = data['pinnedJournees'] ?? [];
        final List<Map<String, dynamic>> sanitizedPinnedJournees = [];
        for (int i = 0; i < pinCount; i++) {
          if (i < pinnedJourneesRaw.length && pinnedJourneesRaw[i] != null) {
            final item = Map<String, dynamic>.from(pinnedJourneesRaw[i]);
            if (isVisitingOther && item['id'] != null) {
              try {
                final jDoc =
                    await _firestore
                        .collection('journees')
                        .doc(item['id'].toString())
                        .get();
                if (!jDoc.exists || (jDoc.data()?['estPublic'] != true)) {
                  sanitizedPinnedJournees.add({});
                  continue;
                }
              } catch (_) {
                sanitizedPinnedJournees.add({});
                continue;
              }
            }
            sanitizedPinnedJournees.add(item);
          } else {
            sanitizedPinnedJournees.add({});
          }
        }
        _pinnedJourneesState = List.generate(
          pinCount,
          (index) => PinnedItemState(
            data: sanitizedPinnedJournees[index],
            originalIndex: index,
          ),
        );

        final List<dynamic> pinnedSouvenirsRaw = data['pinnedSouvenirs'] ?? [];
        final List<Map<String, dynamic>> sanitizedPinnedSouvenirs = [];
        for (int i = 0; i < pinCount; i++) {
          if (i < pinnedSouvenirsRaw.length && pinnedSouvenirsRaw[i] != null) {
            final item = Map<String, dynamic>.from(pinnedSouvenirsRaw[i]);
            if (isVisitingOther && item['id'] != null) {
              try {
                final sDoc =
                    await _firestore
                        .collection('souvenirs')
                        .doc(item['id'].toString())
                        .get();
                if (!sDoc.exists || (sDoc.data()?['estPublic'] != true)) {
                  sanitizedPinnedSouvenirs.add({});
                  continue;
                }
              } catch (_) {
                sanitizedPinnedSouvenirs.add({});
                continue;
              }
            }
            sanitizedPinnedSouvenirs.add(item);
          } else {
            sanitizedPinnedSouvenirs.add({});
          }
        }
        _pinnedSouvenirsState = List.generate(
          pinCount,
          (index) => PinnedItemState(
            data: sanitizedPinnedSouvenirs[index],
            originalIndex: index,
          ),
        );

        final bool blurEnabledFromFirestore =
            data['profileCardBlurEnabled'] ?? false;

        setState(() {
          _likeCount = data['likeCount'] ?? 0;
          _friendCount = profileUserFriends.length;
          _mutualFriendsCount = mutualFriends.length;
          _displayedSouvenirs =
              _allSouvenirs.take(_maxFloatingSouvenirs).toList();
          _hiddenSouvenirs = _allSouvenirs.skip(_maxFloatingSouvenirs).toList();
          _souvenirZOrders.clear();
          for (var i = 0; i < _displayedSouvenirs.length; i++) {
            _souvenirZOrders[_displayedSouvenirs[i].id] = i.toDouble();
          }
          _isFideliteActive = data['isTruthAdjustmentActive'] ?? false;
          _profileCardBlurEnabled = blurEnabledFromFirestore;
        });
      }

      return {
        'userData': userDataDoc,
        'todaysJournee':
            todaysJourneeQuery.docs.isNotEmpty
                ? todaysJourneeQuery.docs.first
                : null,
      };
    } catch (e, stacktrace) {
      print("!!!!!! ERREUR FATALE DANS _loadProfileData !!!!!!");
      print(e);
      print(stacktrace);
      rethrow;
    }
  }

  Future<void> _giveLike() async {
    if (_likesBlocked ||
        widget.userId == currentUser?.uid ||
        currentUser == null)
      return;

    final profileRef = _firestore.collection('users').doc(widget.userId);
    final likeRef = profileRef.collection('likes').doc(currentUser!.uid);

    try {
      String myUsername = currentUser!.displayName ?? '';
      if (myUsername.isEmpty) {
        final myDoc =
            await _firestore.collection('users').doc(currentUser!.uid).get();
        myUsername = (myDoc.data()?['username'] as String?) ?? 'Utilisateur';
      }

      await _firestore.runTransaction((transaction) async {
        final likeSnap = await transaction.get(likeRef);
        final now = DateTime.now();

        if (likeSnap.exists) {
          final lastLiked =
              (likeSnap.data()?['lastLiked'] as Timestamp?)?.toDate();
          final countToday =
              (likeSnap.data()?['dailyCount'] as num?)?.toInt() ?? 0;

          // Limite à 5 likes par jour par profil
          if (lastLiked != null &&
              lastLiked.year == now.year &&
              lastLiked.month == now.month &&
              lastLiked.day == now.day &&
              countToday >= 5) {
            throw Exception('Limite quotidienne de 5 likes atteinte.');
          }

          transaction.set(likeRef, {
            'count': FieldValue.increment(1),
            'dailyCount':
                (lastLiked != null &&
                        lastLiked.day == now.day &&
                        lastLiked.month == now.month &&
                        lastLiked.year == now.year)
                    ? countToday + 1
                    : 1,
            'username': myUsername,
            'lastLiked': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
        } else {
          transaction.set(likeRef, {
            'count': 1,
            'dailyCount': 1,
            'username': myUsername,
            'lastLiked': FieldValue.serverTimestamp(),
          });
        }

        transaction.update(profileRef, {'likeCount': FieldValue.increment(1)});
      });

      if (mounted) {
        setState(() {
          _heartClickCount++;
          _likeCount++;

          if (_heartClickCount >= _requiredHeartClicks) {
            _heartClickCount = 0;
            _requiredHeartClicks = _random.nextInt(10) + 1;
            final size = MediaQuery.of(context).size;
            final newX = _random.nextDouble() * (size.width - 50);
            final newY = _random.nextDouble() * (size.height - 150) + 100;
            _heartPosition = Offset(newX, newY);

            _heartSize = 30.0 + _random.nextDouble() * 30.0;
            const heartColors = [
              Colors.red,
              Colors.pink,
              Colors.purple,
              Colors.redAccent,
              Colors.deepPurpleAccent,
            ];
            _heartColor = heartColors[_random.nextInt(heartColors.length)];
          }
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceAll('Exception: ', '')),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    }
  }

  void _handleSpamClick() {
    if (_likesBlocked) return;

    setState(() {
      _spamWarningCount++;
    });

    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    if (_spamWarningCount >= 3) {
      setState(() {
        _likesBlocked = true;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context)?.likesBlockedSpam ??
                'Likes bloqués en raison du spam.',
          ),
          backgroundColor: Colors.red,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${AppLocalizations.of(context)?.spamWarningMessage ?? 'Avertissement de spam.'} ($_spamWarningCount/3)',
          ),
          backgroundColor: Colors.orange,
        ),
      );
    }
  }

  Future<void> _showLikesPopup() async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(child: CircularProgressIndicator()),
    );

    try {
      final likersSnapshot =
          await _firestore
              .collection('users')
              .doc(widget.userId)
              .collection('likes')
              .orderBy('count', descending: true)
              .limit(100)
              .get();

      final likers = await Future.wait(
        likersSnapshot.docs.map((doc) async {
          final userDoc =
              await _firestore.collection('users').doc(doc.id).get();
          final userData = userDoc.data() as Map<String, dynamic>?;
          final username = userData?['username'] ?? doc.data()['username'];

          return {
            'id': doc.id,
            'username': username ?? 'Utilisateur inconnu',
            'count': doc.data()['count'] ?? 0,
          };
        }),
      );

      if (!mounted) return;
      Navigator.of(context).pop();

      showDialog(
        context: context,
        builder: (context) {
          final isDarkMode = Theme.of(context).brightness == Brightness.dark;
          return AlertDialog(
            backgroundColor: isDarkMode ? Colors.grey[850] : Colors.white,
            title: Text(
              AppLocalizations.of(context)?.peopleWhoLikedProfile ??
                  'Personnes qui ont aimé ce profil',
            ),
            content: SizedBox(
              width: double.maxFinite,
              child:
                  likers.isEmpty
                      ? Center(
                        child: Text(
                          AppLocalizations.of(context)?.noOneLikedYet ??
                              "Personne n'a encore aimé ce profil.",
                        ),
                      )
                      : ListView.builder(
                        shrinkWrap: true,
                        itemCount: likers.length,
                        itemBuilder: (context, index) {
                          final liker = likers[index];
                          final bool isFriend = _currentUserFriends.contains(
                            liker['id'],
                          );

                          return ListTile(
                            title: Text(liker['username'].toString()),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (isFriend)
                                  Icon(
                                    CupertinoIcons.person_2_fill,
                                    color:
                                        Theme.of(context).colorScheme.primary,
                                    size: 20,
                                  ),
                                const SizedBox(width: 8),
                                const Icon(
                                  Icons.favorite,
                                  color: Colors.pink,
                                  size: 16,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  liker['count'].toString(),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
            ),
            actions: [
              TextButton(
                child: Text(AppLocalizations.of(context)?.closeBtn ?? 'Fermer'),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          );
        },
      );
    } catch (e) {
      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Erreur lors du chargement des likes: $e")),
        );
      }
    }
  }

  void _sendSouvenirToBack(Souvenir souvenir) {
    if (_souvenirZOrders.isEmpty) return;
    final minZ = _souvenirZOrders.values.reduce((a, b) => a < b ? a : b);
    setState(() {
      _souvenirZOrders[souvenir.id] = minZ - 1;
    });
  }

  void _handleSouvenirReplacement(Souvenir oldSouvenir) {
    if (!mounted || _hiddenSouvenirs.isEmpty) return;
    setState(() {
      final oldIndex = _displayedSouvenirs.indexWhere(
        (s) => s.id == oldSouvenir.id,
      );
      if (oldIndex != -1) {
        final newSouvenir = _hiddenSouvenirs.removeAt(0);
        final oldZOrder = _souvenirZOrders[oldSouvenir.id] ?? 0.0;
        _souvenirZOrders.remove(oldSouvenir.id);
        _souvenirZOrders[newSouvenir.id] = oldZOrder;
        _displayedSouvenirs[oldIndex] = newSouvenir;
        _hiddenSouvenirs.add(oldSouvenir);
      }
    });
  }

  List<Souvenir> _getSortedSouvenirs() {
    final sortedList = List<Souvenir>.from(_displayedSouvenirs);
    sortedList.sort((a, b) {
      final zA = _souvenirZOrders[a.id] ?? 0.0;
      final zB = _souvenirZOrders[b.id] ?? 0.0;
      return zA.compareTo(zB);
    });
    return sortedList;
  }

  Future<void> _toggleFidelite(bool newValue) async {
    if (currentUser?.uid != widget.userId) return;

    setState(() {
      _isFideliteActive = newValue;
    });

    try {
      await _firestore.collection('users').doc(widget.userId).update({
        'isTruthAdjustmentActive': newValue,
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _isFideliteActive = !newValue;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${AppLocalizations.of(context)?.errorPrefix ?? "Erreur : "}$e',
            ),
          ),
        );
      }
    }
  }

  // --- DEBUT DES FONCTIONS POUR LE POP-UP ---

  double _calculateFontSize(String text) {
    if (text.length < 50) return 18.0;
    if (text.length < 100) return 16.0;
    if (text.length < 200) return 15.0;
    return 14.0;
  }

  Color _getQualiteColor(String qualiteStr) {
    String q = qualiteStr.toLowerCase();
    if (q.contains('nostalgie')) return Colors.purple;
    if (q.contains('jamais') || q.contains('oublie')) return Colors.blue;
    if (q.contains('bonheur')) return Colors.green;
    return Colors.grey;
  }

  String _getQualiteLabel(String qualiteStr) {
    final l10n = AppLocalizations.of(context);
    String q = qualiteStr.toLowerCase();
    if (q.contains('nostalgie')) return l10n?.qualiteNostalgie ?? 'Nostalgie';
    if (q.contains('jamais') || q.contains('oublie'))
      return l10n?.qualiteJamaisOublie ?? 'Jamais Oublié';
    if (q.contains('bonheur')) return l10n?.qualiteBonheur ?? 'Bonheur';
    return l10n?.souvenirLabel ?? 'Souvenir';
  }

  IconData _getQualiteIcon(String qualiteStr) {
    String q = qualiteStr.toLowerCase();
    if (q.contains('nostalgie')) return Icons.history;
    if (q.contains('jamais') || q.contains('oublie')) return Icons.favorite;
    if (q.contains('bonheur')) return Icons.wb_sunny_rounded;
    return Icons.star;
  }

  // POPUP JOURNÉE
  void _showJourneeDetailDialog(JourneeModel journee) {
    final isDark = _isDarkMode;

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
                          // ── Header ──
                          Padding(
                            padding: const EdgeInsets.fromLTRB(20, 16, 8, 0),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '${journee.date.day.toString().padLeft(2, '0')}/'
                                    '${journee.date.month.toString().padLeft(2, '0')}/'
                                    '${journee.date.year}',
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
                          // ── Content ──
                          Flexible(
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.fromLTRB(
                                20,
                                10,
                                20,
                                20,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (journee.emoji != null) ...[
                                    Text(
                                      journee.emoji!,
                                      style: const TextStyle(fontSize: 36),
                                    ),
                                    const SizedBox(height: 8),
                                  ],
                                  Text(
                                    journee.texte1 ?? '',
                                    style: TextStyle(
                                      fontSize: _calculateFontSize(
                                        journee.texte1 ?? '',
                                      ),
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
                                            color: Colors.blueGrey.shade700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                  if (journee.photoUrls.isNotEmpty) ...[
                                    const SizedBox(height: 14),
                                    SizedBox(
                                      height: 120,
                                      child: ListView.builder(
                                        scrollDirection: Axis.horizontal,
                                        itemCount: journee.photoUrls.length,
                                        itemBuilder:
                                            (_, i) => Padding(
                                              padding: const EdgeInsets.only(
                                                right: 8,
                                              ),
                                              child: ClipRRect(
                                                borderRadius:
                                                    BorderRadius.circular(12),
                                                child: Image.network(
                                                  journee.photoUrls[i],
                                                  width: 120,
                                                  height: 120,
                                                  fit: BoxFit.cover,
                                                ),
                                              ),
                                            ),
                                      ),
                                    ),
                                  ],
                                  if ((journee.motsCles ?? []).isNotEmpty) ...[
                                    const SizedBox(height: 14),
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 4,
                                      children:
                                          (journee.motsCles ?? [])
                                              .map(
                                                (k) => Chip(
                                                  label: Text(
                                                    k,
                                                    style: const TextStyle(
                                                      fontSize: 11,
                                                    ),
                                                  ),
                                                  visualDensity:
                                                      VisualDensity.compact,
                                                  padding: EdgeInsets.zero,
                                                ),
                                              )
                                              .toList(),
                                    ),
                                  ],
                                ],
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

  // POPUP SOUVENIR
  void _showSouvenirDetailDialog(SouvenirModel souvenir) {
    final isDark = _isDarkMode;
    final String qualiteStr = souvenir.qualite.toString();

    final Color badgeColor = _getQualiteColor(qualiteStr);
    final String badgeLabel = _getQualiteLabel(qualiteStr);
    final IconData badgeIcon = _getQualiteIcon(qualiteStr);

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
                          // ── Header ──
                          Padding(
                            padding: const EdgeInsets.fromLTRB(20, 16, 8, 0),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '${souvenir.date.day.toString().padLeft(2, '0')}'
                                    '/${souvenir.date.month.toString().padLeft(2, '0')}'
                                    '/${souvenir.date.year}',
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
                          // ── Content ──
                          Flexible(
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.fromLTRB(
                                20,
                                10,
                                20,
                                20,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // Qualité badge
                                  Row(
                                    children: [
                                      Icon(
                                        badgeIcon,
                                        color: badgeColor,
                                        size: 20,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        badgeLabel,
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: badgeColor,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    souvenir.texte,
                                    style: TextStyle(
                                      fontSize: _calculateFontSize(
                                        souvenir.texte,
                                      ),
                                      height: 1.65,
                                      color:
                                          isDark
                                              ? Colors.grey.shade100
                                              : Colors.black87,
                                    ),
                                  ),
                                  if (souvenir.photoUrls.isNotEmpty) ...[
                                    const SizedBox(height: 14),
                                    SizedBox(
                                      height: 120,
                                      child: ListView.builder(
                                        scrollDirection: Axis.horizontal,
                                        itemCount: souvenir.photoUrls.length,
                                        itemBuilder:
                                            (_, i) => Padding(
                                              padding: const EdgeInsets.only(
                                                right: 8,
                                              ),
                                              child: ClipRRect(
                                                borderRadius:
                                                    BorderRadius.circular(12),
                                                child: Image.network(
                                                  souvenir.photoUrls[i],
                                                  width: 120,
                                                  height: 120,
                                                  fit: BoxFit.cover,
                                                ),
                                              ),
                                            ),
                                      ),
                                    ),
                                  ],
                                ],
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

  Future<void> _onPinTapped(
    Map<String, dynamic> pinData,
    String itemType,
  ) async {
    final String? docId = pinData['id'];
    if (docId == null || !mounted) return;

    final currentContext = context;
    bool loaderOpen = true;
    showDialog(
      context: currentContext,
      barrierDismissible: false,
      builder: (_) => const PopScope(
        canPop: false,
        child: Center(child: CircularProgressIndicator()),
      ),
    ).whenComplete(() => loaderOpen = false);

    try {
      final DocumentSnapshot doc =
          await (itemType == 'souvenir'
              ? _firestore.collection('souvenirs').doc(docId).get()
              : _firestore.collection('journees').doc(docId).get());

      if (!mounted) return;
      if (loaderOpen) {
        loaderOpen = false;
        Navigator.of(currentContext).pop();
      }

      if (!doc.exists) throw Exception("$itemType introuvable");

      if (itemType == 'souvenir') {
        final souvenir = SouvenirModel.fromFirestore(doc);
        _showSouvenirDetailDialog(souvenir);
      } else {
        final journee = JourneeModel.fromFirestore(doc);
        _showJourneeDetailDialog(journee);
      }
    } catch (e) {
      if (mounted) {
        if (loaderOpen && Navigator.canPop(currentContext)) {
          loaderOpen = false;
          Navigator.of(currentContext).pop();
        }
        ScaffoldMessenger.of(currentContext).showSnackBar(
          SnackBar(
            content: Text(
              '${AppLocalizations.of(currentContext)?.loadingError ?? "Erreur de chargement."} ($e)',
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final backgroundColor = _isDarkMode ? Colors.black : Colors.white;
    final cardColor = _isDarkMode ? Colors.grey[900]! : Colors.white;
    final textColor = _isDarkMode ? Colors.white : Colors.black87;
    final hintColor = _isDarkMode ? Colors.grey[400]! : Colors.grey[600]!;

    return Scaffold(
      backgroundColor: backgroundColor,
      extendBodyBehindAppBar: true,
      body: FutureBuilder<Map<String, dynamic>>(
        future: _profileDataFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snapshot.hasData || snapshot.data == null) {
            return const Center(
              child: Text("Impossible de charger le profil."),
            );
          }

          final DocumentSnapshot? userDataDoc = snapshot.data!['userData'];
          if (userDataDoc == null || !userDataDoc.exists) {
            return const Center(child: Text("Cet utilisateur n'existe pas."));
          }

          final userData = userDataDoc.data() as Map<String, dynamic>;
          final DocumentSnapshot? todaysJournee =
              snapshot.data!['todaysJournee'];

          return Scaffold(
            extendBodyBehindAppBar: true,
            backgroundColor: Colors.transparent,
            appBar: AppBar(
              title: Text(
                userData['username'] ?? 'Profil',
                style: TextStyle(color: textColor),
              ),
              backgroundColor: backgroundColor.withOpacity(0.5),
              elevation: 0,
              iconTheme: IconThemeData(color: textColor),
              flexibleSpace: ClipRect(
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                  child: Container(color: Colors.transparent),
                ),
              ),
              actions: [_buildAppBarMenu(userData)],
            ),
            body: Stack(
              children: [
                ..._getSortedSouvenirs().map((souvenir) {
                  return FloatingSouvenirCard(
                    key: ValueKey(souvenir.id),
                    souvenir: souvenir,
                    blurBackground: _profileCardBlurEnabled,
                    onNeedsReplacement:
                        () => _handleSouvenirReplacement(souvenir),
                    onSendToBack: () => _sendSouvenirToBack(souvenir),
                  );
                }),
                RefreshIndicator(
                  onRefresh: () async {
                    final future = _loadProfileData();
                    setState(() {
                      _profileDataFuture = future;
                      _chaptersFuture = null;
                    });
                    await future;
                  },
                  child: ListView(
                    padding: EdgeInsets.fromLTRB(
                      16,
                      MediaQuery.of(context).padding.top + kToolbarHeight + 16,
                      16,
                      16,
                    ),
                    children: [
                      _buildHeader(userData, theme, textColor, hintColor),
                      const SizedBox(height: 24),
                      _buildAutobiographieContainer(
                        userData,
                        theme,
                        cardColor,
                        textColor,
                        hintColor,
                      ),
                      _buildPinnedSection(
                        title:
                            AppLocalizations.of(context)?.pinnedDaysTitle ??
                            'Journées Épinglées',
                        pinnedItemsState: _pinnedJourneesState,
                        itemType: 'journee',
                        theme: theme,
                        textColor: textColor,
                      ),
                      _buildPinnedSection(
                        title:
                            AppLocalizations.of(context)?.pinnedMemoriesTitle ??
                            'Souvenirs Épinglés',
                        pinnedItemsState: _pinnedSouvenirsState,
                        itemType: 'souvenir',
                        theme: theme,
                        textColor: textColor,
                      ),
                      _buildTodayJourneeSection(
                        todaysJournee,
                        theme,
                        textColor,
                        cardColor,
                        hintColor,
                      ),
                    ],
                  ),
                ),
                ..._pinnedJourneesState.where((item) => item.isFloating).map((
                  itemState,
                ) {
                  return FloatingPinnedItemCard(
                    key: ValueKey('journee-float-${itemState.originalIndex}'),
                    itemData: itemState.data,
                  );
                }),
                ..._pinnedSouvenirsState.where((item) => item.isFloating).map((
                  itemState,
                ) {
                  return FloatingPinnedItemCard(
                    key: ValueKey('souvenir-float-${itemState.originalIndex}'),
                    itemData: itemState.data,
                  );
                }),

                if (!_likesBlocked && widget.userId != currentUser?.uid)
                  Positioned(
                    left: _heartPosition.dx,
                    top: _heartPosition.dy,
                    child: GestureDetector(
                      onTap: _giveLike,
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.05),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.favorite,
                          color: _heartColor,
                          size: _heartSize,
                          shadows: const [
                            Shadow(color: Colors.black54, blurRadius: 15.0),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildStatItem(String label, String value, Color textColor) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: textColor,
          ),
        ),
        const SizedBox(height: 4),
        Text(label, style: TextStyle(fontSize: 14, color: Colors.grey[600])),
      ],
    );
  }

  Widget _buildStatsRow(ThemeData theme, Color textColor) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        _buildStatItem(
          AppLocalizations.of(context)?.friendsStat ?? "Amis",
          _friendCount.toString(),
          textColor,
        ),
        if (widget.userId != currentUser?.uid && _mutualFriendsCount > 0)
          Container(height: 40, width: 1, color: Colors.grey.withOpacity(0.5)),
        if (widget.userId != currentUser?.uid && _mutualFriendsCount > 0)
          _buildStatItem(
            AppLocalizations.of(context)?.mutualFriendsStat ?? "En commun",
            _mutualFriendsCount.toString(),
            textColor,
          ),
      ],
    );
  }

  Widget _buildHeader(
    Map<String, dynamic> userData,
    ThemeData theme,
    Color textColor,
    Color hintColor,
  ) {
    final username = userData['username'] ?? 'Utilisateur';
    final rawFirstName = (userData['firstName'] as String?)?.trim();
    final rawLastName = (userData['lastName'] as String?)?.trim();
    final rawName = (userData['name'] as String?)?.trim();

    final String firstName;
    final String lastName;
    if (rawFirstName != null && rawFirstName.isNotEmpty) {
      firstName = rawFirstName;
      lastName = rawLastName ?? '';
    } else if (rawName != null && rawName.isNotEmpty) {
      final parts = rawName.split(' ');
      firstName = parts.first;
      lastName =
          parts.length > 1 ? parts.sublist(1).join(' ') : (rawLastName ?? '');
    } else {
      firstName = '';
      lastName = rawLastName ?? '';
    }
    final displayName =
        '$firstName $lastName'.trim().isEmpty
            ? username
            : '$firstName $lastName'.trim();

    final profilePicUrl = userData['profileImageUrl'] ?? '';
    final qualiteDeVie =
        userData['qualiteDeVieActuelle'] ?? userData['qualityOfLife'] ?? 50;
    final (color: qolColor, message: qolMessage) = _getQualiteDeVieInfo(
      qualiteDeVie,
    );
    final bool isOwnProfile = widget.userId == currentUser?.uid;

    return _SectionCard(
      cardColor: _isDarkMode ? Colors.grey[900]! : Colors.white,
      blur: _profileCardBlurEnabled,
      child: Column(
        children: [
          CircleAvatar(
            radius: 50,
            backgroundImage:
                profilePicUrl.isNotEmpty ? NetworkImage(profilePicUrl) : null,
            backgroundColor: _isDarkMode ? Colors.grey[800] : Colors.grey[200],
            child:
                profilePicUrl.isEmpty
                    ? const Icon(Icons.person, size: 50)
                    : null,
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                displayName,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: textColor,
                ),
                textAlign: TextAlign.center,
              ),
              if (userData['isVip'] ?? false)
                Padding(
                  padding: const EdgeInsets.only(left: 8.0),
                  child: Icon(
                    Icons.star,
                    color: Colors.amber.shade700,
                    size: 24,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '@$username',
                style: theme.textTheme.titleMedium?.copyWith(color: hintColor),
              ),
              const SizedBox(width: 8),
              Icon(Icons.vibration, size: 16, color: hintColor),
            ],
          ),
          const SizedBox(height: 20),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: _buildStatsRow(theme, textColor),
          ),
          const SizedBox(height: 20),
          GestureDetector(
            onTap: _showLikesPopup,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.pink.withOpacity(0.1),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.favorite, color: Colors.pink, size: 18),
                  const SizedBox(width: 8),
                  Text(
                    '$_likeCount',
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: textColor,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          Column(
            children: [
              Text(
                AppLocalizations.of(context)?.qualityOfLifeLabel ??
                    'Niveau de Vie',
                style: theme.textTheme.titleMedium?.copyWith(
                  color: qolColor,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              LinearProgressIndicator(
                value: qualiteDeVie / 100.0,
                backgroundColor:
                    _isDarkMode ? Colors.grey[700] : Colors.grey[300],
                valueColor: AlwaysStoppedAnimation<Color>(qolColor),
                minHeight: 10,
                borderRadius: BorderRadius.circular(5),
              ),
              const SizedBox(height: 8),
              Text(
                '$qualiteDeVie/100 - $qolMessage',
                style: theme.textTheme.bodySmall?.copyWith(color: qolColor),
              ),
            ],
          ),
          if (isOwnProfile) ...[
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  AppLocalizations.of(context)?.loyaltyModeLabel ??
                      'Mode Fidélité',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color:
                        _isFideliteActive
                            ? theme.colorScheme.primary
                            : hintColor,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(width: 10),
                Switch(
                  value: _isFideliteActive,
                  onChanged: _toggleFidelite,
                  activeColor: theme.colorScheme.primary,
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPinnedSection({
    required String title,
    required List<PinnedItemState> pinnedItemsState,
    required String itemType,
    required ThemeData theme,
    required Color textColor,
  }) {
    return Padding(
      padding: const EdgeInsets.only(top: 24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.bold,
              color: textColor,
            ),
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: List.generate(pinnedItemsState.length, (index) {
                final itemState = pinnedItemsState[index];

                if (_arePinsFloating || itemState.data.isEmpty) {
                  return _buildEmptyPinSlot(theme);
                } else {
                  return _buildPinnedItem(itemState.data, theme, itemType);
                }
              }),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPinnedItem(
    Map<String, dynamic> pinnedItemData,
    ThemeData theme,
    String itemType,
  ) {
    final String shape = pinnedItemData['pin_shape'] ?? 'carrer';
    final String color = pinnedItemData['pin_color'] ?? 'bleu';
    final String assetPath = 'assets/${shape}_${color}.png';
    final String text = pinnedItemData['texte'] ?? '';

    final double padding;
    switch (shape) {
      case 'coeur':
      case 'etoile':
        padding = 20.0;
        break;
      case 'rond':
        padding = 18.0;
        break;
      default:
        padding = 12.0;
    }

    return GestureDetector(
      onTap: () => _onPinTapped(pinnedItemData, itemType),
      child: Container(
        width: 150, // Taille fixe
        height: 160, // Taille fixe
        margin: const EdgeInsets.only(right: 12),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Image.asset(
              assetPath,
              fit: BoxFit.contain,
              errorBuilder:
                  (ctx, err, st) => Container(color: Colors.grey.shade200),
            ),
            Padding(
              padding: EdgeInsets.all(padding),
              child: Center(
                child: Text(
                  text,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    shadows: [
                      const Shadow(blurRadius: 4, color: Colors.black54),
                    ],
                  ),
                  overflow: TextOverflow.ellipsis,
                  maxLines: 4,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAutobiographieContainer(
    Map<String, dynamic> userData,
    ThemeData theme,
    Color cardColor,
    Color textColor,
    Color hintColor,
  ) {
    final bool isPublic = userData['isAutobiographiePublic'] ?? false;
    final bool isOwnProfile = widget.userId == currentUser?.uid;

    if (!isPublic && !isOwnProfile) {
      return _SectionCard(
        cardColor: cardColor,
        blur: _profileCardBlurEnabled,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.lock_outline, color: hintColor),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                AppLocalizations.of(context)?.autobiographyIsPrivate ??
                    "L'autobiographie de cet utilisateur est privée.",
                style: TextStyle(color: hintColor),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        ElevatedButton.icon(
          icon: Icon(
            _isAutobiographieVisible ? Icons.visibility_off : Icons.visibility,
          ),
          label: Text(
            _isAutobiographieVisible
                ? (AppLocalizations.of(context)?.hideAutobiographyBtn ??
                    "Masquer l'Autobiographie")
                : (AppLocalizations.of(context)?.viewAutobiographyBtn ??
                    "Voir l'Autobiographie"),
          ),
          onPressed: () {
            setState(() {
              _isAutobiographieVisible = !_isAutobiographieVisible;
            });
          },
          style: ElevatedButton.styleFrom(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          ),
        ),
        if (_isAutobiographieVisible) ...[
          const SizedBox(height: 16),
          _buildAutobiographieContent(theme, cardColor, textColor),
        ],
      ],
    );
  }

  Widget _buildAutobiographieContent(
    ThemeData theme,
    Color cardColor,
    Color textColor,
  ) {
    _chaptersFuture ??= _firestore
        .collection('users')
        .doc(widget.userId)
        .collection('chapters')
        .orderBy('number')
        .get();
    return FutureBuilder<QuerySnapshot>(
      future: _chaptersFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return _SectionCard(
            blur: _profileCardBlurEnabled,
            cardColor: cardColor,
            child: Center(
              child: Text(
                AppLocalizations.of(context)?.autobiographyNoChapters ??
                    "Cette autobiographie n'a pas encore de chapitres.",
                style: TextStyle(color: theme.hintColor),
              ),
            ),
          );
        }

        final chapters = snapshot.data!.docs;
        return Column(
          children:
              chapters.map((doc) {
                final chapterData = doc.data() as Map<String, dynamic>;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 16.0),
                  child: _buildChapterCard(
                    chapterData,
                    theme,
                    cardColor,
                    textColor,
                  ),
                );
              }).toList(),
        );
      },
    );
  }

  Widget _buildChapterCard(
    Map<String, dynamic> chapterData,
    ThemeData theme,
    Color cardColor,
    Color textColor,
  ) {
    final int chapterNumber = chapterData['number'] ?? 0;
    final String chapterContent = chapterData['content'] ?? '';

    final RegExp imageMarkerRegex = RegExp(
      r'\[(?:IMAGE|PHOTO_FOR_PARAGRAPH_HERE):(https?:\/\/[^\s\]]+)\]',
    );
    final List<Widget> contentWidgets = [];
    List<String> paragraphs = chapterContent.split(imageMarkerRegex);
    Iterable<Match> matches = imageMarkerRegex.allMatches(chapterContent);

    for (int i = 0; i < paragraphs.length; i++) {
      String paragraph = paragraphs[i];
      if (paragraph.trim().isNotEmpty) {
        contentWidgets.add(
          Text(
            paragraph.trim(),
            style: theme.textTheme.bodyLarge?.copyWith(
              height: 1.6,
              color: textColor,
            ),
          ),
        );
        contentWidgets.add(const SizedBox(height: 10));
      }

      if (i < matches.length) {
        final Match match = matches.elementAt(i);
        final String imageUrl = match.group(1)!;
        if (imageUrl.isNotEmpty) {
          contentWidgets.add(
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10.0),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(
                  imageUrl,
                  width: double.infinity,
                  height: 200,
                  fit: BoxFit.cover,
                  loadingBuilder:
                      (context, child, progress) =>
                          progress == null
                              ? child
                              : Container(height: 200, color: Colors.grey[200]),
                  errorBuilder:
                      (context, error, stackTrace) => Container(
                        height: 200,
                        color: Colors.grey[200],
                        child: const Icon(Icons.broken_image),
                      ),
                ),
              ),
            ),
          );
          contentWidgets.add(const SizedBox(height: 10));
        }
      }
    }

    return _SectionCard(
      blur: _profileCardBlurEnabled,
      cardColor: cardColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${AppLocalizations.of(context)?.chapterTitle ?? 'Chapitre'} $chapterNumber',
            style: theme.textTheme.headlineSmall?.copyWith(color: textColor),
          ),
          const SizedBox(height: 16),
          ...contentWidgets,
        ],
      ),
    );
  }

  Widget _buildEmptyPinSlot(ThemeData theme) {
    return Container(
      width: 150,
      height: 160,
      margin: const EdgeInsets.only(right: 12),
      decoration: BoxDecoration(
        color: (_isDarkMode ? Colors.grey[800] : Colors.grey[200])?.withOpacity(
          0.5,
        ),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(Icons.push_pin_outlined, color: theme.hintColor, size: 30),
    );
  }

  Widget _buildTodayJourneeSection(
    DocumentSnapshot? journeeDoc,
    ThemeData theme,
    Color textColor,
    Color cardColor,
    Color hintColor,
  ) {
    return Padding(
      padding: const EdgeInsets.only(top: 24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppLocalizations.of(context)?.todayJourneeTitle ??
                "Journée d'aujourd'hui",
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.bold,
              color: textColor,
            ),
          ),
          const SizedBox(height: 12),
          _SectionCard(
            blur: _profileCardBlurEnabled,
            cardColor: cardColor,
            child:
                journeeDoc == null
                    ? Center(
                      child: Text(
                        AppLocalizations.of(context)?.noJourneePublishedToday ??
                            'Aucune journée publiée aujourd\'hui.',
                        style: TextStyle(color: hintColor),
                      ),
                    )
                    : _buildJourneeCard(
                      journeeDoc.data() as Map<String, dynamic>,
                      theme,
                      textColor,
                      hintColor,
                    ),
          ),
        ],
      ),
    );
  }

  Widget _buildJourneeCard(
    Map<String, dynamic> journeeData,
    ThemeData theme,
    Color textColor,
    Color hintColor,
  ) {
    final currentUid = FirebaseAuth.instance.currentUser?.uid;
    final bool isOwner = journeeData['userId'] == currentUid;
    final hiddenFriends = journeeData['hiddenTextFriends'] is List
        ? (journeeData['hiddenTextFriends'] as List).whereType<String>().toList()
        : const <String>[];
    final bool isHiddenFromMe =
        currentUid != null && hiddenFriends.contains(currentUid);
    final rawText =
        (journeeData['texte1'] ?? journeeData['texte'] ?? '').toString();
    final rawMasked = journeeData['texte1Masked'] as String?;
    final visibleText =
        (!isOwner && isHiddenFromMe && rawMasked != null && rawMasked.isNotEmpty)
            ? rawMasked
            : rawText;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (journeeData['emoji'] != null)
          Text(journeeData['emoji'], style: const TextStyle(fontSize: 40)),
        SizedBox(height: journeeData['emoji'] != null ? 8 : 0),
        Text(
          visibleText,
          style: theme.textTheme.bodyLarge?.copyWith(color: textColor),
        ),
        if (journeeData['commentaire'] != null &&
            journeeData['commentaire'].toString().isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8.0),
            child: Text(
              journeeData['commentaire'],
              style: theme.textTheme.bodyMedium?.copyWith(
                fontStyle: FontStyle.italic,
                color: hintColor,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildAppBarMenu(Map<String, dynamic> userData) {
    if (widget.userId == currentUser?.uid) {
      return const SizedBox.shrink();
    }
    final username = userData['username'] ?? 'cet utilisateur';
    return PopupMenuButton<String>(
      onSelected: (value) {
        if (value == 'report_user') {
          _handleReportUser(username);
        } else if (value == 'remove_friend') {
          _handleRemoveFriend(username);
        } else if (value == 'block_user') {
          _handleBlockUser(username);
        }
      },
      itemBuilder:
          (BuildContext context) => <PopupMenuEntry<String>>[
            PopupMenuItem<String>(
              value: 'report_user',
              child: Text(
                AppLocalizations.of(context)?.reportUserMenu ?? 'Signaler',
                style: const TextStyle(color: Colors.red),
              ),
            ),
            PopupMenuItem<String>(
              value: 'remove_friend',
              child: Text(
                AppLocalizations.of(context)?.removeFriendMenu ??
                    "Supprimer l'ami",
                style: const TextStyle(color: Colors.orange),
              ),
            ),
            PopupMenuItem<String>(
              value: 'block_user',
              child: Text(
                AppLocalizations.of(context)?.blockUserMenu ?? 'Bloquer',
                style: const TextStyle(color: Colors.redAccent),
              ),
            ),
          ],
    );
  }

  Future<void> _handleReportUser(String username) async {
    final currentUserId = FirebaseAuth.instance.currentUser?.uid;
    if (currentUserId == null) return;

    final controller = TextEditingController();
    final motif = await showDialog<String>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: Text(
              '${AppLocalizations.of(context)?.reportUserDialogTitle ?? 'Signaler'} @$username',
            ),
            content: TextField(
              controller: controller,
              decoration: InputDecoration(
                hintText:
                    AppLocalizations.of(context)?.reportReasonHint ??
                    'Précisez la raison (faux profil, harcèlement...)',
                border: const OutlineInputBorder(),
              ),
              maxLines: 3,
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(AppLocalizations.of(context)?.cancel ?? 'Annuler'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  foregroundColor: Colors.white,
                ),
                onPressed: () => Navigator.pop(ctx, controller.text.trim()),
                child: Text(AppLocalizations.of(context)?.report ?? 'Signaler'),
              ),
            ],
          ),
    );
    controller.dispose();

    if (motif == null || motif.isEmpty) return;

    try {
      await FirebaseFirestore.instance.collection('reports').add({
        'reporterUserId': currentUserId,
        'reportedAuthorId': widget.userId,
        'targetId': widget.userId,
        'targetType': 'user',
        'reason': motif,
        'status': 'pending',
        'createdAt': FieldValue.serverTimestamp(),
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context)?.reportedToModeration ??
                  'Profil signalé à la modération.',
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
    }
  }

  Future<void> _handleBlockUser(String username) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: Text(
              '${AppLocalizations.of(context)?.blockUserDialogTitle ?? 'Bloquer'} @$username ?',
            ),
            content: Text(
              AppLocalizations.of(context)?.blockUserDialogContent ??
                  'Vous ne verrez plus les publications de cet utilisateur, et il ne pourra plus interagir avec votre profil.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(AppLocalizations.of(context)?.cancel ?? 'Annuler'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  foregroundColor: Colors.white,
                ),
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(
                  AppLocalizations.of(context)?.blockUserMenu ?? 'Bloquer',
                ),
              ),
            ],
          ),
    );

    if (confirm != true || currentUser == null) return;

    try {
      await _firestore.collection('users').doc(currentUser!.uid).update({
        'blockedUsers': FieldValue.arrayUnion([widget.userId]),
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '@$username ${AppLocalizations.of(context)?.userBlockedMessage ?? 'a été bloqué(e).'}',
            ),
            backgroundColor: Colors.orange,
          ),
        );
        Navigator.of(context).pop(); // Quitter la page de profil
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erreur lors du blocage : $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _handleRemoveFriend(String username) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: Text(
              '${AppLocalizations.of(context)?.removeFriendDialogTitle ?? 'Supprimer'} @$username ?',
            ),
            content: Text(
              AppLocalizations.of(context)?.removeFriendDialogContent ??
                  'Cet utilisateur ne fera plus partie de votre liste d\'amis.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(AppLocalizations.of(context)?.cancel ?? 'Annuler'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.orange,
                  foregroundColor: Colors.white,
                ),
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(
                  AppLocalizations.of(context)?.delete ?? 'Supprimer',
                ),
              ),
            ],
          ),
    );

    if (confirm != true || currentUser == null) return;

    try {
      final friendSnap =
          await _firestore
              .collection('friends')
              .where('users', arrayContains: currentUser!.uid)
              .get();

      final batch = _firestore.batch();
      for (final doc in friendSnap.docs) {
        final users = List<dynamic>.from(doc.data()['users'] ?? []);
        if (users.contains(widget.userId)) {
          batch.delete(doc.reference);
        }
      }
      await batch.commit();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '@$username ${AppLocalizations.of(context)?.friendRemovedMessage ?? 'a été retiré(e) de vos amis.'}',
            ),
            backgroundColor: Colors.orange,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur : $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  ({Color color, String message}) _getQualiteDeVieInfo(int qualite) {
    final l10n = AppLocalizations.of(context);
    if (qualite >= 85)
      return (
        color: Colors.green,
        message: l10n?.qolStatusExcellent ?? "Excellente",
      );
    if (qualite >= 65)
      return (
        color: Colors.lightGreen,
        message: l10n?.qolStatusGood ?? "Bonne",
      );
    if (qualite >= 45)
      return (color: Colors.blue, message: l10n?.qolStatusNormal ?? "Normale");
    if (qualite >= 25)
      return (
        color: Colors.orange,
        message: l10n?.qolStatusDifficult ?? "Difficile",
      );
    return (
      color: Colors.red,
      message: l10n?.qolStatusVeryDifficult ?? "Très difficile",
    );
  }
}

class _SectionCard extends StatelessWidget {
  final Widget child;
  final Color cardColor;
  final bool blur;

  const _SectionCard({
    required this.child,
    required this.cardColor,
    this.blur = false,
  });

  @override
  Widget build(BuildContext context) {
    Widget card = Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: cardColor.withOpacity(blur ? 0.75 : 1.0),
        borderRadius: BorderRadius.circular(20),
      ),
      child: child,
    );

    if (blur) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: card,
        ),
      );
    }
    return card;
  }
}

class FloatingSouvenirCard extends StatefulWidget {
  final Souvenir souvenir;
  final VoidCallback onNeedsReplacement;
  final VoidCallback onSendToBack;
  final bool blurBackground;

  const FloatingSouvenirCard({
    required Key key,
    required this.souvenir,
    required this.onNeedsReplacement,
    required this.onSendToBack,
    this.blurBackground = false,
  }) : super(key: key);

  @override
  _FloatingSouvenirCardState createState() => _FloatingSouvenirCardState();
}

class _FloatingSouvenirCardState extends State<FloatingSouvenirCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  final Random _random = Random();
  double _x = 0, _y = 0, _vx = 0, _vy = 0;
  int _bounceCount = 0;
  static const int _maxBounces = 3;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 16),
    )..addListener(_updatePosition);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _initializePositionAndVelocity(context);
        _controller.repeat();
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(FloatingSouvenirCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.souvenir.id != oldWidget.souvenir.id) {
      _bounceCount = 0;
      _initializePositionAndVelocity(context);
    }
  }

  void _initializePositionAndVelocity(BuildContext context) {
    final size = MediaQuery.of(context).size;
    const cardWidth = 180.0;
    const cardHeight = 120.0;
    final maxX = max(0.0, size.width - cardWidth);
    final maxY = max(0.0, size.height - cardHeight);
    setState(() {
      _x = _random.nextDouble() * maxX;
      _y = _random.nextDouble() * maxY;
      _vx = (_random.nextDouble() - 0.5) * 1.2;
      _vy = (_random.nextDouble() - 0.5) * 1.2;
    });
  }

  void _updatePosition() {
    if (!mounted) return;
    final size = MediaQuery.of(context).size;
    const cardWidth = 180.0;
    const cardHeight = 120.0;
    final maxX = max(0.0, size.width - cardWidth);
    final maxY = max(0.0, size.height - cardHeight);
    bool bounced = false;
    bool needsReplacement = false;
    setState(() {
      _x += _vx;
      _y += _vy;
      if ((_x <= 0 && _vx < 0) || (_x >= maxX && _vx > 0)) {
        _vx *= -1;
        bounced = true;
      }
      if ((_y <= 0 && _vy < 0) || (_y >= maxY && _vy > 0)) {
        _vy *= -1;
        bounced = true;
      }
      if (bounced) {
        _bounceCount++;
        if (_bounceCount >= _maxBounces) needsReplacement = true;
      }
    });
    if (bounced) {
      widget.onSendToBack();
      if (needsReplacement) widget.onNeedsReplacement();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDarkMode = theme.brightness == Brightness.dark;

    final cardBackground = Container(
      decoration: BoxDecoration(
        color: isDarkMode ? Colors.grey[850]! : Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.2),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
    );

    Widget cardContent = Center(
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Text(
          widget.souvenir.texte,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: isDarkMode ? Colors.white70 : Colors.black87,
          ),
          maxLines: 5,
          textAlign: TextAlign.center,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );

    if (widget.blurBackground) {
      cardContent = ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: ImageFiltered(
          imageFilter: ImageFilter.blur(sigmaX: 3.5, sigmaY: 3.5),
          child: cardContent,
        ),
      );
    }

    return Positioned(
      left: _x,
      top: _y,
      child: SizedBox(
        width: 180,
        height: 120,
        child: Stack(children: [cardBackground, cardContent]),
      ),
    );
  }
}

class FloatingPinnedItemCard extends StatefulWidget {
  final Map<String, dynamic> itemData;

  const FloatingPinnedItemCard({Key? key, required this.itemData})
    : super(key: key);

  @override
  State<FloatingPinnedItemCard> createState() => _FloatingPinnedItemCardState();
}

class _FloatingPinnedItemCardState extends State<FloatingPinnedItemCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  final Random _random = Random();
  double _x = 0, _y = 0, _vx = 0, _vy = 0;
  Size _cardActualSize = const Size(150.0, 200.0); // Taille par défaut
  ImageStream? _imageStream;
  ImageStreamListener? _imageStreamListener;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 16),
    )..addListener(_updatePosition);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _initializePositionAndVelocity(context);
        _controller.repeat();
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // On résout les vraies dimensions de l'image de l'épingle
    _resolveImageSize();
  }

  void _resolveImageSize() {
    if (_imageStream != null && _imageStreamListener != null) {
      _imageStream!.removeListener(_imageStreamListener!);
    }
    final String shape = widget.itemData['pin_shape'] ?? 'carrer';
    final String color = widget.itemData['pin_color'] ?? 'bleu';
    final assetPath = 'assets/${shape}_${color}.png';

    final imageProvider = AssetImage(assetPath);
    final config = createLocalImageConfiguration(context);

    final stream = imageProvider.resolve(config);
    final listener = ImageStreamListener((ImageInfo info, bool _) {
      if (mounted) {
        final double aspect = info.image.width / info.image.height;
        setState(() {
          // Ajuste la hauteur de la boîte de collision exactement sur le PNG
          _cardActualSize = Size(150.0, 150.0 / aspect);
        });
      }
    });
    _imageStream = stream;
    _imageStreamListener = listener;
    stream.addListener(listener);
  }

  void _initializePositionAndVelocity(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final maxX = max(0.0, size.width - _cardActualSize.width);
    final maxY = max(0.0, size.height - _cardActualSize.height);
    setState(() {
      _x = _random.nextDouble() * maxX;
      _y = _random.nextDouble() * maxY;
      _vx = (_random.nextDouble() - 0.5) * 1.5;
      _vy = (_random.nextDouble() - 0.5) * 1.5;
    });
  }

  void _updatePosition() {
    if (!mounted) return;
    final size = MediaQuery.of(context).size;
    final maxX = max(0.0, size.width - _cardActualSize.width);
    final maxY = max(0.0, size.height - _cardActualSize.height);
    setState(() {
      _x += _vx;
      _y += _vy;
      // On utilise _cardActualSize pour des collisions pixel perfect
      if ((_x <= 0 && _vx < 0) || (_x >= maxX && _vx > 0)) {
        _vx *= -1;
      }
      if ((_y <= 0 && _vy < 0) || (_y >= maxY && _vy > 0)) {
        _vy *= -1;
      }
    });
  }

  @override
  void dispose() {
    if (_imageStream != null && _imageStreamListener != null) {
      _imageStream!.removeListener(_imageStreamListener!);
    }
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final String shape = widget.itemData['pin_shape'] ?? 'carrer';
    final String color = widget.itemData['pin_color'] ?? 'bleu';
    final String assetPath = 'assets/${shape}_${color}.png';
    final String text = widget.itemData['texte'] ?? '';

    final double padding;
    switch (shape) {
      case 'coeur':
      case 'etoile':
        padding = 32.0;
        break;
      case 'rond':
        padding = 28.0;
        break;
      default:
        padding = 18.0;
    }

    return Positioned(
      left: _x,
      top: _y,
      child: SizedBox(
        width: _cardActualSize.width,
        height: _cardActualSize.height,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(assetPath, fit: BoxFit.contain),
            Padding(
              padding: EdgeInsets.all(padding),
              child: Align(
                alignment: Alignment.center,
                child: Text(
                  text,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.black87,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                  maxLines: 5,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
