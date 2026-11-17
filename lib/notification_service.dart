import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

const String ONE_SIGNAL_APP_ID = '83c44506-2022-4432-a8fe-004e4406416e';

class NotificationService {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Enregistre une demande de notification dans la file `notification_queue`.
  /// La Cloud Function `processNotificationQueue` s'occupe de l'envoi réel avec les clés sécurisées côté serveur.
  static Future<void> sendTargetedNotification({
    required String receiverId,
    required String title,
    required String message,
    required String notifType,
    Map<String, dynamic>? extraData,
  }) async {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return;

    try {
      await _firestore.collection('notification_queue').add({
        'senderId': currentUser.uid,
        'senderName': currentUser.displayName ?? 'Un ami',
        'receiverId': receiverId,
        'title': title,
        'message': message,
        'notifType': notifType,
        if (extraData != null) 'extraData': extraData,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('[NotificationService] Erreur mise en file notification: $e');
    }
  }

  static Future<void> notifyFriendRequest({
    required String receiverId,
    required String senderName,
  }) async {
    await sendTargetedNotification(
      receiverId: receiverId,
      title: 'Nouvelle demande d\'ami',
      message: '$senderName vous a envoyé une demande d\'ami.',
      notifType: 'demande_amis',
    );
  }

  static Future<void> notifyOwnerOnInteraction({
    required String journeeId,
    required String interactorName,
    required String action,
  }) async {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return;

    final journeeDoc =
        await _firestore.collection('journees').doc(journeeId).get();
    if (!journeeDoc.exists) return;

    final data = journeeDoc.data();
    if (data == null) return;

    final ownerId = data['userId'] as String?;
    if (ownerId == null || ownerId == currentUser.uid) return;

    // Détection robuste insensible aux problèmes d'encodage
    final notifType = action.toLowerCase().contains('comment') ? 'commentaires' : 'reactions';
    await sendTargetedNotification(
      receiverId: ownerId,
      title: 'Nouvelle interaction !',
      message: '$interactorName a $action votre journée.',
      notifType: notifType,
      extraData: {'journeeId': journeeId},
    );
  }

  static Future<void> notifyMention(
    String receiverId,
    String authorName,
  ) async {
    await sendTargetedNotification(
      receiverId: receiverId,
      title: 'Vous avez été mentionné',
      message: '$authorName vous a mentionné dans une publication.',
      notifType: 'mentions_tags',
    );
  }

  static Future<void> notifyFriendsOfNewPost(String authorName) async {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return;

    final friendsSnapshot =
        await _firestore
            .collection('friends')
            .where('users', arrayContains: currentUser.uid)
            .get();

    final friendIds =
        friendsSnapshot.docs
            .expand((doc) => List<String>.from(doc['users']))
            .toSet()
          ..remove(currentUser.uid);

    for (final friendId in friendIds) {
      await sendTargetedNotification(
        receiverId: friendId,
        title: 'Nouvelle journée !',
        message: '$authorName a partagé sa journée.',
        notifType: 'post_amis',
      );
    }
  }
}

