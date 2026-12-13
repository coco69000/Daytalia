#!/usr/bin/env python3
"""
Met à jour la fiche Google Play Store (ASO FR & EN) de Daytalia
via l'API officielle Google Play Developer (Android Publisher v3).

Usage :
  python tools/update_play_store_aso.py --dry-run
  python tools/update_play_store_aso.py --key tools/play-service-account.json
  python tools/update_play_store_aso.py --key chemin/vers/cle.json --changes-not-sent-for-review
"""

import argparse
import os
import sys

PACKAGE_NAME = "com.parrel.daytalia"
SCOPES = ["https://www.googleapis.com/auth/androidpublisher"]

LISTINGS = {
    "fr-FR": {
        "title": "Daytalia : Journal Intime IA",
        "shortDescription": "Journal intime, souvenirs, capsules temporelles et autobiographie générée par IA",
        "fullDescription": (
            "Transformez votre quotidien en une histoire inoubliable avec Daytalia — votre journal intime "
            "personnel, carnet de souvenirs et compagnon d'autobiographie enrichi par l'intelligence artificielle.\n\n"
            "Que vous souhaitiez noter vos pensées du jour, suivre votre humeur, conserver vos plus beaux souvenirs "
            "ou envoyer un message à votre futur moi, Daytalia réunit tout ce dont vous avez besoin dans un espace "
            "élégant, privé et sécurisé.\n\n"
            "✨ FONCTIONNALITÉS PRINCIPALES\n\n"
            "📖 Journal quotidien & Journée en direct\n"
            "• Racontez vos journées facilement avec du texte mis en forme, des photos et la dictée vocale.\n"
            "• Utilisez le mode « Journée en direct » pour capturer vos moments au fil de la journée jusqu'à minuit.\n"
            "• Évaluez votre ressenti et suivez l'évolution de vos journées et de votre bien-être mois après mois.\n\n"
            "🤖 Insights IA & Autobiographie automatique\n"
            "• Laissez l'IA analyser vos récits pour vous offrir des bilans mensuels personnalisés et des insights sur votre parcours.\n"
            "• Transformez automatiquement vos journées et souvenirs en chapitres d'autobiographie cohérents et émouvants.\n"
            "• Exportez votre histoire de vie en PDF ou Word pour la conserver ou l'imprimer.\n\n"
            "⏳ Capsules temporelles\n"
            "• Écrivez des lettres et des messages à votre futur moi, accompagnés de vos souvenirs du moment.\n"
            "• Choisissez la date d'ouverture et redécouvrez vos émotions des mois ou des années plus tard.\n\n"
            "💖 Souvenirs & Moments épinglés\n"
            "• Classez vos instants les plus précieux dans votre espace Memories.\n"
            "• Épinglez vos journées et souvenirs favoris sur votre profil pour les retrouver en un clin d'œil.\n\n"
            "👥 Partage maîtrisé avec vos amis\n"
            "• Ajoutez vos proches et choisissez librement quelles journées ou quels souvenirs partager.\n"
            "• Commentez, réagissez et partagez vos meilleurs moments tout en gardant votre espace intime 100 % privé.\n\n"
            "🔒 VIE PRIVÉE & SÉCURITÉ AVANT TOUT\n"
            "• Vos écrits sont privés par défaut et protégés par chiffrement HTTPS/TLS.\n"
            "• Conformité RGPD : aucune revente de vos données, aucune publicité intrusive.\n"
            "• Export de vos données et suppression définitive de votre compte accessibles en un clic.\n\n"
            "🎨 PERSONNALISATION COMPLÈTE\n"
            "• Mode clair ou sombre, thèmes de couleurs et cartes personnalisables selon votre style.\n"
            "• Disponible dans plus de 30 langues.\n\n"
            "Téléchargez Daytalia dès aujourd'hui et commencez à écrire, préserver et revivre l'histoire de votre vie !"
        ),
    },
    "en-US": {
        "title": "Daytalia: AI Diary & Journal",
        "shortDescription": "Daily journal, memory keeper, time capsules & AI autobiography. Private & safe",
        "fullDescription": (
            "Turn your everyday life into a timeless story with Daytalia — your personal daily journal, "
            "memory keeper, and AI-powered autobiography companion.\n\n"
            "Whether you want to reflect on your day, track your mood and feelings, preserve cherished memories, "
            "or send a letter to your future self, Daytalia brings everything together in a calm, private, "
            "and beautifully customizable space.\n\n"
            "✨ KEY FEATURES\n\n"
            "📖 Daily Journal & Live Day Mode\n"
            "• Capture your days effortlessly with rich text, photos, and voice-to-text dictation.\n"
            "• Use Live Day mode to log moments as they happen throughout the day until midnight.\n"
            "• Rate your daily mood and track your emotional journey and monthly averages over time.\n\n"
            "🤖 AI Insights & Automatic Autobiography\n"
            "• Get personalized monthly AI insights that highlight patterns, reflections, and growth across your journal entries.\n"
            "• Automatically turn your daily entries and memories into structured, beautifully written autobiography chapters.\n"
            "• Export your life story to PDF or Word anytime to keep, share, or print.\n\n"
            "⏳ Time Capsules\n"
            "• Write messages and seal memories for your future self to unlock on a chosen date.\n"
            "• Revisit your past thoughts, goals, and milestones months or years later.\n\n"
            "💖 Memory Keeping & Pinned Highlights\n"
            "• Organize your most meaningful moments in your dedicated Memories gallery.\n"
            "• Pin your favorite days and memories to your profile for instant access.\n\n"
            "👥 Optional Social Sharing with Friends\n"
            "• Connect with close friends and choose exactly which entries or memories stay private and which you share.\n"
            "• React, comment, and celebrate life's highlights together on your own terms.\n\n"
            "🔒 PRIVACY & SECURITY FIRST\n"
            "• Private by default with HTTPS/TLS encryption and strict access controls.\n"
            "• GDPR compliant: your personal stories are never sold or used for targeted ads.\n"
            "• Full data portability (PDF/Word export) and one-tap permanent account deletion.\n\n"
            "🎨 MAKE IT YOURS\n"
            "• Light & dark modes, custom accent colors, and personalized journal cards.\n"
            "• Available in 30+ languages.\n\n"
            "Download Daytalia today and start documenting, understanding, and cherishing your life story!"
        ),
    },
}


def validate_listings() -> bool:
    ok = True
    for lang, data in LISTINGS.items():
        title_len = len(data["title"])
        short_len = len(data["shortDescription"])
        full_len = len(data["fullDescription"])
        print(f"[{lang}] title={title_len}/30, short={short_len}/80, full={full_len}/4000")
        if title_len > 30:
            print(f"  ERREUR: title dépasse 30 caractères ({title_len})")
            ok = False
        if short_len > 80:
            print(f"  ERREUR: shortDescription dépasse 80 caractères ({short_len})")
            ok = False
        if full_len > 4000:
            print(f"  ERREUR: fullDescription dépasse 4000 caractères ({full_len})")
            ok = False
    return ok


def main() -> int:
    parser = argparse.ArgumentParser(description="Met à jour la fiche Google Play ASO de Daytalia.")
    parser.add_argument(
        "--key",
        default="tools/play-service-account.json",
        help="Chemin vers la clé JSON du compte de service Google Cloud.",
    )
    parser.add_argument(
        "--dry-run",
        action="store_true",
        help="Valide uniquement les textes et longueurs sans appeler Google Play API.",
    )
    parser.add_argument(
        "--changes-not-sent-for-review",
        action="store_true",
        help="Enregistre les modifications sans les envoyer immédiatement en examen Google Play.",
    )
    args = parser.parse_args()

    if not validate_listings():
        return 1

    if args.dry_run:
        print("Dry-run OK : tous les textes respectent les limites Google Play.")
        return 0

    if not os.path.exists(args.key):
        print(f"ERREUR : fichier de clé introuvable : {args.key}")
        print("Place ta clé JSON de compte de service à cet emplacement ou passe --key <chemin>.")
        return 1

    from google.oauth2 import service_account
    from googleapiclient.discovery import build

    credentials = service_account.Credentials.from_service_account_file(args.key, scopes=SCOPES)
    service = build("androidpublisher", "v3", credentials=credentials)

    print(f"Création d'un edit pour {PACKAGE_NAME}...")
    edit = service.edits().insert(body={}, packageName=PACKAGE_NAME).execute()
    edit_id = edit["id"]
    print(f"Edit ID : {edit_id}")

    for lang, data in LISTINGS.items():
        print(f"Mise à jour de la fiche [{lang}]...")
        service.edits().listings().update(
            packageName=PACKAGE_NAME,
            editId=edit_id,
            language=lang,
            body=data,
        ).execute()

    print("Validation et publication de l'edit...")
    commit_kwargs = {"packageName": PACKAGE_NAME, "editId": edit_id}
    if args.changes_not_sent_for_review:
        commit_kwargs["changesNotSentForReview"] = True
    result = service.edits().commit(**commit_kwargs).execute()
    print(f"Succès ! Edit commité : {result.get('id')}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
