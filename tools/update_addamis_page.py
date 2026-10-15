# -*- coding: utf-8 -*-
import re

path = r"lib/addamis_page.dart"
with open(path, "r", encoding="utf-8") as f:
    content = f.read()

# Add import
if "app_localizations.dart" not in content:
    content = "import 'l10n/app_localizations.dart';\n" + content

# Replace strings
replacements = [
    (
        "title: const Text('Gestion des amis'),",
        "title: Text(AppLocalizations.of(context)?.friendsManagementTitle ?? 'Gestion des amis'),"
    ),
    (
        "const Tab(text: 'Rechercher'),",
        "Tab(text: AppLocalizations.of(context)?.tabSearch ?? 'Rechercher'),"
    ),
    (
        "Tab(text: 'Demandes (${_friendRequests.length})'),",
        "Tab(text: '${AppLocalizations.of(context)?.tabRequests ?? 'Demandes'} (${_friendRequests.length})'),"
    ),
    (
        "Tab(text: 'Amis (${_friends.length})'),",
        "Tab(text: '${AppLocalizations.of(context)?.tabFriends ?? 'Amis'} (${_friends.length})'),"
    ),
    (
        "hintText: 'Rechercher par pseudo',",
        "hintText: AppLocalizations.of(context)?.searchByUsernameHint ?? 'Rechercher par pseudo',"
    ),
    (
        "'Aucun résultat',",
        "AppLocalizations.of(context)?.noResultsFound ?? 'Aucun résultat',"
    ),
    (
        "_buildSuggestionCategory('Retrouvés dans vos contacts', _contactsOnApp),",
        "_buildSuggestionCategory(AppLocalizations.of(context)?.foundInContactsTitle ?? 'Retrouvés dans vos contacts', _contactsOnApp),"
    ),
    (
        "_buildSuggestionCategory('Personnes que vous pourriez connaître', _suggestions),",
        "_buildSuggestionCategory(AppLocalizations.of(context)?.peopleYouMayKnowTitle ?? 'Personnes que vous pourriez connaître', _suggestions),"
    ),
    (
        "_buildInviteCategory('Inviter des amis', _contactsToInvite),",
        "_buildInviteCategory(AppLocalizations.of(context)?.inviteFriendsTitle ?? 'Inviter des amis', _contactsToInvite),"
    ),
    (
        "'Aucune suggestion pour le moment. Essayez de rechercher un ami !',",
        "AppLocalizations.of(context)?.noSuggestionsPrompt ?? 'Aucune suggestion pour le moment. Essayez de rechercher un ami !',"
    ),
    (
        "\"Autorisez l'accès à vos contacts pour trouver vos amis plus facilement.\",",
        "AppLocalizations.of(context)?.contactsPermissionPrompt ?? \"Autorisez l'accès à vos contacts pour trouver vos amis plus facilement.\","
    ),
    (
        "child: const Text(\"Ouvrir les paramètres\"),",
        "child: Text(AppLocalizations.of(context)?.openSettingsBtn ?? \"Ouvrir les paramètres\"),"
    ),
    (
        "statusLabel: title == 'Retrouvés dans vos contacts' ? 'est sur Daytalia' : null,",
        "statusLabel: (title == 'Retrouvés dans vos contacts' || title == (AppLocalizations.of(context)?.foundInContactsTitle ?? 'Retrouvés dans vos contacts')) ? (AppLocalizations.of(context)?.isOnDaytaliaLabel ?? 'est sur Daytalia') : null,"
    ),
    (
        'contact.displayName ?? "Contact sans nom",',
        'contact.displayName ?? (AppLocalizations.of(context)?.unnamedContactLabel ?? "Contact sans nom"),'
    ),
    (
        'contact.phones?.isNotEmpty == true ? contact.phones!.first.number ?? "" : "Numéro inconnu",',
        'contact.phones?.isNotEmpty == true ? contact.phones!.first.number ?? "" : (AppLocalizations.of(context)?.unknownNumberLabel ?? "Numéro inconnu"),'
    ),
    (
        "child: const Text('Inviter'),",
        "child: Text(AppLocalizations.of(context)?.inviteBtn ?? 'Inviter'),"
    ),
    (
        "child: const Text('Ajouter'),",
        "child: Text(AppLocalizations.of(context)?.addFriendBtn ?? 'Ajouter'),"
    ),
    (
        "'Aucune demande d\\'ami',",
        "AppLocalizations.of(context)?.noFriendRequestsLabel ?? 'Aucune demande d\\'ami',"
    ),
    (
        "'Vous n\\'avez pas encore d\\'amis',",
        "AppLocalizations.of(context)?.noFriendsYetLabel ?? 'Vous n\\'avez pas encore d\\'amis',"
    ),
    (
        "title: const Text('Supprimer un ami'),",
        "title: Text(AppLocalizations.of(context)?.deleteFriendDialogTitle ?? 'Supprimer un ami'),"
    ),
    (
        "content: Text('Êtes-vous sûr de vouloir supprimer $friendName de vos amis ?'),",
        "content: Text('${AppLocalizations.of(context)?.deleteFriendConfirmMessage ?? 'Êtes-vous sûr de vouloir supprimer cet ami ?'} ($friendName)'),"
    ),
    (
        "tooltip: 'Supprimer cet ami',",
        "tooltip: AppLocalizations.of(context)?.deleteFriendTooltip ?? 'Supprimer cet ami',"
    ),
    (
        "const SnackBar(content: Text('Demande d\\'ami déjà envoyée'))",
        "SnackBar(content: Text(AppLocalizations.of(context)?.friendRequestAlreadySent ?? 'Demande d\\'ami déjà envoyée'))"
    ),
    (
        "const SnackBar(content: Text('Cet utilisateur vous a déjà envoyé une demande.'))",
        "SnackBar(content: Text(AppLocalizations.of(context)?.userAlreadySentRequest ?? 'Cet utilisateur vous a déjà envoyé une demande.'))"
    ),
    (
        "const SnackBar(content: Text('Vous êtes déjà amis'))",
        "SnackBar(content: Text(AppLocalizations.of(context)?.alreadyFriendsMessage ?? 'Vous êtes déjà amis'))"
    ),
    (
        "const SnackBar(content: Text('Demande d\\'ami envoyée'))",
        "SnackBar(content: Text(AppLocalizations.of(context)?.friendRequestSentMessage ?? 'Demande d\\'ami envoyée'))"
    ),
    (
        "SnackBar(content: Text('Erreur lors de l\\'envoi de la demande : $e'))",
        "SnackBar(content: Text('${AppLocalizations.of(context)?.friendRequestSendError ?? 'Erreur lors de l\\'envoi de la demande :'} $e'))"
    ),
    (
        "SnackBar(content: Text(accept ? 'Ami ajouté' : 'Demande refusée'))",
        "SnackBar(content: Text(accept ? (AppLocalizations.of(context)?.friendAddedMessage ?? 'Ami ajouté') : (AppLocalizations.of(context)?.requestDeclinedMessage ?? 'Demande refusée')))"
    ),
    (
        "SnackBar(content: Text('$friendName a été supprimé(e) de vos amis.'))",
        "SnackBar(content: Text('$friendName ${AppLocalizations.of(context)?.friendRemovedSuccess ?? 'a été supprimé(e) de vos amis.'}'))"
    ),
    (
        "SnackBar(content: Text('Erreur lors de la suppression : $e'))",
        "SnackBar(content: Text('${AppLocalizations.of(context)?.friendDeleteError ?? 'Erreur lors de la suppression :'} $e'))"
    ),
    (
        "const SnackBar(content: Text(\"Impossible d'ouvrir l'application SMS.\"))",
        "SnackBar(content: Text(AppLocalizations.of(context)?.cannotOpenSmsApp ?? \"Impossible d'ouvrir l'application SMS.\"))"
    ),
    (
        "const SnackBar(content: Text(\"Une erreur est survenue lors de l'invitation.\"))",
        "SnackBar(content: Text(AppLocalizations.of(context)?.inviteErrorOccurred ?? \"Une erreur est survenue lors de l'invitation.\"))"
    )
]

for old, new in replacements:
    if old in content:
        content = content.replace(old, new)
    else:
        print(f"Warning: pattern not found: {old[:40]}...")

with open(path, "w", encoding="utf-8") as f:
    f.write(content)

print("Updated addamis_page.dart successfully")
