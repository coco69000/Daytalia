# -*- coding: utf-8 -*-
path = r"lib/profiluser_page.dart"
with open(path, "r", encoding="utf-8") as f:
    content = f.read()

# Add import
if "app_localizations.dart" not in content:
    content = "import 'l10n/app_localizations.dart';\n" + content

replacements = [
    (
        "title: const Text('Personnes qui ont aimé ce profil'),",
        "title: Text(AppLocalizations.of(context)?.peopleWhoLikedProfile ?? 'Personnes qui ont aimé ce profil'),"
    ),
    (
        'child: Text("Personne n\'a encore aimé ce profil."),',
        'child: Text(AppLocalizations.of(context)?.noOneLikedYet ?? "Personne n\'a encore aimé ce profil."),'
    ),
    (
        "child: const Text('Fermer'),",
        "child: Text(AppLocalizations.of(context)?.closeBtn ?? 'Fermer'),"
    ),
    (
        "Text(\n                'Niveau de Vie',",
        "Text(\n                AppLocalizations.of(context)?.qualityOfLifeLabel ?? 'Niveau de Vie',"
    ),
    (
        "Text(\n                  'Mode Fidélité',",
        "Text(\n                  AppLocalizations.of(context)?.loyaltyModeLabel ?? 'Mode Fidélité',"
    ),
    (
        "Text(\n                \"L'autobiographie de cet utilisateur est privée.\",",
        "Text(\n                AppLocalizations.of(context)?.autobiographyIsPrivate ?? \"L'autobiographie de cet utilisateur est privée.\","
    ),
    (
        '_isAutobiographieVisible\n                ? "Masquer l\'Autobiographie"\n                : "Voir l\'Autobiographie",',
        '_isAutobiographieVisible ? (AppLocalizations.of(context)?.hideAutobiographyBtn ?? "Masquer l\'Autobiographie") : (AppLocalizations.of(context)?.viewAutobiographyBtn ?? "Voir l\'Autobiographie"),'
    ),
    (
        'Text(\n                "Cette autobiographie n\'a pas encore de chapitres.",',
        'Text(\n                AppLocalizations.of(context)?.autobiographyNoChapters ?? "Cette autobiographie n\'a pas encore de chapitres.",'
    ),
    (
        "Text(\n            'Chapitre $chapterNumber',",
        "Text(\n            '${AppLocalizations.of(context)?.chapterTitle ?? 'Chapitre'} $chapterNumber',"
    ),
    (
        "Text(\n            \"Journée d'aujourd'hui\",",
        "Text(\n            AppLocalizations.of(context)?.todayJourneeTitle ?? \"Journée d'aujourd'hui\","
    ),
    (
        "child: Text(\n                        'Aucune journée publiée aujourd\\'hui.',",
        "child: Text(\n                        AppLocalizations.of(context)?.noJourneePublishedToday ?? 'Aucune journée publiée aujourd\\'hui.',"
    ),
    (
        "child: Text(\n                'Signaler',",
        "child: Text(\n                AppLocalizations.of(context)?.reportUserMenu ?? 'Signaler',"
    ),
    (
        "child: Text(\n                \"Supprimer l'ami\",",
        "child: Text(\n                AppLocalizations.of(context)?.removeFriendMenu ?? \"Supprimer l'ami\","
    ),
    (
        "child: Text('Bloquer', style: TextStyle(color: Colors.redAccent)),",
        "child: Text(AppLocalizations.of(context)?.blockUserMenu ?? 'Bloquer', style: const TextStyle(color: Colors.redAccent)),"
    ),
    (
        "title: Text('Signaler @$username'),",
        "title: Text('${AppLocalizations.of(context)?.reportUserDialogTitle ?? 'Signaler'} @$username'),"
    ),
    (
        "hintText: 'Précisez la raison (faux profil, harcèlement...)',",
        "hintText: AppLocalizations.of(context)?.reportReasonHint ?? 'Précisez la raison (faux profil, harcèlement...)',"
    ),
    (
        "content: const Text('Profil signalé à la modération.'),",
        "content: Text(AppLocalizations.of(context)?.reportedToModeration ?? 'Profil signalé à la modération.'),"
    ),
    (
        "title: Text('Bloquer @$username ?'),",
        "title: Text('${AppLocalizations.of(context)?.blockUserDialogTitle ?? 'Bloquer'} @$username ?'),"
    ),
    (
        "content: const Text(\n          'Vous ne verrez plus les publications de cet utilisateur, '\n          'et il ne pourra plus interagir avec votre profil.',\n        ),",
        "content: Text(AppLocalizations.of(context)?.blockUserDialogContent ?? 'Vous ne verrez plus les publications de cet utilisateur, et il ne pourra plus interagir avec votre profil.'),"
    ),
    (
        "SnackBar(content: Text('@$username a été bloqué(e).'),",
        "SnackBar(content: Text('@$username ${AppLocalizations.of(context)?.userBlockedMessage ?? 'a été bloqué(e).'}'),"
    ),
    (
        "title: Text('Supprimer @$username de vos amis ?'),",
        "title: Text('${AppLocalizations.of(context)?.removeFriendDialogTitle ?? 'Supprimer'} @$username ?'),"
    ),
    (
        "content: const Text('Cet utilisateur ne fera plus partie de votre liste d\\'amis.'),",
        "content: Text(AppLocalizations.of(context)?.removeFriendDialogContent ?? 'Cet utilisateur ne fera plus partie de votre liste d\\'amis.'),"
    ),
    (
        "SnackBar(content: Text('@$username a été retiré(e) de vos amis.'),",
        "SnackBar(content: Text('@$username ${AppLocalizations.of(context)?.friendRemovedMessage ?? 'a été retiré(e) de vos amis.'}'),"
    ),
    (
        "content: const Text(\n          'Likes bloqués en raison du spam.',\n        ),",
        "content: Text(AppLocalizations.of(context)?.likesBlockedSpam ?? 'Likes bloqués en raison du spam.'),"
    ),
    (
        "content: Text(\n            'Avertissement de spam (${_spamWarningCount}/3). Veuillez cliquer sur le cœur.',\n          ),",
        "content: Text('${AppLocalizations.of(context)?.spamWarningMessage ?? 'Avertissement de spam.'} ($_spamWarningCount/3)'),"
    )
]

for old, new in replacements:
    if old in content:
        content = content.replace(old, new)
    else:
        print(f"Warning: pattern not found: {old[:40]}...")

with open(path, "w", encoding="utf-8") as f:
    f.write(content)

print("Updated profiluser_page.dart successfully")
