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
    String? senderName,
    Map<String, dynamic>? extraData,
  }) async {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return;

    try {
      await _firestore.collection('notification_queue').add({
        'senderId': currentUser.uid,
        'senderName': senderName ?? currentUser.displayName ?? 'Un ami',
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

    try {
      final journeeDoc =
          await _firestore.collection('journees').doc(journeeId).get();
      if (!journeeDoc.exists) return;

      final data = journeeDoc.data();
      if (data == null) return;

      final ownerId = data['userId'] as String?;
      if (ownerId == null || ownerId == currentUser.uid) return;

      // Détection robuste insensible aux problèmes d'encodage
      final notifType =
          action.toLowerCase().contains('comment') ? 'commentaires' : 'reactions';
      await sendTargetedNotification(
        receiverId: ownerId,
        title: 'Nouvelle interaction !',
        message: '$interactorName a $action votre journée.',
        notifType: notifType,
        senderName: interactorName,
        extraData: {'journeeId': journeeId},
      );
    } catch (e) {
      debugPrint('[NotificationService] Erreur notifyOwnerOnInteraction: $e');
    }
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

    try {
      final friendsSnapshot =
          await _firestore
              .collection('friends')
              .where('users', arrayContains: currentUser.uid)
              .get();

      final friendIds =
          friendsSnapshot.docs
              .expand((doc) {
                final users = doc.data()['users'];
                return users is List ? users.whereType<String>() : const <String>[];
              })
              .toSet()
            ..remove(currentUser.uid);

      if (friendIds.isEmpty) return;

      final idsList = friendIds.toList();
      const batchLimit = 450;
      for (int i = 0; i < idsList.length; i += batchLimit) {
        final chunk = idsList.sublist(
          i,
          (i + batchLimit > idsList.length) ? idsList.length : i + batchLimit,
        );
        final batch = _firestore.batch();
        for (final friendId in chunk) {
          final ref = _firestore.collection('notification_queue').doc();
          batch.set(ref, {
            'senderId': currentUser.uid,
            'senderName': authorName,
            'receiverId': friendId,
            'title': 'Nouvelle journée !',
            'message': '$authorName a partagé sa journée.',
            'notifType': 'post_amis',
            'createdAt': FieldValue.serverTimestamp(),
          });
        }
        await batch.commit();
      }
    } catch (e) {
      debugPrint('[NotificationService] Erreur notifyFriendsOfNewPost: $e');
    }
  }
}

