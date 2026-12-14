import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';

class MediaItem {
  final XFile? file;
  final String? url;
  final bool isVideo;

  MediaItem({this.file, this.url, required this.isVideo});
}

Future<Duration?> getVideoDuration(XFile videoFile) async {
  VideoPlayerController? controller;
  try {
    if (kIsWeb) {
      controller = VideoPlayerController.networkUrl(Uri.parse(videoFile.path));
    } else {
      controller = VideoPlayerController.file(File(videoFile.path));
    }
    await controller.initialize();
    return controller.value.duration;
  } catch (e) {
    debugPrint("[VideoDuration] Erreur lecture durée: $e");
    return null;
  } finally {
    try {
      await controller?.dispose();
    } catch (_) {}
  }
}

class JourneeModel {
  String? id;
  String? userId;
  String? texte;
  String? texte1Masked;
  bool estPublic;
  DateTime date;
  String? userCountry;
  List<String>? hiddenTextFriends;
  List<Map<String, dynamic>>? hiddenTextDetails;
  String? emoji;
  String? commentaire;
  final String qualite;
  int? note; // Stocké sous forme d'entier (0-100)
  List<String>? motsCles;
  List<String> photoUrls;
  List<String> videoUrls;
  Map<String, List<String>> reactions;
  final List<String> mentionedUserIds;
  bool isRepost;
  String? repostedFromUserId;
  String? repostedFromUserName;
  String? cardColor;
  List<String>? conseilsIA;

  JourneeModel({
    this.id,
    this.userId,
    this.texte,
    this.texte1Masked,
    required this.estPublic,
    required this.date,
    this.userCountry,
    this.hiddenTextFriends,
    this.hiddenTextDetails,
    this.emoji,
    this.commentaire,
    this.qualite = 'normale',
    this.note,
    this.motsCles,
    this.photoUrls = const [],
    this.videoUrls = const [],
    Map<String, List<String>>? reactions,
    this.mentionedUserIds = const [],
    this.isRepost = false,
    this.repostedFromUserId,
    this.repostedFromUserName,
    this.cardColor,
    this.conseilsIA,
  }) : reactions = reactions != null
           ? reactions.map((k, v) => MapEntry(k, List<String>.from(v)))
           : <String, List<String>>{};

  // Getter de compatibilité descendante si du code appelle encore .texte1
  String? get texte1 => texte;

  // Contenu affichable : `texte` est déjà résolu selon la visibilité dans fromFirestore
  String get displayContent => texte ?? commentaire ?? '';

  // Affichage formaté pour les widgets
  String get formattedNote => note != null ? '$note/100' : '';

  Map<String, dynamic> toFirestore() {
    return {
      'texte': texte,
      'texte1': texte, // Pour compatibilité si d'autres versions lisent 'texte1'
      'texte1Masked': texte1Masked,
      'estPublic': estPublic,
      'date': Timestamp.fromDate(date),
      'userId': userId ?? FirebaseAuth.instance.currentUser?.uid,
      'userCountry': userCountry,
      'hiddenTextFriends': hiddenTextFriends ?? [],
      'hiddenTextDetails': hiddenTextDetails,
      'emoji': emoji,
      'commentaire': commentaire,
      'qualite': qualite,
      'note': note, // Sauvegardé en int
      'motsCles': motsCles,
      'photoUrls': photoUrls,
      'videoUrls': videoUrls,
      'reactions': reactions,
      'mentionedUserIds': mentionedUserIds,
      'isRepost': isRepost,
      'repostedFromUserId': repostedFromUserId,
      'repostedFromUserName': repostedFromUserName,
      'cardColor': cardColor,
      'conseilsIA': conseilsIA,
    }..removeWhere((key, value) => value == null);
  }

  factory JourneeModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};

    // Parsing tolérant pour la note (supporte int, String "85/100" ou String "85")
    int? parsedNote;
    final rawNote = data['note'];
    if (rawNote is int) {
      parsedNote = rawNote;
    } else if (rawNote is String) {
      parsedNote = int.tryParse(rawNote.split('/').first.trim());
    }

    // Extraction des réactions
    Map<String, List<String>> reactionsMap = {};
    if (data['reactions'] is Map) {
      (data['reactions'] as Map).forEach((key, value) {
        if (value is List) {
          reactionsMap[key.toString()] =
              value.whereType<String>().toList();
        }
      });
    }

    // Récupération des mots-clés
    final rawKeywords = data['motsCles'] ?? data['mots_cles'];
    List<String>? keywords;
    if (rawKeywords is List) {
      keywords = rawKeywords.whereType<String>().toList();
    }

    // Gestion de l'affichage masqué selon l'utilisateur connecté
    final currentUserId = FirebaseAuth.instance.currentUser?.uid;
    final bool isOwner = data['userId'] == currentUserId;
    final hiddenFriends = data['hiddenTextFriends'] is List
        ? (data['hiddenTextFriends'] as List).whereType<String>().toList()
        : <String>[];
    final bool isHiddenFromMe = currentUserId != null && hiddenFriends.contains(currentUserId);

    final rawText = data['texte1'] ?? data['texte'] ?? '';
    final rawMasked = data['texte1Masked'] as String?;

    String? visibleText = rawText;
    if (!isOwner && isHiddenFromMe && rawMasked != null) {
      visibleText = rawMasked;
    }

    return JourneeModel(
      id: doc.id,
      userId: data['userId'],
      texte: visibleText,
      texte1Masked: rawMasked,
      estPublic: data['estPublic'] ?? false,
      date: data['date'] is Timestamp
          ? (data['date'] as Timestamp).toDate()
          : DateTime.now(),
      userCountry: data['userCountry'],
      hiddenTextFriends: hiddenFriends,
      hiddenTextDetails: data['hiddenTextDetails'] is List
          ? (data['hiddenTextDetails'] as List)
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList()
          : null,
      emoji: data['emoji']?.toString(),
      commentaire: data['commentaire']?.toString(),
      qualite: data['qualite']?.toString() ?? 'normale',
      note: parsedNote,
      motsCles: keywords,
      photoUrls: data['photoUrls'] is List
          ? (data['photoUrls'] as List).whereType<String>().toList()
          : const [],
      videoUrls: data['videoUrls'] is List
          ? (data['videoUrls'] as List).whereType<String>().toList()
          : const [],
      reactions: reactionsMap,
      mentionedUserIds: data['mentionedUserIds'] is List
          ? (data['mentionedUserIds'] as List).whereType<String>().toList()
          : const [],
      isRepost: data['isRepost'] == true,
      repostedFromUserId: data['repostedFromUserId']?.toString(),
      repostedFromUserName: data['repostedFromUserName']?.toString(),
      cardColor: data['cardColor']?.toString(),
      conseilsIA: data['conseilsIA'] is List
          ? (data['conseilsIA'] as List).whereType<String>().toList()
          : null,
    );
  }

  bool isValid() {
    return (texte?.isNotEmpty ?? false) &&
        (texte?.length ?? 0) <= 1000 &&
        date.isBefore(DateTime.now());
  }

  bool hasUserReacted(String userId, String emojiType) {
    return reactions[emojiType]?.contains(userId) ?? false;
  }

  void toggleReaction(String userId, String emojiType) {
    if (hasUserReacted(userId, emojiType)) {
      reactions[emojiType]?.remove(userId);
      if (reactions[emojiType]?.isEmpty ?? false) {
        reactions.remove(emojiType);
      }
    } else {
      if (!reactions.containsKey(emojiType)) {
        reactions[emojiType] = [];
      }
      reactions[emojiType]?.add(userId);
    }
  }

  int getReactionCount(String emojiType) {
    return reactions[emojiType]?.length ?? 0;
  }
}
