import 'package:flutter/scheduler.dart' show Ticker;
// home_page.dart
import 'ai_model_selector.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:math' as math;
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'journee_page.dart';
import 'souvenir_page.dart';
import 'addamis_page.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'dart:ui';
import 'profil_page.dart';
import 'profiluser_page.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';
import 'JourneeEnDirectPage_page.dart';
import 'journee_model.dart';
import 'dart:async';
import 'souvenir_model.dart';
import 'theme_manager.dart';
import 'notification_service.dart';
import 'services/ai_service.dart';
import 'autobiographie_page.dart';
import 'l10n/app_localizations.dart';

const int _kNonVipAutobiographyCooldownDays = 14;
// ... Le reste du code (getUserSubscriptionData, showVipPromotionPopup, AutobiographieDialog) reste inchangé ...

Future<Map<String, dynamic>> getUserSubscriptionData() async {
  final user = FirebaseAuth.instance.currentUser;
  if (user == null) {
    return {
      'isVip': false,
      'lastIaAnalysisUpdate': null,
      'lastAutobiographyUpdate': null,
      'autobiographyGeneralPrompt': '',
    };
  }
  try {
    final userDoc =
        await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .get();
    if (userDoc.exists) {
      return {
        'isVip': userDoc.data()?['isVip'] == true,
        'lastIaAnalysisUpdate':
            userDoc.data()?['lastIaAnalysisUpdate'] as Timestamp?,
        'lastAutobiographyUpdate':
            userDoc.data()?['lastAutobiographyUpdate'] as Timestamp?,
        'autobiographyGeneralPrompt':
            userDoc.data()?['autobiographyGeneralPrompt'] ?? '',
      };
    }
  } catch (e) {
    debugPrint("Erreur de récupération des données d'abonnement: $e");
  }
  return {
    'isVip': false,
    'lastIaAnalysisUpdate': null,
    'lastAutobiographyUpdate': null,
    'autobiographyGeneralPrompt': '',
  };
}

void showVipPromotionPopup(BuildContext context, String featureName) {
  final loc = AppLocalizations.of(context);
  final parentContext = context;
  showDialog(
    context: context,
    builder:
        (dialogCtx) => AlertDialog(
          title: Row(
            children: [
              const Icon(Icons.star, color: Colors.amber),
              const SizedBox(width: 8),
              Text(loc?.premiumFeature ?? "Fonctionnalité Premium"),
            ],
          ),
          content: Text(
            loc?.vipOptionContent ??
                "La fonctionnalité '$featureName' est réservée aux membres VIP. Passez à la version premium pour en profiter !",
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(),
              child: Text(loc?.later ?? "Plus tard"),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.of(dialogCtx).pop();
                if (parentContext.mounted) {
                  showGlobalVipSubscriptionDialog(parentContext);
                }
              },
              child: Text(loc?.becomeVip ?? "Devenir VIP"),
            ),
          ],
        ),
  );
}


class MovingContentCard extends StatefulWidget {
  final dynamic data;
  final String design;
  final String color;
  final String animationType;
  final String size;
  final VoidCallback onSendToBack;
  final VoidCallback onReplaceRequest;
  final BoxConstraints parentConstraints;
  final Function(BuildContext context, dynamic data) contentBuilder;
  final VoidCallback onLongPress;
  final VoidCallback? onTap;

  const MovingContentCard({
    super.key,
    required this.data,
    required this.design,
    required this.color,
    required this.animationType,
    required this.size,
    required this.onSendToBack,
    required this.onReplaceRequest,
    required this.parentConstraints,
    required this.contentBuilder,
    required this.onLongPress,
    this.onTap,
  });

  @override
  _MovingContentCardState createState() => _MovingContentCardState();
}

class _MovingContentCardState extends State<MovingContentCard>
    with TickerProviderStateMixin, AutomaticKeepAliveClientMixin {
  // --- Contrôleurs ---
  // Mouvement : Ticker basé sur le temps réel (indépendant du framerate)
  late final Ticker _ticker;
  Duration _lastTick = Duration.zero;
  late final AnimationController _effectController;
  late final AnimationController _entryController;
  late Animation<double> _effectAnimation;
  late final Animation<double> _entryScale;
  late final Animation<double> _entryFade;

  // Notifie uniquement le sous-arbre animé (pas de setState à chaque frame)
  final ValueNotifier<Offset> _position = ValueNotifier(Offset.zero);
  final ValueNotifier<bool> _pressed = ValueNotifier(false);

  // --- État du mouvement (pixels / seconde) ---
  double _velocityX = 0.0, _velocityY = 0.0;

  // --- Dimensions ---
  Size _parentSize = Size.zero;
  Size _cardActualSize = Size.zero;
  late double _cardWidth;
  final GlobalKey _cardKey = GlobalKey();
  ImageStream? _imageStream;
  ImageStreamListener? _imageListener;

  // --- État de l'animation ---
  int _collisionCount = 0;
  final math.Random _random = math.Random();
  String _animationSpeed = 'normal';
  bool _isStaticMode = false;
  bool _initialized = false;
  bool _paused = false;

  // Pour "changer"
  Timer? _fadeTimer;
  bool _isFading = false;
  int _fadeGeneration = 0;

  @override
  bool get wantKeepAlive => true;

  double get _speedFactor {
    switch (_animationSpeed) {
      case 'lent':
        return 0.6;
      case 'rapide':
        return 1.7;
      default:
        return 1.0;
    }
  }

  @override
  void initState() {
    super.initState();
    _setBaseCardSize();

    _ticker = createTicker(_onTick);
    _effectController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    );
    _effectAnimation = const AlwaysStoppedAnimation<double>(0);

    _entryController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 550),
    );
    _entryScale = Tween<double>(begin: 0.6, end: 1.0).animate(
      CurvedAnimation(parent: _entryController, curve: Curves.easeOutBack),
    );
    _entryFade = CurvedAnimation(
      parent: _entryController,
      curve: const Interval(0.0, 0.6, curve: Curves.easeOut),
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _updateDimensionsAndInitialize();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolveImageSize();
  }

  @override
  void didUpdateWidget(covariant MovingContentCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final sizeChanged = widget.size != oldWidget.size;
    if (sizeChanged) _setBaseCardSize();
    if (sizeChanged ||
        widget.design != oldWidget.design ||
        widget.color != oldWidget.color) {
      _resolveImageSize();
    }

    // Le parent a changé de taille (rotation écran, clavier...) : on recadre
    final newParent = widget.parentConstraints.biggest;
    if (_initialized && newParent != _parentSize) {
      _parentSize = newParent;
      _clampPosition();
    }

    if (widget.animationType != oldWidget.animationType) {
      _initializeAnimations();
    }
  }

  void _resolveImageSize() {
    final provider = AssetImage(_getImagePath(widget.design, widget.color));
    final stream = provider.resolve(createLocalImageConfiguration(context));
    if (stream.key == _imageStream?.key) return;
    _disposeImageListener();
    _imageStream = stream;
    _imageListener = ImageStreamListener((ImageInfo info, bool _) {
      if (!mounted || info.image.height == 0) return;
      final double aspect = info.image.width / info.image.height;
      _cardActualSize = Size(_cardWidth, _cardWidth / aspect);
      if (_initialized) _clampPosition();
      if (mounted) setState(() {});
    }, onError: (_, __) {});
    stream.addListener(_imageListener!);
  }

  void _disposeImageListener() {
    if (_imageListener != null) {
      _imageStream?.removeListener(_imageListener!);
    }
    _imageListener = null;
    _imageStream = null;
  }

  // =========================================================================
  // --- 1. DIMENSIONS ET INITIALISATION ---
  // =========================================================================

  Future<void> _updateDimensionsAndInitialize() async {
    if (!mounted) return;
    _parentSize = widget.parentConstraints.biggest;
    if (_cardActualSize == Size.zero) {
      _cardActualSize = Size(_cardWidth, _cardWidth);
    }
    _setRandomInitialPosition();
    await _loadAnimationSettings();
    if (!mounted) return;
    _initialized = true;
    _initializeAnimations();
    _entryController.forward();
  }

  void _setBaseCardSize() {
    const double baseSize = 250.0;
    switch (widget.size) {
      case 'tres_petit':
        _cardWidth = baseSize * 0.7;
        break;
      case 'petit':
        _cardWidth = baseSize * 0.85;
        break;
      case 'gros':
        _cardWidth = baseSize * 1.1;
        break;
      default:
        _cardWidth = baseSize;
    }
  }

  Future<void> _loadAnimationSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      _animationSpeed = prefs.getString('animationSpeed') ?? 'normal';
    } catch (e) {
      debugPrint('Erreur de chargement des paramètres d\'animation : $e');
    }
  }

  void _initializeAnimations() {
    if (!mounted) return;
    _effectController.stop();
    _fadeTimer?.cancel();
    _fadeGeneration++;
    _isFading = false;
    _isStaticMode = false;

    switch (widget.animationType) {
      case 'rotation':
        // Tour complet déclenché à l'impact, avec un léger "pop"
        _effectController.duration = const Duration(milliseconds: 700);
        _effectController.value = 0;
        _effectAnimation = Tween<double>(begin: 0.0, end: 2 * math.pi).animate(
          CurvedAnimation(
            parent: _effectController,
            curve: Curves.easeInOutCubic,
          ),
        );
        break;
      case 'pulsation':
        _effectController.duration = _getEffectDuration();
        _effectAnimation = Tween<double>(begin: 0.93, end: 1.07).animate(
          CurvedAnimation(parent: _effectController, curve: Curves.easeInOutSine),
        );
        _effectController.repeat(reverse: true);
        break;
      case 'flottant':
        _effectController.duration = _getEffectDuration() * 2;
        _effectAnimation = Tween<double>(begin: 0, end: 2 * math.pi).animate(
          CurvedAnimation(parent: _effectController, curve: Curves.linear),
        );
        _effectController.repeat();
        break;
      case 'changer':
        _isStaticMode = true;
        _effectController.value = 0;
        _effectAnimation = const AlwaysStoppedAnimation<double>(1.0);
        _scheduleRandomFade();
        break;
      case 'rebondissant':
      default:
        _effectAnimation = const AlwaysStoppedAnimation<double>(0);
    }

    _lastTick = Duration.zero;
    if (_isStaticMode || _paused) {
      if (_ticker.isActive) _ticker.stop();
    } else if (!_ticker.isActive) {
      _ticker.start();
    }
    if (mounted) setState(() {});
  }

  // =========================================================================
  // --- 2. BOUCLE PRINCIPALE (delta-time) ---
  // =========================================================================

  void _onTick(Duration elapsed) {
    if (!mounted || _isStaticMode || _parentSize == Size.zero) return;
    if (_lastTick == Duration.zero) {
      _lastTick = elapsed;
      return;
    }
    // dt plafonné : évite les "sauts" après un freeze ou un retour d'arrière-plan
    final double dt =
        ((elapsed - _lastTick).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _lastTick = elapsed;

    final pos = _position.value;
    final result = _handleBoundaryCollisions(
      pos.dx + _velocityX * dt * _speedFactor,
      pos.dy + _velocityY * dt * _speedFactor,
    );
    _velocityX = result[2];
    _velocityY = result[3];
    _position.value = Offset(result[0], result[1]);
  }

  // =========================================================================
  // --- 3. COLLISIONS ---
  // =========================================================================

  Offset _floatOffset() {
    if (widget.animationType != 'flottant') return Offset.zero;
    final v = _effectAnimation.value;
    return Offset(math.sin(v) * 15, math.cos(v * 2) * 10);
  }

  double _pulseScale() =>
      widget.animationType == 'pulsation' ? _effectAnimation.value : 1.0;

  Size get _baseSize => Size(
    _cardActualSize.width > 0 ? _cardActualSize.width : _cardWidth,
    _cardActualSize.height > 0 ? _cardActualSize.height : _cardWidth,
  );

  /// Retourne [x, y, vx, vy]
  List<double> _handleBoundaryCollisions(double x, double y) {
    double vx = _velocityX, vy = _velocityY;
    bool collided = false;

    // Marge due à l'échelle (pulsation) et au flottement
    final scale = _pulseScale();
    final size = _baseSize;
    final extraX = (size.width * (scale - 1)) / 2;
    final extraY = (size.height * (scale - 1)) / 2;
    final f = _floatOffset();
    final marginL = math.max(0.0, extraX) + math.max(0.0, -f.dx);
    final marginR = math.max(0.0, extraX) + math.max(0.0, f.dx);
    final marginT = math.max(0.0, extraY) + math.max(0.0, -f.dy);
    final marginB = math.max(0.0, extraY) + math.max(0.0, f.dy);

    final minX = marginL;
    final maxX = _parentSize.width - size.width - marginR;
    final minY = marginT;
    final maxY = _parentSize.height - size.height - marginB;

    if (maxX <= minX) {
      x = math.max(0.0, (_parentSize.width - size.width) / 2);
      vx = 0;
    } else if (x < minX) {
      x = minX;
      vx = vx.abs();
      collided = true;
    } else if (x > maxX) {
      x = maxX;
      vx = -vx.abs();
      collided = true;
    }

    if (maxY <= minY) {
      y = math.max(0.0, (_parentSize.height - size.height) / 2);
      vy = 0;
    } else if (y < minY) {
      y = minY;
      vy = vy.abs();
      collided = true;
    } else if (y > maxY) {
      y = maxY;
      vy = -vy.abs();
      collided = true;
    }

    if (collided) _handleCollisionEvent();
    return [x, y, vx, vy];
  }

  void _clampPosition() {
    final size = _baseSize;
    final maxX = math.max(0.0, _parentSize.width - size.width);
    final maxY = math.max(0.0, _parentSize.height - size.height);
    final p = _position.value;
    _position.value = Offset(p.dx.clamp(0.0, maxX), p.dy.clamp(0.0, maxY));
  }

  void _setRandomInitialPosition() {
    if (_parentSize == Size.zero) return;
    final size = _baseSize;
    final double margin = widget.animationType == 'flottant' ? 20 : 5;
    final double availableWidth = _parentSize.width - size.width - (2 * margin);
    final double availableHeight =
        _parentSize.height - size.height - (2 * margin);

    double x = _position.value.dx, y = _position.value.dy;
    if (availableWidth > 0 && availableHeight > 0) {
      x = margin + _random.nextDouble() * availableWidth;
      y = margin + _random.nextDouble() * availableHeight;
    } else {
      x = math.max(0.0, (_parentSize.width - size.width) / 2);
      y = math.max(0.0, (_parentSize.height - size.height) / 2);
    }
    _position.value = Offset(x, y);

    // Vitesse en px/s, direction aléatoire, vitesse minimale garantie
    final angle = _random.nextDouble() * 2 * math.pi;
    final speed = 70 + _random.nextDouble() * 40;
    _velocityX = math.cos(angle) * speed;
    _velocityY = math.sin(angle) * speed;
    if (_velocityX.abs() < 35) _velocityX = (_velocityX < 0 ? -1 : 1) * 35;
    if (_velocityY.abs() < 35) _velocityY = (_velocityY < 0 ? -1 : 1) * 35;
  }

  void _handleCollisionEvent() {
    if (widget.animationType == 'rotation' && !_effectController.isAnimating) {
      _effectController.forward(from: 0.0);
    }
    widget.onSendToBack();
    _collisionCount++;
    if (_collisionCount >= 3) {
      _collisionCount = 0;
      widget.onReplaceRequest();
    }
  }

  Duration _getEffectDuration() {
    switch (_animationSpeed) {
      case 'lent':
        return const Duration(milliseconds: 3000);
      case 'rapide':
        return const Duration(milliseconds: 1200);
      default:
        return const Duration(milliseconds: 2000);
    }
  }

  // =========================================================================
  // --- 4. MODE "CHANGER" (fondu / téléportation / fondu) ---
  // =========================================================================

  void _scheduleRandomFade() {
    if (widget.animationType != 'changer') return;
    _fadeTimer?.cancel();
    _fadeTimer = Timer(
      Duration(seconds: 5 + _random.nextInt(10)),
      _startFadeAnimation,
    );
  }

  Future<void> _startFadeAnimation() async {
    if (!mounted || _isFading || widget.animationType != 'changer') return;
    _isFading = true;
    final int gen = ++_fadeGeneration;
    _effectController.duration = const Duration(milliseconds: 700);

    try {
      _effectAnimation = Tween<double>(begin: 1.0, end: 0.0).animate(
        CurvedAnimation(parent: _effectController, curve: Curves.easeInOut),
      );
      await _effectController.forward(from: 0);
      if (!mounted || gen != _fadeGeneration || widget.animationType != 'changer') return;

      _setRandomInitialPosition();
      await Future.delayed(const Duration(milliseconds: 120));
      if (!mounted || gen != _fadeGeneration || widget.animationType != 'changer') return;

      _effectAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
        CurvedAnimation(parent: _effectController, curve: Curves.easeInOut),
      );
      await _effectController.forward(from: 0);
      if (!mounted || gen != _fadeGeneration || widget.animationType != 'changer') return;

      _isFading = false;
      _scheduleRandomFade();
    } on TickerCanceled {
      if (gen == _fadeGeneration) _isFading = false;
    }
  }

  // =========================================================================
  // --- 5. BUILD ---
  // =========================================================================

  Future<void> _handleTap() async {
    final onTap = widget.onTap;
    if (onTap == null) return;
    _paused = true;
    if (_ticker.isActive) _ticker.stop();
    _effectController.stop();
    try {
      onTap();
    } finally {
      // Reprend après un court délai pour laisser la navigation s'installer
      await Future.delayed(const Duration(milliseconds: 250));
      if (mounted) {
        _paused = false;
        _initializeAnimations();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);

    final card = RepaintBoundary(
      child: GestureDetector(
        onLongPress: widget.onLongPress,
        onTapDown: (_) => _pressed.value = true,
        onTapUp: (_) => _pressed.value = false,
        onTapCancel: () => _pressed.value = false,
        onTap: widget.onTap == null ? null : _handleTap,
        child: ValueListenableBuilder<bool>(
          valueListenable: _pressed,
          builder:
              (context, pressed, child) => AnimatedScale(
                scale: pressed ? 0.96 : 1.0,
                duration: const Duration(milliseconds: 120),
                curve: Curves.easeOut,
                child: child,
              ),
          child: Stack(
            key: _cardKey,
            alignment: Alignment.center,
            children: [
              Image.asset(
                _getImagePath(widget.design, widget.color),
                width: _cardWidth,
                fit: BoxFit.contain,
                gaplessPlayback: true,
                filterQuality: FilterQuality.medium,
                errorBuilder:
                    (context, error, stackTrace) => Container(
                      width: _cardWidth,
                      height: _cardWidth,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade200,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Icon(
                        Icons.broken_image,
                        color: Colors.grey.shade400,
                        size: 40,
                      ),
                    ),
              ),
              Positioned.fill(
                child: Padding(
                  padding: EdgeInsets.all(_cardWidth / 6),
                  child: widget.contentBuilder(context, widget.data),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    return AnimatedBuilder(
      animation: Listenable.merge([_position, _effectController, _entryController]),
      child: card,
      builder: (context, child) {
        Widget c = child!;
        Offset pos = _position.value;

        switch (widget.animationType) {
          case 'rotation':
            final t = _effectController.value;
            // petit "pop" pendant le tour
            final pop = 1.0 + 0.08 * math.sin(t * math.pi);
            c = Transform.rotate(
              angle: _effectAnimation.value,
              child: Transform.scale(scale: pop, child: c),
            );
            break;
          case 'pulsation':
            c = Transform.scale(scale: _effectAnimation.value, child: c);
            break;
          case 'flottant':
            pos += _floatOffset();
            // légère inclinaison pour un effet plus organique
            c = Transform.rotate(
              angle: math.sin(_effectAnimation.value) * 0.025,
              child: c,
            );
            break;
          case 'changer':
            final o = _effectAnimation.value.clamp(0.0, 1.0);
            c = Opacity(
              opacity: o,
              child: Transform.scale(scale: 0.92 + 0.08 * o, child: c),
            );
            break;
        }

        // Animation d'apparition
        c = Opacity(
          opacity: _entryFade.value.clamp(0.0, 1.0),
          child: Transform.scale(scale: _entryScale.value, child: c),
        );

        return Positioned(left: pos.dx, top: pos.dy, child: c);
      },
    );
  }

  String _getImagePath(String design, String color) {
    final safeDesign = design.isNotEmpty ? design : 'carrer';
    final safeColor = color.isNotEmpty ? color : 'bleu';
    return 'assets/${safeDesign}_${safeColor}.png';
  }

  @override
  void dispose() {
    _fadeTimer?.cancel();
    _disposeImageListener();
    _ticker.dispose();
    _effectController.dispose();
    _entryController.dispose();
    _position.dispose();
    _pressed.dispose();
    super.dispose();
  }
}

class _BlinkingDots extends StatefulWidget {
  const _BlinkingDots({Key? key}) : super(key: key);
  @override
  _BlinkingDotsState createState() => _BlinkingDotsState();
}

class _BlinkingDotsState extends State<_BlinkingDots>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat(reverse: true);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder:
          (context, child) => Opacity(
            opacity: _controller.value,
            child: const Text(
              '...',
              style: TextStyle(
                fontSize: 15,
                color: Colors.grey,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
}

class HomePage extends StatefulWidget {
  const HomePage({Key? key}) : super(key: key);
  @override
  HomePageState createState() => HomePageState();
}

class HomePageState extends State<HomePage>
    with SingleTickerProviderStateMixin, AutomaticKeepAliveClientMixin {
  TabController? _tabController;
  StreamSubscription<QuerySnapshot>? _friendsSubscription;
  List<JourneeModel> _myJournees = [];
  List<SouvenirModel> _mySouvenirs = [];
  ValueNotifier<String> journeeFilterNotifier = ValueNotifier<String>('tout');
  ValueNotifier<String> souvenirFilterNotifier = ValueNotifier<String>('tout');
  bool _isFullScreen = false;
  List<JourneeModel> _displayedJournees = [];
  List<JourneeModel> _filteredJournees = [];
  List<SouvenirModel> _displayedSouvenirs = [];
  List<SouvenirModel> _filteredSouvenirs = [];
  late Future<String> _cardSizeFuture;
  final ValueNotifier<String> _tabTitleNotifier = ValueNotifier<String>(
    'Mes Journées',
  );
  List<JourneeModel> _friendsJournees = [];
  List<JourneeModel> _globalJournees = [];
  List<SouvenirModel> _souvenirs = [];
  List<String> _friendIds = [];
  List<String> _blockedUserIds = [];
  StreamSubscription<DocumentSnapshot>? _blockedUsersSubscription;
  final _firestore = FirebaseFirestore.instance;
  DateTime _today = DateTime.now();
  bool _isLoading = false;

  late PageController _verticalMainPageController;
  late PageController _myJourneesPageController;
  late PageController _friendsJourneesPageController;
  late PageController _globalJourneesPageController;
  Timer? _midnightTimer;
  final Set<String> _loadingUserIds = {};
  String _lastJourneeFilterSortKey = '';
  StreamSubscription<QuerySnapshot>? _myJourneesSubscription;
  StreamSubscription<QuerySnapshot>? _friendsJourneesSubscription;
  List<StreamSubscription<QuerySnapshot>> _friendsJourneesSubscriptions = [];
  StreamSubscription<QuerySnapshot>? _globalJourneesSubscription;
  StreamSubscription<QuerySnapshot>? _mySouvenirsSubscription;
  Map<String, double> _journeeZOrders = {};
  Map<String, double> _souvenirZOrders = {};
  TextEditingController _controller = TextEditingController();
  List<String> _motsCles = [];
  int? _note;
  bool _isNoteObtained = false;
  static const int _maxDisplayedCards = 8;
  bool _isCalmGridMode = false;
  String _journeeSortOrder = 'recent'; // 'recent' ou 'ancien'
  String _souvenirSortOrder = 'recent';

  Color _getCustomCardColor(String colorKey, bool isDark) {
    switch (colorKey) {
      case 'noir':
        return isDark ? Colors.grey.shade900 : Colors.black87;
      case 'rouge':
        return isDark ? Colors.red.shade900 : Colors.red.shade400;
      case 'vert':
        return isDark ? Colors.green.shade900 : Colors.green.shade400;
      case 'orange':
        return isDark ? Colors.orange.shade900 : Colors.orange.shade400;
      case 'jaune':
        return isDark ? Colors.yellow.shade900 : Colors.yellow.shade600;
      case 'violet':
        return isDark ? Colors.purple.shade900 : Colors.purple.shade300;
      case 'rose':
        return isDark ? Colors.pink.shade900 : Colors.pink.shade300;
      case 'blanc':
        return isDark ? Colors.grey.shade300 : Colors.white;
      case 'bleu':
      default:
        return isDark ? Colors.blue.shade900 : Colors.blue.shade300;
    }
  }

  // Futures pour la personnalisation
  late Future<String> _journeeCardDesignFuture;
  late Future<String> _souvenirCardDesignFuture;
  late Future<String> _journeeCardAnimationFuture;
  late Future<String> _souvenirCardAnimationFuture;

  // AJOUT : Futures pour les couleurs
  late Future<String> _journeeCardColorFuture;
  late Future<String> _souvenirCardColorFuture;
  // Nouveaux futures pour forcer les couleurs globales
  late Future<bool> _forceGlobalJourneeColorFuture;
  late Future<bool> _forceGlobalSouvenirColorFuture;
  String _journeeCardColorPref = 'bleu';
  String _souvenirCardColorPref = 'bleu';
  bool _forceGlobalJourneeColorPref = false;
  bool _forceGlobalSouvenirColorPref = false;
  int _friendRequestCount = 0;
  StreamSubscription<QuerySnapshot>? _friendRequestsSubscription;

  // --- NOUVELLES VARIABLES D'ÉTAT POUR L'ONGLET MONDIAL ---
  bool _shareInGlobalFeed = false;
  String _globalFilter = 'mon_pays'; // Options: 'mon_pays' ou 'tous_les_pays'
  String? _currentUserCountry;
  bool _isLoadingGlobalPrefs = true;
  // --- FIN DES NOUVELLES VARIABLES ---

  @override
  bool get wantKeepAlive => true;
  bool _isVip = false;
  Map<String, Map<String, dynamic>> _userCache = {};

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _verticalMainPageController = PageController(initialPage: 0);
    _myJourneesPageController = PageController(viewportFraction: 0.85);
    _friendsJourneesPageController = PageController(viewportFraction: 0.85);
    _globalJourneesPageController = PageController(viewportFraction: 0.85);
    _scheduleMidnightUpdate();
    _loadGlobalPreferences(); // <-- NOUVEL APPEL
    _setupRealtimeListeners();
    _listenToFriendRequests();

    _cardSizeFuture = _getCardSizeFromPreferences();

    journeeFilterNotifier.addListener(_updateDisplayedJournees);
    souvenirFilterNotifier.addListener(_updateDisplayedSouvenirs);
    _loadVipStatus();

    // Charger toutes les préférences de personnalisation
    _journeeCardDesignFuture = _getPreference('journeeCardDesign', 'carrer');
    _souvenirCardDesignFuture = _getPreference('cardDesign', 'carrer');
    _journeeCardAnimationFuture = _getPreference(
      'journeeAnimation',
      'rebondissant',
    );
    _souvenirCardAnimationFuture = _getPreference(
      'cardAnimation',
      'rebondissant',
    );
    // AJOUT : Chargement des préférences de couleur
    _journeeCardColorFuture = _getPreference('journeeCardColor', 'bleu');
    _souvenirCardColorFuture = _getPreference('cardColor', 'bleu');
    // Initialisation des switches pour forcer les couleurs
    _forceGlobalJourneeColorFuture = _getPreferenceBool(
      'forceGlobalJourneeColor',
      false,
    );
    _forceGlobalSouvenirColorFuture = _getPreferenceBool(
      'forceGlobalSouvenirColor',
      false,
    );
    _loadLocalColorPreferences();

    // Lancer la petite animation de "slide" après l'initialisation de la vue
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _showSwipeHint();
    });
  }

  void _showSwipeHint() async {
    await Future.delayed(
      const Duration(milliseconds: 800),
    ); // Attend un peu le chargement initial
    if (!mounted || !_verticalMainPageController.hasClients) return;

    // Glisse légèrement vers le bas (100 pixels)
    await _verticalMainPageController.animateTo(
      100.0,
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeOut,
    );

    if (!mounted || !_verticalMainPageController.hasClients) return;

    // Revient à la position initiale
    await _verticalMainPageController.animateTo(
      0.0,
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeIn,
    );
  }

  Future<bool> _getPreferenceBool(String key, bool defaultValue) async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    return prefs.getBool(key) ?? defaultValue;
  }

  Future<void> _loadLocalColorPreferences() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _journeeCardColorPref = prefs.getString('journeeCardColor') ?? 'bleu';
      _souvenirCardColorPref = prefs.getString('cardColor') ?? 'bleu';
      _forceGlobalJourneeColorPref = prefs.getBool('forceGlobalJourneeColor') ?? false;
      _forceGlobalSouvenirColorPref = prefs.getBool('forceGlobalSouvenirColor') ?? false;
    });
  }

  Future<void> _loadVipStatus() async {
    final data = await getUserSubscriptionData();
    if (mounted) {
      setState(() {
        _isVip = data['isVip'];
      });
    }
  }

  // --- NOUVELLE MÉTHODE POUR CHARGER LES PRÉFÉRENCES MONDIALES ---
  Future<void> _loadGlobalPreferences() async {
    setState(() => _isLoadingGlobalPrefs = true);
    final prefs = await SharedPreferences.getInstance();
    final currentUser = FirebaseAuth.instance.currentUser;

    if (currentUser != null) {
      try {
        final userDoc =
            await _firestore.collection('users').doc(currentUser.uid).get();
        if (userDoc.exists) {
          // IMPORTANT: Suppose que le document utilisateur a un champ 'country'.
          // Exemple: 'FR' pour la France. Ce champ est généralement défini lors de l'inscription par numéro de téléphone.
          _currentUserCountry = userDoc.data()?['country'];
        }
      } catch (e) {
        print("Erreur de récupération du pays de l'utilisateur: $e");
      }
    }

    if (mounted) {
      setState(() {
        _shareInGlobalFeed = prefs.getBool('shareInGlobalFeed') ?? false;
        _isLoadingGlobalPrefs = false;
      });
      _setupGlobalJourneesListener();
    }
  }

  void _listenToFriendRequests() {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return;

    // On s'assure de ne pas avoir de listener fantôme
    _friendRequestsSubscription?.cancel();

    _friendRequestsSubscription = _firestore
        .collection('friend_requests')
        .where('receiverId', isEqualTo: currentUser.uid)
        .where('status', isEqualTo: 'pending')
        .snapshots()
        .listen(
          (snapshot) {
            if (mounted) {
              setState(() {
                _friendRequestCount = snapshot.docs.length;
              });
            }
          },
          onError: (e) {
            print('Erreur lors de l\'écoute des demandes d\'amis: $e');
          },
        );
  }

  Future<String> _getCardSizeFromPreferences() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    return prefs.getString('cardSize') ?? 'normal';
  }

  Future<String> _getPreference(String key, String defaultValue) async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    return prefs.getString(key) ?? defaultValue;
  }

  Future<void> _preloadUsers(List<String> userIds) async {
    final missingIds = userIds
        .where(
          (id) =>
              id.isNotEmpty &&
              !_userCache.containsKey(id) &&
              !_loadingUserIds.contains(id),
        )
        .toSet()
        .toList();
    if (missingIds.isEmpty) return;
    _loadingUserIds.addAll(missingIds);

    const chunkSize = 30;
    try {
      for (var i = 0; i < missingIds.length; i += chunkSize) {
        final chunk = missingIds.sublist(
          i,
          i + chunkSize > missingIds.length ? missingIds.length : i + chunkSize,
        );
        try {
          final snap = await _firestore
              .collection('users')
              .where(FieldPath.documentId, whereIn: chunk)
              .get();

          if (mounted) {
            setState(() {
              for (var doc in snap.docs) {
                _userCache[doc.id] = doc.data();
              }
            });
          }
        } catch (e) {
          debugPrint('[USER_CACHE] Preload error: $e');
        }
      }
    } finally {
      _loadingUserIds.removeAll(missingIds);
    }
  }

  Future<Map<String, dynamic>> _getUserData(String userId) async {
    if (_userCache.containsKey(userId)) {
      return _userCache[userId]!;
    }
    if (_loadingUserIds.contains(userId)) {
      return const {'username': 'Utilisateur Inconnu'};
    }
    _loadingUserIds.add(userId);

    try {
      final userDoc = await _firestore.collection('users').doc(userId).get();
      if (userDoc.exists) {
        final userData = userDoc.data() as Map<String, dynamic>;
        if (mounted) {
          setState(() {
            _userCache[userId] = userData;
          });
        }
        return userData;
      }
    } catch (e) {
      debugPrint("Erreur de récupération des données utilisateur pour $userId: $e");
    } finally {
      _loadingUserIds.remove(userId);
    }
    const fallback = {'_missing': true, 'username': 'Utilisateur Inconnu'};
    _userCache[userId] = fallback;
    return fallback;
  }

  // Dans la classe HomePageState de votre fichier home_page.dart

  void _updateDisplayedJournees() {
    setState(() {
      _filteredJournees = _filterJournees(
        _myJournees,
        journeeFilterNotifier.value,
      );

      final filterSortKey = '${journeeFilterNotifier.value}|$_journeeSortOrder';
      final bool filterOrSortChanged = filterSortKey != _lastJourneeFilterSortKey;
      _lastJourneeFilterSortKey = filterSortKey;

      final currentIds = _displayedJournees.map((j) => j.id).whereType<String>().toSet();
      final filteredById = {for (final j in _filteredJournees) if (j.id != null) j.id!: j};
      final int targetCount = math.min(_maxDisplayedCards, _filteredJournees.length);

      // Conserver l'ordre existant uniquement si filtre/tri inchangés, cartes toujours présentes, et quota atteint
      if (!filterOrSortChanged &&
          _displayedJournees.isNotEmpty &&
          _displayedJournees.length >= targetCount &&
          currentIds.every(filteredById.containsKey)) {
        _displayedJournees = _displayedJournees.map((j) => filteredById[j.id!]!).toList();
      } else {
        List<JourneeModel> listeMelangee = List.from(_filteredJournees);
        listeMelangee.shuffle();
        _displayedJournees = listeMelangee.take(_maxDisplayedCards).toList();
      }
      _preloadUsers(_displayedJournees.map((j) => j.userId).whereType<String>().toList());

      _journeeZOrders.clear();
      for (var i = 0; i < _displayedJournees.length; i++) {
        final journee = _displayedJournees[i];
        if (journee.id != null) {
          _journeeZOrders[journee.id!] = i.toDouble();
        }
      }
    });
  }

  void _updateDisplayedSouvenirs() {
    setState(() {
      _filteredSouvenirs = _filterSouvenirs(
        _mySouvenirs,
        souvenirFilterNotifier.value,
      );

      // --- ON CRÉE UNE COPIE ET ON LA MÉLANGE ICI ---
      List<SouvenirModel> listeMelangee = List.from(_filteredSouvenirs);
      listeMelangee.shuffle();
      // ----------------------------------------------

      _displayedSouvenirs = listeMelangee.take(_maxDisplayedCards).toList();
      _preloadUsers(_displayedSouvenirs.map((s) => s.userId).whereType<String>().toList());

      _souvenirZOrders.clear();
      for (var i = 0; i < _displayedSouvenirs.length; i++) {
        final souvenir = _displayedSouvenirs[i];
        if (souvenir.id != null) {
          _souvenirZOrders[souvenir.id!] = i.toDouble();
        }
      }
    });
  }

  void _setupRealtimeListeners() {
  if (!mounted) return;
  User? currentUser = FirebaseAuth.instance.currentUser;
  if (currentUser == null) return;

  // 1. Écoute en temps réel de MES journées
  _myJourneesSubscription = _firestore
      .collection('journees')
      .where('userId', isEqualTo: currentUser.uid)
      .snapshots()
      .listen((snapshot) {
    if (mounted) {
      setState(() {
        _myJournees = snapshot.docs.map((doc) => JourneeModel.fromFirestore(doc)).toList();
        _isLoading = false;
        _updateDisplayedJournees();
      });
    }
  }, onError: (e) {
    print('Erreur lors de l\'écoute des journées: $e');
    if (mounted) setState(() => _isLoading = false);
  });

  // Écoute des utilisateurs bloqués pour filtrer immédiatement leur contenu
  _blockedUsersSubscription?.cancel();
  _blockedUsersSubscription = _firestore
      .collection('users')
      .doc(currentUser.uid)
      .snapshots()
      .listen((snapshot) {
    if (mounted && snapshot.exists) {
      final data = snapshot.data();
      final blocked = List<String>.from(data?['blockedUsers'] ?? []);
      final oldSet = _blockedUserIds.toSet();
      final newSet = blocked.toSet();
      if (oldSet.length != newSet.length || !oldSet.containsAll(newSet)) {
        setState(() {
          _blockedUserIds = blocked;
        });
        _setupFriendsJourneesListener();
        _setupGlobalJourneesListener();
      }
    }
  });

  // 2. NOUVEAU : Écoute en temps réel de la liste d'amis
  // Cela garantit que si un ami est ajouté/supprimé, l'interface se met à jour immédiatement
  _friendsSubscription?.cancel();
  _friendsSubscription = _firestore
      .collection('friends')
      .where('users', arrayContains: currentUser.uid)
      .snapshots()
      .listen((snapshot) {
    if (mounted) {
      setState(() {
        _friendIds = snapshot.docs
            .map((doc) {
              final rawUsers = doc.data()['users'];
              final List<String> users =
                  rawUsers is List ? rawUsers.whereType<String>().toList() : [];
              return users.firstWhere(
                (id) => id != currentUser.uid,
                orElse: () => '',
              );
            })
            .where((id) => id.isNotEmpty)
            .toList();
      });
      // À chaque modification de la liste d'amis, on met à jour l'écoute des journées des amis
      _setupFriendsJourneesListener();
    }
  }, onError: (e) {
    print('Erreur lors de l\'écoute des amis: $e');
  });

  // Initialisation immédiate de l'écoute des journées des amis au démarrage
  _setupFriendsJourneesListener();

  // 3. Écoute en temps réel des journées mondiales
  _setupGlobalJourneesListener();

  // 4. Écoute en temps réel de MES souvenirs
  _mySouvenirsSubscription = _firestore
      .collection('souvenirs')
      .where('userId', isEqualTo: currentUser.uid)
      .snapshots()
      .listen((snapshot) {
    if (mounted) {
      setState(() {
        _mySouvenirs = snapshot.docs.map((doc) => SouvenirModel.fromFirestore(doc)).toList();
        _updateDisplayedSouvenirs();
      });
    }
  }, onError: (e) {
    print('Erreur lors de l\'écoute des souvenirs: $e');
  });
}
void _setupFriendsJourneesListener() {
  for (var sub in _friendsJourneesSubscriptions) {
    sub.cancel();
  }
  _friendsJourneesSubscriptions.clear();
  _friendsJourneesSubscription?.cancel();

  final currentUser = FirebaseAuth.instance.currentUser;
  
  // Si pas d'amis, on vide la liste et on arrête ici proprement
  if (currentUser == null || _friendIds.isEmpty) {
    if (mounted) {
      setState(() => _friendsJournees = []);
    }
    return;
  }

  final _fNow = DateTime.now();
  final _fStartOfToday = DateTime(_fNow.year, _fNow.month, _fNow.day);
  final _fEndOfToday = _fStartOfToday.add(const Duration(days: 1));

  const chunkSize = 30;
  final Map<int, List<JourneeModel>> chunkResults = {};

  for (var i = 0; i < _friendIds.length; i += chunkSize) {
    final chunkIndex = i ~/ chunkSize;
    final chunk = _friendIds.sublist(
      i,
      (i + chunkSize > _friendIds.length) ? _friendIds.length : i + chunkSize,
    );

    final sub = _firestore
        .collection('journees')
        .where('userId', whereIn: chunk)
        .where('estPublic', isEqualTo: true)
        .where('date', isGreaterThanOrEqualTo: Timestamp.fromDate(_fStartOfToday))
        .where('date', isLessThan: Timestamp.fromDate(_fEndOfToday))
        .orderBy('date', descending: true)
        .limit(50)
        .snapshots()
        .listen((snapshot) {
      if (!mounted) return;
      chunkResults[chunkIndex] = snapshot.docs
          .map((doc) => JourneeModel.fromFirestore(doc))
          .toList();

      final allFriendsJournees = chunkResults.values
          .expand((x) => x)
          .where((j) => !_blockedUserIds.contains(j.userId))
          .toList();
      allFriendsJournees.sort((a, b) => b.date.compareTo(a.date));

      setState(() {
        _friendsJournees = allFriendsJournees;
      });
    }, onError: (e) {
      debugPrint('Erreur lors de l\'écoute des journées des amis (chunk $chunkIndex): $e');
    });

    _friendsJourneesSubscriptions.add(sub);
  }
}

  // --- NOUVELLE MÉTHODE POUR LE LISTENER DYNAMIQUE MONDIAL ---
  void _setupGlobalJourneesListener() {
    if (!mounted) return;

    _globalJourneesSubscription?.cancel();

    final now = DateTime.now();
    final startOfToday = DateTime(now.year, now.month, now.day);
    final endOfToday = startOfToday.add(const Duration(days: 1));

    Query query = _firestore
        .collection('journees')
        .where('estPublic', isEqualTo: true)
        .where('date', isGreaterThanOrEqualTo: Timestamp.fromDate(startOfToday))
        .where('date', isLessThan: Timestamp.fromDate(endOfToday))
        .orderBy('date', descending: true)
        .limit(30);

    _globalJourneesSubscription = query.snapshots().listen(
      (snapshot) {
        if (mounted) {
          List<JourneeModel> fetchedJournees =
              snapshot.docs
                  .map((doc) => JourneeModel.fromFirestore(doc))
                  .where((j) => !_blockedUserIds.contains(j.userId))
                  .toList();

          if (_globalFilter == 'mon_pays' &&
              _currentUserCountry != null &&
              _currentUserCountry!.isNotEmpty) {
            fetchedJournees =
                fetchedJournees
                    .where(
                      (journee) => journee.userCountry == _currentUserCountry,
                    )
                    .toList();
          }

          setState(() {
            _globalJournees = fetchedJournees;
          });
        }
      },
      onError: (e) {
        print('Erreur lors de l\'écoute des journées mondiales filtrées: $e');
      },
    );
  }

  void _scheduleMidnightUpdate() {
    if (!mounted) return;
    _midnightTimer?.cancel();

    final now = DateTime.now();
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    final timeUntilMidnight = tomorrow.difference(now);

    _midnightTimer = Timer(timeUntilMidnight, () {
      if (mounted) {
        setState(() {
          _today = tomorrow;
        });
        _setupFriendsJourneesListener();
        _setupGlobalJourneesListener();
        _scheduleMidnightUpdate();
      }
    });
  }

  @override
  void dispose() {
    _midnightTimer?.cancel();
    _tabController?.dispose();
    _verticalMainPageController.dispose();
    _myJourneesPageController.dispose();
    _friendsJourneesPageController.dispose();
    _globalJourneesPageController.dispose();
    _friendRequestsSubscription?.cancel();
    _friendsSubscription?.cancel();
    _blockedUsersSubscription?.cancel();
    _myJourneesSubscription?.cancel();
    _friendsJourneesSubscription?.cancel();
    for (var sub in _friendsJourneesSubscriptions) {
      sub.cancel();
    }
    _friendsJourneesSubscriptions.clear();
    _globalJourneesSubscription?.cancel();
    _mySouvenirsSubscription?.cancel();
    _controller.dispose();
    journeeFilterNotifier.removeListener(_updateDisplayedJournees);
    souvenirFilterNotifier.removeListener(_updateDisplayedSouvenirs);
    journeeFilterNotifier.dispose();
    souvenirFilterNotifier.dispose();
    _tabTitleNotifier.dispose();
    super.dispose();
  }

  Future<void> _loadAppBrightness() async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      String? themeMode = prefs.getString('themeMode');

      Brightness loadedBrightness = Brightness.light;
      if (themeMode == 'dark') {
        loadedBrightness = Brightness.dark;
      } else if (themeMode == 'light') {
        loadedBrightness = Brightness.light;
      } else {
        loadedBrightness =
            WidgetsBinding.instance.platformDispatcher.platformBrightness;
      }

      if (mounted) {
        appBrightnessNotifier.value = loadedBrightness;
      }
    } catch (e) {
      print('Erreur de chargement de la couleur de fond : $e');
    }
  }

  Future<void> _loadFriends() async {
    if (!mounted) return;

    User? currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return;

    try {
      QuerySnapshot friendsSnapshot =
          await _firestore
              .collection('friends')
              .where('users', arrayContains: currentUser.uid)
              .get();

      if (mounted) {
        setState(() {
          _friendIds =
              friendsSnapshot.docs
                  .map((doc) {
                    final rawUsers = (doc.data() as Map<String, dynamic>?)?['users'];
                    final List<String> users =
                        rawUsers is List ? rawUsers.whereType<String>().toList() : [];
                    return users.firstWhere(
                      (id) => id != currentUser.uid,
                      orElse: () => '',
                    );
                  })
                  .where((id) => id.isNotEmpty)
                  .toList();
        });
      }
    } catch (e) {
      print('Error loading friends: $e');
    }
  }

  Future<bool> _hasPostedJourneeOnDate(DateTime date) async {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return false;

    final startOfDay = DateTime(date.year, date.month, date.day);
    final endOfDay = DateTime(date.year, date.month, date.day, 23, 59, 59, 999);

    final querySnapshot =
        await _firestore
            .collection('journees')
            .where('userId', isEqualTo: currentUser.uid)
            .where(
              'date',
              isGreaterThanOrEqualTo: Timestamp.fromDate(startOfDay),
            )
            .where('date', isLessThanOrEqualTo: Timestamp.fromDate(endOfDay))
            .get();

    return querySnapshot.docs.isNotEmpty;
  }

  Future<void> _showConseilsDialog(JourneeModel journee) async {
    final loc = AppLocalizations.of(context);

    // 1. Si déjà en cache mémoire sur le modèle -> affichage immédiat sans appel IA
    if (journee.conseilsIA != null && journee.conseilsIA!.isNotEmpty) {
      _afficherPopupConseils(journee.conseilsIA!);
      return;
    }

    bool isCancelled = false;

    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => AlertDialog(
        title: Text(loc?.aiAdvice ?? "Conseils IA"),
        content: Row(
          children: [
            const CircularProgressIndicator(strokeWidth: 2.5),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                loc?.generatingAdvice ?? "Génération de vos conseils...",
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              isCancelled = true;
              Navigator.of(ctx).pop();
            },
            child: Text(loc?.cancel ?? "Annuler"),
          ),
        ],
      ),
    );

    try {
      // 2. Vérification Firestore (au cas où les conseils ont déjà été enregistrés)
      if (journee.id != null) {
        final docSnap =
            await _firestore.collection('journees').doc(journee.id).get();
        final saved = docSnap.data()?['conseilsIA'];
        if (saved is List && saved.isNotEmpty) {
          final existingConseils = List<String>.from(saved)
              .map((e) => e.trim())
              .where((e) => e.isNotEmpty)
              .toList();
          if (existingConseils.isNotEmpty) {
            journee.conseilsIA = existingConseils;
            if (!mounted || isCancelled) return;
            if (Navigator.of(context).canPop()) Navigator.pop(context);
            _afficherPopupConseils(existingConseils);
            return;
          }
        }
      }

      // 3. Sinon, première (et unique) génération IA
      final String texteAnalyse =
          journee.texte1 ??
          journee.commentaire ??
          (loc?.noDetailsProvided ?? 'Aucun détail fourni.');

      final String prompt = '''
Tu es un coach de vie bienveillant. Lis ce récit de journée : "$texteAnalyse"
Donne exactement 3 conseils courts, concrets et encourageants basés sur ce texte.
Réponds simplement avec les 3 conseils, un par ligne, sans numérotation, sans puces et sans crochets [...].
''';

      final content = await AiService.generateCompletion(
        maxTokens: 300,
        temperature: 0.7,
        messages: [
          {'role': 'user', 'content': prompt},
        ],
      );

      if (!mounted || isCancelled) return;
      if (Navigator.of(context).canPop()) {
        Navigator.pop(context); // Fermer le loader
      }

      final contentClean = content
          .replaceAll(RegExp(r'<think>[\s\S]*?<\/think>', dotAll: true), '')
          .replaceAll(RegExp(r'```[\s\S]*?```'), '')
          .replaceAll(RegExp(r'\[[^\]]{0,60}\]'), '')
          .replaceAll('**', '')
          .trim();

      final conseilsList = contentClean
          .split('\n')
          .map(
            (s) => s
                .trim()
                .replaceFirst(RegExp(r'^(\d+[\.\)\-]|[-•*])\s*'), '')
                .trim(),
          )
          .where((s) => s.isNotEmpty)
          .toList();

      if (conseilsList.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(loc?.unableToLoadData ?? 'Aucun conseil généré.'),
            backgroundColor: Colors.orange,
          ),
        );
        return;
      }

      // 4. Sauvegarde définitive dans Firestore pour ne plus jamais régénérer
      journee.conseilsIA = conseilsList;
      if (journee.id != null) {
        await _firestore.collection('journees').doc(journee.id).update({
          'conseilsIA': conseilsList,
        });
      }

      if (mounted) {
        _afficherPopupConseils(conseilsList);
      }
    } catch (e) {
      if (!mounted || isCancelled) return;
      if (Navigator.of(context).canPop()) {
        Navigator.pop(context);
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${loc?.errorPrefix ?? "Erreur : "}$e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  // --- SOUS-MÉTHODE POUR AFFICHER LE POPUP ---
  void _afficherPopupConseils(List<String> conseilsList) {
    final loc = AppLocalizations.of(context);
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: Row(
              children: [
                Icon(Icons.psychology, color: Theme.of(context).colorScheme.primary),
                const SizedBox(width: 10),
                Text(
                  loc?.aiAdvice ?? 'Conseils IA',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.primary,
                    fontSize: 18,
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: double.maxFinite,
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: conseilsList.length,
                separatorBuilder: (_, __) => const Divider(),
                itemBuilder: (context, index) {
                  return ListTile(
                    leading: CircleAvatar(
                      backgroundColor: Theme.of(context).colorScheme.primary.withValues(alpha: 0.15),
                      radius: 12,
                      child: Text(
                        '${index + 1}',
                        style: TextStyle(
                          fontSize: 12,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                    ),
                    title: Text(
                      conseilsList[index],
                      style: const TextStyle(fontSize: 14),
                    ),
                    contentPadding: EdgeInsets.zero,
                  );
                },
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(loc?.close ?? 'Fermer'),
              ),
            ],
          ),
    );
  }

  void _showReactionsDetailsDialog(JourneeModel journee) {
    final loc = AppLocalizations.of(context);
    showDialog(
      context: context,
      builder: (context) {
        final isDark = appBrightnessNotifier.value == Brightness.dark;
        return AlertDialog(
          backgroundColor: isDark ? Colors.grey[900] : Colors.white,
          title: Text(
            loc?.reactions ?? 'Réactions',
            style: TextStyle(color: isDark ? Colors.white : Colors.black),
          ),
          content: SizedBox(
            width: double.maxFinite,
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: journee.reactions.keys.length,
              itemBuilder: (context, index) {
                String emoji = journee.reactions.keys.elementAt(index);
                List<String> users = journee.reactions[emoji] ?? [];
                return ListTile(
                  leading: Text(emoji, style: const TextStyle(fontSize: 24)),
                  title: Text(
                    '${users.length} personne(s)',
                    style: TextStyle(
                      color: isDark ? Colors.white70 : Colors.black87,
                    ),
                  ),
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(loc?.close ?? 'Fermer'),
            ),
          ],
        );
      },
    );
  }

  void _sendJourneeToBack(JourneeModel journee) {
    if (journee.id == null || _journeeZOrders.isEmpty) return;
    final minZ = _journeeZOrders.values.reduce((a, b) => a < b ? a : b);

    setState(() {
      _journeeZOrders[journee.id!] = minZ - 1;
    });
  }

  void _replaceJournee(JourneeModel oldJournee) {
    if (_filteredJournees.length <= _maxDisplayedCards) return;

    final displayedIds = _displayedJournees.map((j) => j.id).toSet();
    final availableToDisplay =
        _filteredJournees.where((j) => !displayedIds.contains(j.id)).toList();

    if (availableToDisplay.isNotEmpty) {
      setState(() {
        final indexToReplace = _displayedJournees.indexOf(oldJournee);
        if (indexToReplace != -1) {
          _displayedJournees[indexToReplace] = availableToDisplay.first;
        }
      });
    }
  }

  void _sendSouvenirToBack(SouvenirModel souvenir) {
    if (souvenir.id == null || _souvenirZOrders.isEmpty) return;
    final minZ = _souvenirZOrders.values.reduce((a, b) => a < b ? a : b);
    setState(() {
      _souvenirZOrders[souvenir.id!] = minZ - 1;
    });
  }

  void _replaceSouvenir(SouvenirModel oldSouvenir) {
    if (_filteredSouvenirs.length <= _maxDisplayedCards) return;

    final displayedIds = _displayedSouvenirs.map((s) => s.id).toSet();
    final availableToDisplay =
        _filteredSouvenirs.where((s) => !displayedIds.contains(s.id)).toList();

    if (availableToDisplay.isNotEmpty) {
      setState(() {
        final indexToReplace = _displayedSouvenirs.indexOf(oldSouvenir);
        if (indexToReplace != -1) {
          _displayedSouvenirs[indexToReplace] = availableToDisplay.first;
        }
      });
    }
  }

  void _toggleGlobalSharing(bool value) async {
    if (!mounted) return;

    setState(() {
      _shareInGlobalFeed = value;
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('shareInGlobalFeed', value);

    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return;

    // On recherche la journée postée AUJOURD'HUI par l'utilisateur
    final todayStart = DateTime(_today.year, _today.month, _today.day);
    final todayEnd = todayStart.add(const Duration(days: 1));

    final querySnapshot =
        await _firestore
            .collection('journees')
            .where('userId', isEqualTo: currentUser.uid)
            .where(
              'date',
              isGreaterThanOrEqualTo: Timestamp.fromDate(todayStart),
            )
            .where('date', isLessThan: Timestamp.fromDate(todayEnd))
            .limit(1)
            .get();

    // Si une journée existe pour aujourd'hui, on la met à jour
    if (querySnapshot.docs.isNotEmpty) {
      final docSnap = querySnapshot.docs.first;
      final docId = docSnap.id;
      final docData = docSnap.data();

      // On prépare les données à mettre à jour
      final Map<String, dynamic> updateData = {'estPublic': value};

      // SÉCURITÉ : Si le post contient du texte masqué, ne jamais exposer texte1 en clair au fil mondial
      final masked = docData['texte1Masked'] as String?;
      if (value && masked != null && masked.isNotEmpty && docData['hasMaskedText'] == true) {
        updateData['texte1'] = masked;
        updateData['texte'] = masked;
      }

      // --- C'EST LA PARTIE CRUCIALE ---
      // Si l'utilisateur active le partage ET que son pays est connu...
      if (value &&
          _currentUserCountry != null &&
          _currentUserCountry!.isNotEmpty) {
        // ...on ajoute le pays de l'utilisateur au document de la journée.
        updateData['userCountry'] = _currentUserCountry!;
      } else if (!value) {
        // Optionnel mais propre : si l'utilisateur rend sa journée privée,
        // on peut retirer le champ 'userCountry'
        updateData['userCountry'] = FieldValue.delete();
      }
      // --- FIN DE LA PARTIE CRUCIALE ---

      await _firestore.collection('journees').doc(docId).update(updateData);

      if (mounted) {
        final loc = AppLocalizations.of(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              value
                  ? (loc?.journeeVisibleGlobal ??
                      'Votre journée est maintenant visible dans le fil mondial.')
                  : (loc?.journeeNotVisibleGlobal ??
                      'Votre journée n\'est plus visible dans le fil mondial.'),
            ),
            backgroundColor: value ? Colors.green : Colors.orange,
          ),
        );
      }
    } else {
      // Si aucune journée n'a été postée aujourd'hui
      if (value && mounted) {
        final loc = AppLocalizations.of(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              loc?.postJourneeFirst ??
                  'Postez votre journée d\'aujourd\'hui pour qu\'elle apparaisse dans le fil mondial.',
            ),
            backgroundColor: Theme.of(context).colorScheme.primary,
          ),
        );
      }
    }
  }

  void _onGlobalFilterChanged(String newFilter) {
    if (_globalFilter == newFilter) return;
    setState(() {
      _globalFilter = newFilter;
    });
    _setupGlobalJourneesListener();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);

    bool hasPostedToday = _hasPostedToday();

    return DefaultTabController(
      length: 3,
      child: ValueListenableBuilder<Brightness>(
        valueListenable: appBrightnessNotifier,
        builder: (context, currentBrightness, child) {
          final isDarkMode = currentBrightness == Brightness.dark;
          final textColor = isDarkMode ? Colors.white : Colors.white;
          final appBarColor =
              isDarkMode ? Colors.black : Theme.of(context).colorScheme.primary;
          final iconColor = isDarkMode ? Colors.white : Colors.white;

          return Scaffold(
            backgroundColor: isDarkMode ? Colors.black : Colors.white,
            appBar: AppBar(
              backgroundColor: appBarColor,
              // --- MODIFICATION COMMENCE ICI ---
              leading: Stack(
                children: [
                  IconButton(
                    icon: Icon(Icons.group_add, color: iconColor),
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const AddFriendsPage(),
                        ),
                      );
                    },
                  ),
                  if (_friendRequestCount > 0)
                    Positioned(
                      right: 8,
                      top: 8,
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          color: Colors.red,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        constraints: const BoxConstraints(
                          minWidth: 16,
                          minHeight: 16,
                        ),
                        child: Text(
                          _friendRequestCount > 5
                              ? '5+'
                              : _friendRequestCount.toString(),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                ],
              ),
              // --- MODIFICATION TERMINE ICI ---
              title: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.rotationY(3.14159),
                    child: IconButton(
                      icon: Icon(
                        Icons.auto_stories,
                        color:
                            isDarkMode ? Colors.white : Colors.amber.shade300,
                        size: 28,
                      ),
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const AutobiographiePage(),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Daytalia',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: textColor,
                      fontSize: 24,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: () {
                      _showNiveauDeVieDialog();
                    },
                    child: Icon(
                      Icons.favorite,
                      color: isDarkMode ? Colors.white : Colors.red.shade300,
                      size: 28,
                    ),
                  ),
                ],
              ),
              actions: [
                IconButton(
                  icon: Icon(Icons.person, color: iconColor),
                  onPressed: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const ProfilePage(),
                      ),
                    );
                    if (mounted) {
                      _loadVipStatus();
                      _loadLocalColorPreferences();
                      final myUid = FirebaseAuth.instance.currentUser?.uid;
                      if (myUid != null) {
                        _userCache.remove(myUid);
                        _getUserData(myUid);
                      }
                      // Recharger les préférences après retour de la page profil
                      setState(() {
                        _journeeCardDesignFuture = _getPreference(
                          'journeeCardDesign',
                          'carrer',
                        );
                        _souvenirCardDesignFuture = _getPreference(
                          'cardDesign',
                          'carrer',
                        );
                        _journeeCardAnimationFuture = _getPreference(
                          'journeeAnimation',
                          'rebondissant',
                        );
                        _souvenirCardAnimationFuture = _getPreference(
                          'cardAnimation',
                          'rebondissant',
                        );
                        _cardSizeFuture = _getCardSizeFromPreferences();
                        // AJOUT : Recharger la couleur et les options globales
                        _journeeCardColorFuture = _getPreference(
                          'journeeCardColor',
                          'bleu',
                        );
                        _souvenirCardColorFuture = _getPreference(
                          'cardColor',
                          'bleu',
                        );
                        _forceGlobalJourneeColorFuture = _getPreferenceBool(
                          'forceGlobalJourneeColor',
                          false,
                        );
                        _forceGlobalSouvenirColorFuture = _getPreferenceBool(
                          'forceGlobalSouvenirColor',
                          false,
                        );
                      });
                    }
                  },
                ),
              ],
              bottom: TabBar(
                controller: _tabController,
                indicatorColor: iconColor,
                labelColor: textColor,
                unselectedLabelColor:
                    isDarkMode ? Colors.grey : Colors.white.withValues(alpha: 0.72),
                tabs: [
                  ValueListenableBuilder<String>(
                    valueListenable: _tabTitleNotifier,
                    builder: (context, tabTitle, _) {
                      final l10n = AppLocalizations.of(context);
                      final displayTitle = tabTitle == 'Mes Souvenirs'
                          ? (l10n?.mySouvenirs ?? 'Mes Souvenirs')
                          : (l10n?.myJournees ?? 'Mes Journées');
                      return Tab(text: displayTitle);
                    },
                  ),
                  Tab(text: AppLocalizations.of(context)?.friends ?? 'Amis'),
                  Tab(text: AppLocalizations.of(context)?.world ?? 'Mondial'),
                ],
                onTap: (index) {
                  if (index == 0) {
                  } else {
                    if (_verticalMainPageController.hasClients &&
                        _verticalMainPageController.page == 1) {
                      _verticalMainPageController.jumpToPage(0);
                      _tabTitleNotifier.value = 'Mes Journées';
                    }
                  }
                },
              ),
            ),
            body: TabBarView(
              controller: _tabController,
              children: [
                PageView(
                  controller: _verticalMainPageController,
                  onPageChanged: (index) {
                    if (index == 0) {
                      _tabTitleNotifier.value = 'Mes Journées';
                    } else if (index == 1) {
                      _tabTitleNotifier.value = 'Mes Souvenirs';
                    }
                  },
                  scrollDirection: Axis.vertical,
                  children: [
                    _buildMyJourneesTab(hasPostedToday),
                    _buildMySouvenirsTab(),
                  ],
                ),
                _buildFriendsJourneesTab(hasPostedToday),
                _buildGlobalJourneesTab(hasPostedToday),
              ],
            ),
          );
        },
      ),
    );
  }

  // Dans la classe HomePageState de home_page.dart
  Widget _buildMyJourneesTab(bool hasPostedToday) {
    return LayoutBuilder(
      builder: (context, constraints) {

        return Stack(
          children: [
            // --- 1. CONTENU PRINCIPAL ---
            if (_isLoading)
              const Center(child: CircularProgressIndicator())
            // ANCIENNE VERSION : La liste s'affiche directement sans cadre autour
            else if (hasPostedToday)
              ValueListenableBuilder<String>(
                valueListenable: journeeFilterNotifier,
                builder: (context, filter, _) {
                  final journeesAffichees = _filterJournees(
                    _myJournees.where((j) {
                      final isToday =
                          j.date.year == _today.year &&
                          j.date.month == _today.month &&
                          j.date.day == _today.day;
                      return j.note != null || isToday;
                    }).toList(),
                    filter,
                  );

                  return _buildJourneeList(
                    journeesAffichees,
                    'Mes Journées',
                    showRepublishButton: false,
                    hasUserPostedToday: hasPostedToday,
                    isMyJourneesFeed: true,
                    pageController: _myJourneesPageController,
                  );
                },
              )
            // CAS 2 : Cartes flottantes si rien n'est posté
            else if (_displayedJournees.isNotEmpty)
              _buildFloatingCards(constraints)
            // CAS 3 : Message vide
            else
              _buildEmptyMessage(
                AppLocalizations.of(context)?.emptyJourneesMessage ??
                    "Aucune journée à afficher. \nCréez-en une pour commencer !",
              ),

            // --- 2. BOUTONS EN HAUT À DROITE (Filtre + Mode Calme/Flottant) ---
            if (!hasPostedToday)
              Positioned(
                top: 8,
                right: 8,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: Icon(
                        _isCalmGridMode ? Icons.bubble_chart : Icons.grid_view_rounded,
                        color:
                            appBrightnessNotifier.value == Brightness.dark
                                ? Theme.of(context).colorScheme.primary
                                : Theme.of(context).colorScheme.primary,
                      ),
                      tooltip: _isCalmGridMode
                          ? (AppLocalizations.of(context)?.floatingMode ?? 'Mode flottant')
                          : (AppLocalizations.of(context)?.calmMode ?? 'Mode calme'),
                      onPressed: () => setState(() => _isCalmGridMode = !_isCalmGridMode),
                    ),
                    IconButton(
                      icon: Icon(
                        Icons.filter_list,
                        color:
                            appBrightnessNotifier.value == Brightness.dark
                                ? Colors.white
                                : Theme.of(context).colorScheme.primary,
                      ),
                      onPressed:
                          () => _showJourneeFilterDialog(journeeFilterNotifier),
                    ),
                  ],
                ),
              ),

            // --- 3. BOUTON SIMILAIRES (En haut à gauche) ---
            if (hasPostedToday)
              Positioned(
                top: 12,
                left: 12,
                child: _buildSimilarButton(context),
              ),
          ],
        );
      },
    );
  }



  Widget _buildSimilarButton(BuildContext context) {
    return GestureDetector(
      onTap: () {
        if (_isVip) {
          final todayJournee =
              _myJournees
                  .where(
                    (j) =>
                        j.date.year == _today.year &&
                        j.date.month == _today.month &&
                        j.date.day == _today.day,
                  )
                  .firstOrNull;

          if (todayJournee != null && todayJournee.note != null) {
            _showSimilarJourneesDialog();
          } else {
            final loc = AppLocalizations.of(context);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  loc?.confirmJourneeFirst ??
                      'Confirmez votre journée d\'abord pour activer la recherche de similaires.',
                ),
                backgroundColor: Colors.orange,
              ),
            );
          }
        } else {
          showVipPromotionPopup(
            context,
            AppLocalizations.of(context)?.similarJournees ?? "Journées Similaires",
          );
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
        decoration: BoxDecoration(
          color: _isVip
              ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.14)
              : Colors.grey.shade300,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: (_isVip
                      ? Theme.of(context).colorScheme.primary
                      : Colors.grey)
                  .withValues(alpha: 0.2),
              blurRadius: 5,
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              _isVip ? Icons.compare_arrows : Icons.lock,
              color: _isVip ? Theme.of(context).colorScheme.primary : Colors.grey.shade600,
              size: 13,
            ),
            const SizedBox(width: 4),
            Text(
              AppLocalizations.of(context)?.similarShortBtn ?? 'Similaires',
              style: TextStyle(
                color: _isVip ? Theme.of(context).colorScheme.primary : Colors.grey.shade600,
                fontWeight: FontWeight.bold,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFloatingCards(BoxConstraints constraints) {
    if (_isCalmGridMode) {
      final isDark = Theme.of(context).brightness == Brightness.dark;
      final primaryColor = Theme.of(context).colorScheme.primary;
      final cardBgColor =
          isDark ? Theme.of(context).colorScheme.surface : Colors.white;

      return GridView.builder(
        // 54px en haut pour placer la grille juste en-dessous des boutons
        padding: const EdgeInsets.fromLTRB(12, 54, 12, 12),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: 0.85,
        ),
        itemCount: _filteredJournees.length,
        itemBuilder: (context, index) {
          final journee = _filteredJournees[index];

          return Card(
            elevation: isDark ? 0 : 2,
            color: cardBgColor, // Ignore la couleur personnalisée en mode calme
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(
                color: primaryColor.withValues(alpha: isDark ? 0.28 : 0.16),
                width: 1,
              ),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => _showJourneeDetailDialog(journee),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: _buildJourneeCardContent(journee),
              ),
            ),
          );
        },
      );
    }

    return FutureBuilder<String>(
      future: _cardSizeFuture,
      builder: (context, sizeSnapshot) {
        if (!sizeSnapshot.hasData)
          return const Center(child: CircularProgressIndicator());
        return FutureBuilder<String>(
          future: _journeeCardDesignFuture,
          builder: (context, designSnapshot) {
            if (!designSnapshot.hasData)
              return const Center(child: CircularProgressIndicator());
            return FutureBuilder<String>(
              future: _journeeCardAnimationFuture,
              builder: (context, animationSnapshot) {
                if (!animationSnapshot.hasData)
                  return const Center(child: CircularProgressIndicator());
                return FutureBuilder<String>(
                  future: _journeeCardColorFuture,
                  builder: (context, colorSnapshot) {
                    if (!colorSnapshot.hasData)
                      return const Center(child: CircularProgressIndicator());
                    return FutureBuilder<bool>(
                      future: _forceGlobalJourneeColorFuture,
                      builder: (context, forceSnapshot) {
                        if (!forceSnapshot.hasData)
                          return const Center(
                            child: CircularProgressIndicator(),
                          );

                        final sortedJournees = List<JourneeModel>.from(
                          _displayedJournees,
                        )..sort(
                          (a, b) => (_journeeZOrders[a.id] ?? 0.0).compareTo(
                            _journeeZOrders[b.id] ?? 0.0,
                          ),
                        );
                        final visibleJournees = sortedJournees.take(_maxDisplayedCards).toList();

                        return Stack(
                          children:
                              visibleJournees.map((journee) {
                                final actualColor =
                                    (forceSnapshot.data! ||
                                            journee.cardColor == null)
                                        ? colorSnapshot.data!
                                        : journee.cardColor!;
                                return MovingContentCard(
                                  key: ValueKey(journee.id),
                                  data: journee,
                                  design: designSnapshot.data!,
                                  color: actualColor,
                                  animationType: animationSnapshot.data!,
                                  size: sizeSnapshot.data!,
                                  onSendToBack:
                                      () => _sendJourneeToBack(journee),
                                  onReplaceRequest:
                                      () => _replaceJournee(journee),
                                  parentConstraints: constraints,
                                  contentBuilder:
                                      (ctx, data) => _buildJourneeCardContent(
                                        data as JourneeModel,
                                      ),
                                  onLongPress: () {},
                                  onTap:
                                      () => _showJourneeDetailDialog(journee),
                                );
                              }).toList(),
                        );
                      },
                    );
                  },
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _buildMySouvenirsTab() {
    return LayoutBuilder(
      builder: (context, constraints) {
        return Stack(
          children: [
            if (_isLoading)
              const Center(child: CircularProgressIndicator())
            else if (_displayedSouvenirs.isNotEmpty)
              _isCalmGridMode
                  ? Builder(
                      builder: (context) {
                        final isDark = Theme.of(context).brightness == Brightness.dark;
                        final primaryColor = Theme.of(context).colorScheme.primary;
                        final cardBgColor =
                            isDark ? Theme.of(context).colorScheme.surface : Colors.white;

                        return GridView.builder(
                          padding: const EdgeInsets.fromLTRB(12, 54, 12, 12),
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            crossAxisSpacing: 12,
                            mainAxisSpacing: 12,
                            childAspectRatio: 0.85,
                          ),
                          itemCount: _filteredSouvenirs.length,
                          itemBuilder: (context, index) {
                            final souvenir = _filteredSouvenirs[index];

                            return Card(
                              elevation: isDark ? 0 : 2,
                              color: cardBgColor,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                                side: BorderSide(
                                  color: primaryColor.withValues(
                                    alpha: isDark ? 0.28 : 0.16,
                                  ),
                                  width: 1,
                                ),
                              ),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(16),
                                onTap: () => _showSouvenirDetailDialog(souvenir),
                                child: Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: _buildSouvenirCardContent(souvenir),
                                ),
                              ),
                            );
                          },
                        );
                      },
                    )
                  : FutureBuilder<String>(
                      future: _cardSizeFuture,
                      builder: (context, sizeSnapshot) {
                        if (!sizeSnapshot.hasData)
                          return const Center(child: CircularProgressIndicator());
                        final cardSize = sizeSnapshot.data!;

                        return FutureBuilder<String>(
                          future: _souvenirCardDesignFuture,
                          builder: (context, designSnapshot) {
                            if (!designSnapshot.hasData)
                              return const Center(child: CircularProgressIndicator());
                            final cardDesign = designSnapshot.data!;

                            return FutureBuilder<String>(
                              future: _souvenirCardAnimationFuture,
                              builder: (context, animationSnapshot) {
                                if (!animationSnapshot.hasData)
                                  return const Center(
                                    child: CircularProgressIndicator(),
                                  );
                                final cardAnimation = animationSnapshot.data!;

                                return FutureBuilder<String>(
                                  future: _souvenirCardColorFuture,
                                  builder: (context, colorSnapshot) {
                                    if (!colorSnapshot.hasData)
                                      return const Center(
                                        child: CircularProgressIndicator(),
                                      );
                                    final globalCardColor = colorSnapshot.data!;

                                    return FutureBuilder<bool>(
                                      future: _forceGlobalSouvenirColorFuture,
                                      builder: (context, forceSnapshot) {
                                        if (!forceSnapshot.hasData)
                                          return const Center(
                                            child: CircularProgressIndicator(),
                                          );
                                        final forceGlobal = forceSnapshot.data!;

                                        final sortedSouvenirs = List<
                                          SouvenirModel
                                        >.from(_displayedSouvenirs)..sort((a, b) {
                                          final zA = _souvenirZOrders[a.id] ?? 0.0;
                                          final zB = _souvenirZOrders[b.id] ?? 0.0;
                                          return zA.compareTo(zB);
                                        });
                                        final visibleSouvenirs = sortedSouvenirs.take(_maxDisplayedCards).toList();

                                        return Stack(
                                          children:
                                              visibleSouvenirs.map((souvenir) {
                                          final actualColor =
                                              (forceGlobal ||
                                                      souvenir.cardColor ==
                                                          null)
                                                  ? globalCardColor
                                                  : souvenir.cardColor!;
                                          return MovingContentCard(
                                            key: ValueKey(souvenir.id),
                                            data: souvenir,
                                            design: cardDesign,
                                            color: actualColor,
                                            animationType: cardAnimation,
                                            size: cardSize,
                                            onSendToBack:
                                                () => _sendSouvenirToBack(
                                                  souvenir,
                                                ),
                                            onReplaceRequest:
                                                () =>
                                                    _replaceSouvenir(souvenir),
                                            parentConstraints: constraints,
                                            contentBuilder:
                                                (ctx, data) =>
                                                    _buildSouvenirCardContent(
                                                      data as SouvenirModel,
                                                    ),
                                            onLongPress: () {},
                                            onTap:
                                                () => _showSouvenirDetailDialog(
                                                  souvenir,
                                                ),
                                          );
                                        }).toList(),
                                  );
                                },
                              );
                            },
                          );
                        },
                      );
                    },
                  );
                },
              )
            else
              _buildEmptyMessage(
                AppLocalizations.of(context)?.emptySouvenirsMessage ??
                    "Vous n'avez aucun souvenir pour le moment.",
              ),

            Positioned(
              top: 8,
              right: 8,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: Icon(
                      _isCalmGridMode ? Icons.bubble_chart : Icons.grid_view_rounded,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    tooltip: _isCalmGridMode
                        ? (AppLocalizations.of(context)?.floatingMode ?? 'Mode flottant')
                        : (AppLocalizations.of(context)?.calmMode ?? 'Mode calme'),
                    onPressed: () => setState(() => _isCalmGridMode = !_isCalmGridMode),
                  ),
                  IconButton(
                    icon: Icon(
                      Icons.filter_list,
                      color:
                          appBrightnessNotifier.value == Brightness.dark
                              ? Colors.white
                              : Theme.of(context).colorScheme.primary,
                    ),
                    onPressed:
                        () => _showSouvenirFilterDialog(souvenirFilterNotifier),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  // Code corrigé
  String _getImagePath(String design, String color) {
    final safeDesign = design.isNotEmpty ? design : 'carrer';
    final safeColor = color.isNotEmpty ? color : 'bleu';
    // Correction : Ajoutez le chemin complet du dossier 'assets/'.
    return 'assets/${safeDesign}_${safeColor}.png';
  }

  // NOUVEAU : Widget pour construire le contenu d'une carte Journée
  Widget _buildJourneeCardContent(JourneeModel journee) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isDarkCalm = Theme.of(context).brightness == Brightness.dark && _isCalmGridMode;
        final textColor = isDarkCalm ? Colors.white : Colors.black87;

        return Center(
          child: Padding(
            padding: const EdgeInsets.all(8.0),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min, // Important pour le FittedBox
                children: [
                  if (journee.emoji != null)
                    Text(journee.emoji!, style: const TextStyle(fontSize: 28)),
                  const SizedBox(height: 8),
                  SizedBox(
                    width:
                        150, // Permet le retour à la ligne avant le scaleDown
                    child: Text(
                      journee.texte1 ?? (AppLocalizations.of(context)?.noDescription ?? 'Aucune description'),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        color: textColor,
                        fontWeight: FontWeight.w600,
                        height: 1.3,
                      ),
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (journee.note != null)
                    Text(
                      '${AppLocalizations.of(context)?.ratingPrefix ?? "Note: "}${journee.note}',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: _isCalmGridMode
                            ? Theme.of(context).colorScheme.primary
                            : (isDarkCalm ? Colors.blue.shade200 : Colors.blueGrey),
                        fontSize: 12,
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // NOUVEAU : Widget pour construire le contenu d'une carte Souvenir
  Widget _buildSouvenirCardContent(SouvenirModel souvenir) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isDarkCalm = Theme.of(context).brightness == Brightness.dark && _isCalmGridMode;
        final textColor = isDarkCalm ? Colors.white : Colors.black87;

        return Center(
          child: Padding(
            padding: const EdgeInsets.all(8.0),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 150,
                    child: Text(
                      souvenir.texte,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.3,
                        color: textColor,
                        fontWeight: FontWeight.w600,
                      ),
                      overflow: TextOverflow.ellipsis,
                      maxLines: 4,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: _getQualiteColor(
                        souvenir.qualite,
                      ).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      _getQualiteLabel(souvenir.qualite),
                      style: TextStyle(
                        fontSize: 10,
                        color: _getQualiteColor(souvenir.qualite),
                        fontWeight: FontWeight.bold,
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
  }

  Widget _buildFriendsJourneesTab(bool hasPostedToday) {
    return _buildJourneeList(
      _friendsJournees,
      AppLocalizations.of(context)?.friendsJourneesTitle ?? 'Journées de mes amis',
      showRepublishButton: true,
      hasUserPostedToday: hasPostedToday,
      pageController: _friendsJourneesPageController,
    );
  }

  // --- WIDGET POUR L'ONGLET MONDIAL (MODIFIÉ) ---
  Widget _buildGlobalJourneesTab(bool hasPostedToday) {
    if (_isLoadingGlobalPrefs) {
      return const Center(child: CircularProgressIndicator());
    }

    return Column(
      children: [
        // Barre de contrôle compacte — visible uniquement quand le partage est actif
        if (_shareInGlobalFeed)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            color: Theme.of(context).scaffoldBackgroundColor,
            child: Row(
              children: [
                ActionChip(
                  label: Text(
                    AppLocalizations.of(context)?.myCountry ?? 'Mon Pays',
                    style: TextStyle(
                      fontSize: 11,
                      color: _globalFilter == 'mon_pays' ? Colors.white : null,
                    ),
                  ),
                  backgroundColor:
                      _globalFilter == 'mon_pays'
                          ? Theme.of(context).colorScheme.primary
                          : null,
                  onPressed: () => _onGlobalFilterChanged('mon_pays'),
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                ),
                const SizedBox(width: 6),
                ActionChip(
                  label: Text(
                    AppLocalizations.of(context)?.allCountries ?? 'Tous les Pays',
                    style: TextStyle(
                      fontSize: 11,
                      color:
                          _globalFilter == 'tous_les_pays'
                              ? Colors.white
                              : null,
                    ),
                  ),
                  backgroundColor:
                      _globalFilter == 'tous_les_pays'
                          ? Theme.of(context).colorScheme.primary
                          : null,
                  onPressed: () => _onGlobalFilterChanged('tous_les_pays'),
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: () => _toggleGlobalSharing(false),
                  icon: const Icon(Icons.visibility_off, size: 13),
                  label: Text(
                    AppLocalizations.of(context)?.disableFilter ?? 'Désactiver',
                    style: const TextStyle(fontSize: 11),
                  ),
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.grey,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ],
            ),
          ),
        const Divider(height: 1),
        Expanded(
          child: Stack(
            fit: StackFit.expand,
            children: [
              _buildJourneeList(
                _globalJournees,
                AppLocalizations.of(context)?.worldJourneesTitle ?? 'Journées mondiales',
                showRepublishButton: true,
                hasUserPostedToday: hasPostedToday,
                pageController: _globalJourneesPageController,
              ),
              // Overlay flou + switch d'activation — clippé pour ne pas déborder sur la barre du haut
              if (!_shareInGlobalFeed)
                ClipRect(
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 6.0, sigmaY: 6.0),
                    child: Container(
                      color: Colors.black.withValues(alpha: 0.15),
                      alignment: Alignment.center,
                      child: Card(
                        elevation: 8,
                        margin: const EdgeInsets.symmetric(horizontal: 32),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 20,
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.public,
                                size: 40,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                AppLocalizations.of(context)?.enableSharingToSeeWorld ??
                                    'Activez le partage pour voir les journées du monde entier.',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 16),
                              SwitchListTile(
                                title: Text(
                                  AppLocalizations.of(context)?.shareMyJournee ??
                                      'Partager ma journée',
                                ),
                                value: _shareInGlobalFeed,
                                onChanged: _toggleGlobalSharing,
                                activeColor: Theme.of(context).colorScheme.primary,
                                secondary: const Icon(Icons.visibility),
                                dense: true,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  List<SouvenirModel> _filterSouvenirs(
    List<SouvenirModel> souvenirs,
    String filter,
  ) {
    var filtered = souvenirs.where((souvenir) {
      switch (filter) {
        case 'public':
          return souvenir.estPublic;
        case 'prive':
          return !souvenir.estPublic;
        case 'nostalgie':
          return souvenir.qualite == SouvenirQualite.nostalgie;
        case 'bonheur':
          return souvenir.qualite == SouvenirQualite.bonheur;
        case 'jamais_oublie':
          return souvenir.qualite == SouvenirQualite.jamaisOublie;
        default:
          return true;
      }
    }).toList();

    filtered.sort((a, b) => _souvenirSortOrder == 'recent'
        ? b.date.compareTo(a.date)
        : a.date.compareTo(b.date));

    return filtered;
  }

  void _showSouvenirFilterDialog(ValueNotifier<String> filterNotifier) {
    showDialog(
      context: context,
      builder: (context) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        return Dialog(
          backgroundColor: isDark ? const Color(0xFF18181B) : Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          insetPadding: const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        AppLocalizations.of(context)?.souvenirsFilters ?? 'Filtres Souvenirs',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, size: 20),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Ordre temporel',
                    style: TextStyle(fontSize: 12, color: Colors.grey, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    children: [
                      ChoiceChip(
                        label: Text(
                          AppLocalizations.of(context)?.mostRecent ?? 'Plus récente',
                          style: const TextStyle(fontSize: 12),
                        ),
                        selected: _souvenirSortOrder == 'recent',
                        onSelected: (selected) {
                          if (selected) {
                            setState(() => _souvenirSortOrder = 'recent');
                            _updateDisplayedSouvenirs();
                            Navigator.pop(context);
                          }
                        },
                      ),
                      ChoiceChip(
                        label: Text(
                          AppLocalizations.of(context)?.leastRecent ?? 'Moins récente',
                          style: const TextStyle(fontSize: 12),
                        ),
                        selected: _souvenirSortOrder == 'ancien',
                        onSelected: (selected) {
                          if (selected) {
                            setState(() => _souvenirSortOrder = 'ancien');
                            _updateDisplayedSouvenirs();
                            Navigator.pop(context);
                          }
                        },
                      ),
                    ],
                  ),
                  const Divider(height: 20),
                  Text(
                    AppLocalizations.of(context)?.typeAndEmotion ?? 'Type & Émotion',
                    style: const TextStyle(fontSize: 12, color: Colors.grey, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      _buildChipFilter(filterNotifier, 'tout', AppLocalizations.of(context)?.filterAll ?? 'Tous'),
                      _buildChipFilter(filterNotifier, 'public', AppLocalizations.of(context)?.publicLabel ?? 'Public'),
                      _buildChipFilter(filterNotifier, 'prive', AppLocalizations.of(context)?.privateLabel ?? 'Privé'),
                      _buildChipFilter(filterNotifier, 'nostalgie', AppLocalizations.of(context)?.qualiteNostalgie ?? 'Nostalgie'),
                      _buildChipFilter(filterNotifier, 'bonheur', AppLocalizations.of(context)?.qualiteBonheur ?? 'Bonheur'),
                      _buildChipFilter(filterNotifier, 'jamais_oublie', AppLocalizations.of(context)?.qualiteJamaisOublie ?? 'Jamais oublié'),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildChipFilter(ValueNotifier<String> notifier, String key, String label) {
    return ValueListenableBuilder<String>(
      valueListenable: notifier,
      builder: (context, current, _) {
        final isSelected = current == key;
        return FilterChip(
          label: Text(label, style: TextStyle(fontSize: 12, color: isSelected ? Colors.white : null)),
          selected: isSelected,
          selectedColor: Theme.of(context).colorScheme.primary,
          onSelected: (_) {
            notifier.value = key;
            Navigator.pop(context);
          },
          visualDensity: VisualDensity.compact,
        );
      },
    );
  }

  Future<int> _calculateTruthPercentage() async {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return 0;

    try {
      final creationDate = currentUser.metadata.creationTime;
      if (creationDate == null) {
        return 0;
      }

      final totalDaysSinceRegistration =
          DateTime.now().difference(creationDate.toLocal()).inDays + 1;
      if (totalDaysSinceRegistration <= 0) return 0;

      final journeesCountSnap = await _firestore
          .collection('journees')
          .where('userId', isEqualTo: currentUser.uid)
          .count()
          .get();

      final totalJournees = journeesCountSnap.count ?? 0;

      final double reliabilityPercentage =
          (totalJournees / totalDaysSinceRegistration) * 100;

      return reliabilityPercentage.clamp(0, 100).round();
    } catch (e) {
      debugPrint('Erreur lors du calcul du pourcentage de fidélité : $e');
      return 50;
    }
  }

  Future<void> _showNiveauDeVieDialog() async {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return;

    final qolFuture = _fetchQolData(currentUser.uid);

    // Ouvrir immédiatement la boîte de dialogue
    showDialog(
      context: context,
      builder: (BuildContext context) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final bgColor = isDark ? const Color(0xFF121212) : Colors.white;

        return FutureBuilder<Map<String, dynamic>>(
          future: qolFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return Dialog(
                backgroundColor: bgColor,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                child: Padding(
                  padding: const EdgeInsets.all(32.0),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CircularProgressIndicator(),
                      const SizedBox(height: 16),
                      Text(
                        AppLocalizations.of(context)?.loadingQualityOfLife ??
                            "Chargement de votre qualité de vie...",
                        style: const TextStyle(fontSize: 14),
                      ),
                    ],
                  ),
                ),
              );
            }

            if (snapshot.hasError || !snapshot.hasData) {
              return AlertDialog(
                title: Text(AppLocalizations.of(context)?.error ?? "Erreur"),
                content: Text(
                  AppLocalizations.of(context)?.unableToLoadData ??
                      "Impossible de charger les données.",
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(AppLocalizations.of(context)?.close ?? "Fermer"),
                  ),
                ],
              );
            }

            final data = snapshot.data!;
            return _buildQolDialogContent(context, data, currentUser.uid);
          },
        );
      },
    );
  }

  // Fonction séparée pour le chargement des données en tâche de fond
  Future<Map<String, dynamic>> _fetchQolData(String uid) async {
    final results = await Future.wait([
      getUserSubscriptionData(),
      FirebaseFirestore.instance.collection('users').doc(uid).get(),
      _calculateTruthPercentage(),
    ]);

    return {
      'subData': results[0] as Map<String, dynamic>,
      'userDoc': results[1] as DocumentSnapshot,
      'truthPercentage': results[2] as int,
    };
  }

  Widget _buildQolDialogContent(
    BuildContext context,
    Map<String, dynamic> data,
    String uid,
  ) {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return const SizedBox.shrink();

    final userSubscriptionData = data['subData'] as Map<String, dynamic>;
    final isVip = userSubscriptionData['isVip'] == true;
    final lastIaUpdateTimestamp =
        (userSubscriptionData['lastIaAnalysisUpdate'] ??
                userSubscriptionData['lastIaUpdate'])
            as Timestamp?;
    DateTime? lastIaUpdate = lastIaUpdateTimestamp?.toDate();
    bool isUpdatingIA = false;

    final userDoc = data['userDoc'] as DocumentSnapshot;
    final userData =
        Map<String, dynamic>.from(userDoc.data() as Map<String, dynamic>? ?? {});

    bool isIAAnalysisActive = userData['isIAAnalysisActive'] ?? false;
    bool isTruthAdjustmentActive =
        userData['isTruthAdjustmentActive'] ?? false;
    final int truthPercentage = data['truthPercentage'] as int? ?? 50;
    int qualiteDeVieActuelle = userData['qualiteDeVieActuelle'] ?? 50;

      int adjustNoteWithTruth(int note, int truthPercentage) {
        int adjusted = (note * truthPercentage / 100).round();
        debugPrint(
          '[FIDELITE] Ajustement -> Note de base: $note, Fiabilité: $truthPercentage%, Résultat: $adjusted',
        );
        return adjusted;
      }

      Future<Map<String, dynamic>> analyseEmotionsEtSouvenirsParIA() async {
        final l10n = mounted ? AppLocalizations.of(context) : null;
        if (currentUser == null)
          return {
            'qualiteDeVie': 50,
            'analyse': l10n?.userNotFound ?? 'Utilisateur non trouvé.',
            'recommandations': [],
          };

        DocumentSnapshot userDoc =
            await _firestore.collection('users').doc(currentUser.uid).get();
        if (!userDoc.exists) {
          return {
            'qualiteDeVie': 50,
            'analyse': l10n?.userProfileNotFound ?? 'Profil utilisateur non trouvé.',
            'recommandations': [],
          };
        }

        Map<String, dynamic> userData = userDoc.data() as Map<String, dynamic>;
        List<Map<String, dynamic>> newLifeEvents = [];
        List<DocumentReference> elementsToUpdateRefs = [];

        final categoriesSnapshot =
            await _firestore
                .collection('users')
                .doc(currentUser.uid)
                .collection('categories_elements')
                .get();

        for (final categoryDoc in categoriesSnapshot.docs) {
          final categoryName = categoryDoc.data()['nom'] ?? 'Inconnue';
          final elementsSnapshot =
              await categoryDoc.reference.collection('elements').get();

          for (final elementDoc in elementsSnapshot.docs) {
            final elementData = elementDoc.data();
            if (elementData.containsKey('lastAnalyzed') &&
                elementData['lastAnalyzed'] != null) {
              continue;
            }
            final rawDate = elementData['date'];
            final dateIso = rawDate is Timestamp
                ? rawDate.toDate().toIso8601String()
                : DateTime.now().toIso8601String();
            newLifeEvents.add({
              'category': categoryName,
              'text': elementData['texte'],
              'explanation': elementData['explication'],
              'date': dateIso,
            });
            elementsToUpdateRefs.add(elementDoc.reference);
          }
        }

        // Si aucun nouvel élément non analysé, récupérer les dernières journées/souvenirs pour permettre une vraie analyse IA
        if (newLifeEvents.isEmpty) {
          final recentJourneesSnap = await _firestore
              .collection('journees')
              .where('userId', isEqualTo: currentUser.uid)
              .limit(15)
              .get();
          for (final jDoc in recentJourneesSnap.docs) {
            final jData = jDoc.data();
            final txt = (jData['texte1'] ?? jData['texte'] ?? '').toString().trim();
            if (txt.isEmpty) continue;
            final rawDate = jData['date'];
            final dateIso = rawDate is Timestamp
                ? rawDate.toDate().toIso8601String()
                : DateTime.now().toIso8601String();
            newLifeEvents.add({
              'category': 'Journée',
              'text': txt.length > 300 ? txt.substring(0, 300) : txt,
              'explanation': 'Note: ${jData['note'] ?? 50}/100',
              'date': dateIso,
            });
          }
        }

        if (newLifeEvents.isEmpty) {
          return {
            'qualiteDeVie': userData['iaQualiteDeVie'] ?? 50,
            'analyse': l10n?.allElementsAnalyzed ??
                "Tous les éléments ont déjà été analysés. Votre note de vie reste inchangée.",
            'recommandations': userData['iaRecommendations'] ?? [],
          };
        }

        // Limiter à 30 événements max pour éviter de dépasser la limite de taille du prompt serveur
        if (newLifeEvents.length > 30) {
          newLifeEvents = newLifeEvents.sublist(newLifeEvents.length - 30);
        }

        int previousQualityOfLife = userData['iaQualiteDeVie'] ?? userData['qualiteDeVieActuelle'] ?? 50;
        final bonheurList = _mySouvenirs.where((s) => s.qualite == SouvenirQualite.bonheur).toList();
        final jamaisList = _mySouvenirs.where((s) => s.qualite == SouvenirQualite.jamaisOublie).toList();
        final nostalgieList = _mySouvenirs.where((s) => s.qualite == SouvenirQualite.nostalgie).toList();
        int avgOf(List<SouvenirModel> list, int fallback) =>
            list.isEmpty ? fallback : (list.map((s) => s.noteQualite).reduce((a, b) => a + b) / list.length).round();

        final memoriesData = {
          "Jamais Oublié": {
            "count": jamaisList.length,
            "averageNote": avgOf(jamaisList, userData['jamaisOublieNote'] ?? 50),
          },
          "Bonheur": {
            "count": bonheurList.length,
            "averageNote": avgOf(bonheurList, userData['bonheurNote'] ?? 50),
          },
          "Nostalgie": {
            "count": nostalgieList.length,
            "averageNote": avgOf(nostalgieList, userData['nostalgieNote'] ?? 50),
          },
        };

        try {
          final content = await AiService.generateCompletion(
            actionType: 'qol_analysis',
            maxTokens: 800,
            messages: [
              {
                'role': 'user',
                'content': '''
                      Tu es un psychologue. Mets à jour la note de qualité de vie d'un utilisateur en te basant sur de NOUVEAUX événements.
                      Contexte :
                      1. Qualité de vie PRÉCÉDENTE : $previousQualityOfLife/100.
                      2. Souvenirs : ${jsonEncode(memoriesData)}.
                      3. NOUVEAUX événements : ${jsonEncode(newLifeEvents)}.
                      Instructions :
                      - Ajuste la qualité de vie PRÉCÉDENTE.
                      - Rédige une analyse concise.
                      - Propose 2 recommandations.
                      Réponds UNIQUEMENT au format JSON EXACT :
                      {
                        "qualiteDeVie": 0-100,
                        "analyse": "Texte.",
                        "recommandations": ["Rec 1", "Rec 2"]
                      }
                      ''',
              },
            ],
          );

          Map<String, dynamic>? parsedJson;
          try {
            final codeBlockMatch = RegExp(
              r'```(?:json)?\s*'
              r'([\s\S]*?)'
              r'\s*```',
            ).firstMatch(content);
            if (codeBlockMatch != null) {
              final block = codeBlockMatch.group(1)!.trim();
              parsedJson = jsonDecode(block) as Map<String, dynamic>;
            } else {
              final jsonMatch = RegExp(r'\{[\s\S]*\}', dotAll: true).firstMatch(content);
              if (jsonMatch != null) {
                parsedJson = jsonDecode(jsonMatch.group(0)!) as Map<String, dynamic>;
              }
            }
          } catch (_) {}

          if (parsedJson != null) {
            final int qualiteDeVieCalculee =
                parsedJson['qualiteDeVie'] is int
                    ? parsedJson['qualiteDeVie']
                    : int.tryParse(parsedJson['qualiteDeVie'].toString()) ??
                        previousQualityOfLife;

            for (var i = 0; i < elementsToUpdateRefs.length; i += 450) {
              final chunk = elementsToUpdateRefs.skip(i).take(450);
              WriteBatch batch = _firestore.batch();
              for (final docRef in chunk) {
                batch.update(docRef, {'lastAnalyzed': Timestamp.now()});
              }
              await batch.commit();
            }

            return {
              'qualiteDeVie': qualiteDeVieCalculee,
              'analyse': parsedJson['analyse'] ?? 'Analyse non disponible.',
              'recommandations': List<String>.from(
                parsedJson['recommandations'] ?? [],
              ),
            };
          }
          return {
            'qualiteDeVie': previousQualityOfLife,
            'analyse': l10n?.unableToGenerateFullAnalysis ?? 'Impossible de générer une analyse complète.',
            'recommandations': [],
          };
        } catch (e) {
          throw Exception(l10n?.aiConnectionError(e.toString()) ?? 'Erreur de connexion à l\'IA : $e');
        }
      }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF121212) : Colors.white;
    final textColor = isDark ? Colors.white : Colors.black87;

    return StatefulBuilder(
            builder: (context, setStateDialog) {
              bool canUpdateIA = false;
              int remainingDays = 0;

              if (isVip) {
                canUpdateIA = true;
              } else {
                final currentLastIaUpdate = lastIaUpdate;
                if (currentLastIaUpdate == null) {
                  canUpdateIA = true;
                } else {
                  remainingDays =
                      7 - DateTime.now().difference(currentLastIaUpdate).inDays;
                  canUpdateIA = remainingDays <= 0;
                }
              }

              int calculateDisplayQualiteDeVie() {
                int baseNote =
                    isIAAnalysisActive
                        ? (userData['iaQualiteDeVie'] ?? qualiteDeVieActuelle)
                        : qualiteDeVieActuelle;
                int finalNote =
                    isTruthAdjustmentActive
                        ? adjustNoteWithTruth(baseNote, truthPercentage)
                        : baseNote;

                debugPrint(
                  '[FIDELITE] UI MAJ -> Note de base (IA=$isIAAnalysisActive): $baseNote | Fidélité Active: $isTruthAdjustmentActive | Note Finale Affichée: $finalNote',
                );
                return finalNote;
              }

              int displayQualiteDeVie = calculateDisplayQualiteDeVie();
              String displayAnalyse =
                  isIAAnalysisActive
                      ? (userData['iaAnalyse'] ?? 'Analyse IA non disponible')
                      : _getQualiteDeVieMessage(displayQualiteDeVie, context);
              List<String> recommandations =
                  isIAAnalysisActive
                      ? List<String>.from(userData['iaRecommendations'] ?? [])
                      : [];

              Color couleur = _getQualiteDeVieColor(displayQualiteDeVie);

              return Dialog(
                backgroundColor: Colors.transparent,
                insetPadding: const EdgeInsets.all(20),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: bgColor,
                    borderRadius: BorderRadius.circular(28),
                    boxShadow: [
                      BoxShadow(
                        color: couleur.withOpacity(0.2),
                        blurRadius: 20,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // --- EN-TÊTE ---
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Icon(Icons.favorite, color: couleur, size: 32),
                            IconButton(
                              icon: Icon(
                                Icons.close,
                                color: Colors.grey.shade500,
                              ),
                              onPressed: () => Navigator.of(context).pop(),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          AppLocalizations.of(context)?.yourQualityOfLife ??
                              'Votre Qualité de Vie',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: textColor,
                          ),
                        ),
                        const SizedBox(height: 24),

                        // --- BARRE DE PROGRESSION & SCORE ---
                        Stack(
                          alignment: Alignment.center,
                          children: [
                            SizedBox(
                              height: 120,
                              width: 120,
                              child: CircularProgressIndicator(
                                value: displayQualiteDeVie / 100,
                                backgroundColor:
                                    isDark
                                        ? Colors.grey[800]
                                        : Colors.grey.shade200,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  couleur,
                                ),
                                strokeWidth: 12,
                                strokeCap: StrokeCap.round,
                              ),
                            ),
                            Column(
                              children: [
                                Text(
                                  '$displayQualiteDeVie',
                                  style: TextStyle(
                                    fontSize: 36,
                                    fontWeight: FontWeight.w900,
                                    color: couleur,
                                    height: 1.0,
                                  ),
                                ),
                                Text(
                                  '/100',
                                  style: TextStyle(
                                    fontSize: 16,
                                    color: Colors.grey.shade500,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 24),

                        // --- FIABILITÉ ---
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color:
                                isDark
                                    ? Colors.grey[800]
                                    : Colors.grey.shade100,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.verified_user_rounded,
                                color: Theme.of(context).colorScheme.primary,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '${AppLocalizations.of(context)?.dataReliability ?? "Fiabilité des données : "}$truthPercentage%',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: textColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),

                        // --- ANALYSE IA ---
                        if (isIAAnalysisActive)
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: couleur.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: couleur.withOpacity(0.3),
                              ),
                            ),
                            child: Text(
                              displayAnalyse,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontStyle: FontStyle.italic,
                                color: textColor,
                                fontSize: 14,
                                height: 1.4,
                              ),
                            ),
                          ),

                        // --- RECOMMANDATIONS ---
                        if (recommandations.isNotEmpty) ...[
                          const SizedBox(height: 20),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              AppLocalizations.of(context)?.recommendationsTitle ??
                                  'Recommandations',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                                color: textColor,
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          ...recommandations
                              .map(
                                (rec) => Padding(
                                  padding: const EdgeInsets.only(bottom: 8.0),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Icon(
                                        Icons.check_circle,
                                        color: couleur,
                                        size: 20,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          rec,
                                          style: TextStyle(
                                            fontSize: 14,
                                            color: textColor,
                                            height: 1.4,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              )
                              .toList(),
                        ],

                        const SizedBox(height: 32),

                        // --- BOUTON DE MISE À JOUR IA ---
                        if (isIAAnalysisActive)
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton(
                              onPressed:
                                  (isUpdatingIA || !canUpdateIA)
                                      ? null
                                      : () async {
                                        setStateDialog(
                                          () => isUpdatingIA = true,
                                        );
                                        try {
                                          final resultIA =
                                              await analyseEmotionsEtSouvenirsParIA();
                                          await FirebaseFirestore.instance
                                              .collection('users')
                                              .doc(currentUser.uid)
                                              .update({
                                                'iaQualiteDeVie':
                                                    resultIA['qualiteDeVie'],
                                                'iaAnalyse':
                                                    resultIA['analyse'],
                                                'iaRecommendations':
                                                    resultIA['recommandations'],
                                              });

                                          setStateDialog(() {
                                            userData['iaQualiteDeVie'] =
                                                resultIA['qualiteDeVie'];
                                            userData['iaAnalyse'] =
                                                resultIA['analyse'];
                                            userData['iaRecommendations'] =
                                                resultIA['recommandations'];
                                            if (!isVip) {
                                              lastIaUpdate = DateTime.now();
                                            }
                                          });
                                        } catch (e) {
                                          if (context.mounted)
                                            ScaffoldMessenger.of(
                                              context,
                                            ).showSnackBar(
                                              SnackBar(
                                                content: Text('${AppLocalizations.of(context)?.errorPrefix ?? "Erreur : "}$e'),
                                              ),
                                            );
                                        } finally {
                                          if (context.mounted)
                                            setStateDialog(
                                              () => isUpdatingIA = false,
                                            );
                                        }
                                      },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: couleur,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 16,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                elevation: 0,
                              ),
                              child:
                                  isUpdatingIA
                                      ? const SizedBox(
                                        height: 20,
                                        width: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                      : Text(
                                        !canUpdateIA
                                            ? "${AppLocalizations.of(context)?.availableInDays ?? 'Disponible dans quelques jours'} ($remainingDays)"
                                            : (AppLocalizations.of(context)?.updateAnalysis ?? "Mettre à jour l'analyse"),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 16,
                                        ),
                                      ),
                            ),
                          ),

                        const SizedBox(height: 16),

                        // --- TOGGLES OPTIONS (Fidélité & IA) ---
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () async {
                                  setStateDialog(
                                    () =>
                                        isTruthAdjustmentActive =
                                            !isTruthAdjustmentActive,
                                  );
                                  debugPrint(
                                    '[FIDELITE] Clic sur le bouton Fidélité. Nouvel état dans la base de données : $isTruthAdjustmentActive',
                                  );
                                  await FirebaseFirestore.instance
                                      .collection('users')
                                      .doc(currentUser.uid)
                                      .update({
                                        'isTruthAdjustmentActive':
                                            isTruthAdjustmentActive,
                                      });
                                },
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 12,
                                  ),
                                  side: BorderSide(
                                    color:
                                        isTruthAdjustmentActive
                                            ? Theme.of(context).colorScheme.primary
                                            : Colors.grey.shade300,
                                    width: 2,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  backgroundColor:
                                      isTruthAdjustmentActive
                                          ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.1)
                                          : Colors.transparent,
                                ),
                                child: Text(
                                  isTruthAdjustmentActive
                                      ? (AppLocalizations.of(context)?.loyaltyOn ?? 'Fidélité ON')
                                      : (AppLocalizations.of(context)?.loyaltyOff ?? 'Fidélité OFF'),
                                  style: TextStyle(
                                    color:
                                        isTruthAdjustmentActive
                                            ? Theme.of(context).colorScheme.primary
                                            : Colors.grey.shade600,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () async {
                                  if (!isIAAnalysisActive) {
                                    // Si déjà analysé et en cooldown, réactiver l'affichage sans relancer un appel IA
                                    final hasExistingIa =
                                        (userData['iaAnalyse'] as String?)
                                            ?.isNotEmpty ==
                                        true;
                                    if (hasExistingIa && !canUpdateIA) {
                                      setStateDialog(
                                        () => isIAAnalysisActive = true,
                                      );
                                      await FirebaseFirestore.instance
                                          .collection('users')
                                          .doc(currentUser.uid)
                                          .update({'isIAAnalysisActive': true});
                                      return;
                                    }

                                    bool loaderOpen = true;
                                    showDialog(
                                      context: context,
                                      barrierDismissible: false,
                                      builder:
                                          (_) => const PopScope(
                                            canPop: false,
                                            child: Center(
                                              child: CircularProgressIndicator(),
                                            ),
                                          ),
                                    ).whenComplete(() => loaderOpen = false);
                                    try {
                                      final resultIA =
                                          await analyseEmotionsEtSouvenirsParIA();
                                      await FirebaseFirestore.instance
                                          .collection('users')
                                          .doc(currentUser.uid)
                                          .update({
                                            'iaQualiteDeVie':
                                                resultIA['qualiteDeVie'],
                                            'iaAnalyse': resultIA['analyse'],
                                            'iaRecommendations':
                                                resultIA['recommandations'],
                                            'isIAAnalysisActive': true,
                                            'lastIaAnalysisUpdate':
                                                FieldValue.serverTimestamp(),
                                          });
                                      if (context.mounted) {
                                        setStateDialog(() {
                                          isIAAnalysisActive = true;
                                          userData['iaQualiteDeVie'] =
                                              resultIA['qualiteDeVie'];
                                          userData['iaAnalyse'] =
                                              resultIA['analyse'];
                                          userData['iaRecommendations'] =
                                              resultIA['recommandations'];
                                        });
                                      }
                                    } catch (e) {
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              'Une erreur est survenue: $e',
                                            ),
                                          ),
                                        );
                                      }
                                    } finally {
                                      if (context.mounted && loaderOpen) {
                                        loaderOpen = false;
                                        Navigator.of(context).pop();
                                      }
                                    }
                                  } else {
                                    setStateDialog(
                                      () => isIAAnalysisActive = false,
                                    );
                                    await FirebaseFirestore.instance
                                        .collection('users')
                                        .doc(currentUser.uid)
                                        .update({'isIAAnalysisActive': false});
                                  }
                                },
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 12,
                                  ),
                                  side: BorderSide(
                                    color:
                                        isIAAnalysisActive
                                            ? Colors.deepPurple
                                            : Colors.grey.shade300,
                                    width: 2,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  backgroundColor:
                                      isIAAnalysisActive
                                          ? Colors.deepPurple.withOpacity(0.1)
                                          : Colors.transparent,
                                ),
                                child: Text(
                                  isIAAnalysisActive
                                      ? (AppLocalizations.of(context)?.aiOn ?? 'IA ON')
                                      : (AppLocalizations.of(context)?.aiOff ?? 'IA OFF'),
                                  style: TextStyle(
                                    color:
                                        isIAAnalysisActive
                                            ? Colors.deepPurple
                                            : Colors.grey.shade600,
                                    fontWeight: FontWeight.bold,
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
                ),
              );
            },
          );
  }

  String _getQualiteDeVieMessage(int qualiteDeVie, [BuildContext? ctx]) {
    final loc = ctx != null ? AppLocalizations.of(ctx) : null;
    if (qualiteDeVie < 20) {
      return loc?.qolVeryLowDesc ??
          "Votre qualité de vie est actuellement très basse. Il est important de prendre soin de vous, de vous entourer et de chercher du soutien.";
    } else if (qualiteDeVie < 40) {
      return loc?.qolLowDesc ??
          "Votre qualité de vie peut être améliorée. Concentrez-vous sur des activités positives et prenez soin de votre bien-être mental et physique.";
    } else if (qualiteDeVie < 60) {
      return loc?.qolMediumDesc ??
          "Votre qualité de vie est moyenne. Il y a des opportunités d'amélioration et de croissance personnelle.";
    } else if (qualiteDeVie < 80) {
      return loc?.qolGoodDesc ??
          "Votre qualité de vie est bonne ! Continuez à maintenir un équilibre positif dans votre vie.";
    } else {
      return loc?.qolExcellentDesc ??
          "Votre qualité de vie est excellente ! Continuez à cultiver les habitudes qui vous apportent du bonheur et de la satisfaction.";
    }
  }

  Color _getQualiteDeVieColor(int qualiteDeVie) {
    if (qualiteDeVie < 20) {
      return Colors.red.shade700;
    } else if (qualiteDeVie < 50) {
      return Colors.orange.shade700;
    } else if (qualiteDeVie < 80) {
      return Colors.green.shade500;
    } else {
      return Colors.green.shade700;
    }
  }

  Widget _buildJourneeCard(
    JourneeModel journee,
    String title, {
    bool showRepublishButton = false,
    required bool hasUserPostedToday,
    bool isMyJourneesFeed = false,
  }) {
    bool isMyJournees = isMyJourneesFeed;
    final currentUser = FirebaseAuth.instance.currentUser;

    final bool isMentioned = (journee.mentionedUserIds ?? []).contains(
      currentUser?.uid,
    );
    final bool journeeHasHiddenText =
        (journee.hiddenTextFriends ?? []).isNotEmpty;
    final bool isHiddenFromMe = (journee.hiddenTextFriends ?? []).contains(
      currentUser?.uid,
    );
    bool shouldBlurText =
        !isMyJournees && (!hasUserPostedToday && !isMentioned);
    bool shouldShowPartialMask =
        !isMyJournees && journeeHasHiddenText && isHiddenFromMe;
    bool isToday =
        journee.date.year == _today.year &&
        journee.date.month == _today.month &&
        journee.date.day == _today.day;
    bool isLive = journee.note == null;
    final wordCount = _countWords(journee.texte1 ?? '');

    final cachedUser = _userCache[journee.userId];
    final Map<String, dynamic> personalizationPreferences =
        cachedUser?['personalizationPreferences'] ?? {};

    if (cachedUser == null && journee.userId != null) {
      _getUserData(journee.userId!);
    }

    final isDark = appBrightnessNotifier.value == Brightness.dark;

    bool forceGlobal = isMyJournees
        ? _forceGlobalJourneeColorPref
        : (personalizationPreferences['forceGlobalJourneeColor'] ?? false);
    String globalJourneeColor = isMyJournees
        ? _journeeCardColorPref
        : (personalizationPreferences['journeeCardColor'] ?? 'bleu');
    String colorPref =
        forceGlobal
            ? globalJourneeColor
            : (journee.cardColor ?? globalJourneeColor);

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

        final Color cardEndColor = isDark ? Colors.grey.shade900 : Colors.white;
        final Color mainTextColor =
            cardColor.computeLuminance() > 0.5 ? Colors.black87 : Colors.white;
        final Color secondaryTextColor = mainTextColor.withOpacity(0.7);

        return Card(
          margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          elevation: 8,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
            side:
                journee.isRepost
                    ? const BorderSide(color: Colors.grey, width: 2.0)
                    : BorderSide.none,
          ),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [cardColor, cardEndColor],
              ),
              boxShadow: [
                BoxShadow(
                  color: cardColor.withOpacity(0.3), // Opacité réduite
                  spreadRadius: 1, // Réduit de 4 à 1
                  blurRadius: 10,  // Réduit de 20 à 10
                  offset: const Offset(0, 4), // Offset plus discret
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                20.0,
                20.0,
                20.0,
                10.0,
              ), // Padding ajusté
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 1. EN-TÊTE FIXE
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Flexible(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (journee.isRepost)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 4.0),
                                child: Text(
                                  '${AppLocalizations.of(context)?.fromUser ?? "De "}${journee.repostedFromUserName ?? 'un ami'}',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontStyle: FontStyle.italic,
                                    color: secondaryTextColor,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            if (isMyJournees)
                              Chip(
                                label: Text(
                                  journee.estPublic
                                      ? (AppLocalizations.of(context)?.publicLabel ?? 'Public')
                                      : (AppLocalizations.of(context)?.privateLabel ?? 'Privé'),
                                  style: TextStyle(
                                    color:
                                        journee.estPublic
                                            ? Colors.green
                                            : Colors.red,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 11,
                                  ),
                                ),
                                backgroundColor:
                                    journee.estPublic
                                        ? Colors.green.shade50
                                        : Colors.red.shade50,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(15),
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (isMyJournees)
                        PopupMenuButton<String>(
                          icon: Icon(Icons.more_vert, color: mainTextColor),
                          onSelected: (value) {
                            if (value == 'modifier')
                              _modifierJournee(journee);
                            else if (value == 'supprimer')
                              _supprimerJournee(journee);
                          },
                          itemBuilder:
                              (BuildContext context) => [
                                PopupMenuItem(
                                  value: 'modifier',
                                  child: Text(AppLocalizations.of(context)?.edit ?? 'Modifier'),
                                ),
                                PopupMenuItem(
                                  value: 'supprimer',
                                  child: Text(AppLocalizations.of(context)?.delete ?? 'Supprimer'),
                                ),
                              ],
                        )
                      else
                        PopupMenuButton<String>(
                          icon: Icon(Icons.more_vert, color: mainTextColor),
                          onSelected: (value) {
                            if (value == 'signaler') {
                              _signalerPublication(
                                targetId: journee.id ?? '',
                                targetType: 'journee',
                                authorId: journee.userId ?? '',
                                contentSnippet: journee.texte1 ?? journee.commentaire ?? '',
                              );
                            }
                          },
                          itemBuilder:
                              (BuildContext context) => [
                                PopupMenuItem(
                                  value: 'signaler',
                                  child: Text(
                                    AppLocalizations.of(context)?.reportPost ?? 'Signaler ce post',
                                    style: const TextStyle(color: Colors.red),
                                  ),
                                ),
                              ],
                        ),
                    ],
                  ),
                  if (!isMyJournees && !hasUserPostedToday && !isMentioned)
                    Expanded(
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: SingleChildScrollView(
                              child: Padding(
                                padding: const EdgeInsets.only(top: 12.0),
                                child: ImageFiltered(
                                  imageFilter: ImageFilter.blur(
                                    sigmaX: 6,
                                    sigmaY: 6,
                                  ),
                                  child: Opacity(
                                    opacity: 0.45,
                                    child: Text(
                                      journee.texte1 ?? '',
                                      style: TextStyle(
                                        fontSize: _calculateFontSize(
                                          journee.texte1 ?? '',
                                        ),
                                        color: mainTextColor,
                                        height: 1.5,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Center(
                            child: Padding(
                              padding: const EdgeInsets.all(16.0),
                              child: Container(
                                decoration: BoxDecoration(
                                  border: Border.all(
                                    color: mainTextColor.withOpacity(0.6),
                                    width: 2,
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                  color: mainTextColor.withOpacity(0.1),
                                ),
                                padding: const EdgeInsets.all(20),
                                child: Text(
                                  AppLocalizations.of(context)?.postJourneeToSeeContent ??
                                      'Postez votre journée pour voir le contenu complet des autres utilisateurs.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: mainTextColor,
                                    fontStyle: FontStyle.italic,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    const SizedBox(height: 10),

                  // 2. TEXTE & IMAGES (Qui peuvent scroller si c'est trop long)
                  if (!isMyJournees && !hasUserPostedToday && !isMentioned)
                    const SizedBox.shrink()
                  else
                    Expanded(
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            shouldBlurText
                                ? ImageFiltered(
                                  imageFilter: ImageFilter.blur(
                                    sigmaX: 5,
                                    sigmaY: 5,
                                  ),
                                  child: Text(
                                    journee.texte1 ?? '',
                                    style: TextStyle(
                                      fontSize: _calculateFontSize(
                                        journee.texte1 ?? '',
                                      ),
                                      color: mainTextColor,
                                      height: 1.5,
                                    ),
                                  ),
                                )
                                : isMyJournees
                                ? Text(
                                  journee.texte1 ?? '',
                                  style: TextStyle(
                                    fontSize: _calculateFontSize(
                                      journee.texte1 ?? '',
                                    ),
                                    color: mainTextColor,
                                    height: 1.5,
                                  ),
                                )
                                : shouldShowPartialMask &&
                                    !(journee.texte1Masked ?? '').contains('*')
                                ? ImageFiltered(
                                  imageFilter: ImageFilter.blur(
                                    sigmaX: 5,
                                    sigmaY: 5,
                                  ),
                                  child: Text(
                                    journee.texte1 ?? '',
                                    style: TextStyle(
                                      fontSize: _calculateFontSize(
                                        journee.texte1 ?? '',
                                      ),
                                      color: mainTextColor,
                                      height: 1.5,
                                    ),
                                  ),
                                )
                                : shouldShowPartialMask
                                ? _buildTextWithBlurredAsterisks(
                                  journee.texte1Masked ?? '',
                                  style: TextStyle(
                                    fontSize: _calculateFontSize(
                                      journee.texte1 ?? '',
                                    ),
                                    color: mainTextColor,
                                    height: 1.5,
                                  ),
                                )
                                : Text(
                                  journee.texte1 ?? '',
                                  style: TextStyle(
                                    fontSize: _calculateFontSize(
                                      journee.texte1 ?? '',
                                    ),
                                    color: mainTextColor,
                                    height: 1.5,
                                  ),
                                ),

                            if (!isMyJournees && isMentioned) ...[
                              const SizedBox(height: 10),
                              Center(
                                child: ElevatedButton.icon(
                                  icon: const Icon(Icons.repeat, size: 18),
                                  label: Text(
                                    AppLocalizations.of(context)?.republishJournee ??
                                        'Republier cette journée',
                                  ),
                                  onPressed: () => _republierJournee(journee),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Theme.of(context).colorScheme.primary,
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 8,
                                    ),
                                  ),
                                ),
                              ),
                            ],

                            if (journee.photoUrls.isNotEmpty) ...[
                              const SizedBox(height: 12),
                              SizedBox(
                                height: 80,
                                child: ListView.builder(
                                  scrollDirection: Axis.horizontal,
                                  itemCount: journee.photoUrls.length,
                                  itemBuilder: (context, index) {
                                    final imageUrl = journee.photoUrls[index];
                                    return Padding(
                                      padding: const EdgeInsets.only(
                                        right: 8.0,
                                      ),
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(
                                          10.0,
                                        ),
                                        child: Image.network(
                                          imageUrl,
                                          width: 80,
                                          height: 80,
                                          fit: BoxFit.cover,
                                          loadingBuilder: (
                                            context,
                                            child,
                                            loadingProgress,
                                          ) {
                                            if (loadingProgress == null)
                                              return child;
                                            return Container(
                                              width: 80,
                                              height: 80,
                                              color: Colors.grey[200],
                                              child: Center(
                                                child: CircularProgressIndicator(
                                                  valueColor:
                                                      AlwaysStoppedAnimation<
                                                        Color
                                                      >(Theme.of(context).colorScheme.primary),
                                                ),
                                              ),
                                            );
                                          },
                                          errorBuilder: (
                                            context,
                                            error,
                                            stackTrace,
                                          ) {
                                            return Container(
                                              width: 80,
                                              height: 80,
                                              color: Colors.grey[200],
                                              child: const Icon(
                                                Icons.broken_image,
                                                color: Colors.grey,
                                                size: 40,
                                              ),
                                            );
                                          },
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                              const SizedBox(height: 8),
                            ],

                            if (journee.commentaire != null &&
                                journee.commentaire!.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 8.0),
                                child: Text(
                                  journee.commentaire!,
                                  style: TextStyle(
                                    fontStyle: FontStyle.italic,
                                    color: secondaryTextColor,
                                    fontSize: 14,
                                  ),
                                ),
                              ),

                            if (isMyJournees && isToday && isLive) ...[
                              const SizedBox(height: 10),
                              Center(
                                child: ElevatedButton(
                                  onPressed:
                                      wordCount >= 4
                                          ? () => _confirmerJournee(journee)
                                          : () {
                                            Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                builder:
                                                    (context) =>
                                                        JourneeEnDirectPage(
                                                          journeeToEdit:
                                                              journee,
                                                        ),
                                              ),
                                            );
                                          },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor:
                                        wordCount >= 4
                                            ? Colors.green.shade600
                                            : Colors.orange.shade600,
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 20,
                                      vertical: 12,
                                    ),
                                    elevation: 3,
                                  ),
                                  child: Text(
                                     wordCount >= 4
                                         ? (AppLocalizations.of(context)?.confirmMyJournee ?? 'Confirmer ma journée')
                                         : (AppLocalizations.of(context)?.writeToConfirm ?? 'Écrivez pour confirmer'),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),

                  // 3. BAS DE CARTE FIXE (Épinglé)
                  const SizedBox(height: 5),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      if (journee.emoji != null)
                        Padding(
                          padding: const EdgeInsets.only(right: 8.0),
                          child: Text(
                            journee.emoji!,
                            style: const TextStyle(
                              fontSize: 24,
                            ), // Remis à sa place en bas
                          ),
                        ),
                      if (journee.note != null)
                        Text(
                          '${AppLocalizations.of(context)?.ratingPrefix ?? "Note: "}${journee.note}',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: secondaryTextColor,
                            fontSize: 14,
                          ),
                        ),
                      const Spacer(),
                      if (journee.reactions.isNotEmpty)
                        Builder(
                          builder: (context) {
                            int totalReactions = journee.reactions.values.fold(
                              0,
                              (sum, list) => sum + list.length,
                            );
                            // Prendre les 2 emojis les plus utilisés pour l'aperçu
                            var sortedReactions =
                                journee.reactions.entries.toList()..sort(
                                  (a, b) =>
                                      b.value.length.compareTo(a.value.length),
                                );
                            String topEmojis = sortedReactions
                                .take(2)
                                .map((e) => e.key)
                                .join('');

                            return InkWell(
                              onTap: () => _showReactionsDetailsDialog(journee),
                              borderRadius: BorderRadius.circular(15),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: mainTextColor.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(15),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      topEmojis,
                                      style: const TextStyle(fontSize: 16),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      totalReactions.toString(),
                                      style: TextStyle(
                                        color: mainTextColor,
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      const Spacer(),
                      if (!isMyJournees)
                        IconButton(
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          icon: Icon(
                            Icons.add_reaction_outlined,
                            color: secondaryTextColor,
                          ),
                          tooltip: AppLocalizations.of(context)?.react ?? 'Réagir',
                          onPressed: () => _showReactionPicker(journee),
                        ),
                      const SizedBox(width: 8),
                      IconButton(
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        icon: Icon(
                          Icons.chat_bubble_outline,
                          color: secondaryTextColor,
                        ),
                        tooltip: AppLocalizations.of(context)?.comment ?? 'Commenter',
                        onPressed:
                            () => _showCommentsDialog(
                              journee,
                              isMyJournees: isMyJournees,
                            ),
                      ),
                      if (isMyJournees && journee.note != null) ...[
                        const SizedBox(width: 8),
                        IconButton(
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          icon: Icon(
                            _isVip
                                ? ((journee.conseilsIA != null &&
                                        journee.conseilsIA!.isNotEmpty)
                                    ? Icons.lightbulb
                                    : Icons.lightbulb_outline)
                                : Icons.lock_outline,
                            color:
                                _isVip
                                    ? Colors.amber.shade400
                                    : secondaryTextColor,
                          ),
                          onPressed: () {
                            if (_isVip) {
                              _showConseilsDialog(journee);
                            } else {
                              showVipPromotionPopup(
                                context,
                                AppLocalizations.of(context)?.aiAdvice ?? "Conseils de l'IA",
                              );
                            }
                          },
                          tooltip:
                              _isVip
                                  ? (AppLocalizations.of(context)?.seeAiAdvice ?? 'Voir les conseils de l\'IA')
                                  : (AppLocalizations.of(context)?.vipFeature ?? 'Fonctionnalité VIP'),
                        ),
                      ],
                    ],
                  ),

                  // 4. SOUVENIRS ASSOCIÉS FIXES (Épinglés)
                  _AssociatedMemoriesWidget(
                    journee: journee,
                    souvenirs: _getSouvenirsForJournee(journee),
                    showRepublishButton: showRepublishButton,
                    hasUserPostedToday: hasUserPostedToday,
                    buildSouvenirCard: _buildSouvenirCard,
                    mainTextColor: mainTextColor,
                  ),
                ],
              ),
            ),
          ),
        );
  }

  Widget _buildJourneeList(
    List<JourneeModel> journees,
    String title, {
    bool showRepublishButton = false,
    required bool hasUserPostedToday,
    bool isMyJourneesFeed = false,
    required PageController pageController,
  }) {
    final currentUser = FirebaseAuth.instance.currentUser;

    final List<JourneeModel> filteredJournees =
        journees.where((journee) {
          final isOwner = journee.userId == currentUser?.uid;
          if (!isMyJourneesFeed && isOwner) {
            return false;
          }
          return true;
        }).toList();

    final sortedJournees = List<JourneeModel>.from(filteredJournees)
      ..sort((a, b) => b.date.compareTo(a.date));

    final displayItems = sortedJournees.take(50).toList();
    _preloadUsers(displayItems.map((j) => j.userId).whereType<String>().toList());

    if (displayItems.isEmpty) {
      return _buildEmptyMessage(AppLocalizations.of(context)?.noJourneesAvailable ?? 'Aucune journée disponible pour le moment.');
    }

    return Padding(
      padding: EdgeInsets.only(bottom: (!kIsWeb && Platform.isIOS) ? 110.0 : 90.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: PageView.builder(
              controller: pageController,
              itemCount: displayItems.length,
              itemBuilder: (context, index) {
                final journee = displayItems[index];
                final isMyJournees = isMyJourneesFeed;
                final userData =
                    _userCache[journee.userId] ??
                    {'username': 'Utilisateur Inconnu'};
                final username =
                    userData['username'] ?? 'Utilisateur Inconnu';

                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        16.0,
                        10.0,
                        4.0,
                        5.0,
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child:
                                isMyJournees
                                    ? Center(
                                      child: Text(
                                        _formatDate(journee.date),
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                          color: Theme.of(context).colorScheme.primary,
                                        ),
                                      ),
                                    )
                                    : Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        GestureDetector(
                                          onTap: () {
                                            Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                builder:
                                                    (context) =>
                                                        ProfileUserPage(
                                                          userId:
                                                              journee
                                                                  .userId ??
                                                              '',
                                                        ),
                                              ),
                                            );
                                          },
                                          child: Text(
                                            '@$username',
                                            style: TextStyle(
                                              fontSize: 15,
                                              color: Theme.of(context).colorScheme.primary,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                        Text(
                                          _formatDate(journee.date),
                                          style: const TextStyle(
                                            color: Colors.grey,
                                            fontSize: 11,
                                          ),
                                        ),
                                      ],
                                    ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: _buildJourneeCard(
                        journee,
                        title,
                        showRepublishButton: showRepublishButton,
                        hasUserPostedToday: hasUserPostedToday,
                        isMyJourneesFeed: isMyJourneesFeed,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  void _showReactionPicker(JourneeModel journee) {
    final List<String> reactions = ['👍', '❤️', '😂', '😮', '😢', '😡'];
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return SafeArea(
          child: Container(
            margin: const EdgeInsets.all(16.0),
            padding: const EdgeInsets.symmetric(
              vertical: 20.0,
              horizontal: 16.0,
            ),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(25.0),
            ),
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 20.0,
              runSpacing: 10.0,
              children:
                  reactions.map((emoji) {
                    return InkWell(
                      onTap: () {
                        Navigator.pop(context);
                        _handleReaction(journee, emoji);
                      },
                      borderRadius: BorderRadius.circular(24),
                      child: Padding(
                        padding: const EdgeInsets.all(8.0),
                        child: Text(
                          emoji,
                          style: const TextStyle(fontSize: 32),
                        ),
                      ),
                    );
                  }).toList(),
            ),
          ),
        );
      },
    );
  }

  void _republierJournee(JourneeModel journee) async {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => JourneePage(journeeToRepublish: journee),
      ),
    );
  }

  void _republierSouvenir(JourneeModel journee) async {
    final tempSouvenir = SouvenirModel(
      texte: journee.displayContent.isNotEmpty ? journee.displayContent : (AppLocalizations.of(context)?.souvenirOfDay ?? 'Souvenir de ma journée'),
      date: journee.date,
      estPublic: journee.estPublic,
      qualite: SouvenirQualite.nostalgie,
      noteQualite: journee.note ?? 50,
      photoUrls: journee.photoUrls,
      userId: journee.userId!,
      isRepost: true,
      repostedFromUserId: journee.userId,
      repostedFromUserName: await _getUsernameById(journee.userId!),
    );

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => SouvenirPage(souvenirToRepublish: tempSouvenir),
      ),
    );
  }

  Future<String?> _getUsernameById(String userId) async {
    try {
      DocumentSnapshot userDoc =
          await _firestore.collection('users').doc(userId).get();
      return userDoc['username'];
    } catch (e) {
      print(
        'Erreur lors de la récupération du nom d\'utilisateur pour $userId: $e',
      );
      return null;
    }
  }

  int _countWords(String text) {
    if (text.isEmpty) return 0;
    return text.split(RegExp(r'\s+')).where((word) => word.isNotEmpty).length;
  }

  Future<void> _confirmerJournee(JourneeModel journee) async {
    if (journee.id == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)?.invalidJourneeError ?? 'Erreur : Journée non valide')),
      );
      return;
    }
    if (!mounted) return;
    final bool? wasModified = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) => JourneePage(journeeToEdit: journee),
      ),
    );
    if (wasModified == true && mounted) setState(() {});
  }

  Future<void> _extraireMotsCles(String texte) async {
    try {
      final motsClesText = await AiService.generateCompletion(
        maxTokens: 100,
        messages: [
          {
            'role': 'user',
            'content':
                '''Analyse ce texte et extrais exactement 5 mots-clés qui résument les thèmes principaux de la journée. Réponds uniquement avec une liste JSON de 5 mots, sans texte supplémentaire, ni préambule, ni postface. Assure-toi que la liste 'mots_cles' est toujours présente, même vide si aucun mot-clé n'est pertinent:
              {
                "mots_cles": ["mot1", "mot2", "mot3", "mot4", "mot5"]
              }
              Texte à analyser : $texte''',
          },
        ],
      );

      if (motsClesText.isNotEmpty) {
        String elementsText = motsClesText.trim().replaceAll(
          RegExp(r'^```json\s*|\s*```$'),
          '',
        );
        
        Map<String, dynamic>? parsed;
        try {
          parsed = jsonDecode(elementsText);
        } catch (_) {}

        if (parsed != null && parsed.containsKey('mots_cles')) {
          _motsCles = List<String>.from(parsed['mots_cles']);
        }
      }
    } catch (e) {
      print('Erreur _extraireMotsCles : $e');
    }
  }

  String normaliserId(String texte) {
    final Map<String, String> accentsMap = {
      'à': 'a',
      'á': 'a',
      'â': 'a',
      'ã': 'a',
      'ä': 'a',
      'ç': 'c',
      'è': 'e',
      'é': 'e',
      'ê': 'e',
      'ë': 'e',
      'ì': 'i',
      'í': 'i',
      'î': 'i',
      'ï': 'i',
      'ñ': 'n',
      'ò': 'o',
      'ó': 'o',
      'ô': 'o',
      'õ': 'o',
      'ö': 'o',
      'ù': 'u',
      'ú': 'u',
      'û': 'u',
      'ü': 'u',
      'ý': 'y',
      'ÿ': 'y',
      'À': 'a',
      'Á': 'a',
      'Â': 'a',
      'Ã': 'a',
      'Ä': 'a',
      'Ç': 'c',
      'È': 'e',
      'É': 'e',
      'Ê': 'e',
      'Ë': 'e',
      'Ì': 'i',
      'Í': 'i',
      'Î': 'i',
      'Ï': 'i',
      'Ñ': 'n',
      'Ò': 'o',
      'Ó': 'o',
      'Ô': 'o',
      'Õ': 'o',
      'Ö': 'o',
      'Ù': 'u',
      'Ú': 'u',
      'Û': 'u',
      'Ü': 'u',
      'Ý': 'y',
    };

    String result = texte.toLowerCase();
    accentsMap.forEach((accent, normal) {
      result = result.replaceAll(accent, normal);
    });
    result = result.replaceAll(RegExp(r'[^a-z0-9\s]'), '');
    result = result.trim().replaceAll(RegExp(r'\s+'), '_');

    if (result.isEmpty) {
      result = 'categorie_${DateTime.now().millisecondsSinceEpoch}';
    }
    return result;
  }

  Future<void> _enregistrerElementsInteressants(String texte) async {
    User? currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context)?.mustBeLoggedIn ?? 'Vous devez être connecté')));
      return;
    }

    print('Début de l\'analyse pour catégorisation...');
    print('Texte à analyser: $texte');

    try {
      final elementsTextRaw = await AiService.generateCompletion(
        maxTokens: 500,
        messages: [
          {
            'role': 'user',
            'content':
                '''Analyse ce texte et extrais les éléments intéressants qui pourraient être expliqués dans une biographie.
        Pour chaque élément, détermine une catégorie thématique générale (comme "amis", "travail", "famille", "loisirs", "santé", "voyage", "éducation", "événements").
        Utilise uniquement des mots simples et des catégories générales.
        Réponds STRICTEMENT au format JSON suivant, sans aucun texte supplémentaire, ni préambule, ni postface. Assure-toi que la liste 'elements' est toujours présente, même vide:
        {
          "elements": [
            {
              "texte": "texte intéressant",
              "explication": "explication de l'élément",
              "categorie": "catégorie thématique"
            }
          ]
        }

        Texte à analyser : $texte''',
          },
        ],
      );

      String elementsText = elementsTextRaw.trim().replaceAll(
        RegExp(r'^```json\s*|\s*```$'),
        '',
      );

        print('Réponse brute: $elementsText');

        Map<String, dynamic>? parsedElements;
        try {
          elementsText = elementsText.trim();
          elementsText = elementsText.replaceAll(
            RegExp(r'^```json\s*|\s*```$'),
            '',
          );
          parsedElements = jsonDecode(elementsText);
          print('JSON parsé avec succès');
        } catch (jsonError) {
          print('Erreur lors du parse JSON direct: $jsonError');
          final jsonMatch = RegExp(r'\{[\s\S]*\}').firstMatch(elementsText);
          if (jsonMatch != null) {
            try {
              String matchedJson = jsonMatch.group(0)!;
              print('JSON extrait par regex: $matchedJson');
              parsedElements = jsonDecode(matchedJson);
              print('JSON récupéré via regex');
            } catch (e) {
              print('Échec de la récupération via regex: $e');
            }
          }
        }

        if (parsedElements != null && parsedElements.containsKey('elements')) {
          List<dynamic> elements =
              parsedElements['elements'] is List
                  ? parsedElements['elements']
                  : [];
          print('Éléments trouvés: ${elements.length}');

          if (elements.isNotEmpty) {
            final categoriesSnapshot =
                await FirebaseFirestore.instance
                    .collection('users')
                    .doc(currentUser.uid)
                    .collection('categories_elements')
                    .get();

            Map<String, String> categoriesExistantes = {};
            for (var doc in categoriesSnapshot.docs) {
              String nomCategorie = doc.data()['nom'].toString();
              categoriesExistantes[normaliserId(nomCategorie)] = doc.id;
              categoriesExistantes[nomCategorie.toLowerCase()] = doc.id;
            }

            print(
              'Catégories existantes: ${categoriesExistantes.keys.join(", ")}',
            );
            int elementsTraites = 0;

            for (var element in elements) {
              if (element is! Map<String, dynamic> ||
                  !element.containsKey('texte') ||
                  !element.containsKey('explication') ||
                  !element.containsKey('categorie')) {
                print(
                  'Élément incomplet ou format incorrect, ignoré: $element',
                );
                continue;
              }

              String texteElement = element['texte'] ?? '';
              String explication = element['explication'] ?? '';
              String categorieNom = element['categorie'] ?? '';

              if (texteElement.isEmpty || categorieNom.isEmpty) {
                print('Élément avec texte ou catégorie vide, ignoré');
                continue;
              }

              String categorieNormalisee = normaliserId(categorieNom);
              print(
                'Traitement de l\'élément: "$texteElement" (Catégorie: "$categorieNom", normalisée: "$categorieNormalisee")',
              );

              String categorieId;
              if (categoriesExistantes.containsKey(categorieNormalisee)) {
                categorieId = categoriesExistantes[categorieNormalisee]!;
                print(
                  'Catégorie existante trouvée via ID normalisé: $categorieId',
                );
              } else if (categoriesExistantes.containsKey(
                categorieNom.toLowerCase(),
              )) {
                categorieId = categoriesExistantes[categorieNom.toLowerCase()]!;
                print(
                  'Catégorie existante trouvée via nom exact: $categorieId',
                );
              } else {
                String docId = normaliserId(categorieNom);
                if (docId.isEmpty) {
                  docId = 'categorie_${DateTime.now().millisecondsSinceEpoch}';
                }

                try {
                  final newCategorieRef = FirebaseFirestore.instance
                      .collection('users')
                      .doc(currentUser.uid)
                      .collection('categories_elements')
                      .doc(docId);

                  await newCategorieRef.set({
                    'nom': categorieNom,
                    'createdAt': Timestamp.now(),
                  });

                  categorieId = docId;
                  categoriesExistantes[categorieNormalisee] = categorieId;
                  categoriesExistantes[categorieNom.toLowerCase()] =
                      categorieId;
                  print(
                    'Nouvelle catégorie créée: $categorieNom (ID: $categorieId)',
                  );
                } catch (e) {
                  print('Erreur lors de la création de la catégorie: $e');
                  continue;
                }
              }

              try {
                await FirebaseFirestore.instance
                    .collection('users')
                    .doc(currentUser.uid)
                    .collection('categories_elements')
                    .doc(categorieId)
                    .collection('elements')
                    .add({
                      'texte': texteElement,
                      'explication': explication,
                      'date': Timestamp.now(),
                      'isRepost': false,
                      'repostedFromUserId': null,
                      'repostedFromUserName': null,
                    });

                elementsTraites++;
                print('Élément ajouté à la catégorie: $categorieId');
              } catch (e) {
                print('Erreur lors de l\'ajout de l\'élément: $e');
              }
            }

            if (elementsTraites > 0) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    '$elementsTraites éléments intéressants classifiés et enregistrés',
                  ),
                  backgroundColor: Colors.green,
                ),
              );
            } else {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Aucun élément n\'a pu être enregistré'),
                  backgroundColor: Colors.orange,
                ),
              );
            }
          } else {
            print('Aucun élément trouvé dans le JSON');
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: const Text(
                  'Aucun élément intéressant identifié dans le texte',
                ),
                backgroundColor: Theme.of(context).colorScheme.primary,
              ),
            );
          }
        } else {
          print('Format JSON invalide ou clé "elements" non trouvée');
          print('Contenu parsé: $parsedElements');
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Erreur lors de l\'analyse du texte : Format de réponse IA inattendu.',
              ),
              backgroundColor: Colors.orange,
            ),
          );
        }
    } catch (e) {
      print(
        'Erreur globale lors de l\'enregistrement des éléments intéressants : $e',
      );
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${AppLocalizations.of(context)?.errorPrefix ?? "Erreur : "}$e'), backgroundColor: Colors.red),
      );
    }
  }

  double _calculateFontSize(String text) {
    if (text.length < 50) {
      return 18.0;
    } else if (text.length < 100) {
      return 16.0;
    } else if (text.length < 200) {
      return 15.0;
    } else {
      return 14.0;
    }
  }

  Future<void> _handleReaction(
    JourneeModel journee,
    String selectedEmoji,
  ) async {
    final userId = FirebaseAuth.instance.currentUser?.uid;
    if (userId == null || journee.id == null) return;

    bool isNewReaction = false;

    try {
      final journeeRef = _firestore.collection('journees').doc(journee.id);

      await _firestore.runTransaction((transaction) async {
        final docSnapshot = await transaction.get(journeeRef);
        if (!docSnapshot.exists)
          throw Exception("Le document de la journée n'existe pas.");

        final data = docSnapshot.data() ?? {};
        Map<String, List<String>> currentReactions = {};
        if (data['reactions'] is Map) {
          (data['reactions'] as Map<String, dynamic>).forEach((emoji, users) {
            if (users is List) {
              currentReactions[emoji] = List<String>.from(users);
            }
          });
        }

        String? existingEmoji;
        currentReactions.forEach((emoji, users) {
          if (users.contains(userId)) existingEmoji = emoji;
        });

        if (existingEmoji != null) {
          // L'utilisateur a déjà réagi
          currentReactions[existingEmoji]?.remove(userId);
          if (currentReactions[existingEmoji]?.isEmpty ?? false) {
            currentReactions.remove(existingEmoji);
          }
          if (existingEmoji != selectedEmoji) {
            // Changer de réaction
            currentReactions.update(
              selectedEmoji,
              (v) => [...v, userId],
              ifAbsent: () => [userId],
            );
            isNewReaction = true;
          }
          // Si même emoji : suppression (toggle off)
        } else {
          // Nouvelle réaction
          currentReactions.update(
            selectedEmoji,
            (v) => [...v, userId],
            ifAbsent: () => [userId],
          );
          isNewReaction = true;
        }

        transaction.update(journeeRef, {'reactions': currentReactions});
      });

      // Notifier seulement si c'est une nouvelle réaction (pas une suppression)
      if (isNewReaction) {
        final currentUserDoc =
            await _firestore.collection('users').doc(userId).get();
        final username = currentUserDoc.data()?['username'] ?? 'Quelqu\'un';
        NotificationService.notifyOwnerOnInteraction(
          journeeId: journee.id!,
          interactorName: username,
          action: "réagi à",
        );
      }
    } catch (e) {
      print('Erreur lors de la gestion de la réaction: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${AppLocalizations.of(context)?.errorPrefix ?? "Erreur : "}$e')),
        );
      }
    }
  }

  List<SouvenirModel> _getSouvenirsForJournee(JourneeModel journee) {
    final currentUid = FirebaseAuth.instance.currentUser?.uid;
    if (currentUid == null || journee.userId != currentUid) {
      return [];
    }
    try {
      final journeeDate = DateTime(
        journee.date.year,
        journee.date.month,
        journee.date.day,
      );
      return _mySouvenirs.where((souvenir) {
        final souvenirDate = DateTime(
          souvenir.date.year,
          souvenir.date.month,
          souvenir.date.day,
        );
        return souvenirDate.isAtSameMomentAs(journeeDate);
      }).toList();
    } catch (e) {
      print(
        'Erreur lors de la récupération des souvenirs pour la journée : $e',
      );
      return [];
    }
  }

  void _showSouvenirDetailDialog(SouvenirModel souvenir) {
    final bool isMySouvenir =
        souvenir.userId == FirebaseAuth.instance.currentUser?.uid;
    final isDark = appBrightnessNotifier.value == Brightness.dark;

    final Map<SouvenirQualite, Map<String, dynamic>> qualiteInfo = {
      SouvenirQualite.nostalgie: {
        'label': 'Nostalgie',
        'icon': Icons.history,
        'color': Colors.purple,
      },
      SouvenirQualite.jamaisOublie: {
        'label': 'Jamais oublié',
        'icon': Icons.favorite,
        'color': Colors.red,
      },
      SouvenirQualite.bonheur: {
        'label': 'Bonheur',
        'icon': Icons.wb_sunny_rounded,
        'color': Colors.orange,
      },
    };
    final qInfo = qualiteInfo[souvenir.qualite]!;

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
                                if (isMySouvenir) ...[
                                  IconButton(
                                    tooltip: AppLocalizations.of(context)?.edit ?? 'Modifier',
                                    icon: Icon(
                                      Icons.edit_outlined,
                                      color: Theme.of(ctx).colorScheme.primary,
                                    ),
                                    onPressed: () {
                                      Navigator.of(ctx).pop();
                                      _modifierSouvenir(souvenir);
                                    },
                                  ),
                                  IconButton(
                                    tooltip: AppLocalizations.of(context)?.delete ?? 'Supprimer',
                                    icon: const Icon(
                                      Icons.delete_outline,
                                      color: Colors.redAccent,
                                    ),
                                    onPressed: () async {
                                      Navigator.of(ctx).pop();
                                      await _supprimerSouvenir(souvenir);
                                    },
                                  ),
                                ] else
                                  IconButton(
                                    tooltip: AppLocalizations.of(context)?.report ?? 'Signaler',
                                    icon: const Icon(
                                      Icons.flag_outlined,
                                      color: Colors.redAccent,
                                    ),
                                    onPressed: () {
                                      Navigator.of(ctx).pop();
                                      _signalerPublication(
                                        targetId: souvenir.id ?? '',
                                        targetType: 'souvenir',
                                        authorId: souvenir.userId,
                                        contentSnippet: souvenir.texte,
                                      );
                                    },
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
                                        qInfo['icon'] as IconData,
                                        color: qInfo['color'] as Color,
                                        size: 20,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        qInfo['label'] as String,
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: qInfo['color'] as Color,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    souvenir.texte,
                                    style: TextStyle(
                                      fontSize: 15,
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

  void _modifierSouvenir(SouvenirModel souvenir) async {
    bool canModify = await _canModify('souvenirs', souvenir.id);

    if (!mounted) return;

    if (canModify) {
      final bool? wasModified = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (context) => SouvenirPage(souvenirToEdit: souvenir),
        ),
      );

      if (wasModified == true) {
        await _firestore.collection('souvenirs').doc(souvenir.id).set({
          'dateDerniereModif': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context)?.alreadyModifiedSouvenirToday ?? 'Vous avez déjà modifié ce souvenir aujourd\'hui.'),
          backgroundColor: Colors.orange,
        ),
      );
    }
  }

  bool _isSameDay(DateTime date1, DateTime date2) {
    return date1.year == date2.year &&
        date1.month == date2.month &&
        date1.day == date2.day;
  }

  Future<bool> _canModify(String collection, String? docId) async {
    if (docId == null) return false;

    final docRef = _firestore.collection(collection).doc(docId);
    final docSnapshot = await docRef.get();

    if (!docSnapshot.exists) return true;

    final data = docSnapshot.data();
    final lastModifiedTimestamp = data?['dateDerniereModif'] as Timestamp?;

    if (lastModifiedTimestamp == null) {
      return true;
    }

    final lastModifiedDate = lastModifiedTimestamp.toDate();
    final now = DateTime.now();

    if (!_isSameDay(lastModifiedDate, now)) {
      return true;
    }

    return false;
  }

  void _showJourneeDetailDialog(JourneeModel journee) {
    final bool isMyJournee =
        journee.userId == FirebaseAuth.instance.currentUser?.uid;
    final isDark = appBrightnessNotifier.value == Brightness.dark;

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
                                if (isMyJournee)
                                  IconButton(
                                    tooltip: AppLocalizations.of(context)?.edit ?? 'Modifier',
                                    icon: Icon(
                                      Icons.edit_outlined,
                                      color: Theme.of(ctx).colorScheme.primary,
                                    ),
                                    onPressed: () {
                                      Navigator.of(ctx).pop();
                                      _modifierJournee(journee);
                                    },
                                  )
                                else
                                  IconButton(
                                    tooltip: AppLocalizations.of(context)?.report ?? 'Signaler',
                                    icon: const Icon(
                                      Icons.flag_outlined,
                                      color: Colors.redAccent,
                                    ),
                                    onPressed: () {
                                      Navigator.of(ctx).pop();
                                      _signalerJournee(journee);
                                    },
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
                                          '${AppLocalizations.of(context)?.ratingPrefix ?? "Note : "}${journee.note}',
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

  void _modifierJournee(JourneeModel journee) async {
    bool canModify = await _canModify('journees', journee.id);

    if (!mounted) return;

    if (canModify) {
      final bool? wasModified = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (context) => JourneePage(journeeToEdit: journee),
        ),
      );

      if (wasModified == true) {
        await _firestore.collection('journees').doc(journee.id).set({
          'dateDerniereModif': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context)?.alreadyModifiedJourneeToday ?? 'Vous avez déjà modifié cette journée aujourd\'hui.'),
          backgroundColor: Colors.orange,
        ),
      );
    }
  }

  Future<void> _signalerPublication({
    required String targetId,
    required String targetType, // 'journee', 'souvenir', 'user'
    required String authorId,
    String? contentSnippet,
  }) async {
    final currentUserId = FirebaseAuth.instance.currentUser?.uid;
    if (currentUserId == null) return;

    final controller = TextEditingController();
    final motif = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(AppLocalizations.of(context)?.reportContent ?? 'Signaler ce contenu'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(AppLocalizations.of(context)?.reportReasonPrompt ?? 'Précisez la raison de votre signalement pour notre équipe de modération :'),
            const SizedBox(height: 10),
            TextField(
              controller: controller,
              maxLines: 3,
              decoration: InputDecoration(
                hintText: AppLocalizations.of(context)?.reportReasonHint ?? 'Contenu inapproprié, spam, harcèlement...',
                border: const OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(AppLocalizations.of(context)?.cancel ?? 'Annuler')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: Text(AppLocalizations.of(context)?.sendReport ?? 'Envoyer le signalement'),
          ),
        ],
      ),
    );
    controller.dispose();

    if (motif == null || motif.isEmpty) return;

    try {
      await FirebaseFirestore.instance.collection('reports').add({
        'reporterUserId': currentUserId,
        'reportedAuthorId': authorId,
        'targetId': targetId,
        'targetType': targetType,
        'contentSnippet': contentSnippet ?? '',
        'reason': motif,
        'status': 'pending',
        'createdAt': FieldValue.serverTimestamp(),
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context)?.reportSentSuccess ?? 'Signalement transmis à la modération. Merci.'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${AppLocalizations.of(context)?.sendError ?? "Erreur d\'envoi : "}$e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  void _signalerJournee(JourneeModel journee) {
    _signalerPublication(
      targetId: journee.id ?? '',
      targetType: 'journee',
      authorId: journee.userId ?? '',
      contentSnippet: journee.texte1 ?? journee.commentaire ?? '',
    );
  }

  Widget _buildTextWithBlurredAsterisks(String text, {TextStyle? style}) {
    final baseStyle = style ?? const TextStyle(fontSize: 18, height: 1.5, color: Colors.black);
    final List<TextSpan> spans = [];
    final regex = RegExp(r'\*+');
    int lastEnd = 0;

    for (final match in regex.allMatches(text)) {
      if (match.start > lastEnd) {
        spans.add(TextSpan(text: text.substring(lastEnd, match.start)));
      }
      spans.add(
        TextSpan(
          text: match.group(0),
          style: baseStyle.copyWith(
            color: Colors.transparent,
            shadows: [
              Shadow(
                blurRadius: 8.0,
                color: (baseStyle.color ?? Colors.black).withOpacity(0.9),
                offset: const Offset(0, 0),
              ),
            ],
          ),
        ),
      );
      lastEnd = match.end;
    }

    if (lastEnd < text.length) {
      spans.add(TextSpan(text: text.substring(lastEnd)));
    }

    return RichText(
      text: TextSpan(
        style: baseStyle,
        children: spans,
      ),
    );
  }

  Widget _buildSouvenirCard(
    SouvenirModel souvenir, {
    bool showRepublishButton = false,
    required bool hasUserPostedToday,
  }) {
    final currentUid = FirebaseAuth.instance.currentUser?.uid;
    final authorUid = souvenir.userId.isNotEmpty ? souvenir.userId : currentUid;
    final cachedUser = authorUid != null ? _userCache[authorUid] : null;
    final Map<String, dynamic> personalizationPreferences =
        cachedUser?['personalizationPreferences'] ?? {};

    if (cachedUser == null && authorUid != null) {
      _getUserData(authorUid);
    }

    final isDark = appBrightnessNotifier.value == Brightness.dark;
    final bool isMySouvenir = souvenir.userId == currentUid;

    bool forceGlobal = isMySouvenir
        ? _forceGlobalSouvenirColorPref
        : (personalizationPreferences['forceGlobalSouvenirColor'] ?? false);
    String globalSouvenirColor = isMySouvenir
        ? _souvenirCardColorPref
        : (personalizationPreferences['cardColor'] ?? 'bleu');
    String colorPref =
        forceGlobal
            ? globalSouvenirColor
            : (souvenir.cardColor ?? globalSouvenirColor);

        Color cardColor;
        switch (colorPref) {
          case 'noir':
            cardColor = isDark ? Colors.grey.shade900 : Colors.black87;
            break;
          case 'rouge':
            cardColor = isDark ? Colors.red.shade900 : Colors.red.shade300;
            break;
          case 'vert':
            cardColor = isDark ? Colors.green.shade900 : Colors.green.shade300;
            break;
          case 'orange':
            cardColor =
                isDark ? Colors.orange.shade900 : Colors.orange.shade300;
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

        final Color cardEndColor = isDark ? Colors.grey.shade900 : Colors.white;
        final Color mainTextColor =
            cardColor.computeLuminance() > 0.5 ? Colors.black87 : Colors.white;
        final Color secondaryTextColor = mainTextColor.withOpacity(0.7);

        return GestureDetector(
          onTap: () => _showSouvenirDetailDialog(souvenir),
          child: Card(
            margin: EdgeInsets.zero,
            elevation: 5,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(15),
              side:
                  souvenir.isRepost
                      ? const BorderSide(color: Colors.grey, width: 2.0)
                      : BorderSide.none,
            ),
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(15),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [cardColor, cardEndColor],
                ),
                boxShadow: [
                  BoxShadow(
                    color: cardColor.withOpacity(0.3),
                    spreadRadius: 1,
                    blurRadius: 5,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Padding(
                padding: const EdgeInsets.all(10.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (souvenir.isRepost)
                      Text(
                        'De ${souvenir.repostedFromUserName ?? 'un ami'}',
                        style: TextStyle(
                          fontSize: 10,
                          color: secondaryTextColor,
                        ),
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                      ),
                    if (souvenir.photoUrls.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10.0),
                        child: Image.network(
                          souvenir.photoUrls.first,
                          height: 42,
                          width: double.infinity,
                          fit: BoxFit.cover,
                          loadingBuilder: (context, child, loadingProgress) {
                            if (loadingProgress == null) return child;
                            return Container(
                              height: 42,
                              color: Colors.grey[200],
                              child: const Center(
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.0,
                                ),
                              ),
                            );
                          },
                          errorBuilder: (context, error, stackTrace) {
                            return Container(
                              height: 42,
                              color: Colors.grey[200],
                              child: const Icon(
                                Icons.broken_image,
                                size: 22,
                                color: Colors.grey,
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 6),
                    ],
                    Text(
                      souvenir.texte,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.25,
                        color: mainTextColor,
                        fontWeight: FontWeight.w500,
                      ),
                      maxLines: souvenir.photoUrls.isNotEmpty ? 2 : 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const Spacer(),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Flexible(
                          child: Wrap(
                            spacing: 4,
                            runSpacing: 2,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: _getQualiteColor(
                                    souvenir.qualite,
                                  ).withOpacity(0.15),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  _getQualiteLabel(souvenir.qualite),
                                  style: TextStyle(
                                    color: _getQualiteColor(souvenir.qualite),
                                    fontSize: 8,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color:
                                      souvenir.estPublic
                                          ? Colors.green.shade50
                                          : Colors.red.shade50,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  souvenir.estPublic
                                      ? (AppLocalizations.of(context)?.publicLabel ?? 'Public')
                                      : (AppLocalizations.of(context)?.privateLabel ?? 'Privé'),
                                  style: TextStyle(
                                    color:
                                        souvenir.estPublic
                                            ? Colors.green
                                            : Colors.red,
                                    fontSize: 8,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
  }

  String _getQualiteLabel(SouvenirQualite qualite) {
    final l10n = AppLocalizations.of(context);
    switch (qualite) {
      case SouvenirQualite.nostalgie:
        return l10n?.qualiteNostalgie ?? "Nostalgie";
      case SouvenirQualite.jamaisOublie:
        return l10n?.qualiteJamaisOublie ?? "Jamais Oublié";
      case SouvenirQualite.bonheur:
        return l10n?.qualiteBonheur ?? "Bonheur";
    }
  }

  Color _getQualiteColor(SouvenirQualite qualite) {
    switch (qualite) {
      case SouvenirQualite.nostalgie:
        return Colors.purple;
      case SouvenirQualite.jamaisOublie:
        return Colors.blue;
      case SouvenirQualite.bonheur:
        return Colors.green;
    }
  }

  Future<void> _supprimerSouvenir(SouvenirModel souvenir) async {
    User? currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return;

    try {
      DocumentSnapshot userDoc =
          await FirebaseFirestore.instance
              .collection('users')
              .doc(currentUser.uid)
              .get();

      int qualiteDeVieActuelle =
          userDoc.exists
              ? (userDoc.data()
                      as Map<String, dynamic>)['qualiteDeVieActuelle'] ??
                  50
              : 50;

      int nouvelleQualiteDeVie =
          (qualiteDeVieActuelle * 2 - souvenir.noteQualite).clamp(0, 100);

      await FirebaseFirestore.instance
          .collection('souvenirs')
          .doc(souvenir.id)
          .delete();

      await FirebaseFirestore.instance
          .collection('users')
          .doc(currentUser.uid)
          .update({'qualiteDeVieActuelle': nouvelleQualiteDeVie});

      if (!mounted) return;
      setState(() {
        _mySouvenirs.removeWhere((s) => s.id == souvenir.id);
        _souvenirs.removeWhere((s) => s.id == souvenir.id);
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)?.souvenirDeletedSuccess ?? 'Souvenir supprimé avec succès')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${AppLocalizations.of(context)?.deleteError ?? "Erreur lors de la suppression : "}$e')),
      );
    }
  }

  bool _hasPostedToday() {
    return _myJournees.any(
      (journee) =>
          journee.date.year == _today.year &&
          journee.date.month == _today.month &&
          journee.date.day == _today.day,
    );
  }

  bool _hasPostedTodayWithComment() {
    return _myJournees.any(
      (journee) =>
          journee.date.year == _today.year &&
          journee.date.month == _today.month &&
          journee.date.day == _today.day &&
          journee.commentaire != null &&
          journee.commentaire!.isNotEmpty,
    );
  }

  Future<double> _calculateSimilarity(String text1, String text2) async {
    if (text1.trim().isEmpty || text2.trim().isEmpty) return 0.0;

    try {
      final rawContent = await AiService.generateCompletion(
        maxTokens: 50,
        messages: [
          {
            'role': 'user',
            'content':
                '''Compare les deux textes suivants et donne un pourcentage de similarité basé sur leur contenu, leur ton et leurs thèmes principaux.
        Tu DOIS répondre STRICTEMENT et UNIQUEMENT avec un objet JSON valide contenant une seule clé "similarite" avec un nombre entier entre 0 et 100. Ne mets AUCUN texte avant ou après.
        Exemple de réponse attendue: {"similarite": 75}

        Texte 1: $text1
        Texte 2: $text2''',
          },
        ],
      );

      String content = rawContent.trim();
      if (content.isEmpty) return 0.0;

      content =
          content.replaceAll(RegExp(r'^```(?:json)?\s*|\s*```$'), '').trim();

        try {
          final parsed = jsonDecode(content);
          if (parsed is Map && parsed.containsKey('similarite')) {
            return (parsed['similarite'] as num).toDouble();
          }
        } catch (e) {
          print(
            'Erreur parsing JSON similarité: $e. Fallback Regex sur le contenu: $content',
          );
          // Sécurité supplémentaire : Fallback avec Regex si l'IA n'a pas respecté le JSON
          final match = RegExp(r'"similarite"\s*:\s*(\d+)').firstMatch(content);
          if (match != null && match.group(1) != null) {
            return double.parse(match.group(1)!);
          }
        }
        return 0.0;
    } on TimeoutException {
      print('Erreur : Timeout lors du calcul de similarité (API trop longue).');
      return 0.0;
    } catch (e, stacktrace) {
      print('Erreur lors du calcul de la similarité : $e\n$stacktrace');
      return 0.0;
    }
  }

  Future<Map<JourneeModel, double>> _findSimilarJournees(
    JourneeModel todayJournee, {
    DateTime? searchAfter,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || todayJournee.id == null) return {};

    final todayText = todayJournee.displayContent;
    if (todayText.trim().isEmpty) return {};

    final todayKeywords = (todayJournee.motsCles ?? [])
        .map((k) => k.toLowerCase().trim())
        .where((k) => k.isNotEmpty)
        .toSet();

    // 1. Récupération des journées passées
    final allJourneesSnap = await _firestore
        .collection('journees')
        .where('userId', isEqualTo: user.uid)
        .get();

    // 2. Pré-filtrage local par intersection de mots-clés (Score Jaccard)
    final List<MapEntry<JourneeModel, double>> scoredCandidates = [];

    for (var doc in allJourneesSnap.docs) {
      if (doc.id == todayJournee.id) continue;
      final journee = JourneeModel.fromFirestore(doc);
      final text = journee.displayContent;
      if (text.trim().isEmpty) continue;

      final otherKeywords = (journee.motsCles ?? [])
          .map((k) => k.toLowerCase().trim())
          .where((k) => k.isNotEmpty)
          .toSet();

      double keywordScore = 0.0;
      if (todayKeywords.isNotEmpty && otherKeywords.isNotEmpty) {
        final intersection = todayKeywords.intersection(otherKeywords).length;
        final union = todayKeywords.union(otherKeywords).length;
        keywordScore = union > 0 ? (intersection / union) : 0.0;
      }

      scoredCandidates.add(MapEntry(journee, keywordScore));
    }

    if (scoredCandidates.isEmpty) return {};

    // Trier par pertinence de mots-clés et garder seulement les 5 meilleures
    scoredCandidates.sort((a, b) => b.value.compareTo(a.value));
    final topCandidates = scoredCandidates.take(5).map((e) => e.key).toList();

    // 3. UN SEUL APPEL IA pour évaluer l'ensemble du lot
    final buffer = StringBuffer();
    for (int i = 0; i < topCandidates.length; i++) {
      buffer.writeln('JOURNEE_$i: "${topCandidates[i].displayContent}"');
    }

    final prompt = '''
Tu es un comparateur sémantique de textes.
Texte de référence d'aujourd'hui :
"$todayText"

Textes passés à comparer :
${buffer.toString()}

Attribue à chaque texte un pourcentage de similarité sémantique et thématique entre 0 et 100 avec le texte de référence.
Réponds STRICTEMENT avec du JSON valide sous ce format :
{
  "scores": [
    {"index": 0, "similarity": 75},
    {"index": 1, "similarity": 20}
  ]
}
''';

    try {
      final raw = await AiService.generateCompletion(
        maxTokens: 300,
        temperature: 0.1,
        messages: [
          {'role': 'user', 'content': prompt},
        ],
      );

      final cleanJson = raw.replaceAll(RegExp(r'^```json\s*|\s*```$'), '').trim();
      final parsed = jsonDecode(cleanJson) as Map<String, dynamic>;
      final scoresList = parsed['scores'] as List<dynamic>? ?? [];

      final Map<JourneeModel, double> results = {};
      for (var item in scoresList) {
        final idx = item['index'] as int?;
        final sim = (item['similarity'] as num?)?.toDouble() ?? 0.0;
        if (idx != null && idx >= 0 && idx < topCandidates.length && sim >= 30.0) {
          results[topCandidates[idx]] = sim;
        }
      }

      return results;
    } catch (e) {
      debugPrint('Erreur lors du calcul IA de similarité groupée : $e');
      return {};
    }
  }

  void _showSimilarJourneesDialog() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)?.notLoggedIn ?? "Vous n'êtes pas connecté.")),
      );
      return;
    }

    final todayStart = DateTime(
      DateTime.now().year,
      DateTime.now().month,
      DateTime.now().day,
    );
    final todayEnd = todayStart.add(const Duration(days: 1));
    final todayQuery =
        await _firestore
            .collection('journees')
            .where('userId', isEqualTo: user.uid)
            .where(
              'date',
              isGreaterThanOrEqualTo: Timestamp.fromDate(todayStart),
            )
            .where('date', isLessThan: Timestamp.fromDate(todayEnd))
            .limit(1)
            .get();

    if (todayQuery.docs.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context)?.haventPostedJourneeToday ?? "Vous n'avez pas encore posté de journée aujourd'hui."),
        ),
      );
      return;
    }

    final todayJourneeDoc = todayQuery.docs.first;
    final todayJournee = JourneeModel.fromFirestore(todayJourneeDoc);

    // Affichage du loader annulable
    bool isSearchCancelled = false;

    showDialog(
      context: context,
      barrierDismissible: true,
      builder:
          (ctx) => AlertDialog(
            backgroundColor: Colors.white,
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(
                  valueColor: AlwaysStoppedAnimation<Color>(
                    Theme.of(ctx).colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  AppLocalizations.of(context)?.searchingSimilarJournees ?? "Recherche de journées similaires...",
                  style: TextStyle(
                    color: Theme.of(ctx).colorScheme.primary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  AppLocalizations.of(context)?.tapOutsideOrCancel ??
                      "Touchez l'extérieur ou cliquez sur Annuler pour quitter.",
                  style: const TextStyle(fontSize: 11, color: Colors.grey),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () {
                  isSearchCancelled = true;
                  Navigator.of(ctx).pop();
                },
                child: Text(AppLocalizations.of(context)?.cancel ?? "Annuler"),
              ),
            ],
          ),
    );

    Map<JourneeModel, double> similarJournees = {};
    String? errorMessage;

    try {
      similarJournees = await _findSimilarJournees(todayJournee);
    } catch (e) {
      // Nettoyage du message d'erreur si c'est notre Exception personnalisée
      errorMessage = e.toString().replaceAll('Exception: ', '');
    } finally {
      if (mounted && !isSearchCancelled) {
        if (Navigator.of(context).canPop()) {
          Navigator.pop(context); // Fermer la boite de chargement
        }
      }
    }

    if (!mounted || isSearchCancelled) return;

    // Si on a attrapé une erreur (ex: Pas encore de mots clés)
    if (errorMessage != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(errorMessage), backgroundColor: Colors.orange),
      );
      return;
    }

    if (similarJournees.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context)?.noSimilarJourneesFound ?? 'Aucune journée similaire trouvée (basé sur les mots-clés et l\'IA).',
          ),
          backgroundColor: Theme.of(context).colorScheme.primary,
        ),
      );
      return;
    }

    // Mise en cache des résultats
    await FirebaseFirestore.instance
        .collection('journees')
        .doc(todayJourneeDoc.id)
        .set({
          'similarJourneesCache': similarJournees.map(
            (key, value) => MapEntry(key.id!, value),
          ),
          'lastSimilaritySearchDate': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));

    // Affichage de la pop-up avec les résultats
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(
            AppLocalizations.of(context)?.yourSimilarJournees ?? 'Vos Journées Similaires',
            style: TextStyle(
              color: Theme.of(context).colorScheme.primary,
              fontWeight: FontWeight.bold,
            ),
          ),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppLocalizations.of(context)?.todayJournee ?? "Journée d'aujourd'hui :",
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: Colors.blueGrey,
                    ),
                  ),
                  Card(
                    elevation: 2,
                    margin: const EdgeInsets.symmetric(vertical: 8.0),
                    child: ListTile(
                      title: Text(
                        DateFormat(
                          'dd MMMM yyyy',
                          Localizations.localeOf(context).toLanguageTag(),
                        ).format(todayJournee.date),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text(
                        todayJournee.texte1 ?? '',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  const Divider(height: 24, thickness: 1),
                  Text(
                    AppLocalizations.of(context)?.similarJourneesFound ?? "Journées similaires trouvées :",
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: Colors.blueGrey,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ListView.separated(
                    physics: const NeverScrollableScrollPhysics(),
                    shrinkWrap: true,
                    itemCount: similarJournees.length,
                    separatorBuilder:
                        (context, index) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final entry = similarJournees.entries.elementAt(index);
                      final journee = entry.key;
                      final similarity = entry.value;
                      final color = _getPercentageColor(similarity);

                      return Card(
                        elevation: 2,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(
                            color: color.withOpacity(0.5),
                            width: 1,
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(12.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                DateFormat(
                                  'dd MMMM yyyy',
                                  Localizations.localeOf(context).toLanguageTag(),
                                ).format(journee.date),
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.blueGrey,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                journee.texte1 ?? '...',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Expanded(
                                    child: LinearProgressIndicator(
                                      value: similarity / 100,
                                      backgroundColor: color.withOpacity(0.2),
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                        color,
                                      ),
                                      minHeight: 6,
                                      borderRadius: BorderRadius.circular(
                                        10,
                                      ), // Optionnel, esthétique
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    '${similarity.toStringAsFixed(0)}%',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: color,
                                      fontSize: 14,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                AppLocalizations.of(context)?.close ?? 'Fermer',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.primary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<List<SouvenirModel>> _getSouvenirsForUser(String userId) async {
    try {
      final snapshot =
          await _firestore
              .collection('souvenirs')
              .where('userId', isEqualTo: userId)
              .where('estPublic', isEqualTo: true)
              .get();

      return snapshot.docs
          .map((doc) => SouvenirModel.fromFirestore(doc))
          .toList();
    } catch (e) {
      print('Erreur lors de la récupération des souvenirs: $e');
      return [];
    }
  }

  Color _getPercentageColor(double percentage) {
    if (percentage > 80) return Colors.green.shade700;
    if (percentage > 60) return Colors.green.shade500;
    if (percentage > 40) return Colors.orange.shade500;
    if (percentage > 20) return Colors.red.shade500;
    return Colors.red.shade700;
  }

  void _showJourneeFilterDialog(ValueNotifier<String> filterNotifier) {
    showDialog(
      context: context,
      builder: (context) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        return Dialog(
          backgroundColor: isDark ? const Color(0xFF18181B) : Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          insetPadding: const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        AppLocalizations.of(context)?.journeesFilters ?? 'Filtres Journées',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, size: 20),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Ordre temporel',
                    style: TextStyle(fontSize: 12, color: Colors.grey, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    children: [
                      ChoiceChip(
                        label: Text(
                          AppLocalizations.of(context)?.mostRecent ?? 'Plus récente',
                          style: const TextStyle(fontSize: 12),
                        ),
                        selected: _journeeSortOrder == 'recent',
                        onSelected: (selected) {
                          if (selected) {
                            setState(() => _journeeSortOrder = 'recent');
                            _updateDisplayedJournees();
                            Navigator.pop(context);
                          }
                        },
                      ),
                      ChoiceChip(
                        label: Text(
                          AppLocalizations.of(context)?.leastRecent ?? 'Moins récente',
                          style: const TextStyle(fontSize: 12),
                        ),
                        selected: _journeeSortOrder == 'ancien',
                        onSelected: (selected) {
                          if (selected) {
                            setState(() => _journeeSortOrder = 'ancien');
                            _updateDisplayedJournees();
                            Navigator.pop(context);
                          }
                        },
                      ),
                    ],
                  ),
                  const Divider(height: 20),
                  const Text(
                    'Statut & Note',
                    style: TextStyle(fontSize: 12, color: Colors.grey, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      _buildChipFilter(filterNotifier, 'tout', 'Toutes'),
                      _buildChipFilter(filterNotifier, 'note_plus_80', 'Note > 80%'),
                      _buildChipFilter(filterNotifier, 'note_50_80', 'Note 50-80%'),
                      _buildChipFilter(filterNotifier, 'note_moins_50', 'Note < 50%'),
                      _buildChipFilter(filterNotifier, 'note_moins_30', 'Note < 30%'),
                      _buildChipFilter(filterNotifier, 'avec_emoji', 'Avec emoji'),
                      _buildChipFilter(filterNotifier, 'sans_emoji', 'Sans emoji'),
                      _buildChipFilter(filterNotifier, 'avec_commentaire', 'Avec comm.'),
                      _buildChipFilter(filterNotifier, 'public', AppLocalizations.of(context)?.publicLabel ?? 'Public'),
                      _buildChipFilter(filterNotifier, 'prive', AppLocalizations.of(context)?.privateLabel ?? 'Privé'),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  List<JourneeModel> _filterJournees(
    List<JourneeModel> journees,
    String filter,
  ) {
    var filtered = journees.where((journee) {
      if (filter == 'tout') return true;

      final int? note = journee.note;

      switch (filter) {
        case 'note_plus_80':
          return (note ?? 0) > 80;
        case 'note_50_80':
          return (note ?? 0) >= 50 && (note ?? 0) <= 80;
        case 'note_moins_50':
          return (note ?? 0) < 50;
        case 'note_moins_30':
          return (note ?? 0) < 30;
        case 'avec_emoji':
          return journee.emoji != null && journee.emoji!.isNotEmpty;
        case 'sans_emoji':
          return journee.emoji == null || journee.emoji!.isEmpty;
        case 'avec_commentaire':
          return journee.commentaire != null && journee.commentaire!.isNotEmpty;
        case 'sans_commentaire':
          return journee.commentaire == null || journee.commentaire!.isEmpty;
        case 'public':
          return journee.estPublic;
        case 'prive':
          return !journee.estPublic;
        default:
          return true;
      }
    }).toList();

    filtered.sort((a, b) => _journeeSortOrder == 'recent'
        ? b.date.compareTo(a.date)
        : a.date.compareTo(b.date));

    return filtered;
  }

  bool _isDifferentDate(DateTime date1, DateTime date2) {
    return date1.year != date2.year ||
        date1.month != date2.month ||
        date1.day != date2.day;
  }

  Widget _buildEmptyMessage(String message) {
  // Détecte automatiquement si le mode sombre est actif
  final isDarkMode = Theme.of(context).brightness == Brightness.dark;
  
  return Center(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 20.0, horizontal: 20.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.book_outlined, 
            size: 100, 
            // Couleur adaptée au thème
            color: isDarkMode ? Colors.grey.shade600 : Colors.grey,
          ),
          const SizedBox(height: 20),
          Text(
            message,
            textAlign: TextAlign.center,
            // Couleur de texte adaptée au thème
            style: TextStyle(
              fontSize: 18, 
              color: isDarkMode ? Colors.grey.shade400 : Colors.grey,
            ),
          ),
        ],
      ),
    ),
  );
}

  String _formatDate(DateTime date) {
    final locale = mounted ? Localizations.localeOf(context).toLanguageTag() : Intl.getCurrentLocale();
    final formatted = DateFormat('EEEE d MMMM yyyy', locale).format(date);
    if (formatted.isEmpty) return formatted;
    return formatted[0].toUpperCase() + formatted.substring(1);
  }

  Future<void> _supprimerJournee(JourneeModel journee) async {
    if (journee.id == null) return;

    User? currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return;

    try {
      DocumentSnapshot userDoc =
          await FirebaseFirestore.instance
              .collection('users')
              .doc(currentUser.uid)
              .get();

      int qualiteDeVieActuelle =
          userDoc.exists
              ? (userDoc.data()
                      as Map<String, dynamic>)['qualiteDeVieActuelle'] ??
                  50
              : 50;

      int noteJournee = journee.note ?? 50;

      int nouvelleQualiteDeVie =
          (qualiteDeVieActuelle * 2 - noteJournee).clamp(0, 100);

      await FirebaseFirestore.instance
          .collection('journees')
          .doc(journee.id)
          .delete();

      final List<dynamic> pinnedJournees = List<dynamic>.from(
        userDoc.data() is Map<String, dynamic>
            ? (userDoc.data() as Map<String, dynamic>)['pinnedJournees'] ?? []
            : [],
      );
      final updatedPinnedJournees = pinnedJournees
          .map((pinned) {
            if (pinned is Map && pinned['id'] == journee.id) {
              return null;
            }
            return pinned;
          })
          .toList();

      await FirebaseFirestore.instance
          .collection('users')
          .doc(currentUser.uid)
          .update({'pinnedJournees': updatedPinnedJournees});

      await FirebaseFirestore.instance
          .collection('users')
          .doc(currentUser.uid)
          .update({'qualiteDeVieActuelle': nouvelleQualiteDeVie});

      if (!mounted) return;
      setState(() {
        _myJournees.removeWhere((j) => j.id == journee.id);
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)?.journeeDeletedSuccess ?? 'Journée supprimée avec succès')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${AppLocalizations.of(context)?.deleteError ?? "Erreur lors de la suppression : "}$e')),
      );
    }
  }

  void _showCommentsDialog(JourneeModel journee, {required bool isMyJournees}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
          ),
          child: SizedBox(
            height: MediaQuery.of(context).size.height * 0.7,
            child: CommentsSection(
              journeeId: journee.id!,
              isMyJournees: isMyJournees,
            ),
          ),
        );
      },
    );
  }

  void _showPopupCardSouvenir(
    BuildContext context,
    SouvenirModel souvenir,
    String design,
    String color,
  ) {
    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      barrierColor: Colors.black54,
      transitionDuration: const Duration(milliseconds: 300),
      pageBuilder: (context, animation, secondaryAnimation) {
        final bool isSpecialShape = [
          'coeur',
          'etoile',
          'rond',
        ].contains(design);
        final double paddingValue = isSpecialShape ? 50.0 : 40.0;
        // No need for qualiteAsString here, use souvenir.qualite directly

        return GestureDetector(
          onTap: () => Navigator.of(context).pop(),
          child: Material(
            color: Colors.transparent,
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
              child: Center(
                child: ScaleTransition(
                  scale: CurvedAnimation(
                    parent: animation,
                    curve: Curves.easeOutBack,
                  ),
                  child: GestureDetector(
                    onTap:
                        () {}, // Empêche la propagation du tap vers le parent
                    child: SizedBox(
                      width: MediaQuery.of(context).size.width * 0.65,
                      height: MediaQuery.of(context).size.width * 0.65,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Positioned.fill(
                            child: Image.asset(
                              _getImagePath(design, color),
                              fit: BoxFit.contain,
                              errorBuilder:
                                  (context, error, stackTrace) => Container(
                                    color: Colors.white,
                                    child: const Icon(
                                      Icons.broken_image,
                                      color: Colors.grey,
                                    ),
                                  ),
                            ),
                          ),
                          Padding(
                            padding: EdgeInsets.all(paddingValue),
                            child: SingleChildScrollView(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  if (souvenir.isRepost)
                                    Text(
                                      '${AppLocalizations.of(context)?.repostedFrom ?? "Republié de "}${souvenir.repostedFromUserName ?? 'un ami'}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: Colors.white70,
                                      ),
                                      textAlign: TextAlign.center,
                                    ),
                                  Text(
                                    souvenir.texte,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                      shadows: <Shadow>[
                                        Shadow(
                                          offset: Offset(1.5, 1.5),
                                          blurRadius: 3.0,
                                          color: Colors.black87,
                                        ),
                                        Shadow(
                                          offset: Offset(-1.5, -1.5),
                                          blurRadius: 3.0,
                                          color: Colors.black87,
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (souvenir.photoUrls.isNotEmpty) ...[
                                    const SizedBox(height: 8),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(10),
                                      child: Image.network(
                                        souvenir.photoUrls.first,
                                        height: 100,
                                        width: double.infinity,
                                        fit: BoxFit.cover,
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 6),
                                  Chip(
                                    label: Text(
                                      _getQualiteLabel(souvenir.qualite),
                                      style: TextStyle(
                                        color: _getQualiteColor(
                                          souvenir.qualite,
                                        ), // Use souvenir.qualite directly
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    backgroundColor: _getQualiteColor(
                                      souvenir.qualite,
                                    ).withOpacity(
                                      0.15,
                                    ), // Use souvenir.qualite directly
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    '${AppLocalizations.of(context)?.ratingPrefix ?? "Note: "}${souvenir.noteQualite}/100',
                                    style: const TextStyle(
                                      fontSize: 16,
                                      color: Colors.black87,
                                    ),
                                  ),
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

  void _showPopupCardJournee(
    BuildContext context,
    JourneeModel journee,
    String design,
    String color,
  ) {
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
      final lastSearchTimestamp =
          data?['lastSimilaritySearchDate'] as Timestamp?;

      if (lastSearchTimestamp != null) {
        lastSearchDate = lastSearchTimestamp.toDate();
      }

      if (cache != null && cache.isNotEmpty) {
        hasResultsInCache = true;
        final futures =
            cache.entries.map((entry) async {
              final journeeDoc =
                  await FirebaseFirestore.instance
                      .collection('journees')
                      .doc(entry.key)
                      .get();
              if (journeeDoc.exists) {
                return MapEntry(
                  JourneeModel.fromFirestore(journeeDoc),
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
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      barrierColor: Colors.black54,
      transitionDuration: const Duration(milliseconds: 300),
      pageBuilder: (context, animation, secondaryAnimation) {
        final bool isSpecialShape = [
          'coeur',
          'etoile',
          'rond',
        ].contains(design);
        final double paddingValue = isSpecialShape ? 50.0 : 40.0;

        return GestureDetector(
          onTap: () => Navigator.of(context).pop(),
          child: Material(
            color: Colors.transparent,
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
              child: Center(
                child: ScaleTransition(
                  scale: CurvedAnimation(
                    parent: animation,
                    curve: Curves.easeOutBack,
                  ),
                  child: GestureDetector(
                    onTap:
                        () {}, // Empêche la propagation du tap vers le parent
                    child: SizedBox(
                      width: MediaQuery.of(context).size.width * 0.65,
                      height: MediaQuery.of(context).size.width * 0.65,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Positioned.fill(
                            child: Image.asset(
                              _getImagePath(design, color),
                              fit: BoxFit.contain,
                              errorBuilder:
                                  (context, error, stackTrace) => Container(
                                    color: Colors.white,
                                    child: const Icon(
                                      Icons.broken_image,
                                      color: Colors.grey,
                                    ),
                                  ),
                            ),
                          ),
                          Padding(
                            padding: EdgeInsets.all(paddingValue),
                            child: SingleChildScrollView(
                              child: StatefulBuilder(
                                builder: (
                                  BuildContext dialogCtx,
                                  StateSetter setDialogState,
                                ) {
                                  // ✅ Lancer une recherche / mise à jour
                                  Future<void> handleSearch() async {
                                    if (!dialogCtx.mounted) return;
                                    setDialogState(() {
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
                                      for (final e in displayedSimilarities ?? const <MapEntry<JourneeModel, double>>[]) {
                                        if (e.key.id != null) mergedById[e.key.id!] = e;
                                      }
                                      for (final e in newResults.entries) {
                                        if (e.key.id != null) mergedById[e.key.id!] = e;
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
                                        setDialogState(() {
                                          displayedSimilarities = mergedList;
                                          hasResultsInCache = mergedList.isNotEmpty;
                                          lastSearchDate = DateTime.now();
                                        });
                                      }
                                    } catch (e) {
                                      if (dialogCtx.mounted) {
                                        setDialogState(() {
                                          searchError =
                                              "Erreur : ${e.toString()}";
                                        });
                                      }
                                    } finally {
                                      if (dialogCtx.mounted) {
                                        setDialogState(() {
                                          isSearching = false;
                                        });
                                      }
                                    }
                                  }

                                  // ✅ Affichage via FutureBuilder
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
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        crossAxisAlignment:
                                            CrossAxisAlignment.center,
                                        children: [
                                          Text(
                                            journee.emoji ?? '🤔',
                                            style: const TextStyle(
                                              fontSize: 40,
                                            ),
                                          ),
                                          const SizedBox(height: 10),
                                          Text(
                                            journee.texte1 ?? (AppLocalizations.of(context)?.noText ?? 'Aucun texte'),
                                            textAlign: TextAlign.center,
                                            style: const TextStyle(
                                              fontSize: 18,
                                              fontWeight: FontWeight.bold,
                                              color: Colors.white,
                                              shadows: <Shadow>[
                                                Shadow(
                                                  offset: Offset(1.5, 1.5),
                                                  blurRadius: 3.0,
                                                  color: Colors.black87,
                                                ),
                                                Shadow(
                                                  offset: Offset(-1.5, -1.5),
                                                  blurRadius: 3.0,
                                                  color: Colors.black87,
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(height: 12),
                                          // Removed the Chip displaying 'Qualité'
                                          Text(
                                            '${AppLocalizations.of(context)?.ratingPrefix ?? "Note: "}${journee.note ?? 'N/A'}/100', // Display journee.note instead
                                            style: const TextStyle(
                                              fontSize: 16,
                                              color: Colors.black87,
                                            ),
                                          ),

                                          const SizedBox(height: 20),
                                          const Divider(color: Colors.white70),

                                          // 🔍 Affichage des résultats similaires
                                          if (searchError != null)
                                            Text(
                                              searchError!,
                                              style: const TextStyle(
                                                color: Colors.red,
                                              ),
                                            )
                                          else if (displayedSimilarities !=
                                                  null &&
                                              displayedSimilarities!.isNotEmpty)
                                            Column(
                                              children: [
                                                Text(
                                                   AppLocalizations.of(context)?.similarJourneesFound ?? 'Journées similaires :',
                                                  style: TextStyle(
                                                    fontSize: 16,
                                                    fontWeight: FontWeight.bold,
                                                    color: Colors.white,
                                                  ),
                                                ),
                                                const SizedBox(height: 8),
                                                ...displayedSimilarities!.map((
                                                  entry,
                                                ) {
                                                  return Card(
                                                    color: Colors.white
                                                        .withValues(
                                                          alpha: 0.85,
                                                        ),
                                                    margin:
                                                        const EdgeInsets.symmetric(
                                                          vertical: 4,
                                                        ),
                                                    child: ListTile(
                                                      title: Text(
                                                        DateFormat(
                                                          'd MMMM yyyy',
                                                        ).format(
                                                          entry.key.date,
                                                        ),
                                                        style: const TextStyle(
                                                          fontWeight:
                                                              FontWeight.bold,
                                                        ),
                                                      ),
                                                      subtitle: Text(
                                                        entry.key.texte1 ?? '',
                                                        maxLines: 1,
                                                        overflow:
                                                            TextOverflow
                                                                .ellipsis,
                                                      ),
                                                      trailing: Text(
                                                        '${entry.value.toStringAsFixed(0)}%',
                                                        style: const TextStyle(
                                                          fontWeight:
                                                              FontWeight.bold,
                                                        ),
                                                      ),
                                                    ),
                                                  );
                                                }).toList(),
                                              ],
                                            )
                                          else if (lastSearchDate != null &&
                                              !hasResultsInCache)
                                            Text(
                                               AppLocalizations.of(context)?.noSimilarJourneesFound ?? "Aucune journée similaire trouvée.",
                                              style: TextStyle(
                                                color: Colors.white70,
                                                fontStyle: FontStyle.italic,
                                              ),
                                            ),

                                          const SizedBox(height: 12),

                                          // 🔘 Bouton de recherche
                                          isSearching
                                              ? const CircularProgressIndicator()
                                              : ElevatedButton.icon(
                                                icon: Icon(
                                                  hasResultsInCache
                                                      ? Icons.sync
                                                      : Icons.search,
                                                  color: Colors.white,
                                                ),
                                                label: Text(
                                                  hasResultsInCache
                                                      ? (AppLocalizations.of(context)?.updateSimilarJourneesBtn ?? 'Mettre à jour')
                                                       : (AppLocalizations.of(context)?.searchSimilarJournees ?? 'Rechercher des journées similaires'),
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                  ),
                                                ),
                                                style: ElevatedButton.styleFrom(
                                                  backgroundColor:
                                                      Theme.of(context).colorScheme.primary,
                                                ),
                                                onPressed: handleSearch,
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
}

class CommentsSection extends StatefulWidget {
  final String journeeId;
  final bool isMyJournees;

  const CommentsSection({
    Key? key,
    required this.journeeId,
    required this.isMyJournees,
  }) : super(key: key);

  @override
  _CommentsSectionState createState() => _CommentsSectionState();
}

class _CommentsSectionState extends State<CommentsSection> {
  final TextEditingController _commentController = TextEditingController();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final User? currentUser = FirebaseAuth.instance.currentUser;
  bool _isPosting = false;
  Set<String> _blockedUserIds = {};

  @override
  void initState() {
    super.initState();
    _loadBlockedUsers();
  }

  Future<void> _loadBlockedUsers() async {
    if (currentUser == null) return;
    try {
      final doc = await _firestore.collection('users').doc(currentUser!.uid).get();
      final blocked = List<String>.from(doc.data()?['blockedUsers'] ?? []);
      if (mounted) {
        setState(() => _blockedUserIds = blocked.toSet());
      }
    } catch (_) {}
  }

  Future<void> _postComment() async {
    if (_commentController.text.trim().isEmpty ||
        currentUser == null ||
        _isPosting)
      return;
    setState(() => _isPosting = true);
    try {
      final userDoc =
          await _firestore.collection('users').doc(currentUser!.uid).get();
      final username = userDoc.data()?['username'] ?? 'Utilisateur anonyme';
      await _firestore
          .collection('journees')
          .doc(widget.journeeId)
          .collection('comments')
          .add({
            'text': _commentController.text.trim(),
            'userId': currentUser!.uid,
            'username': username,
            'timestamp': FieldValue.serverTimestamp(),
          });
      NotificationService.notifyOwnerOnInteraction(
        journeeId: widget.journeeId,
        interactorName: username,
        action: "commenté",
      );
      if (mounted) {
        _commentController.clear();
        FocusScope.of(context).unfocus();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${AppLocalizations.of(context)?.sendError ?? "Erreur lors de l\'envoi: "}$e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isPosting = false);
    }
  }

  Future<void> _deleteComment(String commentId) async {
    try {
      await _firestore
          .collection('journees')
          .doc(widget.journeeId)
          .collection('comments')
          .doc(commentId)
          .delete();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${AppLocalizations.of(context)?.deleteError ?? "Erreur lors de la suppression: "}$e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _reportComment(String commentId) async {
    if (currentUser != null) {
      try {
        await _firestore.collection('reports').add({
          'reporterUserId': currentUser!.uid,
          'type': 'comment',
          'journeeId': widget.journeeId,
          'commentId': commentId,
          'timestamp': FieldValue.serverTimestamp(),
        });
      } catch (e) {
        debugPrint('Erreur signalement commentaire: $e');
      }
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppLocalizations.of(context)?.commentReportedSuccess ?? 'Commentaire signalé à la modération.'),
        backgroundColor: Colors.orange,
      ),
    );
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? Colors.grey[900] : Colors.white;
    final textColor = isDark ? Colors.white : Colors.black87;
    final subtitleColor = isDark ? Colors.grey[400] : Colors.grey[600];

    return Container(
      color: bgColor,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 16.0,
              vertical: 12.0,
            ),
            decoration: BoxDecoration(
              color: isDark
                  ? Colors.grey[850]
                  : Theme.of(context).colorScheme.primary.withValues(alpha: 0.08),
              border: Border(
                bottom: BorderSide(
                  color: isDark
                      ? Colors.grey.shade700
                      : Theme.of(context).colorScheme.primary.withValues(alpha: 0.2),
                ),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  AppLocalizations.of(context)?.comments ?? 'Commentaires',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
                IconButton(
                  icon: Icon(
                    Icons.close,
                    color: isDark ? Colors.white70 : Colors.grey,
                  ),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream:
                  _firestore
                      .collection('journees')
                      .doc(widget.journeeId)
                      .collection('comments')
                      .orderBy('timestamp', descending: false)
                      .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(
                    child: Text(
                      AppLocalizations.of(context)?.loadingError ?? 'Erreur de chargement.',
                      style: TextStyle(color: textColor),
                    ),
                  );
                }
                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.chat_bubble_outline,
                          size: 48,
                          color:
                              isDark
                                  ? Colors.grey.shade600
                                  : Colors.grey.shade400,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          AppLocalizations.of(context)?.noCommentsYet ?? 'Aucun commentaire pour le moment.',
                          style: TextStyle(color: subtitleColor),
                        ),
                      ],
                    ),
                  );
                }
                final comments = snapshot.data!.docs.where((doc) {
                  final d = doc.data() as Map<String, dynamic>;
                  return !_blockedUserIds.contains(d['userId']);
                }).toList();
                return ListView.builder(
                  padding: const EdgeInsets.symmetric(vertical: 8.0),
                  itemCount: comments.length,
                  itemBuilder: (context, index) {
                    final comment = comments[index];
                    final data = comment.data() as Map<String, dynamic>;
                    final timestamp = data['timestamp'] as Timestamp?;
                    final date = timestamp?.toDate();
                    final isMyComment = data['userId'] == currentUser?.uid;
                    return ListTile(
                      leading: CircleAvatar(
                        backgroundColor: Theme.of(context)
                            .colorScheme
                            .primary
                            .withValues(alpha: isDark ? 0.28 : 0.14),
                        child: Text(
                          (() {
                            final uname = (data['username'] as String?)?.trim() ?? '';
                            return uname.isNotEmpty ? uname[0].toUpperCase() : 'A';
                          })(),
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                      ),
                      title: Row(
                        children: [
                          Text(
                            data['username'] ??
                                (AppLocalizations.of(context)?.anonymousUser ?? 'Anonyme'),
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: textColor,
                              fontSize: 14,
                            ),
                          ),
                          if (isMyComment) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Theme.of(context)
                                    .colorScheme
                                    .primary
                                    .withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                AppLocalizations.of(context)?.meUser ?? 'Moi',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: Theme.of(context).colorScheme.primary,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      subtitle: Text(
                        data['text'] ?? '',
                        style: TextStyle(color: textColor, fontSize: 14),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (date != null)
                            Text(
                              DateFormat('dd/MM HH:mm').format(date),
                              style: TextStyle(
                                color: subtitleColor,
                                fontSize: 11,
                              ),
                            ),
                          PopupMenuButton<String>(
                            icon: Icon(
                              Icons.more_vert,
                              size: 18,
                              color: subtitleColor,
                            ),
                            onSelected: (value) {
                              if (value == 'delete') _deleteComment(comment.id);
                              if (value == 'report') _reportComment(comment.id);
                            },
                            itemBuilder:
                                (BuildContext context) => [
                                  if (isMyComment || widget.isMyJournees)
                                    PopupMenuItem(
                                      value: 'delete',
                                      child: Text(
                                        AppLocalizations.of(context)?.delete ?? 'Supprimer',
                                        style: const TextStyle(color: Colors.red),
                                      ),
                                    ),
                                  if (!isMyComment)
                                    PopupMenuItem(
                                      value: 'report',
                                      child: Text(AppLocalizations.of(context)?.report ?? 'Signaler'),
                                    ),
                                ],
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
          Container(
            padding: const EdgeInsets.all(10.0),
            decoration: BoxDecoration(
              color: isDark ? Colors.grey[850] : Colors.grey.shade50,
              border: Border(
                top: BorderSide(
                  color: isDark ? Colors.grey.shade700 : Colors.grey.shade200,
                ),
              ),
            ),
            child: SafeArea(
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _commentController,
                      style: TextStyle(color: textColor),
                      decoration: InputDecoration(
                        hintText: AppLocalizations.of(context)?.addCommentHint ?? 'Ajouter un commentaire...',
                        hintStyle: TextStyle(color: subtitleColor),
                        filled: true,
                        fillColor: isDark ? Colors.grey[800] : Colors.white,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(25),
                          borderSide: BorderSide.none,
                        ),
                      ),
                      maxLines: null,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _postComment(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _isPosting
                      ? const SizedBox(
                        width: 40,
                        height: 40,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                      : IconButton(
                        icon: const Icon(Icons.send_rounded),
                        color: Theme.of(context).colorScheme.primary,
                        onPressed: _postComment,
                        tooltip: AppLocalizations.of(context)?.send ?? 'Envoyer',
                      ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AssociatedMemoriesWidget extends StatefulWidget {
  final JourneeModel journee;
  final List<SouvenirModel> souvenirs;
  final bool showRepublishButton;
  final bool hasUserPostedToday;
  final Widget Function(
    SouvenirModel, {
    bool showRepublishButton,
    required bool hasUserPostedToday,
  })
  buildSouvenirCard;
  final Color mainTextColor;

  const _AssociatedMemoriesWidget({
    Key? key,
    required this.journee,
    required this.souvenirs,
    required this.showRepublishButton,
    required this.hasUserPostedToday,
    required this.buildSouvenirCard,
    required this.mainTextColor,
  }) : super(key: key);

  @override
  State<_AssociatedMemoriesWidget> createState() =>
      _AssociatedMemoriesWidgetState();
}

class _AssociatedMemoriesWidgetState extends State<_AssociatedMemoriesWidget> {
  bool _isVisible = false;

  @override
  Widget build(BuildContext context) {
    if (widget.souvenirs.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize:
          MainAxisSize.min, // S'assure qu'il ne prend que la place nécessaire
      children: [
        Center(
          child: SizedBox(
            height: 30, // Réduit la hauteur du bouton pour gagner de la place
            child: IconButton(
              padding: EdgeInsets.zero,
              icon: Icon(
                _isVisible
                    ? Icons.keyboard_arrow_up
                    : Icons.keyboard_arrow_down,
                color: widget.mainTextColor.withOpacity(0.8),
                size: 28,
              ),
              onPressed: () {
                setState(() {
                  _isVisible = !_isVisible;
                });
              },
            ),
          ),
        ),
        if (_isVisible)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Divider(color: widget.mainTextColor.withOpacity(0.3), height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4.0),
                child: Text(
                  AppLocalizations.of(context)?.associatedSouvenirs ?? 'Souvenirs associés :',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: widget.mainTextColor,
                    fontSize: 14,
                  ),
                ),
              ),
              SizedBox(
                height: 120, // Hauteur fixe pour éviter l'overflow
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: widget.souvenirs.length,
                  itemBuilder: (context, index) {
                    return Container(
                      width: 200,
                      margin: const EdgeInsets.only(right: 10.0),
                      child: widget.buildSouvenirCard(
                        widget.souvenirs[index],
                        showRepublishButton: widget.showRepublishButton,
                        hasUserPostedToday: widget.hasUserPostedToday,
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
      ],
    );
  }
}
