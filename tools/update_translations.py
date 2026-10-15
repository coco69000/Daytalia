import json
import os

BLOCK_1_TRANSLATIONS = {
    "language": {
        "fr": "Langue", "en": "Language", "es": "Idioma", "de": "Sprache", "it": "Lingua",
        "pt": "Idioma", "nl": "Taal", "ru": "Язык", "pl": "Język", "uk": "Мова",
        "sv": "Språk", "da": "Sprog", "nb": "Språk", "fi": "Kieli", "el": "Γλώσσα",
        "cs": "Jazyk", "ro": "Limbă", "hu": "Nyelv", "tr": "Dil", "bg": "Език",
        "hr": "Jezik", "sr": "Језик", "sk": "Jazyk", "lt": "Kalba", "lv": "Valoda",
        "et": "Keel", "sl": "Jezik", "sq": "Gjuha", "bs": "Jezik", "mk": "Јазик",
        "is": "Tungumál", "ca": "Idioma"
    },
    "manageNotifications": {
        "fr": "Gérer les notifications", "en": "Manage notifications", "es": "Gestionar notificaciones",
        "de": "Benachrichtigungen verwalten", "it": "Gestisci notifiche", "pt": "Gerir notificações",
        "nl": "Meldingen beheren", "ru": "Управление уведомлениями", "pl": "Zarządzaj powiadomieniami",
        "uk": "Керування сповіщеннями", "sv": "Hantera aviseringar", "da": "Administrer meddelelser",
        "nb": "Administrer varsler", "fi": "Hallitse ilmoituksia", "el": "Διαχείριση ειδοποιήσεων",
        "cs": "Správa oznámení", "ro": "Gestionați notificările", "hu": "Értesítések kezelése",
        "tr": "Bildirimleri yönet", "bg": "Управление на известията", "hr": "Upravljanje obavijestima",
        "sr": "Управљање обавештењима", "sk": "Správa upozornení", "lt": "Valdyti pranešimus",
        "lv": "Pārvaldīt paziņojumus", "et": "Teavituste haldamine", "sl": "Upravljanje obvestil",
        "sq": "Menaxho njoftimet", "bs": "Upravljanje obavještenjima", "mk": "Управувај со известувања",
        "is": "Stjórna tilkynningum", "ca": "Gestiona les notificacions"
    },
    "customizationThemeCards": {
        "fr": "Personnalisation des thèmes et cartes", "en": "Theme & card customization",
        "es": "Personalización de temas y tarjetas", "de": "Theme- und Kartenanpassung",
        "it": "Personalizzazione temi e carte", "pt": "Personalização de temas e cartões",
        "nl": "Thema- en kaartenpersonalisatie", "ru": "Настройка тем и карточек",
        "pl": "Personalizacja motywów i kart", "uk": "Налаштування тем і карток",
        "sv": "Tema- och kortanpassning", "da": "Tilpasning af tema og kort",
        "nb": "Tilpasning av tema og kort", "fi": "Teeman ja korttien mukauttaminen",
        "el": "Προσαρμογή θεμάτων και καρτών", "cs": "Přizpůsobení motivů a karet",
        "ro": "Personalizare teme și carduri", "hu": "Témák és kártyák testreszabása",
        "tr": "Tema ve kart özelleştirme", "bg": "Персонализиране на теми и карти",
        "hr": "Prilagodba tema i kartica", "sr": "Прилагођавање тема и картица",
        "sk": "Prispôsobenie motívov a kariet", "lt": "Temų ir kortelių pritaikymas",
        "lv": "Motīvu un karšu pielāgošana", "et": "Teemade ja kaartide kohandamine",
        "sl": "Prilagoditev tem in kartic", "sq": "Përshtatja e temave dhe kartave",
        "bs": "Prilagođavanje tema i kartica", "mk": "Прилагодување на теми и картички",
        "is": "Sérsníða þemu og spjöld", "ca": "Personalització de temes i targetes"
    },
    "customizationAI": {
        "fr": "Personnalisation de l'IA", "en": "AI Personalization", "es": "Personalización de IA",
        "de": "KI-Personalisierung", "it": "Personalizzazione IA", "pt": "Personalização da IA",
        "nl": "AI-personalisatie", "ru": "Настройка ИИ", "pl": "Personalizacja AI",
        "uk": "Налаштування ШІ", "sv": "AI-personalisering", "da": "AI-personalisering",
        "nb": "AI-tilpasning", "fi": "Tekoälyn mukauttaminen", "el": "Προσαρμογή τεχνητής νοημοσύνης",
        "cs": "Přizpůsobení AI", "ro": "Personalizare AI", "hu": "MI testreszabása",
        "tr": "Yapay Zeka Özelleştirme", "bg": "Персонализиране на AI", "hr": "Prilagodba AI-ja",
        "sr": "Прилагођавање вештачке интелигенције", "sk": "Prispôsobenie AI", "lt": "DI pritaikymas",
        "lv": "MI pielāgošana", "et": "Tehisintellekti kohandamine", "sl": "Prilagoditev umetne inteligence",
        "sq": "Përshtatja e AI", "bs": "Prilagođavanje AI-ja", "mk": "Прилагодување на ВИ",
        "is": "Sérsníða gervigreind", "ca": "Personalització de la IA"
    },
    "privacyPolicy": {
        "fr": "Vie Privée & Confidentialité", "en": "Privacy & Confidentiality", "es": "Privacidad y Confidencialidad",
        "de": "Datenschutz & Vertraulichkeit", "it": "Privacy e Riservatezza", "pt": "Privacidade e Confidencialidade",
        "nl": "Privacy en Vertrouwelijkheid", "ru": "Конфиденциальность", "pl": "Prywatność i Poufność",
        "uk": "Конфіденційність", "sv": "Integritet och Sekretess", "da": "Privatliv og Fortrolighed",
        "nb": "Personvern og Konfidensialitet", "fi": "Yksityisyys ja Luottamuksellisuus",
        "el": "Απόρρητο & Εμπιστευτικότητα", "cs": "Soukromí a Důvěrnost", "ro": "Confidențialitate",
        "hu": "Adatvédelem és Titoktartás", "tr": "Gizlilik ve Güvenlik", "bg": "Поверителност",
        "hr": "Privatnost i Povjerljivost", "sr": "Приватност и Поверљивост", "sk": "Súkromie a Dôvernosť",
        "lt": "Privatumas ir Konfidencialumas", "lv": "Privātums un Konfidencialitāte",
        "et": "Privaatsus ja Konfidentsiaalsus", "sl": "Zasebnost in Zaupnost",
        "sq": "Privatësia dhe Konfidencialiteti", "bs": "Privatnost i Povjerljivost",
        "mk": "Приватност и Доверливост", "is": "Friðhelgi og Trúnaður", "ca": "Privadesa i Confidencialitat"
    },
    "termsOfService": {
        "fr": "Conditions d'utilisation (EULA) & Aide", "en": "Terms of Service (EULA) & Help",
        "es": "Condiciones de uso (EULA) y Ayuda", "de": "Nutzungsbedingungen (EULA) & Hilfe",
        "it": "Termini di servizio (EULA) e Aiuto", "pt": "Termos de serviço (EULA) e Ajuda",
        "nl": "Gebruiksvoorwaarden (EULA) & Hulp", "ru": "Условия использования (EULA) и Помощь",
        "pl": "Warunki korzystania (EULA) i Pomoc", "uk": "Умови використання (EULA) та Довідка",
        "sv": "Användarvillkor (EULA) & Hjälp", "da": "Servicevilkår (EULA) og Hjælp",
        "nb": "Brukervilkår (EULA) og Hjelp", "fi": "Käyttöehdot (EULA) ja Ohje",
        "el": "Όροι χρήσης (EULA) & Βοήθεια", "cs": "Podmínky použití (EULA) a Nápověda",
        "ro": "Termeni de utilizare (EULA) și Ajutor", "hu": "Felhasználási feltételek (EULA) és Súgó",
        "tr": "Kullanım Koşulları (EULA) ve Yardım", "bg": "Условия за ползване (EULA) и Помощ",
        "hr": "Uvjeti korištenja (EULA) i Pomoć", "sr": "Услови коришћења (EULA) и Помоћ",
        "sk": "Podmienky používania (EULA) a Pomoc", "lt": "Naudojimo sąlygos (EULA) ir Pagalba",
        "lv": "Lietošanas noteikumi (EULA) un Palīdzība", "et": "Kasutustingimused (EULA) ja Abi",
        "sl": "Pogoji uporabe (EULA) in Pomoč", "sq": "Kushtet e përdorimit (EULA) & Ndihmë",
        "bs": "Uslovi korištenja (EULA) i Pomoć", "mk": "Услови за користење (EULA) и Помош",
        "is": "Þjónustuskilmálar (EULA) og Hjálp", "ca": "Condicions d'ús (EULA) i Ajuda"
    },
    "about": {
        "fr": "À Propos", "en": "About", "es": "Acerca de", "de": "Über", "it": "Informazioni",
        "pt": "Sobre", "nl": "Over", "ru": "О приложении", "pl": "O aplikacji", "uk": "Про додаток",
        "sv": "Om", "da": "Om", "nb": "Om", "fi": "Tietoja", "el": "Σχετικά", "cs": "O aplikaci",
        "ro": "Despre", "hu": "Névjegy", "tr": "Hakkında", "bg": "Относно", "hr": "O aplikaciji",
        "sr": "О апликацији", "sk": "O aplikácii", "lt": "Apie", "lv": "Par", "et": "Teave",
        "sl": "O aplikaciji", "sq": "Rreth", "bs": "O aplikaciji", "mk": "За апликацијата",
        "is": "Um", "ca": "Quant a"
    },
    "aboutContent": {
        "fr": "Daytalia : Votre journal de vie personnel, enrichi par l'IA.",
        "en": "Daytalia: Your personal life journal, enriched by AI.",
        "es": "Daytalia: Tu diario de vida personal, enriquecido con IA.",
        "de": "Daytalia: Ihr persönliches Lebenstagebuch, angereichert mit KI.",
        "it": "Daytalia: Il tuo diario di vita personale, arricchito dall'IA.",
        "pt": "Daytalia: O seu diário pessoal, enriquecido com IA.",
        "nl": "Daytalia: Uw persoonlijke dagboek, verrijkt met AI.",
        "ru": "Daytalia: Ваш личный дневник жизни, дополненный ИИ.",
        "pl": "Daytalia: Twój osobisty dziennik życia, wzbogacony przez AI.",
        "uk": "Daytalia: Ваш особистий щоденник життя, збагачений ШІ.",
        "sv": "Daytalia: Din personliga livsdagbok, berikad med AI.",
        "da": "Daytalia: Din personlige livsdagbog, beriget med AI.",
        "nb": "Daytalia: Din personlige livsdagbok, beriket med AI.",
        "fi": "Daytalia: Henkilökohtainen elämäpäiväkirjasi, tekoälyllä rikastettuna.",
        "el": "Daytalia: Το προσωπικό σας ημερολόγιο ζωής, εμπλουτισμένο με AI.",
        "cs": "Daytalia: Váš osobní životní deník, obohacený o AI.",
        "ro": "Daytalia: Jurnalul tău personal de viață, îmbogățit de AI.",
        "hu": "Daytalia: Személyes életnaplója, MI által gazdagítva.",
        "tr": "Daytalia: Yapay zeka ile zenginleştirilmiş kişisel yaşam günlüğünüz.",
        "bg": "Daytalia: Вашият личен житейски дневник, обогатен с AI.",
        "hr": "Daytalia: Vaš osobni životni dnevnik, obogaćen AI-jem.",
        "sr": "Daytalia: Ваш лични животни дневник, обогаћен вештачком интелигенцијом.",
        "sk": "Daytalia: Váš osobný životný denník, obohatený o AI.",
        "lt": "Daytalia: Jūsų asmeninis gyvenimo dienoraštis, praturtintas DI.",
        "lv": "Daytalia: Jūsu personīgā dzīves dienasgrāmata, papildināta ar MI.",
        "et": "Daytalia: Teie isiklik elupäevik, mida rikastab tehisintellekt.",
        "sl": "Daytalia: Vaš osebni življenjski dnevnik, obogaten z umetno inteligenco.",
        "sq": "Daytalia: Ditari juaj personal i jetës, i pasuruar me AI.",
        "bs": "Daytalia: Vaš lični životni dnevnik, obogaćen AI-jem.",
        "mk": "Daytalia: Вашиот личен животен дневник, збогатен со ВИ.",
        "is": "Daytalia: Persónuleg lífsdagbók þín, endurbætt með gervigreind.",
        "ca": "Daytalia: El teu diari personal de vida, enriquit amb IA."
    },
    "deleteAccount": {
        "fr": "Supprimer mon compte", "en": "Delete my account", "es": "Eliminar mi cuenta",
        "de": "Mein Konto löschen", "it": "Elimina il mio account", "pt": "Eliminar a minha conta",
        "nl": "Mijn account verwijderen", "ru": "Удалить мой аккаунт", "pl": "Usuń moje konto",
        "uk": "Видалити мій акаунт", "sv": "Radera mitt konto", "da": "Slet min konto",
        "nb": "Slett kontoen min", "fi": "Poista tilini", "el": "Διαγραφή του λογαριασμού μου",
        "cs": "Smazat můj účet", "ro": "Șterge contul meu", "hu": "Fiókom törlése",
        "tr": "Hesabımı sil", "bg": "Изтриване на профила ми", "hr": "Izbriši moj račun",
        "sr": "Обриши мој налог", "sk": "Zmazať môj účet", "lt": "Ištrinti mano paskyrą",
        "lv": "Dzēst manu kontu", "et": "Kustuta minu konto", "sl": "Izbriši moj račun",
        "sq": "Fshi llogarinë time", "bs": "Izbriši moj račun", "mk": "Избриши ја мојата сметка",
        "is": "Eyða reikningnum mínum", "ca": "Eliminar el meu compte"
    },
    "deleteAccountConfirmTitle": {
        "fr": "Supprimer mon compte ?", "en": "Delete my account?", "es": "¿Eliminar mi cuenta?",
        "de": "Mein Konto löschen?", "it": "Eliminare il mio account?", "pt": "Eliminar a minha conta?",
        "nl": "Mijn account verwijderen?", "ru": "Удалить аккаунт?", "pl": "Usunąć konto?",
        "uk": "Видалити акаунт?", "sv": "Radera mitt konto?", "da": "Slet min konto?",
        "nb": "Slette kontoen min?", "fi": "Poistetaanko tilini?", "el": "Διαγραφή του λογαριασμού μου;",
        "cs": "Smazat můj účet?", "ro": "Ștergeți contul?", "hu": "Törli a fiókját?",
        "tr": "Hesabım silinsin mi?", "bg": "Изтриване на профила?", "hr": "Izbrisati račun?",
        "sr": "Обрисати налог?", "sk": "Zmazať účet?", "lt": "Ištrinti paskyrą?",
        "lv": "Dzēst kontu?", "et": "Kas kustutada konto?", "sl": "Izbrišem račun?",
        "sq": "Të fshihet llogaria?", "bs": "Izbrisati račun?", "mk": "Избриши ја сметката?",
        "is": "Eyða reikningnum?", "ca": "Vols eliminar el compte?"
    },
    "deleteAccountConfirmContent": {
        "fr": "Cette action est irréversible. Toutes vos journées, souvenirs, photos et votre autobiographie seront définitivement supprimés.",
        "en": "This action is irreversible. All your days, memories, photos, and autobiography will be permanently deleted.",
        "es": "Esta acción es irreversible. Todos tus días, recuerdos, fotos y autobiografía se eliminarán permanentemente.",
        "de": "Diese Aktion ist unwiderruflich. Alle Ihre Tage, Erinnerungen, Fotos und Ihre Autobiografie werden dauerhaft gelöscht.",
        "it": "Questa azione è irreversibile. Tutte le tue giornate, ricordi, foto e autobiografia saranno cancellati definitivamente.",
        "pt": "Esta ação é irreversível. Todos os seus dias, memórias, fotos e autobiografia serão permanentemente eliminados.",
        "nl": "Deze actie kan niet ongedaan worden gemaakt. Al uw dagen, herinneringen, foto's en autobiografie worden definitief verwijderd.",
        "ru": "Это действие необратимо. Все ваши дни, воспоминания, фотографии и автобиография будут удалены навсегда.",
        "pl": "Ta operacja jest nieodwracalna. Wszystkie Twoje dni, wspomnienia, zdjęcia i autobiografia zostaną trwale usunięte.",
        "uk": "Ця дія є незворотною. Усі ваші дні, спогади, фотографії та автобіографія будуть видалені назавжди.",
        "sv": "Denna åtgärd kan inte ångras. Alla dina dagar, minnen, foton och din självbiografi raderas permanent.",
        "da": "Denne handling kan ikke fortrydes. Alle dine dage, minder, fotos og din selvbiografi slettes permanent.",
        "nb": "Denne handlingen kan ikke angres. Alle dine dager, minner, bilder og din selvbiografi slettes permanent.",
        "fi": "Tätä toimintoa ei voi peruuttaa. Kaikki päiväsi, muistosi, valokuvasi ja omaelämäkertasi poistetaan pysyvästi.",
        "el": "Αυτή η ενέργεια είναι μη αναστρέψιμη. Όλες οι μέρες, οι αναμνήσεις, οι φωτογραφίες και η αυτοβιογραφία σας θα διαγραφούν οριστικά.",
        "cs": "Tato akce je nevratná. Všechny vaše dny, vzpomínky, fotografie a autobiografie budou trvale smazány.",
        "ro": "Această acțiune este ireversibilă. Toate zilele, amintirile, fotografiile și autobiografia dvs. vor fi șterse definitiv.",
        "hu": "Ez a művelet nem vonható vissza. Minden napja, emléke, fotója és önéletrajza véglegesen törlődik.",
        "tr": "Bu işlem geri alınamaz. Tüm günleriniz, anılarınız, fotoğraflarınız ve otobiyografiniz kalıcı olarak silinecektir.",
        "bg": "Това действие е необратимо. Всички ваши дни, спомени, снимки и автобиография ще бъдат окончателно изтрити.",
        "hr": "Ova radnja je nepovratna. Svi vaši dani, sjećanja, fotografije i autobiografija bit će trajno izbrisani.",
        "sr": "Ова радња је неповратна. Сви ваши дани, сећања, фотографије и аутобиографија биће трајно избрисани.",
        "sk": "Táto akcia je nevratná. Všetky vaše dni, spomienky, fotografie a autobiografia budú natrvalo vymazané.",
        "lt": "Šis veiksmas negrįžtamas. Visos jūsų dienos, prisiminimai, nuotraukos ir autobiografija bus ištrinti visam laikui.",
        "lv": "Šī darbība ir neatgriezeniska. Visas jūsu dienas, atmiņas, fotoattēli un autobiogrāfija tiks neatgriezeniski dzēsti.",
        "et": "See toiming on pöördumatu. Kõik teie päevad, mälestused, fotod ja autobiograafia kustutatakse jäädavalt.",
        "sl": "To dejanje je nepreklicno. Vsi vaši dnevi, spomini, fotografije in avtobiografija bodo trajno izbrisani.",
        "sq": "Ky veprim është i pakthyeshëm. Të gjitha ditët, kujtimet, fotot dhe autobiografia juaj do të fshihen përgjithmonë.",
        "bs": "Ova radnja je nepovratna. Svi vaši dani, sjećanja, fotografije i autobiografija bit će trajno izbrisani.",
        "mk": "Ова дејство е неповратно. Сите ваши денови, спомени, фотографии и автобиографија ќе бидат трајно избришани.",
        "is": "Þessi aðgerð er óafturkræf. Öllum dögum, minningum, myndum og sjálfsævisögu þinni verður eytt varanlega.",
        "ca": "Aquesta acció és irreversible. Tots els teus dies, records, fotos i autobiografia s'eliminaran definitivament."
    },
    "deletePermanently": {
        "fr": "Supprimer définitivement", "en": "Delete permanently", "es": "Eliminar definitivamente",
        "de": "Dauerhaft löschen", "it": "Elimina definitivamente", "pt": "Eliminar definitivamente",
        "nl": "Definitief verwijderen", "ru": "Удалить навсегда", "pl": "Usuń trwale",
        "uk": "Видалити назавжди", "sv": "Radera permanent", "da": "Slet permanent",
        "nb": "Slett permanent", "fi": "Poista pysyvästi", "el": "Οριστική διαγραφή",
        "cs": "Trvale smazat", "ro": "Șterge definitiv", "hu": "Végleges törlés",
        "tr": "Kalıcı olarak sil", "bg": "Окончателно изтриване", "hr": "Trajno izbriši",
        "sr": "Трајно обриши", "sk": "Natrvalo zmazať", "lt": "Ištrinti visam laikui",
        "lv": "Dzēst neatgriezeniski", "et": "Kustuta jäädavalt", "sl": "Trajno izbriši",
        "sq": "Fshi përgjithmonë", "bs": "Trajno izbriši", "mk": "Трајно избриши",
        "is": "Eyða varanlega", "ca": "Eliminar definitivament"
    },
    "cancel": {
        "fr": "Annuler", "en": "Cancel", "es": "Cancelar", "de": "Abbrechen", "it": "Annulla",
        "pt": "Cancelar", "nl": "Annuleren", "ru": "Отмена", "pl": "Anuluj", "uk": "Скасувати",
        "sv": "Avbryt", "da": "Annuller", "nb": "Avbryt", "fi": "Peruuta", "el": "Άκυρο",
        "cs": "Zrušit", "ro": "Anulează", "hu": "Mégse", "tr": "İptal", "bg": "Отказ",
        "hr": "Odustani", "sr": "Откажи", "sk": "Zrušiť", "lt": "Atšaukti", "lv": "Atcelt",
        "et": "Tühista", "sl": "Prekliči", "sq": "Anulo", "bs": "Otkaži", "mk": "Откажи",
        "is": "Hætta við", "ca": "Cancel·la"
    },
    "save": {
        "fr": "Enregistrer", "en": "Save", "es": "Guardar", "de": "Speichern", "it": "Salva",
        "pt": "Guardar", "nl": "Opslaan", "ru": "Сохранить", "pl": "Zapisz", "uk": "Зберегти",
        "sv": "Spara", "da": "Gem", "nb": "Lagre", "fi": "Tallenna", "el": "Αποθήκευση",
        "cs": "Uložit", "ro": "Salvează", "hu": "Mentés", "tr": "Kaydet", "bg": "Запази",
        "hr": "Spremi", "sr": "Сачувај", "sk": "Uložiť", "lt": "Išsaugoti", "lv": "Saglabāt",
        "et": "Salvesta", "sl": "Shrani", "sq": "Ruaj", "bs": "Sačuvaj", "mk": "Зачувај",
        "is": "Vista", "ca": "Desa"
    },
    "close": {
        "fr": "Fermer", "en": "Close", "es": "Cerrar", "de": "Schließen", "it": "Chiudi",
        "pt": "Fechar", "nl": "Sluiten", "ru": "Закрыть", "pl": "Zamknij", "uk": "Закрити",
        "sv": "Stäng", "da": "Luk", "nb": "Lukk", "fi": "Sulje", "el": "Κλείσιμο",
        "cs": "Zavřít", "ro": "Închide", "hu": "Bezárás", "tr": "Kapat", "bg": "Затвори",
        "hr": "Zatvori", "sr": "Затвори", "sk": "Zavrieť", "lt": "Uždaryti", "lv": "Aizvērt",
        "et": "Sulge", "sl": "Zapri", "sq": "Mbyll", "bs": "Zatvori", "mk": "Затвори",
        "is": "Loka", "ca": "Tanca"
    },
    "addBio": {
        "fr": "Ajouter une bio", "en": "Add a bio", "es": "Añadir una biografía", "de": "Bio hinzufügen",
        "it": "Aggiungi una biografia", "pt": "Adicionar uma biografia", "nl": "Voeg een biografie toe",
        "ru": "Добавить биографию", "pl": "Dodaj opis", "uk": "Додати біографію", "sv": "Lägg till biografi",
        "da": "Tilføj en biografi", "nb": "Legg til en biografi", "fi": "Lisää esittely", "el": "Προσθήκη βιογραφικού",
        "cs": "Přidat bio", "ro": "Adăugați o biografie", "hu": "Bio hozzáadása", "tr": "Biyografi ekle",
        "bg": "Добавяне на биография", "hr": "Dodaj biografiju", "sr": "Додај биографију", "sk": "Pridať bio",
        "lt": "Pridėti biografiją", "lv": "Pievienot biogrāfiju", "et": "Lisa tutvustus", "sl": "Dodaj biografijo",
        "sq": "Shto një bio", "bs": "Dodaj biografiju", "mk": "Додај биографија", "is": "Bæta við ævisögu",
        "ca": "Afegeix una biografia"
    },
    "enterBioHint": {
        "fr": "Entrez votre bio", "en": "Enter your bio", "es": "Introduce tu biografía",
        "de": "Geben Sie Ihre Bio ein", "it": "Inserisci la tua biografia", "pt": "Introduza a sua biografia",
        "nl": "Voer uw biografie in", "ru": "Введите вашу биографию", "pl": "Wpisz swój opis",
        "uk": "Введіть вашу біографію", "sv": "Ange din biografi", "da": "Indtast din biografi",
        "nb": "Skriv inn din biografi", "fi": "Kirjoita esittelysi", "el": "Εισαγάγετε το βιογραφικό σας",
        "cs": "Zadejte své bio", "ro": "Introduceți biografia", "hu": "Írja be a bióját",
        "tr": "Biyografinizi girin", "bg": "Въведете вашата биография", "hr": "Unesite svoju biografiju",
        "sr": "Унесите своју биографију", "sk": "Zadajte svoje bio", "lt": "Įveskite savo biografiją",
        "lv": "Ievadiet savu biogrāfiju", "et": "Sisestage oma tutvustus", "sl": "Vnesite svojo biografijo",
        "sq": "Futni bion tuaj", "bs": "Unesite svoju biografiju", "mk": "Внесете ја вашата биографија",
        "is": "Sláðu inn ævisögu þína", "ca": "Introdueix la teva biografia"
    },
    "likes": {
        "fr": "J'aime", "en": "Likes", "es": "Me gusta", "de": "Gefällt mir", "it": "Mi piace",
        "pt": "Gostos", "nl": "Vind-ik-leuks", "ru": "Нравится", "pl": "Polubienia", "uk": "Вподобання",
        "sv": "Gilla-markeringar", "da": "Synes godt om", "nb": "Likerklikk", "fi": "Tykkäykset",
        "el": "Μου αρέσει", "cs": "To se mi líbí", "ro": "Aprecieri", "hu": "Kedvelések", "tr": "Beğeniler",
        "bg": "Харесвания", "hr": "Sviđanja", "sr": "Свиђања", "sk": "Páči sa mi to", "lt": "Patinka",
        "lv": "Patīk", "et": "Meeldimised", "sl": "Všečki", "sq": "Pëlqime", "bs": "Sviđanja",
        "mk": "Допаѓања", "is": "Líkar við", "ca": "M'agrada"
    },
    "pinnedJournees": {
        "fr": "Mes journées épinglées", "en": "My pinned days", "es": "Mis días fijados",
        "de": "Meine angepinnten Tage", "it": "Le mie giornate fissate", "pt": "Os meus dias fixados",
        "nl": "Mijn vastgezette dagen", "ru": "Мои закрепленные дни", "pl": "Moje przypięte dni",
        "uk": "Мої закріплені дні", "sv": "Mina fästa dagar", "da": "Mine fastgjorte dage",
        "nb": "Mine festede dager", "fi": "Omat kiinnitetyt päivät", "el": "Οι καρφιτσωμένες μέρες μου",
        "cs": "Moje připnuté dny", "ro": "Zilele mele fixate", "hu": "Kitűzött napjaim",
        "tr": "Sabitlenmiş günlerim", "bg": "Моите закачени дни", "hr": "Moji prikvačeni dani",
        "sr": "Моји закачени дани", "sk": "Moje pripnuté dni", "lt": "Mano prisegtos dienos",
        "lv": "Manas piespraustās dienas", "et": "Minu kinnitatud päevad", "sl": "Moji pripeti dnevi",
        "sq": "Ditët e mia të fiksuara", "bs": "Moji zakačeni dani", "mk": "Моите закачени денови",
        "is": "Festu dagarnir mínir", "ca": "Els meus dies fixats"
    },
    "pinnedSouvenirs": {
        "fr": "Mes souvenirs épinglés", "en": "My pinned memories", "es": "Mis recuerdos fijados",
        "de": "Meine angepinnten Erinnerungen", "it": "I miei ricordi fissati", "pt": "As minhas memórias fixadas",
        "nl": "Mijn vastgezette herinneringen", "ru": "Мои закрепленные воспоминания", "pl": "Moje przypięte wspomnienia",
        "uk": "Мої закріплені спогади", "sv": "Mina fästa minnen", "da": "Mine fastgjorte minder",
        "nb": "Mine festede minner", "fi": "Omat kiinnitetyt muistot", "el": "Οι καρφιτσωμένες αναμνήσεις μου",
        "cs": "Moje připnuté vzpomínky", "ro": "Amintirile mele fixate", "hu": "Kitűzött emlékeim",
        "tr": "Sabitlenmiş anılarım", "bg": "Моите закачени спомени", "hr": "Moja prikvačena sjećanja",
        "sr": "Моја закачена сећања", "sk": "Moje pripnuté spomienky", "lt": "Mano prisegti prisiminimai",
        "lv": "Manas piespraustās atmiņas", "et": "Minu kinnitatud mälestused", "sl": "Moji pripeti spomini",
        "sq": "Kujtimet e mia të fiksuara", "bs": "Moja zakačena sjećanja", "mk": "Моите закачени спомени",
        "is": "Festu minningarnar mínar", "ca": "Els meus records fixats"
    },
    "customization": {
        "fr": "Personnalisation", "en": "Customization", "es": "Personalización", "de": "Anpassung",
        "it": "Personalizzazione", "pt": "Personalização", "nl": "Aanpassing", "ru": "Персонализация",
        "pl": "Personalizacja", "uk": "Персоналізація", "sv": "Anpassning", "da": "Tilpasning",
        "nb": "Tilpasning", "fi": "Mukauttaminen", "el": "Προσαρμογή", "cs": "Přizpůsobení",
        "ro": "Personalizare", "hu": "Testreszabás", "tr": "Özelleştirme", "bg": "Персонализиране",
        "hr": "Prilagodba", "sr": "Прилагођавање", "sk": "Prispôsobenie", "lt": "Pritaikymas",
        "lv": "Pielāgošana", "et": "Kohandamine", "sl": "Prilagoditev", "sq": "Përshtatje",
        "bs": "Prilagođavanje", "mk": "Прилагодување", "is": "Sérsníða", "ca": "Personalització"
    },
    "appTheme": {
        "fr": "Thème de l'application", "en": "App theme", "es": "Tema de la aplicación",
        "de": "App-Design", "it": "Tema dell'applicazione", "pt": "Tema da aplicação",
        "nl": "App-thema", "ru": "Тема приложения", "pl": "Motyw aplikacji", "uk": "Тема додатку",
        "sv": "Apptema", "da": "App-tema", "nb": "App-tema", "fi": "Sovelluksen teema",
        "el": "Θέμα εφαρμογής", "cs": "Motiv aplikace", "ro": "Tema aplicației",
        "hu": "Alkalmazás témája", "tr": "Uygulama teması", "bg": "Тема на приложението",
        "hr": "Tema aplikacije", "sr": "Тема апликације", "sk": "Motív aplikácie",
        "lt": "Programėlės tema", "lv": "Lietotnes motīvs", "et": "Rakenduse teema",
        "sl": "Tema aplikacije", "sq": "Tema e aplikacionit", "bs": "Tema aplikacije",
        "mk": "Тема на апликацијата", "is": "Þema forrits", "ca": "Tema de l'aplicació"
    },
    "themeLight": {
        "fr": "Clair", "en": "Light", "es": "Claro", "de": "Hell", "it": "Chiaro",
        "pt": "Claro", "nl": "Licht", "ru": "Светлая", "pl": "Jasny", "uk": "Світла",
        "sv": "Ljust", "da": "Lyst", "nb": "Lyst", "fi": "Vaalea", "el": "Φωτεινό",
        "cs": "Světlý", "ro": "Luminos", "hu": "Világos", "tr": "Açık", "bg": "Светла",
        "hr": "Svijetla", "sr": "Светла", "sk": "Svetlý", "lt": "Šviesi", "lv": "Gaišs",
        "et": "Hele", "sl": "Svetla", "sq": "E çelët", "bs": "Svijetla", "mk": "Светла",
        "is": "Ljóst", "ca": "Clar"
    },
    "themeDark": {
        "fr": "Sombre", "en": "Dark", "es": "Oscuro", "de": "Dunkel", "it": "Scuro",
        "pt": "Escuro", "nl": "Donker", "ru": "Темная", "pl": "Ciemny", "uk": "Темна",
        "sv": "Mörkt", "da": "Mørkt", "nb": "Mørkt", "fi": "Tumma", "el": "Σκοτεινό",
        "cs": "Tmavý", "ro": "Întunecat", "hu": "Sötét", "tr": "Koyu", "bg": "Тъмна",
        "hr": "Tamna", "sr": "Тамна", "sk": "Tmavý", "lt": "Tamsi", "lv": "Tumšs",
        "et": "Tume", "sl": "Temna", "sq": "E errët", "bs": "Tamna", "mk": "Темна",
        "is": "Dökkt", "ca": "Fosc"
    },
    "themeSystem": {
        "fr": "Système", "en": "System", "es": "Sistema", "de": "System", "it": "Sistema",
        "pt": "Sistema", "nl": "Systeem", "ru": "Системная", "pl": "Systemowy", "uk": "Системна",
        "sv": "System", "da": "System", "nb": "System", "fi": "Järjestelmä", "el": "Σύστημα",
        "cs": "Systém", "ro": "Sistem", "hu": "Rendszer", "tr": "Sistem", "bg": "Системна",
        "hr": "Sustav", "sr": "Систем", "sk": "Systém", "lt": "Sistemos", "lv": "Sistēmas",
        "et": "Süsteem", "sl": "Sistem", "sq": "Sistemi", "bs": "Sistem", "mk": "Систем",
        "is": "Kerfi", "ca": "Sistema"
    },
    "notifications": {
        "fr": "Notifications", "en": "Notifications", "es": "Notificaciones", "de": "Benachrichtigungen",
        "it": "Notifiche", "pt": "Notificações", "nl": "Meldingen", "ru": "Уведомления",
        "pl": "Powiadomienia", "uk": "Сповіщення", "sv": "Aviseringar", "da": "Meddelelser",
        "nb": "Varsler", "fi": "Ilmoitukset", "el": "Ειδοποιήσεις", "cs": "Oznámení",
        "ro": "Notificări", "hu": "Értesítések", "tr": "Bildirimler", "bg": "Известия",
        "hr": "Obavijesti", "sr": "Обавештења", "sk": "Upozornenia", "lt": "Pranešimai",
        "lv": "Paziņojumi", "et": "Teavitused", "sl": "Obvestila", "sq": "Njoftime",
        "bs": "Obavještenja", "mk": "Известувања", "is": "Tilkynningar", "ca": "Notificacions"
    },
    "vipOptionTitle": {
        "fr": "Option VIP", "en": "VIP Option", "es": "Opción VIP", "de": "VIP-Option",
        "it": "Opzione VIP", "pt": "Opção VIP", "nl": "VIP-optie", "ru": "Опция VIP",
        "pl": "Opcja VIP", "uk": "Опція VIP", "sv": "VIP-alternativ", "da": "VIP-mulighed",
        "nb": "VIP-alternativ", "fi": "VIP-vaihtoehto", "el": "Επιλογή VIP", "cs": "Možnost VIP",
        "ro": "Opțiune VIP", "hu": "VIP opció", "tr": "VIP Seçeneği", "bg": "VIP опция",
        "hr": "VIP opcija", "sr": "VIP опција", "sk": "Možnosť VIP", "lt": "VIP parinktis",
        "lv": "VIP opcija", "et": "VIP valik", "sl": "Možnost VIP", "sq": "Opsion VIP",
        "bs": "VIP opcija", "mk": "VIP опција", "is": "VIP valkostur", "ca": "Opció VIP"
    },
    "vipOptionContent": {
        "fr": "Cette option est réservée aux membres VIP. Appuyez sur 'Devenir VIP' pour en savoir plus.",
        "en": "This option is reserved for VIP members. Tap 'Become VIP' to learn more.",
        "es": "Esta opción está reservada para miembros VIP. Pulsa 'Hacerse VIP' para saber más.",
        "de": "Diese Option ist VIP-Mitgliedern vorbehalten. Tippen Sie auf 'VIP werden', um mehr zu erfahren.",
        "it": "Questa opzione è riservata ai membri VIP. Tocca 'Diventa VIP' per saperne di più.",
        "pt": "Esta opção é reservada a membros VIP. Toque em 'Tornar-se VIP' para saber mais.",
        "nl": "Deze optie is gereserveerd voor VIP-leden. Tik op 'VIP worden' voor meer informatie.",
        "ru": "Эта функция доступна только для участников VIP. Нажмите 'Стать VIP', чтобы узнать больше.",
        "pl": "Ta opcja jest zarezerwowana dla członków VIP. Dotknij 'Zostań VIP-em', aby dowiedzieć się więcej.",
        "uk": "Ця функція доступна лише для учасників VIP. Натисніть 'Стати VIP', щоб дізнатися більше.",
        "sv": "Det här alternativet är reserverat för VIP-medlemmar. Tryck på 'Bli VIP' för att läsa mer.",
        "da": "Denne mulighed er forbeholdt VIP-medlemmer. Tryk på 'Bliv VIP' for at få mere at vide.",
        "nb": "Dette alternativet er forbeholdt VIP-medlemmer. Trykk på 'Bli VIP' for å finne ut mer.",
        "fi": "Tämä vaihtoehto on varattu vain VIP-jäsenille. Napauta 'Liity VIPiksi' saadaksesi lisätietoja.",
        "el": "Αυτή η επιλογή προορίζεται για μέλη VIP. Πατήστε 'Γίνετε VIP' για να μάθετε περισσότερα.",
        "cs": "Tato možnost je vyhrazena pro členy VIP. Klepnutím na 'Stát se VIP' se dozvíte více.",
        "ro": "Această opțiune este rezervată membrilor VIP. Atingeți 'Deveniți VIP' pentru a afla mai multe.",
        "hu": "Ez a lehetőség csak VIP tagok számára érhető el. További információért koppintson a 'Legyen VIP' gombra.",
        "tr": "Bu seçenek yalnızca VIP üyelere özeldir. Daha fazla bilgi edinmek için 'VIP Ol'a dokunun.",
        "bg": "Тази опция е запазена за VIP членове. Докоснете 'Стани VIP', за да научите повече.",
        "hr": "Ova opcija je rezervirana za VIP članove. Dodirnite 'Postani VIP' kako biste saznali više.",
        "sr": "Ова опција је резервисана за VIP чланове. Додирните 'Постани VIP' да сазнате више.",
        "sk": "Táto možnosť je vyhradená pre členov VIP. Ťuknutím na 'Stať sa VIP' sa dozviete viac.",
        "lt": "Ši parinktis skirta tik VIP nariams. Norėdami sužinoti daugiau, bakstelėkite 'Tapti VIP'.",
        "lv": "Šī opcija ir pieejama tikai VIP dalībniekiem. Pieskarieties 'Kļūt par VIP', lai uzzinātu vairāk.",
        "et": "See valik on reserveeritud VIP-liikmetele. Lisateabe saamiseks puudutage nuppu 'Hakka VIPiks'.",
        "sl": "Ta možnost je namenjena članom VIP. Tapnite 'Postani VIP', če želite izvedeti več.",
        "sq": "Ky opsion është i rezervuar për anëtarët VIP. Trokitni mbi 'Bëhu VIP' për të mësuar më shumë.",
        "bs": "Ova opcija je rezervisana za VIP članove. Dodirnite 'Postani VIP' da saznate više.",
        "mk": "Оваа опција е резервирана за VIP членови. Допрете 'Стани VIP' за да дознаете повеќе.",
        "is": "Þessi valkostur er aðeins fyrir VIP meðlimi. Ýttu á 'Gerast VIP' til að vita meira.",
        "ca": "Aquesta opció està reservada als membres VIP. Toca 'Fes-te VIP' per saber-ne més."
    },
    "becomeVip": {
        "fr": "Devenir VIP", "en": "Become VIP", "es": "Hacerse VIP", "de": "VIP werden",
        "it": "Diventa VIP", "pt": "Tornar-se VIP", "nl": "VIP worden", "ru": "Стать VIP",
        "pl": "Zostań VIP-em", "uk": "Стати VIP", "sv": "Bli VIP", "da": "Bliv VIP",
        "nb": "Bli VIP", "fi": "Liity VIPiksi", "el": "Γίνετε VIP", "cs": "Stát se VIP",
        "ro": "Deveniți VIP", "hu": "Legyen VIP", "tr": "VIP Ol", "bg": "Стани VIP",
        "hr": "Postani VIP", "sr": "Постани VIP", "sk": "Stať sa VIP", "lt": "Tapti VIP",
        "lv": "Kļūt par VIP", "et": "Hakka VIPiks", "sl": "Postani VIP", "sq": "Bëhu VIP",
        "bs": "Postani VIP", "mk": "Стани VIP", "is": "Gerast VIP", "ca": "Fes-te VIP"
    },
    "ok": {
        "fr": "OK", "en": "OK", "es": "OK", "de": "OK", "it": "OK", "pt": "OK",
        "nl": "OK", "ru": "ОК", "pl": "OK", "uk": "ОК", "sv": "OK", "da": "OK",
        "nb": "OK", "fi": "OK", "el": "OK", "cs": "OK", "ro": "OK", "hu": "OK",
        "tr": "Tamam", "bg": "ОК", "hr": "U redu", "sr": "У реду", "sk": "OK",
        "lt": "Gerai", "lv": "Labi", "et": "OK", "sl": "V redu", "sq": "Në rregull",
        "bs": "U redu", "mk": "Во ред", "is": "Í lagi", "ca": "D'acord"
    },
    "navHome": {
        "fr": "Accueil", "en": "Home", "es": "Inicio", "de": "Startseite", "it": "Home",
        "pt": "Início", "nl": "Home", "ru": "Главная", "pl": "Główna", "uk": "Головна",
        "sv": "Hem", "da": "Hjem", "nb": "Hjem", "fi": "Koti", "el": "Αρχική",
        "cs": "Domů", "ro": "Acasă", "hu": "Kezdőlap", "tr": "Ana Sayfa", "bg": "Начало",
        "hr": "Početna", "sr": "Почетна", "sk": "Domov", "lt": "Pradžia", "lv": "Sākums",
        "et": "Avaleht", "sl": "Domov", "sq": "Kryefaqja", "bs": "Početna", "mk": "Дома",
        "is": "Heim", "ca": "Inici"
    },
    "navAdd": {
        "fr": "Ajouter", "en": "Add", "es": "Añadir", "de": "Hinzufügen", "it": "Aggiungi",
        "pt": "Adicionar", "nl": "Toevoegen", "ru": "Добавить", "pl": "Dodaj", "uk": "Додати",
        "sv": "Lägg till", "da": "Tilføj", "nb": "Legg til", "fi": "Lisää", "el": "Προσθήκη",
        "cs": "Přidat", "ro": "Adaugă", "hu": "Hozzáadás", "tr": "Ekle", "bg": "Добави",
        "hr": "Dodaj", "sr": "Додај", "sk": "Pridať", "lt": "Pridėti", "lv": "Pievienot",
        "et": "Lisa", "sl": "Dodaj", "sq": "Shto", "bs": "Dodaj", "mk": "Додај",
        "is": "Bæta við", "ca": "Afegeix"
    },
    "navMemories": {
        "fr": "Memories", "en": "Memories", "es": "Recuerdos", "de": "Erinnerungen", "it": "Ricordi",
        "pt": "Memórias", "nl": "Herinneringen", "ru": "Воспоминания", "pl": "Wspomnienia", "uk": "Спогади",
        "sv": "Minnen", "da": "Minder", "nb": "Minner", "fi": "Muistot", "el": "Αναμνήσεις",
        "cs": "Vzpomínky", "ro": "Amintiri", "hu": "Emlékek", "tr": "Anılar", "bg": "Спомени",
        "hr": "Sjećanja", "sr": "Сећања", "sk": "Spomienky", "lt": "Prisiminimai", "lv": "Atmiņas",
        "et": "Mälestused", "sl": "Spomini", "sq": "Kujtime", "bs": "Sjećanja", "mk": "Спомени",
        "is": "Minningar", "ca": "Records"
    }
}

try:
    from block_2_translations import BLOCK_2_TRANSLATIONS
except ImportError:
    from tools.block_2_translations import BLOCK_2_TRANSLATIONS

try:
    from block_3_translations import BLOCK_3_TRANSLATIONS
except ImportError:
    from tools.block_3_translations import BLOCK_3_TRANSLATIONS

try:
    from block_4_translations import BLOCK_4_TRANSLATIONS
except ImportError:
    from tools.block_4_translations import BLOCK_4_TRANSLATIONS

try:
    from block_5_translations import BLOCK_5_TRANSLATIONS
except ImportError:
    from tools.block_5_translations import BLOCK_5_TRANSLATIONS

ALL_TRANSLATIONS = {**BLOCK_1_TRANSLATIONS, **BLOCK_2_TRANSLATIONS, **BLOCK_3_TRANSLATIONS, **BLOCK_4_TRANSLATIONS, **BLOCK_5_TRANSLATIONS}

L10N_DIR = os.path.join(os.path.dirname(__file__), "..", "lib", "l10n")

for filename in os.listdir(L10N_DIR):
    if filename.startswith("app_") and filename.endswith(".arb"):
        locale = filename[4:-4]
        filepath = os.path.join(L10N_DIR, filename)
        with open(filepath, "r", encoding="utf-8") as f:
            data = json.load(f)
        
        for key, trans_map in ALL_TRANSLATIONS.items():
            if locale in trans_map:
                data[key] = trans_map[locale]
            elif "en" in trans_map:
                data[key] = trans_map["en"]
            else:
                data[key] = trans_map["fr"]
        
        with open(filepath, "w", encoding="utf-8") as f:
            json.dump(data, f, ensure_ascii=False, indent=2)
            f.write("\n")

print(f"Updated {len(ALL_TRANSLATIONS)} keys across all .arb files in {L10N_DIR}")
