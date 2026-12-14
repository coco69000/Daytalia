// journee_page.dart

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as auth;
import 'package:firebase_storage/firebase_storage.dart';

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:async';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'l10n/app_localizations.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

import 'main.dart'; // Assurez-vous que cette importation est correcte pour votre HomeBarrePage
import 'journee_model.dart'; // Assurez-vous que cette importation est correcte
import 'souvenir_model.dart'; // Importez le modèle de souvenir
import 'home_page.dart' show getUserSubscriptionData, showVipPromotionPopup;
import 'notification_service.dart';
import 'theme_manager.dart';
import 'services/ai_service.dart';

class JourneePage extends StatefulWidget {
  final JourneeModel? journeeToEdit;
  final JourneeModel? journeeToRepublish;

  const JourneePage({super.key, this.journeeToEdit, this.journeeToRepublish});

  @override
  _JourneePageState createState() =>
      _JourneePageState(originalJourneeToRepublish: journeeToRepublish);
}

class _JourneePageState extends State<JourneePage> {
  // AJOUTÉ : Constante pour la longueur minimale du texte
  static const int _minTextLength = 10;

  // Contrôleurs et State
  final quill.QuillController _controller = quill.QuillController.basic();
  final FocusNode _focusNode = FocusNode();
  bool _isLoading = false;
  TextSelection? _previousSelection;

  // Données de la journée
  bool _estPublic = false;
  String? _selectedEmoji;
  // REMOVED: String? _commentaire = ''; // Le commentaire n'est plus un champ distinct de la UI
  int? _note; // Note IA (ou manuelle finale)
  List<String> _motsCles = []; // Initialisé vide
  List<MediaItem> _displayMedia = []; // Gestion unifiée photos et vidéos
  bool _isAiCallInProgress = false; // Verrou anti-double clic
  String? _cachedSouvenirSummary;
  List<String> _mentionedUserIds = []; // Pour stocker les ID des mentions
  String _vipAudioBuffer = "";

  // State pour l'UI et les fonctionnalités
  // REMOVED: bool _isCommentEnabled = true; // Plus besoin car plus de section commentaire
  double _manualProgress = 50.0; // Initialisé à 50
  // REMOVED: bool _isManualProgressActive = false; // Plus pertinent
  bool _isEditingManualNote =
      false; // Indique si le slider de note manuelle est actuellement affiché
  bool _manualNoteSelected =
      false; // Indique si une note manuelle a été explicitement choisie (via slider)

  // Reconnaissance vocale
  late stt.SpeechToText _speech;
  bool _isListening = false;
  bool _isVipProcessing = false;

  // Texte masqué (fonctionnalité avancée)
  final List<Map<String, dynamic>> _hiddenTextDetails = [];
  List<String> _selectedFriendIds = [];

  // Outils
  final ImagePicker _picker = ImagePicker();

  final List<Map<String, dynamic>> _emojis = [
    // Les 4 de la ligne principale (Gratuits)
    {'emoji': '😊', 'comment': 'Content', 'note': '80', 'isVip': false},
    {'emoji': '😌', 'comment': 'Détendu', 'note': '70', 'isVip': false},
    {'emoji': '😁', 'comment': 'Heureux', 'note': '85', 'isVip': false},
    {'emoji': '😐', 'comment': 'Neutre', 'note': '50', 'isVip': false},
    
    // Les 2 nouveaux gratuits qui apparaîtront au début du popup "..."
    {'emoji': '😎', 'comment': 'Cool', 'note': '80', 'isVip': false},
    {'emoji': '😴', 'comment': 'Fatigué', 'note': '40', 'isVip': false},
    
    // Le reste est Premium (VIP)
    {'emoji': '😢', 'comment': 'Triste', 'note': '20', 'isVip': true},
    {'emoji': '😡', 'comment': 'Fâché', 'note': '10', 'isVip': true},
    {'emoji': '😱', 'comment': 'Surpris', 'note': '60', 'isVip': true},
    {'emoji': '🤩', 'comment': 'Wow', 'note': '95', 'isVip': true},
    {'emoji': '🥳', 'comment': 'Festif', 'note': '90', 'isVip': true},
    {'emoji': '🫠', 'comment': 'Mou', 'note': '50', 'isVip': true},
  ];

  // Variable pour le bouton "Poster en tant que souvenir"
  bool _postAsSouvenir = false;

  // Pour la mention d'amis
  List<Map<String, dynamic>> _allFriends = [];
  List<Map<String, dynamic>> _filteredFriends = [];
  OverlayEntry? _overlayEntry;
  String _currentMentionQuery = '';
  // REMOVED: final TextEditingController _commentController = TextEditingController(); // Plus utilisé
  // REMOVED: final FocusNode _commentFocusNode = FocusNode(); // Plus utilisé

  // Pour la republication
  final bool _isRepublishing;
  final JourneeModel? _originalJourneeToRepublish;

  // REMOVED: bool _showMentionSuggestions = false; // Simplifié, géré par l'overlay
  bool _hasHiddenText = false;
  int _previousTextLength = 0;

  // NOUVEAU : Variable d'état pour le statut VIP
  bool _isVip = false;
  String?
  _selectedCardColor; // Couleur locale de la carte (null = suivre le global)

  // CONSTRUCTEUR
  _JourneePageState({JourneeModel? originalJourneeToRepublish})
    : _isRepublishing = originalJourneeToRepublish != null,
      _originalJourneeToRepublish = originalJourneeToRepublish;

  @override
  void initState() {
    super.initState();
    _speech = stt.SpeechToText();
    _loadFriends();
    _checkVipStatus();

    _previousSelection = _controller.selection;

    // Seul le contrôleur Quill est écouté maintenant
    _controller.addListener(_handleControllerChanges);

    if (widget.journeeToEdit != null) {
      _loadJourneeForEditing();
    } else if (_isRepublishing) {
      _loadJourneeForRepublishing();
    } else {
      // On charge l'état par défaut enregistré lors d'une nouvelle création
      _loadDefaultPublicState();
    }
  }

  // --- NOUVELLES METHODES DE SAUVEGARDE ---
  Future<void> _loadDefaultPublicState() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() {
        _estPublic = prefs.getBool('defaultVisibilityPublic') ?? false;
      });
    }
  }

  @override
  void dispose() {
    _speech.stop();
    _controller.removeListener(_handleControllerChanges);
    _controller.dispose();
    _focusNode.dispose();
    _removeOverlay();
    super.dispose();
  }

  // --- MÉTHODES DE CHARGEMENT ---

  // NOUVEAU : Méthode pour vérifier le statut VIP
  Future<void> _checkVipStatus() async {
    auth.User? currentUser = auth.FirebaseAuth.instance.currentUser;
    if (currentUser != null) {
      final subData = await getUserSubscriptionData();
      if (mounted) {
        setState(() {
          _isVip = subData['isVip'] ?? false;
        });
      }
    }
  }

  void _loadJourneeForRepublishing() {
    final originalJournee = _originalJourneeToRepublish!;

    String mainContent =
        originalJournee.texte1 ?? originalJournee.commentaire ?? '\n';
    if (mainContent.trim().isEmpty) {
      mainContent = '\n';
    }
    if (!mainContent.endsWith('\n')) {
      mainContent += '\n';
    }

    _controller.document = quill.Document.fromJson([
      {'insert': mainContent},
    ]);

    setState(() {
      _estPublic = originalJournee.estPublic;
      _note = null;
      _selectedEmoji = originalJournee.emoji;
      _displayMedia.addAll(originalJournee.photoUrls.map((u) => MediaItem(url: u, isVideo: false)));
      _displayMedia.addAll(originalJournee.videoUrls.map((u) => MediaItem(url: u, isVideo: true)));
      _selectedCardColor = originalJournee.cardColor;
      // REMOVED: _isCommentEnabled = true; // Plus besoin de ce flag
    });
  }

  void _loadJourneeForEditing() {
    final journee = widget.journeeToEdit!;

    // Si la journée originale avait un commentaire, on le met dans le texte principal pour l'édition
    String contentToEdit = journee.texte1 ?? journee.commentaire ?? '';
    if (!contentToEdit.endsWith('\n')) {
      contentToEdit += '\n';
    }
    _controller.document = quill.Document.fromJson([
      {'insert': contentToEdit},
    ]);

    setState(() {
      _estPublic = journee.estPublic;
      _selectedEmoji = journee.emoji;
      _selectedCardColor = journee.cardColor;
      // REMOVED: _commentaire et _isCommentEnabled ne sont plus gérés ici.

      if (journee.note != null) {
        _note = journee.note;
        _manualProgress = _note!.toDouble();
        _manualNoteSelected = true;
      }
      _displayMedia.addAll(journee.photoUrls.map((u) => MediaItem(url: u, isVideo: false)));
      _displayMedia.addAll(journee.videoUrls.map((u) => MediaItem(url: u, isVideo: true)));
      _mentionedUserIds = List<String>.from(journee.mentionedUserIds);

      if (journee.hiddenTextFriends != null &&
          journee.hiddenTextFriends!.isNotEmpty) {
        _selectedFriendIds = List<String>.from(journee.hiddenTextFriends!);
        _hasHiddenText = _selectedFriendIds.isNotEmpty;
      }

      // Restaurer les détails de masquage par segment
      if (journee.hiddenTextDetails != null &&
          journee.hiddenTextDetails!.isNotEmpty) {
        _hiddenTextDetails.clear();
        _hiddenTextDetails.addAll(
          journee.hiddenTextDetails!.map(
            (d) => {
              'text': d['text'] as String? ?? '',
              'friendIds': List<String>.from(d['friendIds'] as List? ?? []),
            },
          ),
        );
        _hasHiddenText = true;
      }
    });

    final currentUid = auth.FirebaseAuth.instance.currentUser?.uid;
    if (journee.id != null && currentUid != null) {
      FirebaseFirestore.instance
          .collection('users')
          .doc(currentUid)
          .collection('private_journees')
          .doc(journee.id)
          .get()
          .then((snap) {
        if (snap.exists && mounted) {
          final privateText = snap.data()?['texteOriginal'] as String?;
          if (privateText != null && privateText.isNotEmpty) {
            final c = privateText.endsWith('\n') ? privateText : '$privateText\n';
            _controller.document = quill.Document.fromJson([{'insert': c}]);
          }
          final details = snap.data()?['hiddenTextDetails'] as List?;
          if (details != null && mounted) {
            setState(() {
              _hiddenTextDetails.clear();
              _hiddenTextDetails.addAll(
                details.map((d) => {
                  'text': d['text'] as String? ?? '',
                  'friendIds': List<String>.from(d['friendIds'] as List? ?? []),
                }),
              );
              _hasHiddenText = _hiddenTextDetails.isNotEmpty;
            });
          }
          _applyHiddenTextHighlights();
        }
      }).catchError((_) {});
    }

    // Ré-appliquer le surlignage jaune après que le document soit construit
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _applyHiddenTextHighlights();
    });
  }

  void _applyHiddenTextHighlights() {
    if (!mounted) return;
    final fullText = _controller.document.toPlainText();
    for (final detail in _hiddenTextDetails) {
      final text = detail['text'] as String? ?? '';
      if (text.isEmpty) continue;
      final idx = fullText.indexOf(text);
      if (idx >= 0) {
        _controller.formatText(
          idx,
          text.length,
          quill.Attribute.fromKeyValue('background', '#FFFF00'),
        );
        _controller.formatText(
          idx,
          text.length,
          quill.Attribute.fromKeyValue('color', '#000000'),
        );
      }
    }
  }

  // METHODE DE SELECTION DE COULEUR
  void _showColorPickerDialog() {
    final colors = {
      'bleu': Colors.blue, 
      'vert': Colors.green, 
      'rouge': Colors.red,
      'orange': Colors.orange, 
      'jaune': Colors.yellow, 
      'violet': Colors.purple, 
      'rose': Colors.pink, 
      'blanc': Colors.grey.shade300,
    };
    final premiumColors = {'orange', 'jaune', 'violet', 'rose', 'blanc'};

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(AppLocalizations.of(context)?.postColorDialogTitle ?? 'Couleur de cette publication'),
        content: Wrap(
          spacing: 12, 
          runSpacing: 12,
          children: colors.keys.map((String key) {
            final isPremium = premiumColors.contains(key);
            return GestureDetector(
              onTap: () {
                if (isPremium && !_isVip) {
                  showVipPromotionPopup(
                    context,
                    AppLocalizations.of(context)?.premiumColorsFeature ?? 'Couleurs Premium',
                  );
                } else {
                  setState(() => _selectedCardColor = key);
                  Navigator.pop(context);
                }
              },
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: 45, 
                    height: 45,
                    decoration: BoxDecoration(
                      color: colors[key],
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: _selectedCardColor == key ? Colors.black : Colors.transparent,
                        width: 2,
                      ),
                    ),
                  ),
                  if (isPremium)
                    const Icon(
                      Icons.star, 
                      color: Colors.white, 
                      size: 16,
                    ),
                  if (isPremium && !_isVip)
                    Positioned(
                      right: 2,
                      bottom: 2,
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.55),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.lock,
                          color: Colors.white,
                          size: 9,
                        ),
                      ),
                    ),
                ],
              ),
            );
          }).toList(),
        ),
        actions: [
          TextButton(
            onPressed: () {
              setState(() => _selectedCardColor = null);
              Navigator.pop(context);
            },
            child: Text(AppLocalizations.of(context)?.postColorFollowGlobal ?? "Suivre le paramètre global"),
          ),
        ],
      ),
    );
  }

 // --- POPUP : AFFICHE TOUS LES EMOJIS (GRATUITS + PREMIUM AVEC CADENAS) ---
 void _showAllEmojisPopup() {
    // skip(4) permet de ne pas réafficher les 4 emojis qui sont déjà sur la ligne principale
    final remainingEmojis = _emojis.skip(4).toList();

    showDialog(
      context: context,
      builder: (context) {
        final isDarkMode = Theme.of(context).brightness == Brightness.dark;
        return AlertDialog(
          backgroundColor: isDarkMode ? const Color(0xFF1E1E1E) : Colors.white,
          title: Text(AppLocalizations.of(context)?.moreEmojisDialogTitle ?? "Plus d'emojis"),
          content: SizedBox(
            width: double.maxFinite,
            child: GridView.builder(
              shrinkWrap: true,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 4,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
              ),
              itemCount: remainingEmojis.length,
              itemBuilder: (context, index) {
                final emojiData = remainingEmojis[index];
                final emoji = emojiData['emoji'] as String;
                final isVipEmoji = emojiData['isVip'] == true;
                final isSelected = _selectedEmoji == emoji;

                return GestureDetector(
                  onTap: () {
                    if (isVipEmoji && !_isVip) {
                      showVipPromotionPopup(
                        context,
                        AppLocalizations.of(context)?.premiumEmojisFeature ?? 'Emojis Premium',
                      );
                    } else {
                      setState(() => _selectedEmoji = isSelected ? null : emoji);
                      Navigator.pop(context);
                    }
                  },
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.2)
                              : Colors.transparent,
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          emoji,
                          style: TextStyle(
                            fontSize: 28,
                            // Effet visuel pour les emojis verrouillés
                            color: isVipEmoji && !_isVip ? Colors.grey.withOpacity(0.5) : null,
                          ),
                        ),
                      ),
                      // Affichage du cadenas uniquement pour les VIP
                      if (isVipEmoji && !_isVip)
                        Positioned(
                          right: 0,
                          bottom: 0,
                          child: Container(
                            padding: const EdgeInsets.all(2),
                            decoration: const BoxDecoration(
                              color: Colors.black54, 
                              shape: BoxShape.circle
                            ),
                            child: const Icon(Icons.lock, color: Colors.white, size: 10),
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
              onPressed: () => Navigator.pop(context),
              child: Text(AppLocalizations.of(context)?.closeBtn ?? 'Fermer'),
            ),
          ],
        );
      },
    );
  }

    // Ajoutez cette méthode pour compter précisément le nombre de mots
  int _countWords(String text) {
    if (text.trim().isEmpty) return 0;
    return text.trim().split(RegExp(r'\s+')).length;
  }

  // --- COMPOSANT DE BASE (FORCE UNE SEULE LIGNE DE 4 EMOJIS + "...") ---
 
  // --- MÉTHODES POUR LES FONCTIONNALITÉS ---

  Future<void> _pickMedia() async {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: Icon(Icons.photo_library, color: Theme.of(ctx).colorScheme.primary),
              title: Text(AppLocalizations.of(context)?.addPhotosOption ?? 'Ajouter des photos'),
              onTap: () async {
                Navigator.pop(ctx);
                try {
                  final List<XFile> images = await _picker.pickMultiImage(imageQuality: 85);
                  if (images.isNotEmpty && mounted) {
                    setState(() {
                      _displayMedia.addAll(images.map((f) => MediaItem(file: f, isVideo: false)));
                    });
                  }
                } catch (e) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text("${AppLocalizations.of(context)?.photosSelectError ?? "Erreur sélection photos :"} $e")),
                    );
                  }
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.video_library, color: Colors.deepPurple),
              title: Text(AppLocalizations.of(context)?.addVideoOption ?? 'Ajouter une vidéo (max 40 Mo, 60s max)'),
              onTap: () async {
                Navigator.pop(ctx);
                try {
                  final XFile? video = await _picker.pickVideo(
                    source: ImageSource.gallery,
                    maxDuration: const Duration(seconds: 60),
                  );
                  if (video != null) {
                    final int fileSizeBytes = await video.length();
                    if (fileSizeBytes > 40 * 1024 * 1024) {
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(AppLocalizations.of(context)?.videoTooLargeError ?? "La vidéo est trop volumineuse (max 40 Mo)."),
                            backgroundColor: Colors.red,
                          ),
                        );
                      }
                      return;
                    }
                    final duration = await getVideoDuration(video);
                    if (duration != null && duration.inSeconds > 60) {
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text("${AppLocalizations.of(context)?.videoTooLongError ?? 'La vidéo dépasse la durée maximale autorisée de 60 secondes'} (${duration.inSeconds}s)."),
                            backgroundColor: Colors.red,
                          ),
                        );
                      }
                      return;
                    }
                    if (!mounted) return;
                    setState(() {
                      _displayMedia.add(MediaItem(file: video, isVideo: true));
                    });
                  }
                } catch (e) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text("${AppLocalizations.of(context)?.videoSelectError ?? "Erreur sélection vidéo :"} $e")),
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

  Future<void> _pickImages() => _pickMedia();

  void _removeMedia(int index) {
    setState(() => _displayMedia.removeAt(index));
  }

  void _removeImage(int index) => _removeMedia(index);

  Future<void> _toggleListening() async {
  // 1. Vérifier le statut VIP
  final subData = await getUserSubscriptionData();
  if (!mounted) return;
  final bool isVip = subData['isVip'] ?? false;

  // 2. Demander la permission micro
  var status = await Permission.microphone.request();
  if (!mounted) return;
  if (!status.isGranted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context)?.micPermissionDenied ?? "Permission microphone refusée")),
    );
    return;
  }

  // 3. Initialiser SpeechToText
  bool available = await _speech.initialize(
    onStatus: (val) {
      if (val == 'done' || val == 'notListening') {
        if (mounted) {
          setState(() => _isListening = false);
          if (isVip && _vipAudioBuffer.isNotEmpty) {
            final textToProcess = _vipAudioBuffer;
            _vipAudioBuffer = "";
            _processVipTextWithAI(textToProcess);
          }
        }
      }
    },
    onError: (errorNotification) {
      if (mounted) {
        setState(() => _isListening = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${AppLocalizations.of(context)?.voiceSpeechError ?? "Erreur vocale :"} ${errorNotification.errorMsg}')),
        );
      }
    },
  );
  if (!mounted) return;

  if (!available) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context)?.speechNotAvailable ?? 'Reconnaissance vocale indisponible')),
    );
    return;
  }

  // --- MODE STANDARD (Non-VIP) ---
  if (!isVip) {
    if (_isListening) {
      setState(() => _isListening = false);
      await _speech.stop();
      return;
    }

    setState(() => _isListening = true);
    _speech.listen(
      onResult: (result) {
        if (!mounted || !result.finalResult) return;
        final words = result.recognizedWords.trim();
        if (words.isEmpty) return;

        final plainText = _controller.document.toPlainText();
        final maxOffset = plainText.isNotEmpty ? plainText.length - 1 : 0;
        final selection = _controller.selection;
        final start = selection.isValid ? selection.start.clamp(0, maxOffset) : maxOffset;
        final end = selection.isValid ? selection.end.clamp(start, maxOffset) : start;

        final plainBefore = start > 0 ? plainText.substring(0, start) : '';
        final needsSpace = plainBefore.isNotEmpty && !plainBefore.endsWith(' ') && !plainBefore.endsWith('\n');
        final textToInsert = needsSpace ? ' $words' : words;

        final lengthToReplace = end - start;
        _controller.document.replace(start, lengthToReplace, textToInsert);
        _controller.updateSelection(
          TextSelection.collapsed(offset: start + textToInsert.length),
          quill.ChangeSource.local,
        );
      },
      localeId: 'fr_FR',
    );
    return;
  }

  // --- MODE PREMIUM (VIP) ---
  
  // Si on est déjà en train d'écouter en mode VIP, on arrête tout et on traite
  if (_isListening) {
    setState(() => _isListening = false);
    await _speech.stop();
    
    if (mounted && _vipAudioBuffer.isNotEmpty) {
      final textToProcess = _vipAudioBuffer;
      _vipAudioBuffer = ""; // Reset buffer
      _processVipTextWithAI(textToProcess);
    }
    return;
  }

  // Démarrer l'écoute VIP sans popup bloquant
  setState(() {
    _isListening = true;
    _vipAudioBuffer = "";
  });

  // Lancer l'écoute en arrière-plan
  _speech.listen(
    onResult: (result) {
      if (!mounted) return;
      // On accumule uniquement les résultats finaux dans le buffer VIP
      if (result.finalResult) {
        final words = result.recognizedWords.trim();
        if (words.isEmpty) return;
        if (_vipAudioBuffer.isNotEmpty && !_vipAudioBuffer.endsWith(' ')) {
          _vipAudioBuffer += " ";
        }
        _vipAudioBuffer += words;
      }
    },
    localeId: 'fr_FR',
  );
}

// Méthode pour envoyer le texte à l'IA et l'insérer
Future<void> _processVipTextWithAI(String rawText) async {
  if (rawText.trim().isEmpty) return;

  setState(() => _isVipProcessing = true);

  try {
    final correctedTextRaw = await AiService.generateCompletion(
      maxTokens: 500,
      messages: [
        {
          'role': 'system',
          'content':
              'Tu es un assistant éditorial expert. Ta tâche est de reformuler le texte fourni par l\'utilisateur pour le rendre fluide, naturel et grammaticalement correct. Corrige les hésitations, les répétitions et les bugs de syntaxe typiques de la dictée vocale. Ne change pas le sens. Réponds UNIQUEMENT avec le texte corrigé, sans commentaire.',
        },
        {
          'role': 'user',
          'content': rawText,
        },
      ],
    );

    String correctedText = correctedTextRaw.trim();
    // Nettoyer les éventuels guillemets ou balises markdown si l'IA en met
    correctedText = correctedText.replaceAll(RegExp(r'^"|"$'), '').trim();

    // Insérer au niveau du curseur
    if (mounted && correctedText.isNotEmpty) {
      final plainText = _controller.document.toPlainText();
      final maxOffset = plainText.isNotEmpty ? plainText.length - 1 : 0;
      final selection = _controller.selection;
      final start = selection.isValid ? selection.start.clamp(0, maxOffset) : maxOffset;
      final end = selection.isValid ? selection.end.clamp(start, maxOffset) : start;
      final lengthToReplace = end - start;
      
      _controller.document.replace(start, lengthToReplace, correctedText);
      
      _controller.updateSelection(
        TextSelection.collapsed(offset: start + correctedText.length),
        quill.ChangeSource.local,
      );
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)?.textEnhancedByAI ?? "Texte amélioré par l'IA ✨"), backgroundColor: Colors.green),
      );
    }
  } catch (e) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("${AppLocalizations.of(context)?.textEnhanceError ?? "Erreur lors de l'amélioration IA :"} $e"), backgroundColor: Colors.red),
      );
    }
  } finally {
    if (mounted) setState(() => _isVipProcessing = false);
  }
}

  Future<void> _analyserEtEnregistrer(bool avecNoteIA) async {
    final currentText = _controller.document.toPlainText().trim();
    final int wordCount = _countWords(currentText);

    if (wordCount < 10) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context)?.writeMin10WordsToAnalyze ?? 'Veuillez écrire au moins 10 mots pour analyser la journée.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    // 🛡️ ANTI-DOUBLE APPEL
    if (_isAiCallInProgress) return;
    _isAiCallInProgress = true;
    setState(() => _isLoading = true);

    try {
      final prefs = await SharedPreferences.getInstance();
      final iaPreference = prefs.getString('iaPreference') ?? 'ressenti';
      final consigneNote = iaPreference == 'ressenti'
          ? "Attribue une note de 0 à 100 basée sur le ressenti émotionnel."
          : "Attribue une note de 0 à 100 basée sur la qualité de la journée.";

      final prompt = '''
Tu es un assistant expert pour un journal intime personnel.
Analyse ce texte de journée :
"$currentText"

Consignes :
1. $consigneNote
2. Extrais exactement 5 mots-clés représentatifs.
3. Fais un résumé court et chaleureux en 2 phrases max pour en faire un souvenir.
4. Extrais les passages biographiques marquants avec un thème large en un mot (famille, travail, amis, amour, santé, loisirs, etc.) et un sous-thème précis (ex: "Dispute avec un ami", "Succès au travail").

RÉPONDS STRICTEMENT AU FORMAT JSON SUIVANT, SANS AUCUN TEXTE AUTOUR :
{
  "note": 75,
  "mots_cles": ["mot1", "mot2", "mot3", "mot4", "mot5"],
  "resume_souvenir": "Deux phrases courtes résumant le moment.",
  "extraits": [
    {
      "theme": "travail",
      "sous_theme": "Succès de la réunion",
      "extrait": "phrase exacte tirée du texte"
    }
  ]
}
''';

      try {
        final rawResponse = await AiService.generateCompletion(
          actionType: 'analyse_complete_journee',
          maxTokens: 1800,
          temperature: 0.3,
          messages: [{'role': 'user', 'content': prompt}],
        );

        String cleanJson = rawResponse
            .replaceAll(RegExp(r'^```(?:json)?\s*', multiLine: true), '')
            .replaceAll(RegExp(r'\s*```$', multiLine: true), '')
            .trim();

        final match = RegExp(r'\{[\s\S]*\}').firstMatch(cleanJson);
        if (match != null) {
          cleanJson = match.group(0)!;
        }

        final Map<String, dynamic> parsed = jsonDecode(cleanJson);

        // 1. Récupération de la note (tolérant aux int, double ou String "75/100")
        if (avecNoteIA && parsed['note'] != null) {
          final parsedNum = parsed['note'] is num
              ? parsed['note'] as num
              : num.tryParse(parsed['note'].toString().split('/').first.trim());
          if (parsedNum != null) {
            _note = parsedNum.round().clamp(0, 100);
            _manualNoteSelected = false;
          }
        } else if (!avecNoteIA) {
          _note = null;
        }

        // 2. Récupération des mots-clés
        if (parsed['mots_cles'] is List) {
          _motsCles = List<String>.from(parsed['mots_cles']).take(5).toList();
        }

        // 3. Récupération du résumé souvenir
        if (parsed['resume_souvenir'] is String) {
          _cachedSouvenirSummary = parsed['resume_souvenir'];
        }

        // 4. Enregistrement direct des extraits biographiques (uniquement à la création pour éviter les doublons)
        if (widget.journeeToEdit == null) {
          final List extraits = parsed['extraits'] as List? ?? [];
          if (extraits.isNotEmpty) {
            await _dispatchExtraitsBiographiques(extraits, currentText);
          }
        }
      } catch (aiErr) {
        debugPrint('[IA_UNIQUE] Erreur parsing/IA non bloquante : $aiErr');
      }

      // 5. Enregistrement final dans Firestore (toujours exécuté même si l'IA a échoué)
      await _enregistrerJournee();
    } catch (e) {
      debugPrint('[IA_UNIQUE] Erreur : $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${AppLocalizations.of(context)?.analysisOrSaveError ?? "Erreur lors de l\'analyse ou l\'enregistrement :"} $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      _isAiCallInProgress = false;
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _enregistrerJournee() async {
    auth.User? currentUser = auth.FirebaseAuth.instance.currentUser;
    if (currentUser == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context)?.mustBeLoggedIn ?? 'Vous devez être connecté')));
      return;
    }

    final textePrincipal = _controller.document.toPlainText().trim();

    // Calcul du texte masqué (parties cachées remplacées par des *)
    String maskedText = textePrincipal;
    for (var detail in _hiddenTextDetails) {
      // trim() pour ignorer les \n de fin que Quill ajoute à la sélection
      final hiddenText = (detail['text'] as String? ?? '').trim();
      if (hiddenText.isNotEmpty) {
        if (maskedText.contains(hiddenText)) {
          maskedText = maskedText.replaceFirst(
            hiddenText,
            '*' * hiddenText.length,
          );
        } else {
          // Fallback: normaliser les espaces/sauts de ligne pour la comparaison
          final hiddenNorm = hiddenText.replaceAll(RegExp(r'\s+'), ' ');
          final maskedNorm = maskedText.replaceAll(RegExp(r'\s+'), ' ');
          if (maskedNorm.contains(hiddenNorm)) {
            maskedText = maskedNorm.replaceFirst(
              hiddenNorm,
              '*' * hiddenNorm.length,
            );
          }
        }
      }
    }
    final String? texte1Masked =
        _hiddenTextDetails.isNotEmpty ? maskedText : null;
    // Condition d'enregistrement générale
    if (textePrincipal.isEmpty &&
        _displayMedia.isEmpty &&
        _selectedEmoji == null &&
        !_manualNoteSelected) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context)?.writeSomethingPrompt ??
            'Veuillez écrire quelque chose, ajouter une image, une vidéo, un emoji ou une note manuelle.',
          ),
        ),
      );
      return;
    }

    if (!_isLoading) setState(() => _isLoading = true);

    try {
      final userId = currentUser.uid;
      List<String> uploadedPhotoUrls = [];
      List<String> uploadedVideoUrls = [];

      for (final media in _displayMedia) {
        if (media.file != null) {
          final file = media.file!;
          final rawExt = p.extension(file.name).replaceAll('.', '').toLowerCase();
          final ext = rawExt.isNotEmpty ? rawExt : 'jpeg';
          final isVid = media.isVideo;
          final folder = isVid ? 'videos' : 'photos';
          final mimeType = isVid ? 'video/mp4' : 'image/$ext';

          final fileName = '$userId/$folder/${DateTime.now().millisecondsSinceEpoch}_${p.basename(file.name)}';
          final fileBytes = await file.readAsBytes();

          final ref = FirebaseStorage.instance.ref().child(folder).child(fileName);
          final uploadTask = ref.putData(fileBytes, SettableMetadata(contentType: mimeType));
          final snapshot = await uploadTask;
          final downloadUrl = await snapshot.ref.getDownloadURL();

          if (isVid) {
            uploadedVideoUrls.add(downloadUrl);
          } else {
            uploadedPhotoUrls.add(downloadUrl);
          }
        } else if (media.url != null) {
          if (media.isVideo) {
            uploadedVideoUrls.add(media.url!);
          } else {
            uploadedPhotoUrls.add(media.url!);
          }
        }
      }

      DocumentSnapshot userDoc =
          await FirebaseFirestore.instance
              .collection('users')
              .doc(currentUser.uid)
              .get();

      final userData = userDoc.data() as Map<String, dynamic>? ?? {};
      final int qualiteDeVieActuelle = userData['qualiteDeVieActuelle'] ?? 50;
      final String? userCountry = userData['country'];

      int noteFinale;
      if (_manualNoteSelected) {
        noteFinale = _manualProgress.round();
      } else {
        noteFinale = _note ?? 50;
      }

      int nouvelleQualiteDeVie =
          ((qualiteDeVieActuelle + noteFinale) / 2).round();

      // SÉCURITÉ : Pour un post public avec du texte masqué, le document partagé 'journees' ne doit JAMAIS
      // contenir le texte confidentiel en clair. Seule la version masquée avec * y est stockée.
      final String? textToStore = (_estPublic && texte1Masked != null)
          ? texte1Masked
          : (textePrincipal.isNotEmpty ? textePrincipal : null);

      // Prune deleted @mentions before saving
      if (_mentionedUserIds.isNotEmpty && _allFriends.isNotEmpty) {
        _mentionedUserIds.removeWhere((id) {
          final friend = _allFriends.cast<Map<String, dynamic>>().firstWhere(
            (f) => f['id'] == id,
            orElse: () => <String, dynamic>{},
          );
          final uname = friend['username'] as String? ?? '';
          return uname.isNotEmpty && !textePrincipal.contains('@$uname');
        });
      }

      Map<String, dynamic> journeeData = {
        'texte': textToStore,
        'texte1': textToStore,
        'texte1Masked': texte1Masked,
        'hasMaskedText': _hiddenTextDetails.isNotEmpty,
        // SÉCURITÉ : ne jamais écrire le texte confidentiel en clair dans le document partagé `journees`
        'hiddenTextDetails': null,
        'estPublic': _estPublic,

        // 👇 LA CORRECTION EST ICI 👇
        'date':
            widget.journeeToEdit != null
                ? Timestamp.fromDate(widget.journeeToEdit!.date)
                : Timestamp.now(),

        // 👆 FIN DE LA CORRECTION 👆
        'userId': currentUser.uid,
        'emoji': _selectedEmoji,
        'commentaire':
            null, // REMOVED: Commentaire n'est plus un champ distinct de la UI
        'note': noteFinale,
        'motsCles': _motsCles,
        'photoUrls': uploadedPhotoUrls,
        'videoUrls': uploadedVideoUrls,
        'cardColor': _selectedCardColor,
        'hiddenTextFriends':
            _selectedFriendIds.isNotEmpty ? _selectedFriendIds : null,
        'mentionedUserIds': _mentionedUserIds,
        'isRepost': _isRepublishing,
        'repostedFromUserId':
            _isRepublishing ? _originalJourneeToRepublish!.userId : null,
        'repostedFromUserName':
            _isRepublishing
                ? await _getUsernameById(_originalJourneeToRepublish!.userId!)
                : null,
      };

      if (userCountry != null && userCountry.isNotEmpty) {
        journeeData['userCountry'] = userCountry;
      }

      String? journeeId;
      if (widget.journeeToEdit != null) {
        journeeId = widget.journeeToEdit!.id;
        await FirebaseFirestore.instance
            .collection('journees')
            .doc(journeeId)
            .update(journeeData);
      } else {
        DocumentReference docRef = await FirebaseFirestore.instance
            .collection('journees')
            .add(journeeData);
        journeeId = docRef.id;
      }

      if (_hiddenTextDetails.isNotEmpty && journeeId != null) {
        // Sauvegarde sécurisée du texte original complet STRICTEMENT dans le profil privé de l'auteur
        await FirebaseFirestore.instance
            .collection('users')
            .doc(userId)
            .collection('private_journees')
            .doc(journeeId)
            .set({
          'texteOriginal': textePrincipal,
          'hiddenTextDetails': _hiddenTextDetails
              .map(
                (d) => {
                  'text': d['text'],
                  'friendIds': List<String>.from(
                    d['friendIds'] as List? ?? [],
                  ),
                },
              )
              .toList(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      } else if (widget.journeeToEdit != null && journeeId != null) {
        // Supprimer l'ancien document privé si tout texte masqué a été retiré lors de l'édition
        try {
          await FirebaseFirestore.instance
              .collection('users')
              .doc(userId)
              .collection('private_journees')
              .doc(journeeId)
              .delete();
        } catch (_) {}
      }

      if (_mentionedUserIds.isNotEmpty) {
        final currentUserDoc =
            await FirebaseFirestore.instance
                .collection('users')
                .doc(currentUser.uid)
                .get();
        final myUsername = currentUserDoc.data()?['username'] ?? 'Un ami';

        for (String mentionedId in _mentionedUserIds) {
          await NotificationService.notifyMention(mentionedId, myUsername);
        }
      }

      // Notifier les amis si la publication est publique et qu'il s'agit d'une nouvelle journée
      if (_estPublic && widget.journeeToEdit == null && !_isRepublishing) {
        final currentUserDoc =
            await FirebaseFirestore.instance
                .collection('users')
                .doc(currentUser.uid)
                .get();
        final myUsername = currentUserDoc.data()?['username'] ?? 'Un ami';
        NotificationService.notifyFriendsOfNewPost(myUsername);
      }

      final bool canActuallyPostAsSouvenir =
          _postAsSouvenir &&
          _isVip &&
          (_countWords(textePrincipal) >= 10 || _displayMedia.isNotEmpty);

      if (canActuallyPostAsSouvenir) {
        // ✅ On utilise le résumé déjà calculé par l'appel unique, SANS réappeler l'IA !
        final souvenirTexte = (_cachedSouvenirSummary != null && _cachedSouvenirSummary!.isNotEmpty)
            ? _cachedSouvenirSummary!
            : textePrincipal;

        await FirebaseFirestore.instance.collection('souvenirs').add({
          'userId': currentUser.uid,
          'journeeId': journeeId,
          'date': Timestamp.now(),
          'texte': souvenirTexte,
          'photoUrls': uploadedPhotoUrls,
          'videoUrls': uploadedVideoUrls,
          'emoji': _selectedEmoji,
          'commentaire': null, // Le commentaire n'est plus un champ distinct
          'qualite': SouvenirQualite.bonheur.name,
          'noteQualite': noteFinale,
          'cardColor': _selectedCardColor,
          'estPublic': _estPublic,
          'isRepost': _isRepublishing,
          'repostedFromUserId':
              _isRepublishing ? _originalJourneeToRepublish!.userId : null,
        });
      }

      if (widget.journeeToEdit == null) {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(currentUser.uid)
            .update({'qualiteDeVieActuelle': nouvelleQualiteDeVie});
      }

      // Suppression de l'appel IA en cascade _classifierExtraitsParThemes :
      // Déjà traité en amont sans surcoût par _dispatchExtraitsBiographiques !

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context)?.daySavedSuccess ?? 'Journée enregistrée !'),
            backgroundColor: Theme.of(context).colorScheme.primary,
          ),
        );
        if (Navigator.canPop(context)) {
          Navigator.pop(context, true);
        } else {
          Navigator.pushAndRemoveUntil(
            context,
            MaterialPageRoute(builder: (context) => const HomeBarrePage()),
            (route) => false,
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${AppLocalizations.of(context)?.saveError ?? "Erreur lors de l\'enregistrement :"} $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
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

  Future<void> _dispatchExtraitsBiographiques(List extraits, String texteOriginal) async {
    final currentUser = auth.FirebaseAuth.instance.currentUser;
    if (currentUser == null) return;

    final db = FirebaseFirestore.instance;
    final dateEvent = widget.journeeToEdit?.date ?? DateTime.now();

    for (final item in extraits) {
      if (item is! Map) continue;
      final theme = (item['theme']?.toString() ?? 'divers').trim();
      final sousTheme = (item['sous_theme']?.toString() ?? 'général').trim();
      final passage = (item['extrait']?.toString() ?? '').trim();

      if (passage.isEmpty) continue;

      final themeId = normaliserId(theme);
      final sousThemeId = normaliserId(sousTheme);

      // 1. Sauvegarde dans 'themes_biographiques' (pour l'Autobiographie)
      final themeRef = db
          .collection('users')
          .doc(currentUser.uid)
          .collection('themes_biographiques')
          .doc(themeId);

      await themeRef.set({'nom': theme, 'createdAt': Timestamp.now()}, SetOptions(merge: true));

      final sousThemeRef = themeRef.collection('sous_themes').doc(sousThemeId);
      await sousThemeRef.set({'nom': sousTheme, 'updatedAt': Timestamp.now()}, SetOptions(merge: true));

      await sousThemeRef.collection('extraits').add({
        'texte': passage,
        'sourceType': 'journee',
        'date': Timestamp.fromDate(dateEvent),
        'lastAnalyzedAutobiographie': null,
      });

      // 2. Sauvegarde dans 'categories_elements' (pour la Qualité de vie)
      final catRef = db
          .collection('users')
          .doc(currentUser.uid)
          .collection('categories_elements')
          .doc(themeId);
      await catRef.set({'nom': theme, 'createdAt': Timestamp.now()}, SetOptions(merge: true));

      await catRef.collection('elements').add({
        'texte': passage,
        'explication': sousTheme,
        'date': Timestamp.fromDate(dateEvent),
        'isRepost': false,
        'lastAnalyzed': null,
      });
    }
  }

  Future<void> _enregistrerElementsInteressants(String texte) async {
    auth.User? currentUser = auth.FirebaseAuth.instance.currentUser;
    if (currentUser == null) return;

    print('Début de l\'analyse pour catégorisation...');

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

        Map<String, dynamic>? parsedElements;
        try {
          parsedElements = jsonDecode(elementsText);
        } catch (_) {
          try {
            final sanitized = elementsText.replaceAllMapped(
              RegExp(r'[\x00-\x1F]'),
              (m) => ' ',
            );
            parsedElements = jsonDecode(sanitized);
          } catch (e) {
            print("Erreur de parsing JSON pour les éléments intéressants: $e");
            return;
          }
        }

        if (parsedElements != null && parsedElements.containsKey('elements')) {
          List<dynamic> elements =
              parsedElements['elements'] is List
                  ? parsedElements['elements']
                  : [];
          if (elements.isEmpty) {
            print("Aucun élément intéressant identifié par l'IA.");
            return;
          }

          final categoriesSnapshot =
              await FirebaseFirestore.instance
                  .collection('users')
                  .doc(currentUser.uid)
                  .collection('categories_elements')
                  .get();

          Map<String, String> categoriesExistantes = {
            for (var doc in categoriesSnapshot.docs)
              normaliserId(doc.data()['nom'].toString()): doc.id,
          };

          int elementsTraites = 0;
          for (var element in elements) {
            String categorieNom = element['categorie'] ?? '';
            String texteElement = element['texte'] ?? '';
            if (categorieNom.isEmpty || texteElement.isEmpty) continue;

            String categorieNormalisee = normaliserId(categorieNom);
            String categorieId;

            if (categoriesExistantes.containsKey(categorieNormalisee)) {
              categorieId = categoriesExistantes[categorieNormalisee]!;
            } else {
              final newCategorieRef = FirebaseFirestore.instance
                  .collection('users')
                  .doc(currentUser.uid)
                  .collection('categories_elements')
                  .doc(categorieNormalisee);
              await newCategorieRef.set({
                'nom': categorieNom,
                'createdAt': Timestamp.now(),
              });
              categorieId = categorieNormalisee;
              categoriesExistantes[categorieNormalisee] = categorieId;
            }

            await FirebaseFirestore.instance
                .collection('users')
                .doc(currentUser.uid)
                .collection('categories_elements')
                .doc(categorieId)
                .collection('elements')
                .add({
                  'texte': texteElement,
                  'explication': element['explication'] ?? '',
                  'date': Timestamp.now(),
                  'isRepost': false,
                  'repostedFromUserId': null,
                  'repostedFromUserName': null,
                });
            elementsTraites++;
          }
          print('$elementsTraites éléments intéressants ont été enregistrés.');
        }
    } catch (e) {
      print(
        'Erreur globale lors de l\'enregistrement des éléments intéressants : $e',
      );
    }
  }

  /// Génère un résumé court (2-3 phrases max) adapté à la préférence IA de l'utilisateur.
  Future<String?> _generateSouvenirSummary(String texte) async {
    if (texte.trim().isEmpty) return null;

    SharedPreferences prefs = await SharedPreferences.getInstance();
    String iaPreference = prefs.getString('iaPreference') ?? 'ressenti';

    String instruction;
    if (iaPreference == 'ressenti') {
      instruction =
          'Reformule ce texte en un résumé très court (2 à 3 phrases maximum) en mettant l\'accent sur le ressenti émotionnel et ce qui a le plus compté dans la journée. Utilise un ton chaleureux et concis.';
    } else {
      instruction =
          'Reformule ce texte en un résumé très court (2 à 3 phrases maximum) en focalisant sur les événements et la qualité générale de la journée. Sois précis et concis.';
    }

    try {
      final content = await AiService.generateCompletion(
        maxTokens: 150,
        temperature: 0.6,
        messages: [
          {
            'role': 'system',
            'content':
                'Tu es un assistant qui résume du texte en français de manière claire et concise.',
          },
          {'role': 'user', 'content': '$instruction\n\nTexte : $texte'},
        ],
      );

      String result = content.trim();
      result = result.replaceAll(
        RegExp(r'^```(?:json)?\s*|\s*```\s*$', multiLine: false),
        '',
      );
      final sentences =
          RegExp(
            r'([^.!?]+[.!?])',
          ).allMatches(result).map((m) => m.group(0)!.trim()).toList();
      if (sentences.isEmpty) return result;
      final limited = sentences.take(3).join(' ');
      return limited;
    } catch (e) {
      print('Exception génération résumé souvenir: $e');
      return null;
    }
  }

  /// Classifie des extraits de la journée dans des thèmes/sous-thèmes biographiques sur Firebase.
  Future<void> _classifierExtraitsParThemes(
    String texte,
    String journeeId,
    DateTime dateEvent,
  ) async {
    auth.User? currentUser = auth.FirebaseAuth.instance.currentUser;
    if (currentUser == null || texte.isEmpty) return;
    debugPrint(
      '[THEME_CLASSIFY] ── Début classification journée $journeeId (${texte.length} chars) ──',
    );
    try {
      final rawContent = await AiService.generateCompletion(
        maxTokens: 2000,
        temperature: 0.1,
        messages: [
          {
            'role': 'system',
            'content':
                'Tu es un assistant expert en analyse textuelle. Tu réponds UNIQUEMENT avec du JSON valide, sans aucun texte avant ou après le JSON. Ne fournis jamais d\'explication, de commentaire ou de texte en dehors de l\'objet JSON demandé.',
          },
          {
            'role': 'user',
            'content':
                '''Analyse ce texte de journal intime et découpe-le en segments sémantiques significatifs. Pour CHAQUE segment pertinent :
- Extrais le passage exact (une phrase ou groupe de phrases cohérentes).
- Attribue un thème principal en UN seul mot (catégorie large : famille, travail, amour, santé, amis, loisirs, voyage, école, argent, spiritualité, enfance, nature, créativité, etc.).
- Crée un sous-thème court et très descriptif de 3 à 7 mots (formule émotionnelle ou contextuelle précise, exemples : "Malheur à la maternelle", "Bonheur au nouveau travail", "Dispute avec un ami proche", "Peur de l\'avenir professionnel", "Fierté après une réussite scolaire", "Deuil d\'un proche aimé", "Nouveau départ dans une ville inconnue").

RÈGLE ABSOLUE : Multiplie les extraits. Chaque émotion, événement ou contexte important = un extrait séparé avec son propre sous-thème unique. Ne regroupe pas des événements différents dans un seul extrait.

Réponds UNIQUEMENT avec ce JSON, sans aucun autre texte :
{"extraits":[{"theme":"famille","sous_theme":"Dispute avec la mère ce matin","extrait":"passage exact tiré du texte"}]}

Texte à analyser : $texte''',
          },
        ],
      );

      String raw = rawContent.trim();
      debugPrint(
        '[THEME_CLASSIFY] Réponse brute IA: ${raw.length > 200 ? raw.substring(0, 200) : raw}',
      );
      raw = raw.replaceAll(RegExp(r'^```json\s*|\s*```$'), '');
      final jsonMatch = RegExp(r'\{.*\}', dotAll: true).firstMatch(raw);
      if (jsonMatch == null) {
        debugPrint(
          '[THEME_CLASSIFY] Impossible de trouver le JSON dans la réponse',
        );
        return;
      }
      Map<String, dynamic>? parsed;
      try {
        parsed = jsonDecode(jsonMatch.group(0)!);
      } catch (_) {
        try {
          final sanitized = jsonMatch
              .group(0)!
              .replaceAllMapped(RegExp(r'[\x00-\x1F]'), (m) => ' ');
          parsed = jsonDecode(sanitized);
        } catch (e) {
          debugPrint('[THEME_CLASSIFY] Erreur parsing JSON: $e');
          return;
        }
      }
      final extraits = parsed?['extraits'] as List?;
      if (extraits == null || extraits.isEmpty) {
        debugPrint('[THEME_CLASSIFY] Aucun extrait retourné par l\'IA');
        return;
      }
      debugPrint('[THEME_CLASSIFY] ${extraits.length} extraits à enregistrer');

      final db = FirebaseFirestore.instance;
      int saved = 0;
      for (final extrait in extraits) {
        final theme = (extrait['theme'] as String? ?? '').trim();
        final sousTheme = (extrait['sous_theme'] as String? ?? '').trim();
        final texteExtrait = (extrait['extrait'] as String? ?? '').trim();
        if (theme.isEmpty || sousTheme.isEmpty || texteExtrait.isEmpty)
          continue;
        final themeId = normaliserId(theme);
        final sousThemeId = normaliserId(sousTheme);
        debugPrint(
          '[THEME_CLASSIFY] → thème="$theme" ($themeId) | sous-thème="$sousTheme" ($sousThemeId)',
        );
        final themeRef = db
            .collection('users')
            .doc(currentUser.uid)
            .collection('themes_biographiques')
            .doc(themeId);
        await themeRef.set({
          'nom': theme,
          'createdAt': Timestamp.now(),
        }, SetOptions(merge: true));
        final sousThemeRef = themeRef
            .collection('sous_themes')
            .doc(sousThemeId);
        await sousThemeRef.set({
          'nom': sousTheme,
          'updatedAt': Timestamp.now(),
        }, SetOptions(merge: true));

        final startOfDay = DateTime(
          dateEvent.year,
          dateEvent.month,
          dateEvent.day,
        );
        final endOfDay = startOfDay.add(const Duration(days: 1));

        final existingSnap =
            await sousThemeRef
                .collection('extraits')
                .where(
                  'date',
                  isGreaterThanOrEqualTo: Timestamp.fromDate(startOfDay),
                )
                .where('date', isLessThan: Timestamp.fromDate(endOfDay))
                .limit(1)
                .get();

        if (existingSnap.docs.isNotEmpty) {
          final doc = existingSnap.docs.first;
          final existingTexte = doc.get('texte') as String? ?? '';
          final mergedTexte = existingTexte + '\n' + texteExtrait;
          await doc.reference.update({
            'texte': mergedTexte,
            'lastAnalyzedAutobiographie':
                FieldValue.delete(),
            'journeeId': journeeId,
            'sourceType':
                'journee_et_souvenir',
          });
        } else {
          await sousThemeRef.collection('extraits').add({
            'texte': texteExtrait,
            'journeeId': journeeId,
            'sourceType': 'journee',
            'date': Timestamp.fromDate(dateEvent),
          });
        }
        saved++;
      }
      debugPrint(
        '[THEME_CLASSIFY] ✓ $saved extraits enregistrés dans themes_biographiques (journée)',
      );
    } catch (e) {
      debugPrint('[THEME_CLASSIFY] EXCEPTION: $e');
    }
  }

  Future<List<String>> _extraireMotsCles(String texte) async {
    try {
      final contentRaw = await AiService.generateCompletion(
        maxTokens: 150,
        temperature: 0.1,
        messages: [
          {
            'role': 'system',
            'content':
                'Tu es un assistant qui répond UNIQUEMENT avec du JSON valide. Aucun texte avant ou après le JSON.',
          },
          {
            'role': 'user',
            'content':
                'Extrais 5 mots-clés importants de ce texte. Si tu en trouves plus, choisis les 5 plus importants. Réponds UNIQUEMENT avec ce JSON : {"mots_cles":["mot1","mot2","mot3","mot4","mot5"]}\n\nTexte : $texte',
          },
        ],
      );

      String content = contentRaw
          .replaceAll(RegExp(r'[\u200B-\u200D\uFEFF\u00A0]'), '')
          .trim();

        if (content.isEmpty) {
          print('Contenu vide dans la réponse des mots-clés');
          return _extraireMotsClesLocalement(texte);
        }

        content = content.replaceAll(
          RegExp(r'^```json\s*|\s*```$', multiLine: false),
          '',
        );

        try {
          final motsClesParsed = jsonDecode(content);
          if (motsClesParsed.containsKey('mots_cles') &&
              motsClesParsed['mots_cles'] is List) {
            List<String> extracted = List<String>.from(
              motsClesParsed['mots_cles'],
            );
            if (extracted.length > 5) {
              return extracted.sublist(0, 5);
            } else if (extracted.length < 5) {
              while (extracted.length < 5) {
                extracted.add('défaut${extracted.length + 1}');
              }
            }
            return extracted;
          } else {
            print('Format de réponse invalide pour mots-clés: $content');
            return _extraireMotsClesLocalement(texte);
          }
        } catch (e) {
          print(
            'Erreur de parsing JSON pour mots-clés : $e, contenu : $content',
          );
          return _extraireMotsClesLocalement(texte);
        }
    } catch (e) {
      print('Erreur lors de l\'extraction des mots-clés : $e');
      return _extraireMotsClesLocalement(texte);
    }
  }

  /// Fallback: extract the 5 most frequent meaningful words directly from [texte].
  List<String> _extraireMotsClesLocalement(String texte) {
    const stopWords = {
      'je',
      'tu',
      'il',
      'elle',
      'nous',
      'vous',
      'ils',
      'elles',
      'me',
      'te',
      'se',
      'le',
      'la',
      'les',
      'un',
      'une',
      'des',
      'du',
      'de',
      'et',
      'ou',
      'mais',
      'donc',
      'or',
      'ni',
      'car',
      'que',
      'qui',
      'quoi',
      'dont',
      'où',
      'est',
      'sont',
      'était',
      'avec',
      'dans',
      'sur',
      'pour',
      'par',
      'en',
      'au',
      'aux',
      'ce',
      'cet',
      'cette',
      'ces',
      'mon',
      'ton',
      'son',
      'ma',
      'ta',
      'sa',
      'mes',
      'tes',
      'ses',
      'pas',
      'plus',
      'très',
      'bien',
      'tout',
      'aussi',
      'si',
      'ne',
      'ai',
      'as',
      'a',
      'our',
      'été',
      'avoir',
      'être',
    };
    final freq = <String, int>{};
    for (final word in texte.toLowerCase().split(
      RegExp(r'[^a-zàâäéèêëîïôùûüç]+'),
    )) {
      if (word.length >= 4 && !stopWords.contains(word)) {
        freq[word] = (freq[word] ?? 0) + 1;
      }
    }
    final sorted =
        freq.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final result = sorted.take(5).map((e) => e.key).toList();
    while (result.length < 5) result.add('mot${result.length + 1}');
    return result;
  }

  // --- WIDGETS DE CONSTRUCTION DE L'UI ---
  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Brightness>(
      valueListenable: appBrightnessNotifier,
      builder: (context, brightness, child) {
        final isDarkMode = brightness == Brightness.dark;

        return Theme(
          data: Theme.of(context),
          child: Scaffold(
            backgroundColor:
                isDarkMode ? const Color(0xFF121212) : Colors.grey.shade50,
            appBar: AppBar(
              title: Text(
                _isRepublishing
                    ? (AppLocalizations.of(context)?.repostDay ?? 'Republier la journée')
                    : (widget.journeeToEdit == null
                        ? (AppLocalizations.of(context)?.newDay ?? 'Nouvelle Journée')
                        : (AppLocalizations.of(context)?.editDay ?? 'Modifier la Journée')),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              backgroundColor:
                  isDarkMode ? const Color(0xFF1E1E1E) : Colors.white,
              foregroundColor: isDarkMode ? Colors.white : Colors.black,
              elevation: 1,
              centerTitle: true,
            ),
            body: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildEditorCard(isDarkMode),
                    _buildWordCounter(isDarkMode),
                    _buildVipListeningOverlay(isDarkMode),
                    const SizedBox(height: 12),
                    _buildMediaPreviews(),
                    const SizedBox(height: 16),
                    _buildActionToolbar(isDarkMode),
                    const SizedBox(height: 16),
                    _buildEmojiAndNoteCard(isDarkMode),
                    const SizedBox(height: 16),
                    _buildPostAsSouvenirSwitch(isDarkMode),
                    const SizedBox(height: 24),
                    _buildSaveButtons(),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  // Compteur de mots en direct sous l'éditeur
  Widget _buildWordCounter(bool isDarkMode) {
    final currentText = _controller.document.toPlainText().trim();
    final wordCount = _countWords(currentText);
    final hasEnough = wordCount >= 10;
    final color = hasEnough
        ? Colors.green
        : (wordCount > 0 ? Colors.orange : (isDarkMode ? Colors.white38 : Colors.grey));

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Icon(
            hasEnough ? Icons.check_circle_outline : Icons.info_outline,
            size: 14,
            color: color,
          ),
          const SizedBox(width: 4),
          Text(
            '$wordCount/10 mots requis',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  // Bandeau flottant inférieur pour la dictée vocale VIP
  Widget _buildVipListeningOverlay(bool isDarkMode) {
    if (!_isListening && !_isVipProcessing) return const SizedBox.shrink();

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: isDarkMode
            ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.15)
            : Theme.of(context).colorScheme.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.4),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.15),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          if (_isVipProcessing)
            SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: Theme.of(context).colorScheme.primary,
              ),
            )
          else
            const Icon(Icons.mic, color: Colors.redAccent, size: 24),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              _isVipProcessing
                  ? (AppLocalizations.of(context)?.aiEnhancementInProgress ??
                      "Amélioration IA en cours...")
                  : (AppLocalizations.of(context)?.dictationInProgress ??
                      "Dictée en cours... Vous pouvez relire votre texte."),
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: isDarkMode ? Colors.white : Theme.of(context).colorScheme.primary,
              ),
            ),
          ),
          if (!_isVipProcessing)
            ElevatedButton(
              onPressed: () {
                _toggleListening();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              child: Text(AppLocalizations.of(context)?.finishBtn ?? "Terminer", style: const TextStyle(fontSize: 12)),
            ),
        ],
      ),
    );
  }

  Widget _buildEditorCard(bool isDarkMode) {
    return Card(
      elevation: 2,
      color:
          _isRepublishing
              ? (isDarkMode
                  ? Colors.grey.shade800.withOpacity(0.5)
                  : Colors.grey.shade100.withOpacity(0.5))
              : (isDarkMode ? const Color(0xFF1E1E1E) : Colors.white),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Stack(
        children: [
          Container(
            height: 250,
            padding: const EdgeInsets.all(8),
            child: DefaultTextStyle(
              style: TextStyle(color: isDarkMode ? Colors.white : Colors.black),
              child: quill.QuillEditor.basic(
                controller: _controller,
                focusNode: _focusNode,
                config: quill.QuillEditorConfig(
                  placeholder:
                      _isRepublishing
                          ? 'Texte original (non modifiable)'
                          : '${AppLocalizations.of(context)?.writeDayHerePlaceholder ?? "Écrivez votre journée ici..."} (${AppLocalizations.of(context)?.minWordsRequired ?? "minimum"} $_minTextLength)',
                ),
              ),
            ),
          ),
          if (_isRepublishing)
            Positioned.fill(
              child: Container(
                color: Colors.transparent,
                child: AbsorbPointer(absorbing: true, child: Container()),
              ),
            ),
          if (_isRepublishing)
            Positioned(
              top: 8,
              right: 8,
              child: Tooltip(
                message: 'Le texte original ne peut pas être modifié.',
                child: Icon(
                  Icons.lock_outline,
                  color: isDarkMode ? Colors.white70 : Colors.grey.shade600,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildMediaPreviews() {
    if (_displayMedia.isEmpty) {
      return const SizedBox.shrink();
    }
    return SizedBox(
      height: 100,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: _displayMedia.length,
        itemBuilder: (context, index) {
          final item = _displayMedia[index];
          Widget mediaContent;

          if (item.isVideo) {
            mediaContent = Stack(
              alignment: Alignment.center,
              children: [
                Container(color: Colors.black87),
                const Icon(Icons.play_circle_fill, color: Colors.white, size: 40),
                const Positioned(
                  bottom: 4,
                  child: Text(
                    "VIDÉO",
                    style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            );
          } else {
            if (item.file != null) {
              if (kIsWeb) {
                mediaContent = FutureBuilder<Uint8List>(
                  future: item.file!.readAsBytes(),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.done && snapshot.hasData) {
                      return Image.memory(snapshot.data!, width: 100, height: 100, fit: BoxFit.cover);
                    }
                    return const SizedBox(width: 100, height: 100, child: Center(child: CircularProgressIndicator()));
                  },
                );
              } else {
                mediaContent = Image.file(
                  File(item.file!.path),
                  width: 100,
                  height: 100,
                  fit: BoxFit.cover,
                );
              }
            } else if (item.url != null) {
              mediaContent = Image.network(
                item.url!,
                width: 100,
                height: 100,
                fit: BoxFit.cover,
              );
            } else {
              mediaContent = const SizedBox.shrink();
            }
          }

          return Padding(
            padding: const EdgeInsets.only(right: 10.0),
            child: Stack(
              alignment: Alignment.topRight,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12.0),
                  child: Container(
                    width: 100,
                    height: 100,
                    color: Colors.black12,
                    child: mediaContent,
                  ),
                ),
                GestureDetector(
                  onTap: () => _removeMedia(index),
                  child: Container(
                    margin: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(
                      color: Colors.black54,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.close,
                      color: Colors.white,
                      size: 18,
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

  Widget _buildActionToolbar(bool isDarkMode) {
    return Card(
      elevation: 2,
      color: isDarkMode ? const Color(0xFF1E1E1E) : Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8.0),
        child: Row(
          children: [
            IconButton(
              onPressed: _isRepublishing ? null : _toggleListening,
              icon: Icon(_isListening ? Icons.mic : Icons.mic_none),
              color:
                  _isListening
                      ? Colors.red
                      : (isDarkMode ? Colors.white70 : Colors.grey.shade700),
              tooltip: AppLocalizations.of(context)?.tooltipVoiceDictation ?? 'Dictée vocale',
            ),
            IconButton(
              onPressed: _pickMedia,
              icon: const Icon(Icons.perm_media_outlined),
              color: Theme.of(context).colorScheme.primary,
              tooltip: AppLocalizations.of(context)?.tooltipAddPhotosVideos ?? 'Ajouter photos / vidéos',
            ),
            IconButton(
              onPressed:
                  _isRepublishing ? null : () => _showFriendSelectionDialog(),
              icon: const Icon(Icons.visibility_off_outlined),
              color:
                  _hasHiddenText
                      ? Colors.red.shade700
                      : (isDarkMode ? Colors.white70 : Colors.grey.shade700),
              tooltip: AppLocalizations.of(context)?.tooltipHideText ?? 'Masquer du texte',
            ),
            IconButton(
              onPressed: _isRepublishing ? null : _showColorPickerDialog,
              icon: Icon(
                _selectedCardColor != null ? Icons.palette : Icons.palette_outlined,
              ),
              color:
                  _selectedCardColor != null
                      ? ({
                            'bleu': Colors.blue,
                            'vert': Colors.green,
                            'rouge': Colors.red,
                            'orange': Colors.orange,
                            'jaune': Colors.amber.shade700,
                            'violet': Colors.purple,
                            'rose': Colors.pink,
                            'blanc': isDarkMode ? Colors.white : Colors.grey.shade600,
                          }[_selectedCardColor] ??
                          Theme.of(context).colorScheme.primary)
                      : (isDarkMode ? Colors.white70 : Colors.grey.shade700),
              tooltip: AppLocalizations.of(context)?.tooltipPostColor ?? 'Couleur de la publication',
            ),
            const Spacer(),
            Text(
              _estPublic
                  ? (AppLocalizations.of(context)?.publicLabel ?? 'Public')
                  : (AppLocalizations.of(context)?.privateLabel ?? 'Privé'),
              style: TextStyle(color: isDarkMode ? Colors.white : Colors.black),
            ),
            Switch(
              value: _estPublic,
              onChanged:
                  _togglePublicState,
              activeThumbColor: Theme.of(context).colorScheme.primary,
            ),
          ],
        ),
      ),
    );
  }

  void _togglePublicState(bool value) async {
    setState(() {
      _estPublic = value;
    });
    SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setBool('defaultVisibilityPublic', value);
  }

  // --- COMPOSANT EMOJIS (FORCE UNE SEULE LIGNE : 4 EMOJIS + BOUTON ...) ---
  Widget _buildEmojiAndNoteCard(bool isDarkMode) {
    final visibleEmojis = _emojis.take(4).toList();

    return Card(
      elevation: 2,
      color: isDarkMode ? const Color(0xFF1E1E1E) : Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 16.0),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                ...visibleEmojis.map((emojiData) {
                  final emoji = emojiData['emoji'] as String;
                  final isSelected = _selectedEmoji == emoji;

                  return GestureDetector(
                    onTap: () => setState(() => _selectedEmoji = isSelected ? null : emoji),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.2)
                            : Colors.transparent,
                        shape: BoxShape.circle,
                      ),
                      child: Text(emoji, style: TextStyle(fontSize: isSelected ? 34 : 28)),
                    ),
                  );
                }),
                
                // Bouton "..." : n'affiche que les emojis à partir du 5ème (index 4)
                GestureDetector(
                  onTap: _showAllEmojisPopup,
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: isDarkMode ? Colors.white10 : Colors.grey.shade200,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.more_horiz, 
                      color: isDarkMode ? Colors.white70 : Colors.black54,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _buildNoteManualSection(isDarkMode),
          ],
        ),
      ),
    );
  }

  Widget _buildNoteManualSection(bool isDarkMode) {
    if (_isEditingManualNote) {
      return Column(
        children: [
          Row(
            children: [
              Icon(Icons.sentiment_dissatisfied, color: Colors.grey.shade600),
              Expanded(
                child: Slider(
                  value: _manualProgress,
                  min: 0,
                  max: 100,
                  divisions: 100,
                  label: _manualProgress.round().toString(),
                  onChanged: (double value) {
                    setState(() {
                      _manualProgress = value;
                      _manualNoteSelected = true;
                      _note = null;
                    });
                  },
                  activeColor: Theme.of(context).colorScheme.primary,
                  inactiveColor: Theme.of(context).colorScheme.primary.withValues(alpha: 0.3),
                ),
              ),
              Icon(Icons.sentiment_satisfied, color: Theme.of(context).colorScheme.primary),
            ],
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '${AppLocalizations.of(context)?.manualNoteLabel ?? "Note manuelle :"} ${_manualProgress.round()}/100',
                style: TextStyle(
                  fontSize: 12,
                  fontStyle: FontStyle.italic,
                  color: isDarkMode ? Colors.white70 : Colors.grey.shade600,
                ),
              ),
              const SizedBox(width: 16),
              TextButton(
                onPressed: () {
                  setState(() {
                    _isEditingManualNote = false;
                    _manualNoteSelected = false;
                    _manualProgress = 50.0;
                  });
                },
                child: Text(
                  AppLocalizations.of(context)?.cancelBtn ?? 'Annuler',
                  style: const TextStyle(color: Colors.red),
                ),
              ),
            ],
          ),
        ],
      );
    } else {
      return OutlinedButton.icon(
        icon: const Icon(Icons.edit_note, size: 20),
        label: Text(
          _manualNoteSelected
              ? '${AppLocalizations.of(context)?.manualNoteLabel ?? "Note Manuelle :"} ${_manualProgress.round()}/100'
              : (AppLocalizations.of(context)?.manualNoteButton ?? "Note Manuelle"),
        ),
        onPressed: () {
          setState(() {
            _isEditingManualNote = true;
            _manualNoteSelected = true;
            _note = null;
          });
        },
        style: OutlinedButton.styleFrom(
          foregroundColor: isDarkMode ? Colors.white70 : Colors.black54,
          side: BorderSide(color: isDarkMode ? Colors.white30 : Colors.black26),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      );
    }
  }

    Widget _buildPostAsSouvenirSwitch(bool isDarkMode) {
    final String currentText = _controller.document.toPlainText().trim();
    final int wordCount = _countWords(currentText);

    final bool hasRealContent = (wordCount >= 10) || _displayMedia.isNotEmpty;

    return Card(
      elevation: 2,
      color: isDarkMode ? const Color(0xFF1E1E1E) : Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: SwitchListTile(
        title: Row(
          children: [
            Flexible(
              child: Text(
                AppLocalizations.of(context)?.postAsSouvenir ?? "Poster en tant que souvenir",
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            Icon(Icons.star, color: Colors.amber.shade700, size: 16),
          ],
        ),
        secondary: Icon(
          Icons.auto_stories_outlined,
          color: isDarkMode ? Colors.white70 : Colors.grey.shade700,
        ),
        value: _postAsSouvenir && hasRealContent,
        onChanged: hasRealContent
            ? (value) {
                if (value && !_isVip) {
                  showVipPromotionPopup(context, "Poster en tant que souvenir");
                } else {
                  setState(() => _postAsSouvenir = value);
                }
              }
            : null,
        subtitle: !hasRealContent
            ? Text(
                AppLocalizations.of(context)?.min10WordsOrMediaToActivate ?? "Écrivez au moins 10 mots ou ajoutez un média pour activer.",
                style: const TextStyle(color: Colors.redAccent, fontSize: 12),
              )
            : Text(
                AppLocalizations.of(context)?.vipOnlyOption ?? "Option réservée aux membres VIP.",
                style: TextStyle(
                  color: isDarkMode ? Colors.amber.shade300 : Colors.amber.shade900,
                  fontSize: 12,
                ),
              ),
        activeColor: Colors.amber.shade700,
      ),
    );
  }

    Widget _buildSaveButtons() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    final String currentText = _controller.document.toPlainText().trim();
    final int wordCount = _countWords(currentText);
    
    final bool hasEnoughWords = wordCount >= 10;
    final bool hasMedia = _displayMedia.isNotEmpty;
    final bool hasAnyContent = hasEnoughWords || hasMedia || _selectedEmoji != null || _manualNoteSelected;

    final bool canSaveManual = hasEnoughWords || hasMedia || _selectedEmoji != null;

    if (_manualNoteSelected) {
      return ElevatedButton(
        onPressed: canSaveManual
            ? () {
                if (hasEnoughWords) {
                  _analyserEtEnregistrer(false);
                } else {
                  _enregistrerJournee();
                }
              }
            : null,
        style: ElevatedButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 16),
          backgroundColor: canSaveManual ? Colors.orange.shade700 : Colors.grey.shade400,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        child: Text(canSaveManual ? (AppLocalizations.of(context)?.saveWithoutAINote ?? 'Enregistrer sans note IA') : (AppLocalizations.of(context)?.min10WordsRequired ?? 'Min. 10 mots requis')),
      );
    }
    
    else {
      if (hasEnoughWords) {
        return ElevatedButton(
          onPressed: () => _analyserEtEnregistrer(true),
          style: ElevatedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 16),
            backgroundColor: Theme.of(context).colorScheme.primary,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          child: Text(AppLocalizations.of(context)?.analyzeAndRateWithAI ?? 'Analyser et noter avec IA'),
        );
      } else {
        final bool canSaveDirect = hasMedia || _selectedEmoji != null || _isRepublishing;
        return ElevatedButton(
          onPressed: canSaveDirect ? _enregistrerJournee : null,
          style: ElevatedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 16),
            backgroundColor: canSaveDirect
                ? Theme.of(context).colorScheme.primary
                : Colors.grey.shade400,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          child: Text(
            !canSaveDirect
                ? (AppLocalizations.of(context)?.writeAtLeast10WordsToSave ?? 'Écrivez au moins 10 mots pour enregistrer')
                : (AppLocalizations.of(context)?.saveBtn ?? 'Enregistrer'),
          ),
        );
      }
    }
  }

  void _toggleHiddenTextVisibility(int textIndex) async {
    final hiddenDetail = _hiddenTextDetails[textIndex];
    final hiddenText = hiddenDetail['text'] as String? ?? '';

    List<Map<String, dynamic>> friends =
        _allFriends.isNotEmpty ? _allFriends : await _getFriendsList();
    if (!mounted) return;

    List<String> tempFriendIds = List<String>.from(
      hiddenDetail['friendIds'] as List? ?? [],
    );

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final isDarkMode = appBrightnessNotifier.value == Brightness.dark;
            return AlertDialog(
              backgroundColor:
                  isDarkMode ? const Color(0xFF1E1E1E) : Colors.white,
              title: Row(
                children: [
                  const Icon(
                    Icons.visibility_off,
                    color: Colors.orange,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    AppLocalizations.of(context)?.manageMasking ?? 'Gérer le masquage',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: isDarkMode ? Colors.white : Colors.black,
                    ),
                  ),
                ],
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.yellow.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: Colors.yellow.withOpacity(0.5),
                        ),
                      ),
                      child: Text(
                        '"$hiddenText"',
                        style: TextStyle(
                          color: isDarkMode ? Colors.white : Colors.black,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      AppLocalizations.of(context)?.hideThisTextTo ?? 'Cacher ce texte à :',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: isDarkMode ? Colors.white : Colors.black,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (friends.isEmpty)
                      Text(
                        AppLocalizations.of(context)?.noFriendsFound ?? 'Aucun ami trouvé.',
                        style: TextStyle(
                          color:
                              isDarkMode
                                  ? Colors.white70
                                  : Colors.grey.shade600,
                        ),
                      )
                    else
                      ...friends.map((friend) {
                        final friendId = friend['id'] as String? ?? '';
                        return CheckboxListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            friend['username'] ?? 'Sans nom',
                            style: TextStyle(
                              color: isDarkMode ? Colors.white : Colors.black,
                              fontSize: 14,
                            ),
                          ),
                          value: tempFriendIds.contains(friendId),
                          activeColor: Theme.of(context).colorScheme.primary,
                          onChanged: (bool? value) {
                            setDialogState(() {
                              if (value == true) {
                                if (!tempFriendIds.contains(friendId)) {
                                  tempFriendIds.add(friendId);
                                }
                              } else {
                                tempFriendIds.remove(friendId);
                              }
                            });
                          },
                        );
                      }).toList(),
                  ],
                ),
              ),
              actions: [
                TextButton.icon(
                  icon: const Icon(Icons.delete_outline, size: 18),
                  label: Text(AppLocalizations.of(context)?.deleteMasking ?? 'Supprimer le masquage'),
                  style: TextButton.styleFrom(foregroundColor: Colors.red),
                  onPressed: () {
                    _removeHiddenText(textIndex);
                    Navigator.of(context).pop();
                  },
                ),
                TextButton(
                  child: Text(
                    AppLocalizations.of(context)?.cancelBtn ?? 'Annuler',
                    style: TextStyle(
                      color: isDarkMode ? Colors.white70 : Colors.grey,
                    ),
                  ),
                  onPressed: () => Navigator.of(context).pop(),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.primary,
                  ),
                  child: Text(
                    AppLocalizations.of(context)?.confirmBtn ?? 'Confirmer',
                    style: const TextStyle(color: Colors.white),
                  ),
                  onPressed: () {
                    if (tempFriendIds.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(AppLocalizations.of(context)?.selectAtLeastOneFriend ?? 'Sélectionnez au moins un ami'),
                        ),
                      );
                      return;
                    }
                    setState(() {
                      _hiddenTextDetails[textIndex] = {
                        'friendIds': List<String>.from(tempFriendIds),
                        'text': hiddenText,
                      };
                      _selectedFriendIds.clear();
                      for (var detail in _hiddenTextDetails) {
                        for (final id in List<String>.from(
                          detail['friendIds'] as List? ?? [],
                        )) {
                          if (!_selectedFriendIds.contains(id))
                            _selectedFriendIds.add(id);
                        }
                      }
                      _hasHiddenText = _hiddenTextDetails.isNotEmpty;
                    });
                    Navigator.of(context).pop();
                  },
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _removeHiddenText(int index) {
    setState(() {
      final removedDetail = _hiddenTextDetails.removeAt(index);
      _hasHiddenText = _hiddenTextDetails.isNotEmpty;

      _selectedFriendIds.clear();
      for (var detail in _hiddenTextDetails) {
        List<String> friendIds = List<String>.from(detail['friendIds']);
        for (String friendId in friendIds) {
          if (!_selectedFriendIds.contains(friendId)) {
            _selectedFriendIds.add(friendId);
          }
        }
      }

      final documentText = _controller.document.toPlainText();
      final targetText = removedDetail['text'] as String;

      int startIndex = 0;
      while (true) {
        startIndex = documentText.indexOf(targetText, startIndex);
        if (startIndex == -1) break;

        _controller.formatText(
          startIndex,
          targetText.length,
          quill.Attribute.fromKeyValue('background', null),
        );
        _controller.formatText(
          startIndex,
          targetText.length,
          quill.Attribute.fromKeyValue('color', null),
        );

        startIndex += targetText.length;
      }
    });
  }

  Future<List<Map<String, dynamic>>> _getFriendsList() async {
    auth.User? currentUser = auth.FirebaseAuth.instance.currentUser;
    if (currentUser == null) return [];

    try {
      QuerySnapshot friendsSnapshot =
          await FirebaseFirestore.instance
              .collection('friends')
              .where('users', arrayContains: currentUser.uid)
              .get();

      List<Future<Map<String, dynamic>?>> friendFutures =
          friendsSnapshot.docs.map((doc) async {
            final rawUsers = (doc.data() as Map<String, dynamic>?)?['users'];
            final List<String> users =
                rawUsers is List ? rawUsers.whereType<String>().toList() : [];
            final String friendId = users.firstWhere(
              (id) => id != currentUser.uid,
              orElse: () => '',
            );
            if (friendId.isEmpty) return null;
            DocumentSnapshot userDoc =
                await FirebaseFirestore.instance
                    .collection('users')
                    .doc(friendId)
                    .get();
            final uData = userDoc.data() as Map<String, dynamic>? ?? {};
            return {
              'id': friendId,
              'username': uData['username'] ?? 'Utilisateur inconnu',
              'name': uData['name'] ?? '',
            };
          }).toList();
      final results = await Future.wait(friendFutures);
      return results.whereType<Map<String, dynamic>>().toList();
    } catch (e) {
      return [];
    }
  }

  void _loadFriends() async {
    List<Map<String, dynamic>> friends = await _getFriendsList();
    if (mounted) {
      setState(() {
        _allFriends = friends;
      });
    }
  }

  void _handleControllerChanges() {
    final bool isQuillActive = _focusNode.hasFocus;

    if (!isQuillActive) {
      _removeOverlay();
      return;
    }

    final String plainText = _controller.document.toPlainText();
    final TextSelection selection = _controller.selection;

    if (_previousSelection != null &&
        plainText.length == _previousTextLength &&
        selection != _previousSelection &&
        selection.isCollapsed) {
      final style = _controller.getSelectionStyle();
      if (style.containsKey('background') &&
          style.attributes['background']!.value == '#FFFF00') {
        final int? index = _hiddenTextDetails.indexWhere((detail) {
          final String targetText = detail['text'];
          final int searchFrom = (selection.baseOffset - targetText.length).clamp(0, plainText.length);
          final int textStart = plainText.indexOf(
            targetText,
            searchFrom,
          );
          return textStart != -1 &&
              selection.baseOffset >= textStart &&
              selection.baseOffset <= textStart + targetText.length;
        });
        if (index != -1 && index != null) {
          _toggleHiddenTextVisibility(index);
        }
      }
    }
    _previousSelection = selection;
    _previousTextLength = plainText.length;

    if (selection.isValid && selection.baseOffset > 0 && selection.baseOffset <= plainText.length) {
      final textBeforeCursor = plainText.substring(0, selection.baseOffset);
      final lastAtIndex = textBeforeCursor.lastIndexOf('@');

      if (lastAtIndex != -1) {
        final textAfterAt = textBeforeCursor.substring(lastAtIndex + 1);
        if (!textAfterAt.contains(' ')) {
          _currentMentionQuery = textAfterAt;
          setState(() {
            _filteredFriends =
                _allFriends
                    .where(
                      (friend) =>
                          (friend['username']?.toLowerCase() ?? '').contains(
                            _currentMentionQuery.toLowerCase(),
                          ) ||
                          (friend['name']?.toLowerCase() ?? '').contains(
                            _currentMentionQuery.toLowerCase(),
                          ),
                    )
                    .toList();
          });
          _showOverlay();
        } else {
          _removeOverlay();
        }
      } else {
        _removeOverlay();
      }
    } else {
      _removeOverlay();
    }

    final trimmedText = plainText.trim();
    if (mounted) {
      setState(() {
        if (trimmedText.isEmpty && !_manualNoteSelected) {
          _note = null;
          _isEditingManualNote = false;
          _manualProgress = 50.0;
        }
      });
    }
  }

  void _insertMentionInQuill(String friendName, String friendId) {
    final text = _controller.document.toPlainText();
    final selection = _controller.selection;
    if (!selection.isValid) {
      _removeOverlay();
      return;
    }
    final safeOffset = selection.baseOffset.clamp(0, text.length);
    final textBeforeCursor = text.substring(0, safeOffset);
    final lastAtIndex = textBeforeCursor.lastIndexOf('@');

    if (lastAtIndex != -1) {
      final deleteLength = safeOffset - lastAtIndex;
      _controller.document.delete(lastAtIndex, deleteLength);
      _controller.document.insert(lastAtIndex, '@$friendName ');
      _controller.updateSelection(
        TextSelection.collapsed(offset: lastAtIndex + friendName.length + 2),
        quill.ChangeSource.local,
      );

      setState(() {
        if (!_mentionedUserIds.contains(friendId)) {
          _mentionedUserIds.add(friendId);
        }
      });
    }
    _removeOverlay();
  }

  void _showFriendSelectionDialog({
    Map<String, dynamic>? existingDetail,
    int? indexToEdit,
  }) async {
    final selection = _controller.selection;
    if (!selection.isValid || selection.isCollapsed) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context)?.selectTextToHidePrompt ??
            'Veuillez sélectionner du texte à masquer dans l\'éditeur',
          ),
        ),
      );
      return;
    }

    final selectedText = _controller.document.toPlainText().substring(
      selection.start,
      selection.end,
    );

    if (selectedText.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context)?.selectionIsEmpty ?? 'La sélection est vide')));
      return;
    }

    List<Map<String, dynamic>> friends = await _getFriendsList();
    if (!mounted) return;

    List<String> tempSelectedFriendIds = [];
    if (existingDetail != null) {
      tempSelectedFriendIds = List<String>.from(existingDetail['friendIds']);
    }

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final isDarkMode = appBrightnessNotifier.value == Brightness.dark;
            return AlertDialog(
              backgroundColor:
                  isDarkMode ? const Color(0xFF1E1E1E) : Colors.white,
              title: Text(
                existingDetail != null
                    ? (AppLocalizations.of(context)?.editFriends ?? 'Modifier les amis')
                    : (AppLocalizations.of(context)?.selectFriends ?? 'Sélectionner les amis'),
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: isDarkMode ? Colors.white : Colors.black,
                ),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${AppLocalizations.of(context)?.hiddenTextLabel ?? "Texte masqué :"} "$selectedText"',
                      style: TextStyle(
                        color: isDarkMode ? Colors.white : Colors.black,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      AppLocalizations.of(context)?.hideThisTextTo ?? 'Cacher ce texte à :',
                      style: TextStyle(
                        fontWeight: FontWeight.w500,
                        color: isDarkMode ? Colors.white : Colors.black,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ...friends.isEmpty
                        ? [
                          Text(
                            AppLocalizations.of(context)?.noFriendsFound ?? 'Aucun ami trouvé.',
                            style: TextStyle(
                              color:
                                  isDarkMode
                                      ? Colors.white70
                                      : Colors.grey.shade700,
                            ),
                          ),
                        ]
                        : friends.map((friend) {
                          return CheckboxListTile(
                            title: Text(
                              friend['username'] ?? 'Sans nom',
                              style: TextStyle(
                                color: isDarkMode ? Colors.white : Colors.black,
                              ),
                            ),
                            subtitle:
                                friend['name']?.isNotEmpty == true
                                    ? Text(
                                      friend['name'],
                                      style: TextStyle(
                                        color:
                                            isDarkMode
                                                ? Colors.white70
                                                : Colors.grey.shade700,
                                      ),
                                    )
                                    : null,
                            value: tempSelectedFriendIds.contains(friend['id']),
                            onChanged: (bool? value) {
                              setDialogState(() {
                                if (value == true) {
                                  tempSelectedFriendIds.add(friend['id']);
                                } else {
                                  tempSelectedFriendIds.remove(friend['id']);
                                }
                              });
                            },
                            activeColor: Theme.of(context).colorScheme.primary,
                            checkColor: Colors.white,
                          );
                        }).toList(),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  child: Text(
                    AppLocalizations.of(context)?.cancelBtn ?? 'Annuler',
                    style: const TextStyle(color: Colors.red),
                  ),
                  onPressed: () => Navigator.of(context).pop(),
                ),
                ElevatedButton(
                  child: Text(
                    AppLocalizations.of(context)?.confirmBtn ?? 'Confirmer',
                    style: const TextStyle(color: Colors.white),
                  ),
                  onPressed: () {
                    if (tempSelectedFriendIds.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            AppLocalizations.of(context)?.pleaseSelectAtLeastOneFriend ??
                            'Veuillez sélectionner au moins un ami',
                          ),
                        ),
                      );
                      return;
                    }

                    _controller.formatSelection(
                      quill.Attribute.fromKeyValue('background', '#FFFF00'),
                    );
                    _controller.formatSelection(
                      quill.Attribute.fromKeyValue('color', '#000000'),
                    );

                    setState(() {
                      if (indexToEdit != null) {
                        _hiddenTextDetails[indexToEdit] = {
                          'friendIds': List<String>.from(tempSelectedFriendIds),
                          'text': selectedText.trim(),
                        };
                      } else {
                        _hiddenTextDetails.add({
                          'friendIds': List<String>.from(tempSelectedFriendIds),
                          'text': selectedText.trim(),
                        });
                      }

                      _selectedFriendIds.clear();
                      for (var detail in _hiddenTextDetails) {
                        List<String> friendIds = List<String>.from(
                          detail['friendIds'],
                        );
                        for (String friendId in friendIds) {
                          if (!_selectedFriendIds.contains(friendId)) {
                            _selectedFriendIds.add(friendId);
                          }
                        }
                      }
                      _hasHiddenText = _hiddenTextDetails.isNotEmpty;
                    });

                    Navigator.of(context).pop();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showOverlay() {
    if (_overlayEntry != null) _removeOverlay();
    if (_filteredFriends.isEmpty) return;

    OverlayState? overlayState = Overlay.of(context);

    final RenderBox? editorRenderBox =
        _focusNode.context?.findRenderObject() as RenderBox?;
    if (editorRenderBox == null) return;

    final Offset editorOffset = editorRenderBox.localToGlobal(Offset.zero);

    _overlayEntry = OverlayEntry(
      builder:
          (context) => ValueListenableBuilder<Brightness>(
            valueListenable: appBrightnessNotifier,
            builder: (context, brightness, child) {
              final isDarkMode = brightness == Brightness.dark;
              return Positioned(
                top: editorOffset.dy + editorRenderBox.size.height + 8,
                left: editorOffset.dx + 16,
                width: editorRenderBox.size.width - 32,
                child: Material(
                  elevation: 8.0,
                  borderRadius: BorderRadius.circular(8),
                  color: isDarkMode ? const Color(0xFF1E1E1E) : Colors.white,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 200),
                    child: ListView.builder(
                      padding: EdgeInsets.zero,
                      shrinkWrap: true,
                      itemCount: _filteredFriends.length,
                      itemBuilder: (context, index) {
                        final friend = _filteredFriends[index];
                        return ListTile(
                          leading: CircleAvatar(
                            backgroundColor: Theme.of(context).colorScheme.primary,
                            child: Text(
                              ((friend['username'] as String?)?.trim().isNotEmpty == true
                                      ? (friend['username'] as String).trim()[0]
                                      : 'U')
                                  .toUpperCase(),
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          title: Text(
                            friend['username'] ?? 'Inconnu',
                            style: TextStyle(
                              color: isDarkMode ? Colors.white : Colors.black,
                            ),
                          ),
                          subtitle:
                              friend['name']?.isNotEmpty == true
                                  ? Text(
                                    friend['name'],
                                    style: TextStyle(
                                      color:
                                          isDarkMode
                                              ? Colors.white70
                                              : Colors.grey.shade700,
                                    ),
                                  )
                                  : null,
                          onTap:
                              () => _insertMentionInQuill(
                                friend['username'] ?? 'Inconnu',
                                friend['id'],
                              ),
                        );
                      },
                    ),
                  ),
                ),
              );
            },
          ),
    );
    overlayState.insert(_overlayEntry!);
  }

  void _removeOverlay() {
    _overlayEntry?.remove();
    _overlayEntry = null;
  }

  Future<String?> _getUsernameById(String userId) async {
    try {
      DocumentSnapshot userDoc =
          await FirebaseFirestore.instance
              .collection('users')
              .doc(userId)
              .get();
      if (userDoc.exists) {
        return (userDoc.data() as Map<String, dynamic>)['username'];
      }
      return null;
    } catch (e) {
      print("Erreur de récupération de l'username : $e");
      return null;
    }
  }
}
