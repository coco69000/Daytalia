// dans souvenir_model.dart

import 'package:cloud_firestore/cloud_firestore.dart';

enum SouvenirQualite { nostalgie, jamaisOublie, bonheur }

class SouvenirModel {
  final String? id;
  final String userId;
  final String texte;
  final DateTime date;
  final bool estPublic;
  final SouvenirQualite qualite;
  final String? cardColor;
  final int noteQualite;
  int qualiteDeVieActuelle;
  final List<String> photoUrls; // CHANGEMENT ICI: N'est plus nullable (List<String>?)
  final List<String> videoUrls;

  final bool isRepost;
  final String? repostedFromUserId;
  final String? repostedFromUserName;

  SouvenirModel({
    this.id,
    required this.userId,
    required this.texte,
    required this.date,
    this.cardColor,
    required this.estPublic,
    required this.qualite,
    required this.noteQualite,
    this.qualiteDeVieActuelle = 50,
    this.photoUrls = const [], // CHANGEMENT ICI: Valeur par défaut liste vide
    this.videoUrls = const [],
    this.isRepost = false,
    this.repostedFromUserId,
    this.repostedFromUserName,
  });

  factory SouvenirModel.fromFirestore(DocumentSnapshot doc) {
    final Map<String, dynamic> data =
        doc.data() as Map<String, dynamic>? ?? {};

    final dynamic photoUrlsFromDb = data['photoUrls'];
    final List<String> parsedPhotoUrls = photoUrlsFromDb is List
        ? photoUrlsFromDb.whereType<String>().toList()
        : <String>[];

    final dynamic videoUrlsFromDb = data['videoUrls'];
    final List<String> parsedVideoUrls = videoUrlsFromDb is List
        ? videoUrlsFromDb.whereType<String>().toList()
        : <String>[];

    final dynamic rawDate = data['date'];
    final DateTime parsedDate =
        rawDate is Timestamp ? rawDate.toDate() : DateTime.now();

    return SouvenirModel(
      id: doc.id,
      userId: data['userId']?.toString() ?? '',
      texte: data['texte']?.toString() ?? '',
      date: parsedDate,
      estPublic: data['estPublic'] == true,
      qualite: SouvenirQualite.values.firstWhere(
        (e) => e.name == data['qualite'],
        orElse: () => SouvenirQualite.nostalgie,
      ),
      noteQualite: (data['noteQualite'] as num?)?.toInt() ?? 0,
      qualiteDeVieActuelle:
          (data['qualiteDeVieActuelle'] as num?)?.toInt() ?? 50,
      photoUrls: parsedPhotoUrls,
      videoUrls: parsedVideoUrls,
      isRepost: data['isRepost'] == true,
      repostedFromUserId: data['repostedFromUserId']?.toString(),
      repostedFromUserName: data['repostedFromUserName']?.toString(),
      cardColor: data['cardColor']?.toString(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'userId': userId,
      'texte': texte,
      'date': date,
      'estPublic': estPublic,
      'qualite': qualite.name,
      'noteQualite': noteQualite,
      'cardColor': cardColor,
      'qualiteDeVieActuelle': qualiteDeVieActuelle,
      'photoUrls': photoUrls,
      'videoUrls': videoUrls,
      'isRepost': isRepost,
      'repostedFromUserId': repostedFromUserId,
      'repostedFromUserName': repostedFromUserName,
    };
  }
}