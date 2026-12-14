import 'dart:async';
import 'l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:permission_handler/permission_handler.dart' as ph;
import 'package:url_launcher/url_launcher.dart';
import 'notification_service.dart';
import 'profiluser_page.dart';
import 'theme_manager.dart'; // Ajoutez cette ligne si elle n'y est pas
class AddFriendsPage extends StatefulWidget {
  const AddFriendsPage({super.key});

  @override
  _AddFriendsPageState createState() => _AddFriendsPageState();
}

class _AddFriendsPageState extends State<AddFriendsPage>
    with SingleTickerProviderStateMixin {
  final TextEditingController _searchController = TextEditingController();
  List<Map<String, dynamic>> _searchResults = [];
  bool _isLoading = false;
  late TabController _tabController;
  List<Map<String, dynamic>> _friendRequests = [];
  List<Map<String, dynamic>> _friends = [];

  List<Map<String, dynamic>> _suggestions = [];
  List<Map<String, dynamic>> _contactsOnApp = [];
  List<Contact> _contactsToInvite = [];
  bool _isLoadingSuggestions = false;
  ph.PermissionStatus? _contactPermissionStatus;
  StreamSubscription<QuerySnapshot>? _friendRequestsSubscription;

  String _normalizePhoneNumber(String value) {
    return value.replaceAll(RegExp(r'[^\d+]'), '');
  }

  Set<String> _phoneNumberVariants(String value) {
    final raw = _normalizePhoneNumber(value);
    if (raw.isEmpty) return {};

    final digitsOnly = raw.replaceAll(RegExp(r'\D'), '');
    if (digitsOnly.isEmpty) return {};

    final variants = <String>{};

    // Normalisation au format international E.164
    if (raw.startsWith('+')) {
      variants.add(raw);
    } else if (raw.startsWith('00') && digitsOnly.length > 2) {
      // 0033... -> +33...
      variants.add('+${digitsOnly.substring(2)}');
    } else if (digitsOnly.startsWith('0') && digitsOnly.length == 10) {
      // Numéro français classique 06... ou 07... -> +336...
      variants.add('+33${digitsOnly.substring(1)}');
    } else if (digitsOnly.startsWith('33') && digitsOnly.length == 11) {
      // 336... -> +336...
      variants.add('+$digitsOnly');
    } else {
      // Format générique international
      variants.add('+$digitsOnly');
    }

    // Version en chiffres purs (sans '+') pour compatibilité
    variants.add(digitsOnly);

    return variants;
  }

  final Set<String> _processingRequestIds = {};
  final Set<String> _sendingFriendUserIds = {};

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    // _loadThemePreferences(); // SUPPRIMÉ
    _loadFriendRequests();
    _loadFriends().then((_) {
      if (mounted) _loadAllSuggestions();
    });

    _searchController.addListener(() {
      if (_searchController.text.isEmpty) {
        setState(() {
          _searchResults = [];
        });
      }
    });
  }

  void _searchUsers() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final currentUser = FirebaseAuth.instance.currentUser;
      final query = _searchController.text.trim().toLowerCase();

      if (query.isEmpty) {
        setState(() {
          _searchResults = [];
          _isLoading = false;
        });
        return;
      }

      // Recherche tolérante par mots-clés normalisés
      var results = await FirebaseFirestore.instance
          .collection('users')
          .where('searchKeywords', arrayContains: query)
          .limit(15)
          .get();

      // Rétrocompatibilité : si aucun résultat, recherche par préfixe username
      if (results.docs.isEmpty) {
        results = await FirebaseFirestore.instance
            .collection('users')
            .where('username', isGreaterThanOrEqualTo: query)
            .where('username', isLessThan: '$query\uf8ff')
            .limit(15)
            .get();
      }

      if (!mounted) return;
      setState(() {
        final myFriendIds = _friends.map((f) => f['id'] as String).toSet();
        _searchResults =
            results.docs
                .where(
                  (doc) =>
                      doc.id != currentUser?.uid &&
                      !myFriendIds.contains(doc.id),
                )
                .map(
                  (doc) => {
                    'id': doc.id,
                    'name': doc.data()['name'] ?? '',
                    'username': doc.data()['username'] ?? '',
                    'profilePicUrl': doc.data()['profileImageUrl'] ?? doc.data()['profilePicUrl'] ?? '',
                  },
                )
                .toList();
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Erreur de recherche : $e')));
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _loadFriendRequests() {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return;

    _friendRequestsSubscription?.cancel();
    _friendRequestsSubscription = FirebaseFirestore.instance
        .collection('friend_requests')
        .where('receiverId', isEqualTo: currentUser.uid)
        .where('status', isEqualTo: 'pending')
        .snapshots()
        .listen((snapshot) async {
          if (snapshot.docs.isEmpty) {
            if (mounted) setState(() => _friendRequests = []);
            return;
          }

          // 1. Récupération des IDs d'expéditeurs uniques
          final senderIds = snapshot.docs
              .map((doc) => doc.data()['senderId'] as String?)
              .whereType<String>()
              .toSet()
              .toList();

          if (senderIds.isEmpty) {
            if (mounted) setState(() => _friendRequests = []);
            return;
          }

          // 2. Requête par paquets de 30 (limite Firestore whereIn)
          final Map<String, Map<String, dynamic>> sendersData = {};
          const chunkSize = 30;
          for (var i = 0; i < senderIds.length; i += chunkSize) {
            final chunk = senderIds.sublist(
              i,
              i + chunkSize > senderIds.length ? senderIds.length : i + chunkSize,
            );
            final usersSnap = await FirebaseFirestore.instance
                .collection('users')
                .where(FieldPath.documentId, whereIn: chunk)
                .get();
            for (var doc in usersSnap.docs) {
              sendersData[doc.id] = doc.data();
            }
          }

          // 3. Assemblage des résultats sans requêtes supplémentaires
          final List<Map<String, dynamic>> requests = [];
          for (var doc in snapshot.docs) {
            final sId = doc.data()['senderId'];
            final uData = sendersData[sId];
            if (uData != null) {
              requests.add({
                'requestId': doc.id,
                'senderId': sId,
                'name': uData['name'] ?? '',
                'username': uData['username'] ?? '',
                'profilePicUrl': uData['profileImageUrl'] ?? uData['profilePicUrl'] ?? '',
              });
            }
          }

          if (mounted) {
            setState(() {
              _friendRequests = requests;
            });
          }
        }, onError: (e) {
          debugPrint("Erreur lors de l'écoute des demandes : $e");
        });
  }

  Future<void> _loadFriends() async {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return;
    print("[DEBUG] _loadFriends: Début du chargement des amis.");
    try {
      final snapshot =
          await FirebaseFirestore.instance
              .collection('friends')
              .where('users', arrayContains: currentUser.uid)
              .get();

      final List<String> friendIds = [];
      final Map<String, String> friendshipIdByUserId = {};

      for (var doc in snapshot.docs) {
        final users = List<String>.from(doc.data()['users'] ?? []);
        final friendId = users.firstWhere(
          (id) => id != currentUser.uid,
          orElse: () => '',
        );
        if (friendId.isNotEmpty) {
          friendIds.add(friendId);
          friendshipIdByUserId[friendId] = doc.id;
        }
      }

      if (friendIds.isEmpty) {
        if (mounted) setState(() => _friends = []);
        return;
      }

      final List<Map<String, dynamic>> friendsList = [];
      const chunkSize = 30;
      for (int i = 0; i < friendIds.length; i += chunkSize) {
        final chunk = friendIds.sublist(
          i,
          (i + chunkSize > friendIds.length) ? friendIds.length : i + chunkSize,
        );
        final userDocs = await FirebaseFirestore.instance
            .collection('users')
            .where(FieldPath.documentId, whereIn: chunk)
            .get();

        for (var doc in userDocs.docs) {
          friendsList.add({
            'friendshipId': friendshipIdByUserId[doc.id] ?? '',
            'id': doc.id,
            'name': doc.data()['name'] ?? '',
            'username': doc.data()['username'] ?? '',
            'profilePicUrl': doc.data()['profileImageUrl'] ?? doc.data()['profilePicUrl'] ?? '',
          });
        }
      }

      if (mounted) {
        setState(() {
          _friends = friendsList;
        });
      }
      print(
        "[DEBUG] _loadFriends: Chargement terminé. Nombre d'amis trouvés : ${_friends.length}",
      );
    } catch (e) {
      print('[DEBUG] Erreur lors du chargement des amis : $e');
    }
  }

  Future<Set<String>> _getPendingUserIds() async {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return {};

    final pendingUserIds = <String>{};

    try {
      final results = await Future.wait([
        FirebaseFirestore.instance
            .collection('friend_requests')
            .where('senderId', isEqualTo: currentUser.uid)
            .where('status', isEqualTo: 'pending')
            .get(),
        FirebaseFirestore.instance
            .collection('friend_requests')
            .where('receiverId', isEqualTo: currentUser.uid)
            .where('status', isEqualTo: 'pending')
            .get(),
      ]);

      for (final doc in results[0].docs) {
        final rId = doc.data()['receiverId']?.toString();
        if (rId != null && rId.isNotEmpty) pendingUserIds.add(rId);
      }
      for (final doc in results[1].docs) {
        final sId = doc.data()['senderId']?.toString();
        if (sId != null && sId.isNotEmpty) pendingUserIds.add(sId);
      }
    } catch (e) {
      debugPrint("Erreur récupération pendingUserIds: $e");
      for (final req in _friendRequests) {
        final sId = req['senderId']?.toString();
        if (sId != null && sId.isNotEmpty) pendingUserIds.add(sId);
      }
    }

    return pendingUserIds;
  }

  Future<void> _loadAllSuggestions() async {
    if (!mounted) return;
    print("[DEBUG] _loadAllSuggestions: DÉBUT du chargement de toutes les suggestions.");
    setState(() => _isLoadingSuggestions = true);

    final pendingIds = await _getPendingUserIds();

    final results = await Future.wait([
      _getFriendsOfFriends(pendingIds),
      _getContactsOnApp(pendingIds),
    ]);

    final friendsOfFriends = results[0];
    final contactsOnApp = results[1];

    print("[DEBUG] _loadAllSuggestions: Amis d'amis reçus : ${friendsOfFriends.length}");
    print("[DEBUG] _loadAllSuggestions: Contacts sur l'app reçus : ${contactsOnApp.length}");

    final currentUserId = FirebaseAuth.instance.currentUser?.uid;
    final myFriendIds = _friends
        .map((friend) => friend['id']?.toString())
        .whereType<String>()
        .toSet();
    final contactIds = contactsOnApp
        .map((c) => c['id']?.toString())
        .whereType<String>()
        .toSet();

    // Ne garder dans les suggestions que les amis d'amis (exclure moi-même, mes amis, mes contacts sur l'app et les demandes en attente)
    final suggestionsFiltrees = <String, Map<String, dynamic>>{};
    for (final user in friendsOfFriends) {
      final id = user['id']?.toString();
      if (id == null || id.isEmpty) continue;
      if (id == currentUserId ||
          myFriendIds.contains(id) ||
          contactIds.contains(id) ||
          pendingIds.contains(id)) {
        continue;
      }
      suggestionsFiltrees[id] = user;
    }

    if (mounted) {
      setState(() {
        _suggestions = suggestionsFiltrees.values.toList();
        _isLoadingSuggestions = false;
      });
    }
    print(
      "[DEBUG] _loadAllSuggestions: FIN. Nombre total de suggestions uniques: ${_suggestions.length}. Contacts sur l'app: ${_contactsOnApp.length}. Contacts à inviter: ${_contactsToInvite.length}.",
    );
  }

  void _showFullScreenProfilePic(String? url) {
    if (url == null || url.isEmpty) return;

    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(16),
        child: Stack(
          alignment: Alignment.topRight,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: InteractiveViewer(
                child: Image.network(url, fit: BoxFit.contain),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.close, color: Colors.white, size: 30),
              onPressed: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    );
  }

  Future<List<Map<String, dynamic>>> _getFriendsOfFriends([Set<String>? pendingIds]) async {
    print("[DEBUG] _getFriendsOfFriends: DÉBUT de la recherche des amis d'amis.");
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null || _friends.isEmpty) {
      print("[DEBUG] _getFriendsOfFriends: Arrêt car l'utilisateur n'est pas connecté ou n'a pas d'amis.");
      return [];
    }

    try {
      final myFriendIds = _friends.map((f) => f['id'] as String).toList();
      final friendOfFriendIds = <String>{};

      final friendsToCheck = myFriendIds.take(10).toList();
      if (friendsToCheck.isEmpty) return [];

      final querySnapshot =
          await FirebaseFirestore.instance
              .collection('friends')
              .where('users', arrayContainsAny: friendsToCheck)
              .limit(50)
              .get();

      for (var doc in querySnapshot.docs) {
        final users = doc.data()['users'] as List;
        friendOfFriendIds.addAll(users.map((u) => u.toString()));
      }

      friendOfFriendIds.remove(currentUser.uid);
      friendOfFriendIds.removeAll(myFriendIds);
      if (pendingIds != null) {
        friendOfFriendIds.removeAll(pendingIds);
      }

      if (friendOfFriendIds.isEmpty) return [];

      final userDocs =
          await FirebaseFirestore.instance
              .collection('users')
              .where(
                FieldPath.documentId,
                whereIn: friendOfFriendIds.toList().take(20).toList(),
              )
              .get();

      final finalSuggestions =
          userDocs.docs
              .map(
                (doc) => {
                  'id': doc.id,
                  'name': doc.data()['name'] ?? '',
                  'username': doc.data()['username'] ?? '',
                  'profilePicUrl': doc.data()['profileImageUrl'] ?? doc.data()['profilePicUrl'] ?? '',
                },
              )
              .toList();
      return finalSuggestions;
    } catch (e) {
      print("[DEBUG] Erreur dans _getFriendsOfFriends: $e");
      return [];
    }
  }

  Future<void> _requestContactsWithDisclosure() async {
    final status = await ph.Permission.contacts.status;
    if (status.isGranted) {
      await _loadAllSuggestions();
      return;
    }

    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    final bool? accepted = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: Text(l10n?.contactsDisclosureTitle ?? 'Accès aux contacts'),
        content: Text(
          l10n?.contactsDisclosureMessage ??
              "Daytalia souhaite accéder à vos contacts pour retrouver vos amis déjà inscrits sur l'application et vous permettre d'inviter vos proches par SMS.\n\nLes numéros de téléphone de votre carnet d'adresses sont envoyés de manière sécurisée à nos serveurs uniquement pour cette recherche et ne sont ni conservés ni partagés avec des tiers.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n?.contactsDisclosureDecline ?? 'Refuser'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n?.contactsDisclosureAccept ?? 'Accepter et continuer'),
          ),
        ],
      ),
    );

    if (accepted != true || !mounted) return;

    if (status.isPermanentlyDenied) {
      await ph.openAppSettings();
      return;
    }

    final newStatus = await ph.Permission.contacts.request();
    if (mounted) {
      setState(() {
        _contactPermissionStatus = newStatus;
      });
    }
    if (newStatus.isGranted) {
      await _loadAllSuggestions();
    }
  }

  Future<List<Map<String, dynamic>>> _getContactsOnApp([Set<String>? pendingIds]) async {
    // Vérifie uniquement le statut sans déclencher la popup système automatiquement
    _contactPermissionStatus = await ph.Permission.contacts.status;
    if (_contactPermissionStatus != ph.PermissionStatus.granted) {
      if (mounted) setState(() {});
      return [];
    }

    try {
      final List<Contact> phoneContacts = await FlutterContacts.getAll(
        properties: {ContactProperty.name, ContactProperty.phone},
      );

      final List<String> phoneNumbers =
          phoneContacts
              .where((c) => c.phones.isNotEmpty)
              .expand((c) => c.phones.expand((p) => _phoneNumberVariants(p.number)))
              .toSet()
              .toList();

      if (phoneNumbers.isEmpty) return [];

      // Appel sécurisé à la Cloud Function findContactsOnApp
      final callable = FirebaseFunctions.instance.httpsCallable('findContactsOnApp');
      final result = await callable.call({'phoneNumbers': phoneNumbers});

      final List<dynamic> usersData = result.data['users'] ?? [];
      final List<Map<String, dynamic>> foundUsers =
          usersData.map((u) => Map<String, dynamic>.from(u as Map)).toList();

      // Tous les numéros présents sur l'application (amis inclus) ne doivent pas être invités par SMS
      final Set<String> foundNumbers = {};
      for (var u in foundUsers) {
        if (u['phoneNumber'] != null) {
          foundNumbers.addAll(_phoneNumberVariants(u['phoneNumber'].toString()));
        }
      }

      final contactsToInvite =
          phoneContacts.where((c) {
            if (c.phones.isEmpty) return false;
            final numberVariants = c.phones.expand((p) => _phoneNumberVariants(p.number));
            return numberVariants.every((number) => !foundNumbers.contains(number));
          }).toList();

      // Exclure moi-même, mes amis actuels et les demandes en attente
      final currentUserId = FirebaseAuth.instance.currentUser?.uid;
      final myFriendIds = _friends
          .map((f) => f['id']?.toString())
          .whereType<String>()
          .toSet();

      final List<Map<String, dynamic>> filteredContacts = foundUsers.where((u) {
        final id = u['id']?.toString();
        if (id == null || id.isEmpty) return false;
        if (id == currentUserId) return false;
        if (myFriendIds.contains(id)) return false;
        if (pendingIds != null && pendingIds.contains(id)) return false;
        return true;
      }).toList();

      if (mounted) {
        setState(() {
          _contactsOnApp = filteredContacts;
          _contactsToInvite = contactsToInvite;
        });
      }

      return filteredContacts;
    } catch (e) {
      debugPrint("[Contacts] Erreur sécurisée : $e");
      return [];
    }
  }

  void _inviteContact(Contact contact) async {
    if (contact.phones.isEmpty) return;
    final phoneNumber = contact.phones.first.number;

    final String message =
        AppLocalizations.of(context)?.inviteSmsMessage ??
        "Salut ! Rejoins-moi sur Daytalia : https://play.google.com/store/apps/details?id=com.parrel.daytalia";
    final Uri smsUri = Uri.parse(
      'sms:${Uri.encodeComponent(phoneNumber)}?body=${Uri.encodeComponent(message)}',
    );

    try {
      if (await canLaunchUrl(smsUri)) {
        await launchUrl(smsUri);
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context)?.cannotOpenSmsApp ?? "Impossible d'ouvrir l'application SMS.")),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context)?.inviteErrorOccurred ?? "Une erreur est survenue lors de l'invitation.")),
        );
      }
    }
  }

  Future<void> _sendFriendRequestNotification(
    String receiverId,
    String senderName,
  ) async {
    try {
      await NotificationService.notifyFriendRequest(
        receiverId: receiverId,
        senderName: senderName,
      );
    } catch (e) {
      print("Échec de l'envoi de la notification: $e");
    }
  }

  void _sendFriendRequest(String userId) async {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null || _sendingFriendUserIds.contains(userId)) return;
    _sendingFriendUserIds.add(userId);
    try {
      final friendRequestRef = FirebaseFirestore.instance.collection('friend_requests');
      final existingRequest =
          await friendRequestRef
              .where('senderId', isEqualTo: currentUser.uid)
              .where('receiverId', isEqualTo: userId)
              .get();
      if (existingRequest.docs.isNotEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(AppLocalizations.of(context)?.friendRequestAlreadySent ?? 'Demande d\'ami déjà envoyée')),
          );
        }
        return;
      }
      final existingRequestReverse =
          await friendRequestRef
              .where('senderId', isEqualTo: userId)
              .where('receiverId', isEqualTo: currentUser.uid)
              .get();
      if (existingRequestReverse.docs.isNotEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(AppLocalizations.of(context)?.userAlreadySentRequest ?? 'Cet utilisateur vous a déjà envoyé une demande.')),
          );
        }
        return;
      }
      final existingFriendship =
          await FirebaseFirestore.instance
              .collection('friends')
              .where('users', arrayContains: currentUser.uid)
              .get();
      final isAlreadyFriend = existingFriendship.docs.any(
        (doc) => (doc.data()['users'] as List).contains(userId),
      );
      if (isAlreadyFriend) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(AppLocalizations.of(context)?.alreadyFriendsMessage ?? 'Vous êtes déjà amis')),
          );
        }
        return;
      }
      await friendRequestRef.add({
        'senderId': currentUser.uid,
        'receiverId': userId,
        'status': 'pending',
        'timestamp': FieldValue.serverTimestamp(),
      });
      final senderDoc =
          await FirebaseFirestore.instance
              .collection('users')
              .doc(currentUser.uid)
              .get();
      final senderName = senderDoc.data()?['username'] ?? 'Quelqu\'un';
      await _sendFriendRequestNotification(userId, senderName);
      if (mounted) {
        setState(() {
          _suggestions.removeWhere((u) => u['id'] == userId);
          _contactsOnApp.removeWhere((u) => u['id'] == userId);
          _searchResults.removeWhere((u) => u['id'] == userId);
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context)?.friendRequestSentMessage ?? 'Demande d\'ami envoyée')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${AppLocalizations.of(context)?.friendRequestSendError ?? 'Erreur lors de l\'envoi de la demande :'} $e')),
        );
      }
    } finally {
      _sendingFriendUserIds.remove(userId);
    }
  }

  void _handleFriendRequest(String requestId, bool accept) async {
    if (_processingRequestIds.contains(requestId)) return;
    _processingRequestIds.add(requestId);
    try {
      final db = FirebaseFirestore.instance;
      final requestRef = db.collection('friend_requests').doc(requestId);
      final requestDoc = await requestRef.get();
      if (!requestDoc.exists) return;
      final requestData = requestDoc.data()!;

      final batch = db.batch();
      if (accept) {
        final newFriendRef = db.collection('friends').doc();
        batch.set(newFriendRef, {
          'users': [requestData['senderId'], requestData['receiverId']],
          'timestamp': FieldValue.serverTimestamp(),
        });
      }
      batch.delete(requestRef);
      await batch.commit();

      if (accept) {
        final myDoc =
            await db
                .collection('users')
                .doc(requestData['receiverId'])
                .get();
        final myName = myDoc.data()?['username'] ?? 'Quelqu\'un';

        await NotificationService.sendTargetedNotification(
          receiverId: requestData['senderId'],
          title: 'Demande acceptée !',
          message: '$myName a accepté votre demande d\'ami.',
          notifType: 'amis_retour',
          senderName: myName,
        );
        await _loadFriends();
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(accept ? (AppLocalizations.of(context)?.friendAddedMessage ?? 'Ami ajouté') : (AppLocalizations.of(context)?.requestDeclinedMessage ?? 'Demande refusée'))),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur lors du traitement de la demande : $e')),
        );
      }
    } finally {
      _processingRequestIds.remove(requestId);
    }
  }

  void _deleteFriend(String friendshipId, String friendName) async {
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) {
        return AlertDialog(
          title: Text(AppLocalizations.of(context)?.deleteFriendDialogTitle ?? 'Supprimer un ami'),
          content: Text('${AppLocalizations.of(context)?.deleteFriendConfirmMessage ?? 'Êtes-vous sûr de vouloir supprimer cet ami ?'} ($friendName)'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(AppLocalizations.of(context)?.cancel ?? 'Annuler'),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              style: TextButton.styleFrom(foregroundColor: Colors.red),
              child: Text(AppLocalizations.of(context)?.delete ?? 'Supprimer'),
            ),
          ],
        );
      },
    );

    // Vérification systématique après le dialogue
    if (confirm != true || !mounted) return;

    try {
      await FirebaseFirestore.instance
          .collection('friends')
          .doc(friendshipId)
          .delete();

      if (!mounted) return;
      setState(() {
        _friends.removeWhere((f) => f['friendshipId'] == friendshipId);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$friendName ${AppLocalizations.of(context)?.friendRemovedSuccess ?? 'a été supprimé(e) de vos amis.'}')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${AppLocalizations.of(context)?.friendDeleteError ?? 'Erreur lors de la suppression :'} $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDarkMode = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDarkMode ? Colors.black : Colors.white,
      appBar: AppBar(
        backgroundColor: isDarkMode ? Colors.black : theme.appBarTheme.backgroundColor,
        title: Text(AppLocalizations.of(context)?.friendsManagementTitle ?? 'Gestion des amis'),
        bottom: TabBar(
          controller: _tabController,
          labelColor: theme.colorScheme.primary,
          unselectedLabelColor: theme.textTheme.bodyMedium?.color?.withValues(alpha: 0.6),
          indicatorColor: theme.colorScheme.primary,
          tabs: [
            Tab(text: AppLocalizations.of(context)?.tabSearch ?? 'Rechercher'),
            Tab(text: '${AppLocalizations.of(context)?.tabRequests ?? 'Demandes'} (${_friendRequests.length})'),
            Tab(text: '${AppLocalizations.of(context)?.tabFriends ?? 'Amis'} (${_friends.length})'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildSearchTab(),
          _buildRequestsTab(),
          _buildFriendsTab(),
        ],
      ),
    );
  }

  Widget _buildSearchTab() {
    final theme = Theme.of(context);
    final isDarkMode = theme.brightness == Brightness.dark;
    final textColor = theme.textTheme.bodyMedium?.color;
    final cardColor = isDarkMode ? const Color(0xFF141416) : theme.cardColor;
    final bool isSearching = _searchController.text.isNotEmpty;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16.0),
          child: TextField(
            controller: _searchController,
            style: TextStyle(color: textColor),
            decoration: InputDecoration(
              hintText: AppLocalizations.of(context)?.searchByUsernameHint ?? 'Rechercher par pseudo',
              hintStyle: TextStyle(color: textColor?.withValues(alpha: 0.6)),
              suffixIcon: IconButton(
                icon: Icon(Icons.search, color: theme.iconTheme.color),
                onPressed: _searchUsers,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: textColor ?? Colors.grey),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: textColor?.withValues(alpha: 0.4) ?? Colors.grey),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: theme.primaryColor, width: 2),
              ),
              filled: true,
              fillColor: isDarkMode ? const Color(0xFF141416) : cardColor.withValues(alpha: 0.5),
            ),
            onChanged: (value) => setState(() {}),
            onSubmitted: (_) => _searchUsers(),
          ),
        ),
        Expanded(
          child: isSearching ? _buildSearchResultsList() : _buildSuggestionsSection(),
        ),
      ],
    );
  }

  Widget _buildSearchResultsList() {
    final textColor = Theme.of(context).textTheme.bodyMedium?.color;
    
    if (_isLoading) {
      return Center(child: CircularProgressIndicator(color: textColor));
    }
    if (_searchResults.isEmpty) {
      return Center(
        child: Text(
          AppLocalizations.of(context)?.noResultsFound ?? 'Aucun résultat',
          style: TextStyle(color: textColor?.withOpacity(0.7)),
        ),
      );
    }
    return ListView.builder(
      itemCount: _searchResults.length,
      itemBuilder: (context, index) {
        final user = _searchResults[index];
        return _buildUserTile(user);
      },
    );
  }

  Widget _buildSuggestionsSection() {
    final theme = Theme.of(context);
    final textColor = theme.textTheme.bodyMedium?.color;

    if (_isLoadingSuggestions) {
      return Center(child: CircularProgressIndicator(color: textColor));
    }
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 8.0),
      children: [
        if (_contactsOnApp.isNotEmpty)
          _buildSuggestionCategory(AppLocalizations.of(context)?.foundInContactsTitle ?? 'Retrouvés dans vos contacts', _contactsOnApp),
        if (_suggestions.isNotEmpty)
          _buildSuggestionCategory(AppLocalizations.of(context)?.peopleYouMayKnowTitle ?? 'Personnes que vous pourriez connaître', _suggestions),
        if (_contactsToInvite.isNotEmpty)
          _buildInviteCategory(AppLocalizations.of(context)?.inviteFriendsTitle ?? 'Inviter des amis', _contactsToInvite),
        if (_contactsOnApp.isEmpty &&
            _suggestions.isEmpty &&
            _contactsToInvite.isEmpty &&
            _contactPermissionStatus == ph.PermissionStatus.granted)
          Center(
            child: Padding(
              padding: const EdgeInsets.all(20.0),
              child: Text(
                AppLocalizations.of(context)?.noSuggestionsPrompt ?? 'Aucune suggestion pour le moment. Essayez de rechercher un ami !',
                textAlign: TextAlign.center,
                style: TextStyle(color: textColor?.withOpacity(0.7)),
              ),
            ),
          ),
        if (_contactPermissionStatus != ph.PermissionStatus.granted)
          Center(
            child: Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                children: [
                  Text(
                    AppLocalizations.of(context)?.contactsPermissionPrompt ?? "Autorisez l'accès à vos contacts pour trouver vos amis plus facilement.",
                    textAlign: TextAlign.center,
                    style: TextStyle(color: textColor?.withOpacity(0.7)),
                  ),
                  const SizedBox(height: 10),
                  ElevatedButton(
                    onPressed: _requestContactsWithDisclosure,
                    child: Text(
                      _contactPermissionStatus == ph.PermissionStatus.permanentlyDenied
                          ? (AppLocalizations.of(context)?.openSettingsBtn ?? "Ouvrir les paramètres")
                          : (AppLocalizations.of(context)?.findFriendsViaContactsBtn ?? "Trouver mes amis via mes contacts"),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildSuggestionCategory(String title, List<Map<String, dynamic>> users) {
    final textColor = Theme.of(context).textTheme.bodyMedium?.color;
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Text(
            title,
            style: TextStyle(
              color: textColor,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: users.length,
          itemBuilder: (context, index) => _buildUserTile(
            users[index],
            statusLabel: (title == 'Retrouvés dans vos contacts' || title == (AppLocalizations.of(context)?.foundInContactsTitle ?? 'Retrouvés dans vos contacts')) ? (AppLocalizations.of(context)?.isOnDaytaliaLabel ?? 'est sur Daytalia') : null,
          ),
        ),
        const Divider(height: 32),
      ],
    );
  }

  Widget _buildInviteCategory(String title, List<Contact> contacts) {
    final theme = Theme.of(context);
    final isDarkMode = theme.brightness == Brightness.dark;
    final textColor = theme.textTheme.bodyMedium?.color;
    final cardColor = isDarkMode ? const Color(0xFF141416) : theme.cardColor;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Text(
            title,
            style: TextStyle(
              color: textColor,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: contacts.length,
          itemBuilder: (context, index) {
            final contact = contacts[index];
            return Card(
              color: cardColor,
              margin: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: theme.primaryColor.withOpacity(0.2),
                  child: Text(
                    contact.displayName?.trim().isNotEmpty == true
                        ? contact.displayName!.trim().characters.first
                        : '?',
                    style: TextStyle(color: theme.primaryColor),
                  ),
                ),
                title: Text(
                  contact.displayName ?? (AppLocalizations.of(context)?.unnamedContactLabel ?? "Contact sans nom"),
                  style: TextStyle(color: textColor),
                ),
                subtitle: Text(
                  contact.phones?.isNotEmpty == true ? contact.phones!.first.number ?? "" : (AppLocalizations.of(context)?.unknownNumberLabel ?? "Numéro inconnu"),
                  style: TextStyle(color: textColor?.withOpacity(0.7)),
                ),
                trailing: ElevatedButton(
                  onPressed: () => _inviteContact(contact),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  child: Text(AppLocalizations.of(context)?.inviteBtn ?? 'Inviter'),
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildUserTile(Map<String, dynamic> user, {String? statusLabel}) {
    final theme = Theme.of(context);
    final isDarkMode = theme.brightness == Brightness.dark;
    final textColor = theme.textTheme.bodyMedium?.color;
    final iconColor = theme.iconTheme.color;
    final cardColor = isDarkMode ? const Color(0xFF141416) : theme.cardColor;
    final profilePicUrl = user['profilePicUrl'];

    return Card(
      color: cardColor,
      margin: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
      child: ListTile(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => ProfileUserPage(userId: user['id'])),
        ),
        leading: GestureDetector(
          onTap: () => _showFullScreenProfilePic(profilePicUrl?.toString()),
          child: CircleAvatar(
            backgroundImage: (profilePicUrl != null && profilePicUrl.isNotEmpty) ? NetworkImage(profilePicUrl) : null,
            backgroundColor: textColor?.withOpacity(0.2),
            child: (profilePicUrl == null || profilePicUrl.isEmpty) ? Icon(Icons.person, color: iconColor) : null,
          ),
        ),
        title: Text(user['name'], style: TextStyle(color: textColor)),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('@${user['username']}', style: TextStyle(color: textColor?.withOpacity(0.7))),
            if (statusLabel != null)
              Text(
                statusLabel,
                style: TextStyle(
                  color: Colors.green.shade700,
                  fontWeight: FontWeight.w600,
                ),
              ),
          ],
        ),
        trailing: ElevatedButton(
          onPressed: () => _sendFriendRequest(user['id']),
          style: ElevatedButton.styleFrom(
            backgroundColor: theme.primaryColor,
            foregroundColor: Colors.white,
          ),
          child: Text(AppLocalizations.of(context)?.addFriendBtn ?? 'Ajouter'),
        ),
      ),
    );
  }

  Widget _buildRequestsTab() {
    final theme = Theme.of(context);
    final isDarkMode = theme.brightness == Brightness.dark;
    final textColor = theme.textTheme.bodyMedium?.color;
    final iconColor = theme.iconTheme.color;
    final cardColor = isDarkMode ? const Color(0xFF141416) : theme.cardColor;

    return _friendRequests.isEmpty
        ? Center(
            child: Text(
              AppLocalizations.of(context)?.noFriendRequestsLabel ?? 'Aucune demande d\'ami',
              style: TextStyle(color: textColor?.withOpacity(0.7)),
            ),
          )
        : ListView.builder(
            itemCount: _friendRequests.length,
            itemBuilder: (context, index) {
              final request = _friendRequests[index];
              final profilePicUrl = request['profilePicUrl'];
              return Card(
                color: cardColor,
                margin: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 4.0),
                child: ListTile(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => ProfileUserPage(userId: request['senderId'])),
                  ),
                  leading: GestureDetector(
                    onTap: () => _showFullScreenProfilePic(profilePicUrl?.toString()),
                    child: CircleAvatar(
                      backgroundImage: (profilePicUrl != null && profilePicUrl.isNotEmpty) ? NetworkImage(profilePicUrl) : null,
                      backgroundColor: textColor?.withOpacity(0.2),
                      child: (profilePicUrl == null || profilePicUrl.isEmpty) ? Icon(Icons.person, color: iconColor) : null,
                    ),
                  ),
                  title: Text(request['name'], style: TextStyle(color: textColor)),
                  subtitle: Text('@${request['username']}', style: TextStyle(color: textColor?.withOpacity(0.7))),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.check, color: Colors.green),
                        onPressed: () => _handleFriendRequest(request['requestId'], true),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, color: Colors.red),
                        onPressed: () => _handleFriendRequest(request['requestId'], false),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
  }

  Widget _buildFriendsTab() {
    final theme = Theme.of(context);
    final isDarkMode = theme.brightness == Brightness.dark;
    final textColor = theme.textTheme.bodyMedium?.color;
    final iconColor = theme.iconTheme.color;
    final cardColor = isDarkMode ? const Color(0xFF141416) : theme.cardColor;

    return _friends.isEmpty
        ? Center(
            child: Text(
              AppLocalizations.of(context)?.noFriendsYetLabel ?? 'Vous n\'avez pas encore d\'amis',
              style: TextStyle(color: textColor?.withOpacity(0.7)),
            ),
          )
        : ListView.builder(
            itemCount: _friends.length,
            itemBuilder: (context, index) {
              final friend = _friends[index];
              final profilePicUrl = friend['profilePicUrl'];
              return Card(
                color: cardColor,
                margin: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 4.0),
                child: ListTile(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => ProfileUserPage(userId: friend['id'])),
                  ),
                  leading: GestureDetector(
                    onTap: () => _showFullScreenProfilePic(profilePicUrl?.toString()),
                    child: CircleAvatar(
                      backgroundImage: (profilePicUrl != null && profilePicUrl.isNotEmpty) ? NetworkImage(profilePicUrl) : null,
                      backgroundColor: textColor?.withOpacity(0.2),
                      child: (profilePicUrl == null || profilePicUrl.isEmpty) ? Icon(Icons.person, color: iconColor) : null,
                    ),
                  ),
                  title: Text(friend['name'], style: TextStyle(color: textColor)),
                  subtitle: Text('@${friend['username']}', style: TextStyle(color: textColor?.withOpacity(0.7))),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_forever, color: Colors.redAccent),
                    tooltip: AppLocalizations.of(context)?.deleteFriendTooltip ?? 'Supprimer cet ami',
                    onPressed: () => _deleteFriend(friend['friendshipId'], friend['name']),
                  ),
                ),
              );
            },
          );
  }

  @override
  void dispose() {
    _friendRequestsSubscription?.cancel();
    _searchController.dispose();
    _tabController.dispose();
    super.dispose();
  }
}