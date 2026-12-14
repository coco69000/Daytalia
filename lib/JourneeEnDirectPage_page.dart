import 'package:flutter/material.dart';
import 'l10n/app_localizations.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:permission_handler/permission_handler.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'journee_model.dart';
import 'package:shared_preferences/shared_preferences.dart';
// AJOUTÉ : Imports nécessaires pour la gestion des images
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:image_picker/image_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:path/path.dart' as p;
import 'package:http/http.dart' as http;
import 'dart:convert'; // Contient jsonEncode, jsonDecode et utf8

// AJOUTÉS : Imports pour les fonctions VIP et le modèle IA
import 'home_page.dart' show showVipPromotionPopup, getUserSubscriptionData;
import 'ai_model_selector.dart'; // Contient resolveAiModel
import 'services/ai_service.dart';

class JourneeEnDirectPage extends StatefulWidget {
  final JourneeModel? journeeToEdit;

  const JourneeEnDirectPage({super.key, this.journeeToEdit});

  @override
  _JourneeEnDirectPageState createState() => _JourneeEnDirectPageState();
}

class _JourneeEnDirectPageState extends State<JourneeEnDirectPage> {
  final quill.QuillController _controller = quill.QuillController.basic();
  final FocusNode _focusNode = FocusNode();
  final ScrollController _scrollController = ScrollController();
  bool _estPublic = false;
  bool _isLoading = false;
  late stt.SpeechToText _speech;
  bool _isListening = false;
  String? _selectedCardColor; // null = Suit le paramètre global
  // AJOUTÉ : Variables d'état pour la gestion des images et vidéos
  final ImagePicker _picker = ImagePicker();
  List<MediaItem> _displayMedia = [];
  bool _isVip = false;
  String _vipAudioBuffer = "";

  @override
  void initState() {
    super.initState();
    _speech = stt.SpeechToText();
        _checkVipStatus(); // <--- AJOUTEZ CET APPEL

    if (widget.journeeToEdit != null) {
      String texte = widget.journeeToEdit!.texte1 ?? '';
      if (!texte.endsWith('\n')) {
        texte += '\n';
      }
      _controller.document = quill.Document.fromJson([
        {'insert': texte}
      ]);
      if (widget.journeeToEdit!.photoUrls.isNotEmpty) {
        _displayMedia.addAll(widget.journeeToEdit!.photoUrls.map((u) => MediaItem(url: u, isVideo: false)));
      }
      if (widget.journeeToEdit!.videoUrls.isNotEmpty) {
        _displayMedia.addAll(widget.journeeToEdit!.videoUrls.map((u) => MediaItem(url: u, isVideo: true)));
      }
      _selectedCardColor = widget.journeeToEdit!.cardColor;
      _estPublic = widget.journeeToEdit!.estPublic; // on récupère l'état existant pour l'édition
    } else {
      _loadDefaultPublicState(); // ou la config sauvegardée pour du neuf
    }
  }

  @override
  void dispose() {
    _speech.stop();
    _controller.dispose();
    _focusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _checkVipStatus() async {
    final subData = await getUserSubscriptionData();
    if (mounted) {
      setState(() {
        _isVip = subData['isVip'] ?? false;
      });
    }
  }

Future<void> _loadDefaultPublicState() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() {
        _estPublic = prefs.getBool('defaultVisibilityPublic') ?? false;
      });
    }
  }

  void _togglePublicState(bool value) async {
    setState(() {
      _estPublic = value;
    });
    SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setBool('defaultVisibilityPublic', value);
  }

  // METHODE DE SELECTION DE COULEUR
void _showColorPickerDialog() {
  // Définition des couleurs standard et premium
  final standardColors = {
    'bleu': Colors.blue,
    'vert': Colors.green,
    'rouge': Colors.red,
  };

  final premiumColors = {
    'orange': Colors.orange,
    'jaune': Colors.yellow,
    'violet': Colors.purple,
    'rose': Colors.pink,
    'blanc': Colors.grey.shade300,
  };

  showDialog(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(AppLocalizations.of(context)?.postColorDialogTitle ?? 'Couleur de cette publication'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Section Standard
            Text(AppLocalizations.of(context)?.colorStandard ?? 'Standard', style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: standardColors.keys.map((String key) {
                return GestureDetector(
                  onTap: () {
                    setState(() => _selectedCardColor = key);
                    Navigator.pop(context);
                  },
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: standardColors[key],
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: _selectedCardColor == key ? Colors.black : Colors.transparent,
                        width: 3,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            
            const SizedBox(height: 16),
            
            // Section Premium
            Row(
              children: [
                Text(AppLocalizations.of(context)?.colorPremium ?? 'Premium', style: const TextStyle(fontWeight: FontWeight.bold)),
                if (!_isVip) ...[
                  const SizedBox(width: 5),
                  Icon(Icons.star, size: 16, color: Colors.amber.shade700),
                  Text(AppLocalizations.of(context)?.vipBadge ?? ' (VIP)', style: const TextStyle(fontSize: 12, color: Colors.grey)),
                ]
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: premiumColors.keys.map((String key) {
                final isLocked = !_isVip;
                return GestureDetector(
                  onTap: () {
                    if (isLocked) {
                      // Afficher popup VIP si verrouillé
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
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: premiumColors[key],
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: _selectedCardColor == key ? Colors.black : Colors.transparent,
                            width: 3,
                          ),
                        ),
                      ),
                      if (isLocked)
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.3),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.lock, color: Colors.white, size: 18),
                        ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            setState(() => _selectedCardColor = null); // Reset au global
            Navigator.pop(context);
          },
          child: Text(AppLocalizations.of(context)?.postColorFollowGlobal ?? "Suivre le paramètre global"),
        )
      ],
    ),
  );
}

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

  void _removeMedia(int index) {
    setState(() => _displayMedia.removeAt(index));
  }

  // Dans JourneeEnDirectPage_page.dart

void _toggleListening() async {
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
        final errPrefix = AppLocalizations.of(context)?.voiceSpeechError ?? 'Erreur vocale :';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$errPrefix ${errorNotification.errorMsg}')),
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

  // Si on est déjà en train d'écouter
  if (_isListening) {
    setState(() => _isListening = false);
    await _speech.stop();
    if (mounted && isVip && _vipAudioBuffer.isNotEmpty) {
      final textToProcess = _vipAudioBuffer;
      _vipAudioBuffer = "";
      _processVipTextWithAI(textToProcess);
    }
    return;
  }

  // Démarrage de l'écoute sans popup bloquant
  setState(() {
    _isListening = true;
    _vipAudioBuffer = "";
  });

  _speech.listen(
    onResult: (result) {
      if (!mounted || !result.finalResult) return;
      final words = result.recognizedWords.trim();
      if (words.isEmpty) return;

      if (isVip) {
        if (_vipAudioBuffer.isNotEmpty && !_vipAudioBuffer.endsWith(' ')) {
          _vipAudioBuffer += " ";
        }
        _vipAudioBuffer += words;
      } else {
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
      }
    },
    localeId: 'fr_FR',
  );
}

// 2. Traitement IA avec notification d'état au lieu d'une boîte de dialogue modale
Future<void> _processVipTextWithAI(String rawText) async {
  if (rawText.trim().isEmpty) return;

  setState(() => _isLoading = true);

  try {
    final correctedTextRaw = await AiService.generateCompletion(
      maxTokens: 500,
      messages: [
        {
          'role': 'system',
          'content':
              'Tu es un assistant éditorial expert. Reformule le texte dicté pour le rendre fluide, naturel et grammaticalement correct. Ne change pas le sens. Réponds UNIQUEMENT avec le texte corrigé.',
        },
        {'role': 'user', 'content': rawText},
      ],
    );

    String correctedText = correctedTextRaw.trim().replaceAll(RegExp(r'^"|"$'), '').trim();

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
        SnackBar(
          content: Text(AppLocalizations.of(context)?.textEnhancedByAI ?? "Texte amélioré par l'IA ✨"),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  } catch (e) {
    if (mounted) {
      final errPrefix = AppLocalizations.of(context)?.textEnhanceError ?? "Erreur lors de l'amélioration IA :";
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$errPrefix $e'), backgroundColor: Colors.red),
      );
    }
  } finally {
    if (mounted) setState(() => _isLoading = false);
  }
}

  Future<void> _enregistrerJournee() async {
    User? currentUser  = FirebaseAuth.instance.currentUser ;
    if (currentUser  == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)?.mustBeLoggedIn ?? 'Vous devez être connecté')),
      );
      return;
    }

    final texte = _controller.document.toPlainText().trim();

    if (texte.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)?.pleaseWriteSomething ?? 'Veuillez écrire quelque chose')),
      );
      return;
    }

    final now = DateTime.now();

    String? existingLiveDocId = widget.journeeToEdit?.id;

    // Si on éditait une journée en direct et que minuit (00h) est dépassé -> terminé
    if (widget.journeeToEdit != null) {
      final editDate = widget.journeeToEdit!.date;
      final isSameDay = editDate.year == now.year &&
          editDate.month == now.month &&
          editDate.day == now.day;
      if (!isSameDay) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context)?.liveDayEndedMidnight ??
                  "Minuit est passé, cette journée en direct est terminée.",
            ),
            backgroundColor: Colors.orange,
          ),
        );
        return;
      }
    } else {
      // Vérification côté base : 1 seule journée par jour
      final startOfDay = DateTime(now.year, now.month, now.day);
      final endOfDay = DateTime(now.year, now.month, now.day, 23, 59, 59, 999);
      final existingSnap = await FirebaseFirestore.instance
          .collection('journees')
          .where('userId', isEqualTo: currentUser.uid)
          .where('date', isGreaterThanOrEqualTo: Timestamp.fromDate(startOfDay))
          .where('date', isLessThanOrEqualTo: Timestamp.fromDate(endOfDay))
          .get();

      if (existingSnap.docs.any((d) => d.data()['note'] != null)) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                AppLocalizations.of(context)?.dayAlreadyPublishedComeBackMidnight ??
                    "Vous avez déjà publié votre journée aujourd'hui. Revenez à 00h !",
              ),
              backgroundColor: Colors.orange,
            ),
          );
        }
        return;
      }

      // Si une journée en direct non finalisée existe déjà aujourd'hui, on la met à jour au lieu d'en créer un doublon
      for (final d in existingSnap.docs) {
        if (d.data()['note'] == null) {
          existingLiveDocId = d.id;
          break;
        }
      }
    }

    if (!mounted) return;
    setState(() => _isLoading = true);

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

      DocumentSnapshot userDoc = await FirebaseFirestore.instance.collection('users').doc(currentUser.uid).get();
      final userData = userDoc.data() as Map<String, dynamic>? ?? {};
      final String? userCountry = userData['country'];

      final journeeData = {
        'texte': texte,
        'texte1': texte,
        'estPublic': _estPublic,
        'date': widget.journeeToEdit != null 
            ? Timestamp.fromDate(widget.journeeToEdit!.date) 
            : Timestamp.now(),
        'userId': currentUser.uid,
        'photoUrls': uploadedPhotoUrls,
        'videoUrls': uploadedVideoUrls,
        'note': null,
        'emoji': null,
        'commentaire': null,
        'cardColor': _selectedCardColor,
      };

      if (userCountry != null && userCountry.isNotEmpty) {
        journeeData['userCountry'] = userCountry;
      }

      if (existingLiveDocId != null) {
        await FirebaseFirestore.instance
            .collection('journees')
            .doc(existingLiveDocId)
            .update(journeeData);
      } else {
        await FirebaseFirestore.instance.collection('journees').add(journeeData);
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context)?.daySavedSuccessfully ?? 'Journée enregistrée avec succès'), backgroundColor: Colors.green),
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        final errPrefix = AppLocalizations.of(context)?.saveError ?? "Erreur lors de l'enregistrement :";
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$errPrefix $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if(mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? Colors.black : Colors.white,
      appBar: AppBar(
        backgroundColor: isDark ? Colors.black : null,
        title: Text(widget.journeeToEdit == null ? (AppLocalizations.of(context)?.dayLiveTitle ?? 'Journée en direct') : (AppLocalizations.of(context)?.editDayTitle ?? 'Modifier la journée')),
        elevation: 1,
      ),
      body: Container(
        color: isDark ? Colors.black : Colors.white,
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF121212) : Colors.white,
                  border: Border.all(color: isDark ? Colors.grey.shade800 : Colors.grey.shade300),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: quill.QuillEditor.basic(
                  controller: _controller,
                  focusNode: _focusNode,
                  config: quill.QuillEditorConfig(
                      padding: const EdgeInsets.all(12),
                      placeholder: AppLocalizations.of(context)?.writeDayHerePlaceholder ??
                          'Écrivez votre journée ici...',
                      scrollable: true
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            // Widget pour afficher les médias sélectionnés (photos et vidéos)
            _buildMediaPreviews(),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.perm_media_outlined),
                      onPressed: _pickMedia,
                      tooltip: AppLocalizations.of(context)?.tooltipAddPhotosVideos ?? 'Ajouter photos / vidéos',
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    IconButton(
                      onPressed: _toggleListening,
                      icon: Icon(_isListening ? Icons.mic : Icons.mic_none),
                      color: _isListening ? Colors.red : Theme.of(context).iconTheme.color,
                      tooltip: AppLocalizations.of(context)?.tooltipVoiceDictation ?? 'Dictée vocale',
                    ),
                    IconButton(
                      onPressed: _showColorPickerDialog,
                      icon: Icon(_selectedCardColor != null ? Icons.palette : Icons.palette_outlined),
                      color: _selectedCardColor != null
                          ? ({
                                'bleu': Colors.blue,
                                'vert': Colors.green,
                                'rouge': Colors.red,
                                'orange': Colors.orange,
                                'jaune': Colors.amber.shade700,
                                'violet': Colors.purple,
                                'rose': Colors.pink,
                                'blanc': Theme.of(context).brightness == Brightness.dark ? Colors.white : Colors.grey.shade600,
                              }[_selectedCardColor] ??
                              Theme.of(context).colorScheme.primary)
                          : (Theme.of(context).brightness == Brightness.dark ? Colors.white70 : Colors.grey.shade700),
                      tooltip: AppLocalizations.of(context)?.tooltipPostColor ?? 'Couleur de la publication',
                    ),
                  ],
                ),
                Row(
                  children: [
                    Text(_estPublic ? (AppLocalizations.of(context)?.publicLabel ?? 'Public') : (AppLocalizations.of(context)?.privateLabel ?? 'Privé')),
                    Switch(
                      value: _estPublic,
                      onChanged: _togglePublicState,
                      activeThumbColor: Theme.of(context).colorScheme.primary,
                    ),
                  ],
                ),
              ],
            ),
            if (_isListening)
              Container(
                margin: const EdgeInsets.symmetric(vertical: 8),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: isDark
                      ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.15)
                      : Theme.of(context).colorScheme.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.mic, color: Colors.redAccent, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        AppLocalizations.of(context)?.dictationInProgress ?? "Dictée en cours... Vous pouvez relire votre texte ci-dessus.",
                        style: TextStyle(
                          fontSize: 12,
                          color: isDark ? Colors.white : Theme.of(context).colorScheme.primary,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: _toggleListening,
                      child: Text(AppLocalizations.of(context)?.finishBtn ?? "Terminer", style: const TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _isLoading ? null : _enregistrerJournee,
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(double.infinity, 48),
                backgroundColor: Theme.of(context).colorScheme.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: _isLoading
                  ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3,))
                  : Text(AppLocalizations.of(context)?.saveBtn ?? 'Enregistrer'),
            ),
          ],
        ),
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
          Widget mediaWidget;

          if (item.isVideo) {
            mediaWidget = Stack(
              alignment: Alignment.center,
              children: [
                Container(color: Colors.black87),
                const Icon(Icons.play_circle_fill, color: Colors.white, size: 40),
                Positioned(
                  bottom: 4,
                  child: Text(
                    AppLocalizations.of(context)?.videoBadge ?? "VIDÉO",
                    style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            );
          } else {
            if (item.file != null) {
              if (kIsWeb) {
                mediaWidget = Image.network(item.file!.path, width: 100, height: 100, fit: BoxFit.cover);
              } else {
                mediaWidget = Image.file(File(item.file!.path), width: 100, height: 100, fit: BoxFit.cover);
              }
            } else if (item.url != null) {
              mediaWidget = Image.network(item.url!, width: 100, height: 100, fit: BoxFit.cover);
            } else {
              mediaWidget = const SizedBox.shrink();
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
                    child: mediaWidget,
                  ),
                ),
                GestureDetector(
                  onTap: () => _removeMedia(index),
                  child: Container(
                    margin: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                    child: const Icon(Icons.close, color: Colors.white, size: 18),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}