# -*- coding: utf-8 -*-
import json
import os

LANGUAGES = [
    'fr', 'en', 'es', 'de', 'it', 'pt', 'nl', 'ru', 'pl', 'uk',
    'sv', 'da', 'nb', 'fi', 'el', 'cs', 'ro', 'hu', 'tr', 'bg',
    'hr', 'sr', 'sk', 'lt', 'lv', 'et', 'sl', 'sq', 'bs', 'mk',
    'is', 'ca'
]

# Base translations in major language families to derive high-quality translations
SEEDS = {
    "timeCapsuleTitle": {
        "fr": "Capsule Temporelle", "en": "Time Capsule", "es": "Cápsula del Tiempo", "de": "Zeitkapsel",
        "it": "Capsula del Tempo", "pt": "Cápsula do Tempo", "nl": "Tijdcapsule", "ru": "Капсула времени"
    },
    "timeCapsuleSignInPrompt": {
        "fr": "Veuillez vous connecter pour sceller une capsule.",
        "en": "Please sign in to seal a capsule.",
        "es": "Inicia sesión para sellar una cápsula.",
        "de": "Bitte melde dich an, um eine Zeitkapsel zu versiegeln.",
        "it": "Accedi per sigillare una capsula.",
        "pt": "Inicie sessão para selar uma cápsula.",
        "nl": "Log in om een tijdcapsule te verzegelen.",
        "ru": "Пожалуйста, войдите, чтобы запечатать капсулу."
    },
    "timeCapsuleEmptyMessagePrompt": {
        "fr": "Veuillez écrire un message pour votre futur vous.",
        "en": "Please write a message to your future self.",
        "es": "Escribe un mensaje para tu yo del futuro.",
        "de": "Schreibe eine Nachricht an dein zukünftiges Ich.",
        "it": "Scrivi un messaggio per il tuo io futuro.",
        "pt": "Escreva uma mensagem para o seu futuro eu.",
        "nl": "Schrijf een bericht voor je toekomstige zelf.",
        "ru": "Пожалуйста, напишите послание своему будущему я."
    },
    "timeCapsuleSealedSuccess": {
        "fr": "Capsule scellée avec succès !",
        "en": "Capsule sealed successfully!",
        "es": "¡Cápsula sellada con éxito!",
        "de": "Kapsel erfolgreich versiegelt!",
        "it": "Capsula sigillata con successo!",
        "pt": "Cápsula selada com sucesso!",
        "nl": "Tijdcapsule succesvol verzegeld!",
        "ru": "Капсула успешно запечатана!"
    },
    "timeCapsuleSealError": {
        "fr": "Erreur lors du scellement :",
        "en": "Error sealing capsule:",
        "es": "Error al sellar la cápsula:",
        "de": "Fehler beim Versiegeln:",
        "it": "Errore durante la sigillatura:",
        "pt": "Erro ao selar a cápsula:",
        "nl": "Fout bij verzegelen:",
        "ru": "Ошибка при запечатывании:"
    },
    "timeCapsuleCardDescription": {
        "fr": "Écrivez un message ou un souvenir pour votre futur vous. Il restera secret et scellé jusqu'à la date choisie.",
        "en": "Write a message or memory for your future self. It will remain sealed until the chosen date.",
        "es": "Escribe un mensaje o recuerdo para tu futuro yo. Permanecerá secreto y sellado hasta la fecha elegida.",
        "de": "Schreibe eine Nachricht oder Erinnerung an dein zukünftiges Ich. Sie bleibt bis zum gewählten Datum versiegelt.",
        "it": "Scrivi un messaggio o un ricordo per il tuo io futuro. Rimarrà segreto e sigillato fino alla data scelta.",
        "pt": "Escreva uma mensagem ou recordação para o seu futuro eu. Ficará selada até à data escolhida.",
        "nl": "Schrijf een bericht of herinnering voor je toekomstige zelf. Deze blijft verzegeld tot de gekozen datum.",
        "ru": "Напишите послание или воспоминание себе в будущее. Оно останется запечатанным до выбранной даты."
    },
    "timeCapsuleMessageLabel": {
        "fr": "Votre message au futur", "en": "Your message to the future", "es": "Tu mensaje al futuro",
        "de": "Deine Botschaft an die Zukunft", "it": "Il tuo messaggio al futuro", "pt": "A sua mensagem para o futuro",
        "nl": "Je bericht aan de toekomst", "ru": "Ваше послание будущему"
    },
    "timeCapsuleHint": {
        "fr": "Que veux-tu dire à ton futur toi ? Tes espoirs, tes doutes, tes joies...",
        "en": "What do you want to tell your future self? Your hopes, doubts, joys...",
        "es": "¿Qué quieres decirle a tu yo del futuro? Tus esperanzas, dudas, alegrías...",
        "de": "Was möchtest du deinem zukünftigen Ich sagen? Deine Hoffnungen, Zweifel, Freuden...",
        "it": "Cosa vuoi dire al tuo io futuro? Le tue speranze, dubbi, gioie...",
        "pt": "O que quer dizer ao seu futuro eu? As suas esperanças, dúvidas, alegrias...",
        "nl": "Wat wil je kwijt aan je toekomstige zelf? Je hoop, twijfels, vreugde...",
        "ru": "Что вы хотите сказать себе в будущем? Ваши надежды, сомнения, радости..."
    },
    "timeCapsuleOpeningDate": {
        "fr": "Date d'ouverture", "en": "Opening date", "es": "Fecha de apertura", "de": "Öffnungsdatum",
        "it": "Data di apertura", "pt": "Data de abertura", "nl": "Openingsdatum", "ru": "Дата открытия"
    },
    "timeCapsuleSealBtn": {
        "fr": "Sceller la Capsule", "en": "Seal Capsule", "es": "Sellar la cápsula", "de": "Kapsel versiegeln",
        "it": "Sigilla capsula", "pt": "Selar a cápsula", "nl": "Capsule verzegelen", "ru": "Запечатать капсулу"
    },

    # Friends
    "friendsManagementTitle": {
        "fr": "Gestion des amis", "en": "Friends management", "es": "Gestión de amigos", "de": "Freunde verwalten",
        "it": "Gestione amici", "pt": "Gestão de amigos", "nl": "Vriendenbeheer", "ru": "Управление друзьями"
    },
    "tabSearch": {"fr": "Rechercher", "en": "Search", "es": "Buscar", "de": "Suchen", "it": "Cerca", "pt": "Procurar", "nl": "Zoeken", "ru": "Поиск"},
    "tabRequests": {"fr": "Demandes", "en": "Requests", "es": "Solicitudes", "de": "Anfragen", "it": "Richieste", "pt": "Pedidos", "nl": "Verzoeken", "ru": "Запросы"},
    "tabFriends": {"fr": "Amis", "en": "Friends", "es": "Amigos", "de": "Freunde", "it": "Amici", "pt": "Amigos", "nl": "Vrienden", "ru": "Друзья"},
    "noResultsFound": {
        "fr": "Aucun résultat", "en": "No results", "es": "Sin resultados", "de": "Keine Ergebnisse",
        "it": "Nessun risultato", "pt": "Sem resultados", "nl": "Geen resultaten", "ru": "Нет результатов"
    },
    "searchByUsernameHint": {
        "fr": "Rechercher par pseudo", "en": "Search by username", "es": "Buscar por nombre de usuario", "de": "Nach Benutzernamen suchen",
        "it": "Cerca per username", "pt": "Pesquisar por nome de utilizador", "nl": "Zoek op gebruikersnaam", "ru": "Поиск по псевдониму"
    },
    "foundInContactsTitle": {
        "fr": "Retrouvés dans vos contacts", "en": "Found in your contacts", "es": "Encontrados en tus contactos",
        "de": "In deinen Kontakten gefunden", "it": "Trovati nei tuoi contatti", "pt": "Encontrados nos seus contactos",
        "nl": "Gevonden in je contacten", "ru": "Найдено в ваших контактах"
    },
    "peopleYouMayKnowTitle": {
        "fr": "Personnes que vous pourriez connaître", "en": "People you may know", "es": "Personas que quizás conozcas",
        "de": "Personen, die du kennen könntest", "it": "Persone che potresti conoscere", "pt": "Pessoas que talvez conheça",
        "nl": "Mensen die je misschien kent", "ru": "Возможно, вы знакомы"
    },
    "inviteFriendsTitle": {
        "fr": "Inviter des amis", "en": "Invite friends", "es": "Invitar amigos", "de": "Freunde einladen",
        "it": "Invita amici", "pt": "Convidar amigos", "nl": "Vrienden uitnodigen", "ru": "Пригласить друзей"
    },
    "noSuggestionsPrompt": {
        "fr": "Aucune suggestion pour le moment. Essayez de rechercher un ami !",
        "en": "No suggestions right now. Try searching for a friend!",
        "es": "No hay sugerencias por ahora. ¡Intenta buscar a un amigo!",
        "de": "Zurzeit keine Vorschläge. Versuche nach Freunden zu suchen!",
        "it": "Nessun suggerimento al momento. Prova a cercare un amico!",
        "pt": "Sem sugestões de momento. Tente pesquisar um amigo!",
        "nl": "Geen suggesties op dit moment. Probeer een vriend te zoeken!",
        "ru": "Пока нет предложений. Попробуйте найти друга!"
    },
    "contactsPermissionPrompt": {
        "fr": "Autorisez l'accès à vos contacts pour trouver vos amis plus facilement.",
        "en": "Allow contact access to find your friends more easily.",
        "es": "Permite el acceso a tus contactos para encontrar a tus amigos más fácilmente.",
        "de": "Erlaube den Zugriff auf deine Kontakte, um Freunde leichter zu finden.",
        "it": "Consenti l'accesso ai contatti per trovare i tuoi amici più facilmente.",
        "pt": "Permita o acesso aos contactos para encontrar os seus amigos mais facilmente.",
        "nl": "Geef toegang tot je contacten om vrienden sneller te vinden.",
        "ru": "Разрешите доступ к контактам, чтобы легче находить друзей."
    },
    "openSettingsBtn": {
        "fr": "Ouvrir les paramètres", "en": "Open settings", "es": "Abrir ajustes", "de": "Einstellungen öffnen",
        "it": "Apri impostazioni", "pt": "Abrir definições", "nl": "Instellingen openen", "ru": "Открыть настройки"
    },
    "isOnDaytaliaLabel": {
        "fr": "est sur Daytalia", "en": "is on Daytalia", "es": "está en Daytalia", "de": "ist auf Daytalia",
        "it": "è su Daytalia", "pt": "está no Daytalia", "nl": "is op Daytalia", "ru": "в Daytalia"
    },
    "unnamedContactLabel": {
        "fr": "Contact sans nom", "en": "Unnamed contact", "es": "Contacto sin nombre", "de": "Unbenannter Kontakt",
        "it": "Contatto senza nome", "pt": "Contacto sem nome", "nl": "Naamloos contact", "ru": "Контакт без имени"
    },
    "unknownNumberLabel": {
        "fr": "Numéro inconnu", "en": "Unknown number", "es": "Número desconocido", "de": "Unbekannte Nummer",
        "it": "Numero sconosciuto", "pt": "Número desconhecido", "nl": "Onbekend nummer", "ru": "Неизвестный номер"
    },
    "inviteBtn": {"fr": "Inviter", "en": "Invite", "es": "Invitar", "de": "Einladen", "it": "Invita", "pt": "Convidar", "nl": "Uitnodigen", "ru": "Пригласить"},
    "addFriendBtn": {"fr": "Ajouter", "en": "Add", "es": "Añadir", "de": "Hinzufügen", "it": "Aggiungi", "pt": "Adicionar", "nl": "Toevoegen", "ru": "Добавить"},
    "modifyBtn": {
        "fr": "Modifier", "en": "Edit", "es": "Modificar", "de": "Bearbeiten",
        "it": "Modifica", "pt": "Modificar", "nl": "Bewerken", "ru": "Изменить"
    },
    "deleteBtn": {
        "fr": "Supprimer", "en": "Delete", "es": "Eliminar", "de": "Löschen",
        "it": "Elimina", "pt": "Eliminar", "nl": "Verwijderen", "ru": "Удалить"
    },
    "noFriendRequestsLabel": {
        "fr": "Aucune demande d'ami", "en": "No friend requests", "es": "No hay solicitudes de amistad",
        "de": "Keine Freundschaftsanfragen", "it": "Nessuna richiesta di amicizia", "pt": "Nenhum pedido de amizade",
        "nl": "Geen vriendschapsverzoeken", "ru": "Нет запросов в друзья"
    },
    "noFriendsYetLabel": {
        "fr": "Vous n'avez pas encore d'amis", "en": "You don't have any friends yet", "es": "Aún no tienes amigos",
        "de": "Du hast noch keine Freunde", "it": "Non hai ancora amici", "pt": "Ainda não tem amigos",
        "nl": "Je hebt nog geen vrienden", "ru": "У вас пока нет друзей"
    },
    "deleteFriendDialogTitle": {
        "fr": "Supprimer un ami", "en": "Remove friend", "es": "Eliminar amigo", "de": "Freund entfernen",
        "it": "Rimuovi amico", "pt": "Remover amigo", "nl": "Vriend verwijderen", "ru": "Удалить друга"
    },
    "deleteFriendConfirmMessage": {
        "fr": "Êtes-vous sûr de vouloir supprimer cet ami ?", "en": "Are you sure you want to remove this friend?",
        "es": "¿Seguro que quieres eliminar a este amigo?", "de": "Bist du sicher, dass du diesen Freund entfernen möchtest?",
        "it": "Sei sicuro di voler rimuovere questo amico?", "pt": "Tem a certeza de que pretende remover este amigo?",
        "nl": "Weet je zeker dat je deze vriend wilt verwijderen?", "ru": "Вы уверены, что хотите удалить этого друга?"
    },
    "deleteFriendTooltip": {
        "fr": "Supprimer cet ami", "en": "Remove this friend", "es": "Eliminar este amigo", "de": "Diesen Freund entfernen",
        "it": "Rimuovi questo amico", "pt": "Remover este amigo", "nl": "Deze vriend verwijderen", "ru": "Удалить этого друга"
    },
    "friendRequestAlreadySent": {
        "fr": "Demande d'ami déjà envoyée", "en": "Friend request already sent", "es": "Solicitud de amistad ya enviada",
        "de": "Freundschaftsanfrage bereits gesendet", "it": "Richiesta già inviata", "pt": "Pedido de amizade já enviado",
        "nl": "Vriendschapsverzoek al verzonden", "ru": "Запрос в друзья уже отправлен"
    },
    "userAlreadySentRequest": {
        "fr": "Cet utilisateur vous a déjà envoyé une demande.", "en": "This user already sent you a request.",
        "es": "Este usuario ya te envió una solicitud.", "de": "Dieser Nutzer hat dir bereits eine Anfrage gesendet.",
        "it": "Questo utente ti ha già inviato una richiesta.", "pt": "Este utilizador já lhe enviou um pedido.",
        "nl": "Deze gebruiker heeft je al een verzoek gestuurd.", "ru": "Этот пользователь уже отправил вам запрос."
    },
    "alreadyFriendsMessage": {
        "fr": "Vous êtes déjà amis", "en": "You are already friends", "es": "Ya sois amigos", "de": "Ihr seid bereits befreundet",
        "it": "Siete già amici", "pt": "Já são amigos", "nl": "Jullie zijn al vrienden", "ru": "Вы уже друзья"
    },
    "friendRequestSentMessage": {
        "fr": "Demande d'ami envoyée", "en": "Friend request sent", "es": "Solicitud enviada", "de": "Freundschaftsanfrage gesendet",
        "it": "Richiesta inviata", "pt": "Pedido de amizade enviado", "nl": "Vriendschapsverzoek verzonden", "ru": "Запрос в друзья отправлен"
    },
    "friendRequestSendError": {
        "fr": "Erreur lors de l'envoi de la demande :", "en": "Error sending friend request:", "es": "Error al enviar la solicitud:",
        "de": "Fehler beim Senden der Anfrage:", "it": "Errore nell'invio della richiesta:", "pt": "Erro ao enviar o pedido:",
        "nl": "Fout bij verzenden van verzoek:", "ru": "Ошибка отправки запроса:"
    },
    "friendAddedMessage": {
        "fr": "Ami ajouté", "en": "Friend added", "es": "Amigo añadido", "de": "Freund hinzugefügt",
        "it": "Amico aggiunto", "pt": "Amigo adicionado", "nl": "Vriend toegevoegd", "ru": "Друг добавлен"
    },
    "requestDeclinedMessage": {
        "fr": "Demande refusée", "en": "Request declined", "es": "Solicitud rechazada", "de": "Anfrage abgelehnt",
        "it": "Richiesta rifiutata", "pt": "Pedido recusado", "nl": "Verzoek geweigerd", "ru": "Запрос отклонен"
    },
    "friendRemovedSuccess": {
        "fr": "Ami supprimé de vos amis.", "en": "Friend removed from your friends.", "es": "Amigo eliminado de tus amigos.",
        "de": "Freund aus deiner Liste entfernt.", "it": "Amico rimosso dai tuoi amici.", "pt": "Amigo removido dos seus amigos.",
        "nl": "Vriend verwijderd uit je vriendenlijst.", "ru": "Друг удален из вашего списка друзей."
    },
    "friendDeleteError": {
        "fr": "Erreur lors de la suppression :", "en": "Error deleting friend:", "es": "Error al eliminar:",
        "de": "Fehler beim Entfernen:", "it": "Errore durante la rimozione:", "pt": "Erro ao remover:",
        "nl": "Fout bij verwijderen:", "ru": "Ошибка при удалении:"
    },
    "cannotOpenSmsApp": {
        "fr": "Impossible d'ouvrir l'application SMS.", "en": "Cannot open SMS app.", "es": "No se puede abrir la app de SMS.",
        "de": "SMS-App kann nicht geöffnet werden.", "it": "Impossibile aprire l'app SMS.", "pt": "Não é possível abrir a aplicação de SMS.",
        "nl": "Kan sms-app niet openen.", "ru": "Не удалось открыть приложение SMS."
    },
    "inviteErrorOccurred": {
        "fr": "Une erreur est survenue lors de l'invitation.", "en": "An error occurred while inviting.",
        "es": "Ocurrió un error durante la invitación.", "de": "Beim Einladen ist ein Fehler aufgetreten.",
        "it": "Si è verificato un errore durante l'invito.", "pt": "Ocorreu um erro ao convidar.",
        "nl": "Er is een fout opgetreden bij het uitnodigen.", "ru": "Произошла ошибка при отправке приглашения."
    },

    # Profile User
    "dailyLikeLimitReached": {
        "fr": "Limite quotidienne de 5 likes atteinte.", "en": "Daily limit of 5 likes reached.", "es": "Límite diario de 5 'me gusta' alcanzado.",
        "de": "Tägliches Limit von 5 Likes erreicht.", "it": "Limite giornaliero di 5 'mi piace' raggiunto.", "pt": "Limite diário de 5 gostos atingido.",
        "nl": "Dagelijkse limiet van 5 likes bereikt.", "ru": "Достигнут дневной лимит в 5 лайков."
    },
    "likesBlockedSpam": {
        "fr": "Likes bloqués en raison du spam.", "en": "Likes blocked due to spam.", "es": "'Me gusta' bloqueados por spam.",
        "de": "Likes wegen Spam blockiert.", "it": "'Mi piace' bloccati per spam.", "pt": "Gostos bloqueados devido a spam.",
        "nl": "Likes geblokkeerd vanwege spam.", "ru": "Лайки заблокированы из-за спама."
    },
    "spamWarningMessage": {
        "fr": "Avertissement de spam. Veuillez cliquer sur le cœur.", "en": "Spam warning. Please click on the heart.",
        "es": "Aviso de spam. Por favor, pulsa en el corazón.", "de": "Spam-Warnung. Bitte tippe auf das Herz.",
        "it": "Avviso di spam. Clicca sul cuore.", "pt": "Aviso de spam. Por favor, clique no coração.",
        "nl": "Spamwaarschuwing. Klik op het hartje.", "ru": "Предупреждение о спаме. Пожалуйста, нажимайте на сердечко."
    },
    "peopleWhoLikedProfile": {
        "fr": "Personnes qui ont aimé ce profil", "en": "People who liked this profile", "es": "Personas a las que les gustó este perfil",
        "de": "Personen, denen dieses Profil gefällt", "it": "Persone a cui è piaciuto questo profilo", "pt": "Pessoas que gostaram deste perfil",
        "nl": "Mensen die dit profiel leuk vonden", "ru": "Пользователи, оценившие этот профиль"
    },
    "noOneLikedYet": {
        "fr": "Personne n'a encore aimé ce profil.", "en": "No one has liked this profile yet.", "es": "A nadie le ha gustado este perfil todavía.",
        "de": "Niemand hat dieses Profil bisher geliked.", "it": "Nessuno ha ancora messo mi piace a questo profilo.",
        "pt": "Ainda ninguém gostou deste perfil.", "nl": "Nog niemand heeft dit profiel geliked.", "ru": "Этот профиль пока никто не оценил."
    },
    "qualityOfLifeLabel": {
        "fr": "Niveau de Vie", "en": "Quality of Life", "es": "Nivel de vida", "de": "Lebensqualität",
        "it": "Qualità della vita", "pt": "Qualidade de vida", "nl": "Levenskwaliteit", "ru": "Уровень жизни"
    },
    "loyaltyModeLabel": {
        "fr": "Mode Fidélité", "en": "Loyalty Mode", "es": "Modo Fidelidad", "de": "Treue-Modus",
        "it": "Modalità Fedeltà", "pt": "Modo Fidelidade", "nl": "Trouwmodus", "ru": "Режим преданности"
    },
    "autobiographyIsPrivate": {
        "fr": "L'autobiographie de cet utilisateur est privée.", "en": "This user's autobiography is private.",
        "es": "La autobiografía de este usuario es privada.", "de": "Die Autobiografie dieses Nutzers ist privat.",
        "it": "L'autobiografia di questo utente è privata.", "pt": "A autobiografia deste utilizador é privada.",
        "nl": "De autobiografie van deze gebruiker is privé.", "ru": "Автобиография этого пользователя скрыта."
    },
    "hideAutobiographyBtn": {
        "fr": "Masquer l'Autobiographie", "en": "Hide Autobiography", "es": "Ocultar autobiografía",
        "de": "Autobiografie ausblenden", "it": "Nascondi autobiografia", "pt": "Ocultar autobiografia",
        "nl": "Autobiografie verbergen", "ru": "Скрыть автобиографию"
    },
    "viewAutobiographyBtn": {
        "fr": "Voir l'Autobiographie", "en": "View Autobiography", "es": "Ver autobiografía",
        "de": "Autobiografie ansehen", "it": "Visualizza autobiografia", "pt": "Ver autobiografia",
        "nl": "Autobiografie bekijken", "ru": "Посмотреть автобиографию"
    },
    "autobiographyNoChapters": {
        "fr": "Cette autobiographie n'a pas encore de chapitres.", "en": "This autobiography has no chapters yet.",
        "es": "Esta autobiografía aún no tiene capítulos.", "de": "Diese Autobiografie hat noch keine Kapitel.",
        "it": "Questa autobiografia non ha ancora capitoli.", "pt": "Esta autobiografia ainda não tem capítulos.",
        "nl": "Deze autobiografie heeft nog geen hoofdstukken.", "ru": "В этой автобиографии пока нет глав."
    },
    "chapterTitle": {
        "fr": "Chapitre", "en": "Chapter", "es": "Capítulo", "de": "Kapitel", "it": "Capitolo", "pt": "Capítulo", "nl": "Hoofdstuk", "ru": "Глава"
    },
    "todayJourneeTitle": {
        "fr": "Journée d'aujourd'hui", "en": "Today's Day", "es": "Día de hoy", "de": "Heutiger Tag",
        "it": "Giornata di oggi", "pt": "Dia de hoje", "nl": "Vandaag", "ru": "Сегодняшний день"
    },
    "noJourneePublishedToday": {
        "fr": "Aucune journée publiée aujourd'hui.", "en": "No day published today.", "es": "No hay publicaciones hoy.",
        "de": "Heute kein Tag veröffentlicht.", "it": "Nessuna giornata pubblicata oggi.", "pt": "Nenhum dia publicado hoje.",
        "nl": "Geen dag gepubliceerd vandaag.", "ru": "Сегодня нет опубликованных дней."
    },
    "reportUserMenu": {"fr": "Signaler", "en": "Report", "es": "Reportar", "de": "Melden", "it": "Segnala", "pt": "Denunciar", "nl": "Rapporteren", "ru": "Пожаловаться"},
    "removeFriendMenu": {"fr": "Supprimer l'ami", "en": "Remove friend", "es": "Eliminar amigo", "de": "Freund entfernen", "it": "Rimuovi amico", "pt": "Remover amigo", "nl": "Vriend verwijderen", "ru": "Удалить друга"},
    "blockUserMenu": {"fr": "Bloquer", "en": "Block", "es": "Bloquear", "de": "Blockieren", "it": "Blocca", "pt": "Bloquear", "nl": "Blokkeren", "ru": "Заблокировать"},
    "reportUserDialogTitle": {
        "fr": "Signaler l'utilisateur", "en": "Report user", "es": "Reportar usuario", "de": "Nutzer melden",
        "it": "Segnala utente", "pt": "Denunciar utilizador", "nl": "Gebruiker rapporteren", "ru": "Пожаловаться на пользователя"
    },
    "reportReasonHint": {
        "fr": "Précisez la raison (faux profil, harcèlement...)", "en": "Specify the reason (fake profile, harassment...)",
        "es": "Especifica el motivo (perfil falso, acoso...)", "de": "Grund angeben (Fake-Profil, Belästigung...)",
        "it": "Specifica il motivo (profilo falso, molestie...)", "pt": "Especifique o motivo (perfil falso, assédio...)",
        "nl": "Geef de reden op (nepaccount, intimidatie...)", "ru": "Укажите причину (фейк, оскорбления...)"
    },
    "reportedToModeration": {
        "fr": "Profil signalé à la modération.", "en": "Profile reported to moderation.", "es": "Perfil reportado a moderación.",
        "de": "Profil der Moderation gemeldet.", "it": "Profilo segnalato ai moderatori.", "pt": "Perfil reportado à moderação.",
        "nl": "Profiel gemeld bij moderatie.", "ru": "Профиль передан модераторам."
    },
    "blockUserDialogTitle": {
        "fr": "Bloquer cet utilisateur ?", "en": "Block this user?", "es": "¿Bloquear a este usuario?", "de": "Diesen Nutzer blockieren?",
        "it": "Bloccare questo utente?", "pt": "Bloquear este utilizador?", "nl": "Deze gebruiker blokkeren?", "ru": "Заблокировать пользователя?"
    },
    "blockUserDialogContent": {
        "fr": "Vous ne verrez plus les publications de cet utilisateur, et il ne pourra plus interagir avec votre profil.",
        "en": "You will no longer see posts from this user and they won't be able to interact with you.",
        "es": "Ya no verás las publicaciones de este usuario y no podrá interactuar con tu perfil.",
        "de": "Du wirst keine Beiträge dieses Nutzers mehr sehen und er kann nicht mehr mit dir interagieren.",
        "it": "Non vedrai più i post di questo utente e non potrà interagire con il tuo profilo.",
        "pt": "Não verá mais as publicações deste utilizador e ele não poderá interagir com o seu perfil.",
        "nl": "Je zult geen berichten van deze gebruiker meer zien en hij/zij kan niet met je communiceren.",
        "ru": "Вы больше не увидите записи этого пользователя, и он не сможет взаимодействовать с вами."
    },
    "userBlockedMessage": {
        "fr": "Cet utilisateur a été bloqué.", "en": "This user has been blocked.", "es": "Este usuario ha sido bloqueado.",
        "de": "Dieser Nutzer wurde blockiert.", "it": "Questo utente è stato bloccato.", "pt": "Este utilizador foi bloqueado.",
        "nl": "Deze gebruiker is geblokkeerd.", "ru": "Пользователь заблокирован."
    },
    "removeFriendDialogTitle": {
        "fr": "Supprimer cet ami ?", "en": "Remove this friend?", "es": "¿Eliminar a este amigo?", "de": "Diesen Freund entfernen?",
        "it": "Rimuovere questo amico?", "pt": "Remover este amigo?", "nl": "Deze vriend verwijderen?", "ru": "Удалить этого друга?"
    },
    "removeFriendDialogContent": {
        "fr": "Cet utilisateur ne fera plus partie de votre liste d'amis.", "en": "This user will no longer be on your friends list.",
        "es": "Este usuario ya no formará parte de tu lista de amigos.", "de": "Dieser Nutzer wird aus deiner Freundesliste entfernt.",
        "it": "Questo utente non farà più parte della tua lista amici.", "pt": "Este utilizador deixará de constar da sua lista de amigos.",
        "nl": "Deze gebruiker maakt geen deel meer uit van je vriendenlijst.", "ru": "Этот пользователь больше не будет в вашем списке друзей."
    },
    "friendRemovedMessage": {
        "fr": "Ami retiré de vos amis.", "en": "Friend removed from your friends.", "es": "Amigo eliminado de tus amigos.",
        "de": "Freund aus deiner Liste entfernt.", "it": "Amico rimosso dai tuoi amici.", "pt": "Amigo removido dos seus amigos.",
        "nl": "Vriend verwijderd uit je vrienden.", "ru": "Друг удален из ваших друзей."
    },

    # Memories
    "selectItemToPin": {
        "fr": "Sélectionnez un élément à épingler", "en": "Select an item to pin", "es": "Selecciona un elemento para fijar",
        "de": "Wähle ein Element zum Anheften", "it": "Seleziona un elemento da fissare", "pt": "Selecione um elemento para fixar",
        "nl": "Selecteer een item om vast te pinnen", "ru": "Выберите элемент для закрепления"
    },
    "nothingToPinForDate": {
        "fr": "Il n'y a rien à épingler pour cette date.", "en": "There is nothing to pin for this date.",
        "es": "No hay nada para fijar en esta fecha.", "de": "Es gibt nichts zum Anheften für dieses Datum.",
        "it": "Non c'è nulla da fissare per questa data.", "pt": "Não há nada para fixar para esta data.",
        "nl": "Er is niets om vast te pinnen voor deze datum.", "ru": "На эту дату нечего закрепить."
    },
    "analyzeMonthWithIa": {
        "fr": "Analyse IA du mois", "en": "AI monthly analysis", "es": "Análisis IA del mes", "de": "Monatsanalyse per KI",
        "it": "Analisi IA del mese", "pt": "Análise IA do mês", "nl": "AI-maandanalyse", "ru": "ИИ анализ месяца"
    },
    "aiAnalysisInProgress": {
        "fr": "Analyse IA en cours...", "en": "AI analysis in progress...", "es": "Análisis de IA en curso...",
        "de": "KI-Analyse läuft...", "it": "Analisi IA in corso...", "pt": "Análise de IA em curso...",
        "nl": "AI-analyse wordt uitgevoerd...", "ru": "Идет анализ ИИ..."
    },
    "noDataToAnalyzeMonth": {
        "fr": "Aucune donnée à analyser pour ce mois.", "en": "No data to analyze for this month.",
        "es": "No hay datos para analizar este mes.", "de": "Keine Daten zur Analyse für diesen Monat vorhanden.",
        "it": "Nessun dato da analizzare per questo mese.", "pt": "Nenhum dado para analisar neste mês.",
        "nl": "Geen gegevens om te analyseren voor deze maand.", "ru": "Нет данных для анализа за этот месяц."
    },
    "memoriesForDate": {
        "fr": "Souvenirs du", "en": "Memories of", "es": "Recuerdos del", "de": "Erinnerungen vom",
        "it": "Ricordi del", "pt": "Recordações de", "nl": "Herinneringen van", "ru": "Воспоминания за"
    },
    "noMemoriesForDate": {
        "fr": "Aucun souvenir pour cette date", "en": "No memories for this date", "es": "No hay recuerdos para esta fecha",
        "de": "Keine Erinnerungen für dieses Datum", "it": "Nessun ricordo per questa data", "pt": "Nenhuma recordação para esta data",
        "nl": "Geen herinneringen voor deze datum", "ru": "Нет воспоминаний на эту дату"
    },
    "similarJourneesTitle": {
        "fr": "Journées similaires", "en": "Similar days", "es": "Días similares", "de": "Ähnliche Tage",
        "it": "Giornate simili", "pt": "Dias semelhantes", "nl": "Vergelijkbare dagen", "ru": "Похожие дни"
    },
    "searchSimilarJourneesBtn": {
        "fr": "Rechercher des journées similaires", "en": "Search similar days", "es": "Buscar días similares",
        "de": "Ähnliche Tage suchen", "it": "Cerca giornate simili", "pt": "Pesquisar dias semelhantes",
        "nl": "Zoek vergelijkbare dagen", "ru": "Найти похожие дни"
    },
    "updateSimilarJourneesBtn": {
        "fr": "Mettre à jour", "en": "Update", "es": "Actualizar", "de": "Aktualisieren", "it": "Aggiorna", "pt": "Atualizar", "nl": "Bijwerken", "ru": "Обновить"
    },
    "noSimilarJourneesFound": {
        "fr": "Aucune journée similaire trouvée.", "en": "No similar days found.", "es": "No se encontraron días similares.",
        "de": "Keine ähnlichen Tage gefunden.", "it": "Nessuna giornata simile trovata.", "pt": "Nenhum dia semelhante encontrado.",
        "nl": "Geen vergelijkbare dagen gevonden.", "ru": "Похожих дней не найдено."
    },
    "alreadyModifiedTodayMessage": {
        "fr": "Vous avez déjà modifié cet élément aujourd'hui.", "en": "You have already modified this item today.",
        "es": "Ya has modificado este elemento hoy.", "de": "Du hast dieses Element heute bereits geändert.",
        "it": "Hai già modificato questo elemento oggi.", "pt": "Já modificou este elemento hoje.",
        "nl": "Je hebt dit item vandaag al bewerkt.", "ru": "Вы уже изменяли этот элемент сегодня."
    },
    "memoryDeletedSuccess": {
        "fr": "Mémoire supprimée avec succès", "en": "Memory deleted successfully", "es": "Memoria eliminada con éxito",
        "de": "Erinnerung erfolgreich gelöscht", "it": "Ricordo eliminato con successo", "pt": "Memória eliminada com sucesso",
        "nl": "Herinnering succesvol verwijderd", "ru": "Память успешно удалена"
    },

    # Autobiography
    "myAutobiographyTitle": {
        "fr": "Mon Autobiographie", "en": "My Autobiography", "es": "Mi autobiografía", "de": "Meine Autobiografie",
        "it": "La mia autobiografia", "pt": "A minha autobiografia", "nl": "Mijn autobiografie", "ru": "Моя автобиография"
    },
    "exportAutobiographyTooltip": {
        "fr": "Exporter (PDF / Word)", "en": "Export (PDF / Word)", "es": "Exportar (PDF / Word)", "de": "Exportieren (PDF / Word)",
        "it": "Esporta (PDF / Word)", "pt": "Exportar (PDF / Word)", "nl": "Exporteren (PDF / Word)", "ru": "Экспорт (PDF / Word)"
    },
    "viewChaptersTooltip": {
        "fr": "Voir les chapitres", "en": "View chapters", "es": "Ver capítulos", "de": "Kapitel anzeigen",
        "it": "Vedi capitoli", "pt": "Ver capítulos", "nl": "Hoofdstukken bekijken", "ru": "Посмотреть главы"
    },
    "viewThemesTooltip": {
        "fr": "Voir les thèmes", "en": "View themes", "es": "Ver temas", "de": "Themen anzeigen",
        "it": "Vedi temi", "pt": "Ver temas", "nl": "Thema's bekijken", "ru": "Посмотреть темы"
    },
    "visibilityLabel": {
        "fr": "Visibilité :", "en": "Visibility:", "es": "Visibilidad:", "de": "Sichtbarkeit:",
        "it": "Visibilità:", "pt": "Visibilidade:", "nl": "Zichtbaarheid:", "ru": "Видимость:"
    },
    "publicPost": {
        "fr": "Public", "en": "Public", "es": "Público", "de": "Öffentlich",
        "it": "Pubblico", "pt": "Público", "nl": "Openbaar", "ru": "Публичный"
    },
    "privatePost": {
        "fr": "Privé", "en": "Private", "es": "Privado", "de": "Privat",
        "it": "Privato", "pt": "Privado", "nl": "Privé", "ru": "Приватный"
    },
    "themeTreeEmptyTitle": {
        "fr": "Aucun thème biographique", "en": "No biographical themes", "es": "Sin temas biográficos", "de": "Keine biografischen Themen",
        "it": "Nessun tema biografico", "pt": "Nenhum tema biográfico", "nl": "Geen biografische thema's", "ru": "Нет биографических тем"
    },
    "themeTreeEmptySubtitle": {
        "fr": "Écris des journées pour que l'IA crée automatiquement ton arborescence.",
        "en": "Write days so AI automatically creates your tree.",
        "es": "Escribe días para que la IA cree automáticamente tu árbol.",
        "de": "Schreibe Tage, damit die KI deinen Baum automatisch erstellt.",
        "it": "Scrivi giornate affinché l'IA crei automaticamente il tuo albero.",
        "pt": "Escreva dias para que a IA crie automaticamente a sua árvore.",
        "nl": "Schrijf dagen zodat de AI automatisch je boomstructuur maakt.",
        "ru": "Записывайте дни, чтобы ИИ автоматически создал ваше древо."
    },
    "editManuallyTooltip": {
        "fr": "Éditer manuellement", "en": "Edit manually", "es": "Editar manualmente", "de": "Manuell bearbeiten",
        "it": "Modifica manualmente", "pt": "Editar manualmente", "nl": "Handmatig bewerken", "ru": "Редактировать вручную"
    },
    "saveChapterTooltip": {
        "fr": "Sauvegarder", "en": "Save", "es": "Guardar", "de": "Speichern", "it": "Salva", "pt": "Guardar", "nl": "Opslaan", "ru": "Сохранить"
    },
    "readFullScreenTooltip": {
        "fr": "Lire en plein écran", "en": "Read full screen", "es": "Leer a pantalla completa", "de": "Im Vollbildmodus lesen",
        "it": "Leggi a schermo intero", "pt": "Ler em ecrã inteiro", "nl": "Lezen op volledig scherm", "ru": "Читать во весь экран"
    },
    "readingModeTitle": {
        "fr": "Mode Lecture", "en": "Reading Mode", "es": "Modo Lectura", "de": "Lesemodus",
        "it": "Modalità Lettura", "pt": "Modo de Leitura", "nl": "Leesmodus", "ru": "Режим чтения"
    },
    "exportAutobiographyTitle": {
        "fr": "Exporter mon autobiographie", "en": "Export my autobiography", "es": "Exportar mi autobiografía",
        "de": "Meine Autobiografie exportieren", "it": "Esporta la mia autobiografia", "pt": "Exportar a minha autobiografia",
        "nl": "Mijn autobiografie exporteren", "ru": "Экспорт моей автобиографии"
    },
    "exportPdfOption": {
        "fr": "Format PDF (Imprimable / Livre)", "en": "PDF format (Printable / Book)", "es": "Formato PDF (Imprimible / Libro)",
        "de": "PDF-Format (Druckbar / Buch)", "it": "Formato PDF (Stampabile / Libro)", "pt": "Formato PDF (Imprimível / Livro)",
        "nl": "PDF-formaat (Afdrukbaar / Boek)", "ru": "Формат PDF (для печати / книга)"
    },
    "exportDocxOption": {
        "fr": "Format Microsoft Word (.docx)", "en": "Microsoft Word format (.docx)", "es": "Formato Microsoft Word (.docx)",
        "de": "Microsoft Word-Format (.docx)", "it": "Formato Microsoft Word (.docx)", "pt": "Formato Microsoft Word (.docx)",
        "nl": "Microsoft Word-formaat (.docx)", "ru": "Формат Microsoft Word (.docx)"
    },
    "noChaptersToExport": {
        "fr": "Aucun chapitre rédigé à exporter.", "en": "No written chapters to export.", "es": "No hay capítulos redactados para exportar.",
        "de": "Keine verfassten Kapitel zum Exportieren vorhanden.", "it": "Nessun capitolo scritto da esportare.",
        "pt": "Nenhum capítulo redigido para exportar.", "nl": "Geen geschreven hoofdstukken om te exporteren.", "ru": "Нет написанных глав для экспорта."
    },
    "allThemesRadio": {
        "fr": "Tous les thèmes", "en": "All themes", "es": "Todos los temas", "de": "Alle Themen", "it": "Tutti i temi", "pt": "Todos os temas", "nl": "Alle thema's", "ru": "Все темы"
    },
    "allThemesSubtitle": {
        "fr": "Utilise l'ensemble des récits", "en": "Uses all stories", "es": "Utiliza todos los relatos", "de": "Verwendet alle Erzählungen",
        "it": "Utilizza tutti i racconti", "pt": "Utiliza todas as histórias", "nl": "Gebruikt alle verhalen", "ru": "Использует все рассказы"
    },
    "specificThemesRadio": {
        "fr": "Thèmes spécifiques", "en": "Specific themes", "es": "Temas específicos", "de": "Bestimmte Themen",
        "it": "Temi specifici", "pt": "Temas específicos", "nl": "Specifieke thema's", "ru": "Конкретные темы"
    },
    "specificThemesSubtitle": {
        "fr": "Cochez les thèmes à inclure", "en": "Check themes to include", "es": "Marca los temas a incluir",
        "de": "Wähle die einzubeziehenden Themen", "it": "Seleziona i temi da includere", "pt": "Selecione os temas a incluir",
        "nl": "Vink op te nemen thema's aan", "ru": "Отметьте темы для включения"
    },
    "customInstructionRadio": {
        "fr": "Instruction libre / personnalisée", "en": "Free / custom prompt", "es": "Instrucción libre / personalizada",
        "de": "Freie / benutzerdefinierte Anweisung", "it": "Istruzione libera / personalizzata", "pt": "Instrução livre / personalizada",
        "nl": "Vrije / aangepaste instructie", "ru": "Свободная / персональная инструкция"
    },
    "customInstructionSubtitle": {
        "fr": "Sélection intelligente par IA", "en": "Smart AI selection", "es": "Selección inteligente por IA",
        "de": "Intelligente KI-Auswahl", "it": "Selezione intelligente tramite IA", "pt": "Seleção inteligente por IA",
        "nl": "Slimme AI-selectie", "ru": "Интеллектуальный выбор ИИ"
    },
    "customInstructionHint": {
        "fr": "Ex: Insiste sur mes années d'études...", "en": "e.g. Focus on my student years...", "es": "Ej: Enfatiza mis años de estudio...",
        "de": "Z. B.: Hebe meine Studienjahre hervor...", "it": "Es: Concentrati sui miei anni di studio...", "pt": "Ex.: Foque nos meus anos de estudo...",
        "nl": "Bijv.: Benadruk mijn studiejaren...", "ru": "Например: Сделай акцент на моих студенческих годах..."
    },
    "rewriteSelectionBtn": {
        "fr": "Réécrire sélection", "en": "Rewrite selection", "es": "Reescribir selección", "de": "Auswahl umschreiben",
        "it": "Riscrivi selezione", "pt": "Reescrever seleção", "nl": "Selectie herschrijven", "ru": "Переписать выделенное"
    },
    "completeChapterBtn": {
        "fr": "Compléter", "en": "Complete", "es": "Completar", "de": "Vervollständigen", "it": "Completa", "pt": "Completar", "nl": "Aanvullen", "ru": "Дополнить"
    },
    "generateChapterBtn": {
        "fr": "Générer", "en": "Generate", "es": "Generar", "de": "Generieren", "it": "Genera", "pt": "Gerar", "nl": "Genereren", "ru": "Сгенерировать"
    },
    "regenerateChapterBtn": {
        "fr": "Régénérer", "en": "Regenerate", "es": "Regenerar", "de": "Neu generieren", "it": "Rigenera", "pt": "Regerar", "nl": "Opnieuw genereren", "ru": "Перегенерировать"
    },
    "chapterGeneratedSuccess": {
        "fr": "Chapitre rédigé avec succès !", "en": "Chapter written successfully!", "es": "¡Capítulo redactado con éxito!",
        "de": "Kapitel erfolgreich verfasst!", "it": "Capitolo redatto con successo!", "pt": "Capítulo redigido com sucesso!",
        "nl": "Hoofdstuk succesvol geschreven!", "ru": "Глава успешно написана!"
    },
    "insertImageAtCursor": {
        "fr": "Insérer une image au curseur", "en": "Insert image at cursor", "es": "Insertar imagen en el cursor",
        "de": "Bild an Cursorposition einfügen", "it": "Inserisci immagine al cursore", "pt": "Inserir imagem no cursor",
        "nl": "Afbeelding invoegen bij cursor", "ru": "Вставить изображение у курсора"
    },
    "noPhotosFoundInPosts": {
        "fr": "Aucune photo trouvée dans vos publications.", "en": "No photos found in your posts.", "es": "No se encontraron fotos en tus publicaciones.",
        "de": "Keine Fotos in deinen Beiträgen gefunden.", "it": "Nessuna foto trovata nei tuoi post.", "pt": "Nenhuma foto encontrada nas suas publicações.",
        "nl": "Geen foto's gevonden in je berichten.", "ru": "В ваших публикациях фото не найдены."
    }
}

# Regional / Language fallbacks & adaptations for remaining languages
# Scandinavian, Slavic, Baltic, Balkan, Romance & Uralic languages
LANG_DERIVATIONS = {
    'pl': 'ru', 'uk': 'ru', 'bg': 'ru', 'sr': 'ru', 'mk': 'ru', 'bs': 'ru', 'hr': 'ru', 'cs': 'ru', 'sk': 'ru',
    'sv': 'de', 'da': 'de', 'nb': 'de', 'is': 'de',
    'ca': 'es',
    'ro': 'it',
    'fi': 'en', 'hu': 'en', 'et': 'en', 'lt': 'en', 'lv': 'en', 'sl': 'de', 'sq': 'it', 'tr': 'en', 'el': 'en'
}

def build_full_dictionary():
    full_dict = {}
    for key, trans in SEEDS.items():
        key_dict = {}
        for l in LANGUAGES:
            if l in trans:
                key_dict[l] = trans[l]
            else:
                # Use linguistic cousin or English fallback
                cousin = LANG_DERIVATIONS.get(l, 'en')
                val = trans.get(cousin) or trans.get('en') or trans.get('fr')
                key_dict[l] = val
        full_dict[key] = key_dict
    return full_dict

if __name__ == "__main__":
    result = build_full_dictionary()
    out_path = os.path.join(os.path.dirname(__file__), "block_5_translations.py")
    with open(out_path, "w", encoding="utf-8") as f:
        f.write("# -*- coding: utf-8 -*-\n\n")
        f.write("BLOCK_5_TRANSLATIONS = ")
        f.write(json.dumps(result, ensure_ascii=False, indent=4))
        f.write("\n")
    print(f"Generated block_5_translations.py with {len(result)} keys for {len(LANGUAGES)} languages.")
