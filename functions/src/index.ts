import * as admin from 'firebase-admin';
import { onSchedule } from 'firebase-functions/v2/scheduler';
import { onDocumentCreated } from 'firebase-functions/v2/firestore';
import { onCall, HttpsError, onRequest } from 'firebase-functions/v2/https';
import { defineSecret } from 'firebase-functions/params';

admin.initializeApp();

const db = admin.firestore();
const oneSignalAppId = defineSecret('ONESIGNAL_APP_ID');
const oneSignalRestApiKey = defineSecret('ONESIGNAL_REST_API_KEY');
const siliconFlowApiKey = defineSecret('SILICONFLOW_API_KEY');
const revenueCatAuthHeader = defineSecret('REVENUECAT_WEBHOOK_AUTH');

const SCHEDULE = 'every day 09:00';
const TIME_ZONE = 'Europe/Paris';
const POPULAR_POST_LOOKBACK_DAYS = 7;
const MIN_POPULAR_SCORE = 3;

type NotificationPrefs = Record<string, boolean>;

type UserDoc = {
  username?: string;
  name?: string;
  oneSignalPlayerId?: string;
  notificationPrefs?: NotificationPrefs;
};

type JourneeDoc = {
  userId?: string;
  date?: admin.firestore.Timestamp;
  reactions?: Record<string, unknown>;
  texte1?: string | null;
  commentaire?: string | null;
  photoUrls?: string[];
  estPublic?: boolean;
};

type FriendshipGraph = Map<string, Set<string>>;

type PopularPost = {
  id: string;
  authorId: string;
  authorName: string;
  score: number;
  date: Date;
  summary: string;
};

type Recommendation = {
  id: string;
  username: string;
  score: number;
};

function hasNotificationEnabled(user: UserDoc, key: string): boolean {
  return user.notificationPrefs?.[key] ?? true;
}

function getUserDisplayName(user: UserDoc, fallback = 'Quelqu\'un'): string {
  return user.username?.trim() || user.name?.trim() || fallback;
}

function getReactionScore(reactions?: Record<string, unknown>): number {
  if (!reactions) return 0;

  return Object.values(reactions).reduce<number>((total, value) => {
    if (Array.isArray(value)) {
      return total + value.length;
    }
    return total;
  }, 0);
}

// Calcul de la date N-1 gérant proprement les années bissextiles
function getOneYearAgoRange(): { start: Date; end: Date } {
  const now = new Date();
  const start = new Date(now.getFullYear() - 1, now.getMonth(), now.getDate(), 0, 0, 0, 0);
  const end = new Date(start);
  end.setDate(end.getDate() + 1);
  return { start, end };
}

function formatDateLabel(date: Date): string {
  return new Intl.DateTimeFormat('fr-FR', {
    day: '2-digit',
    month: 'long',
    year: 'numeric',
  }).format(date);
}

function buildExcerpt(text: string | null | undefined): string {
  const cleanText = (text ?? '').trim().replace(/\s+/g, ' ');
  if (!cleanText) {
    return '';
  }
  return cleanText.length > 120 ? `${cleanText.slice(0, 117)}...` : cleanText;
}

async function sendOneSignalNotification(params: {
  playerIds?: string[];
  playerId?: string;
  title: string;
  message: string;
  data?: Record<string, string>;
}): Promise<void> {
  const playerIds = params.playerIds ?? (params.playerId ? [params.playerId] : []);
  if (playerIds.length === 0) return;

  try {
    const response = await fetch('https://onesignal.com/api/v1/notifications', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json; charset=UTF-8',
        Authorization: `Basic ${oneSignalRestApiKey.value()}`,
      },
      body: JSON.stringify({
        app_id: oneSignalAppId.value(),
        include_player_ids: playerIds,
        headings: { fr: params.title, en: params.title },
        contents: { fr: params.message, en: params.message },
        data: params.data ?? {},
      }),
    });

    if (!response.ok) {
      const errorBody = await response.text();
      console.error(`OneSignal error ${response.status}: ${errorBody}`);
    }
  } catch (error) {
    console.error('Error calling OneSignal API:', error);
  }
}

async function loadUsers(): Promise<Array<{ id: string; data: UserDoc }>> {
  const snapshot = await db.collection('users').limit(1000).get();
  return snapshot.docs.map((doc) => ({
    id: doc.id,
    data: doc.data() as UserDoc,
  }));
}

async function loadFriendshipGraph(): Promise<FriendshipGraph> {
  const snapshot = await db.collection('friends').limit(2000).get();
  const graph: FriendshipGraph = new Map();

  for (const doc of snapshot.docs) {
    const users = doc.get('users');
    if (!Array.isArray(users) || users.length < 2) {
      continue;
    }

    const [firstUser, secondUser] = users.map((user) => String(user));
    if (!graph.has(firstUser)) graph.set(firstUser, new Set());
    if (!graph.has(secondUser)) graph.set(secondUser, new Set());

    graph.get(firstUser)!.add(secondUser);
    graph.get(secondUser)!.add(firstUser);
  }

  return graph;
}

function buildFriendRecommendations(graph: FriendshipGraph, userId: string): Recommendation[] {
  const directFriends = graph.get(userId) ?? new Set<string>();
  const candidateScores = new Map<string, number>();

  for (const directFriendId of directFriends) {
    const friendsOfFriend = graph.get(directFriendId);
    if (!friendsOfFriend) continue;

    for (const candidateId of friendsOfFriend) {
      if (candidateId === userId || directFriends.has(candidateId)) {
        continue;
      }
      candidateScores.set(candidateId, (candidateScores.get(candidateId) ?? 0) + 1);
    }
  }

  return [...candidateScores.entries()]
    .map(([id, score]) => ({ id, score, username: '' }))
    .sort((a, b) => b.score - a.score || a.id.localeCompare(b.id))
    .slice(0, 3);
}

async function notifyMemories(): Promise<void> {
  const { start, end } = getOneYearAgoRange();

  // Recherche directe des journées il y a 1 an avec limite
  const snapshot = await db
    .collection('journees')
    .where('date', '>=', admin.firestore.Timestamp.fromDate(start))
    .where('date', '<', admin.firestore.Timestamp.fromDate(end))
    .limit(500)
    .get();

  if (snapshot.empty) return;

  const userIds = [...new Set(snapshot.docs.map((d) => (d.data() as JourneeDoc).userId).filter(Boolean))] as string[];

  // Chargement groupé des utilisateurs par lots de 30
  const userDocsMap = new Map<string, UserDoc>();
  for (let i = 0; i < userIds.length; i += 30) {
    const chunk = userIds.slice(i, i + 30);
    const userSnap = await db
      .collection('users')
      .where(admin.firestore.FieldPath.documentId(), 'in', chunk)
      .get();
    for (const uDoc of userSnap.docs) {
      userDocsMap.set(uDoc.id, uDoc.data() as UserDoc);
    }
  }

  for (const journeeDoc of snapshot.docs) {
    const journeeData = journeeDoc.data() as JourneeDoc;
    const userId = journeeData.userId;
    if (!userId) continue;

    const userData = userDocsMap.get(userId);
    if (!userData || !userData.oneSignalPlayerId || !hasNotificationEnabled(userData, 'memories')) {
      continue;
    }

    const journeeDate = journeeData.date?.toDate();
    const dateLabel = journeeDate ? formatDateLabel(journeeDate) : 'il y a 1 an';
    const excerpt = buildExcerpt(journeeData.texte1 ?? journeeData.commentaire);
    const message = excerpt
      ? `Il y a 1 an (${dateLabel}), vous aviez partagé : "${excerpt}"`
      : `Découvrez votre souvenir d'il y a 1 an (${dateLabel}).`;

    await sendOneSignalNotification({
      playerId: userData.oneSignalPlayerId,
      title: 'Memories - Ce jour-là',
      message,
      data: {
        type: 'memories',
        journeeId: journeeDoc.id,
      },
    });
  }
}

async function notifyPopularPosts(): Promise<void> {
  const cutoff = Date.now() - POPULAR_POST_LOOKBACK_DAYS * 24 * 60 * 60 * 1000;
  const popularSnap = await db
    .collection('journees')
    .where('date', '>=', admin.firestore.Timestamp.fromMillis(cutoff))
    .where('estPublic', '==', true)
    .get();

  const authors = new Map<string, PopularPost>();

  for (const doc of popularSnap.docs) {
    const data = doc.data() as JourneeDoc;
    const authorId = data.userId;
    if (!authorId) continue;

    const score = getReactionScore(data.reactions);
    if (score < MIN_POPULAR_SCORE) continue;

    const existing = authors.get(authorId);
    if (!existing || score > existing.score) {
      authors.set(authorId, {
        id: doc.id,
        authorId,
        authorName: '',
        score,
        date: data.date!.toDate(),
        summary: buildExcerpt(data.texte1 ?? data.commentaire),
      });
    }
  }

  if (authors.size === 0) return;

  const graph = await loadFriendshipGraph();
  const users = await loadUsers();

  for (const user of users) {
    if (!hasNotificationEnabled(user.data, 'post_populaire')) {
      continue;
    }

    const playerId = user.data.oneSignalPlayerId;
    if (!playerId) {
      continue;
    }

    const directFriends = graph.get(user.id) ?? new Set<string>();
    if (directFriends.size === 0) {
      continue;
    }

    let bestPost: PopularPost | null = null;
    for (const friendId of directFriends) {
      const friendPost = authors.get(friendId);
      if (!friendPost) continue;

      if (!bestPost || friendPost.score > bestPost.score) {
        bestPost = friendPost;
      }
    }

    if (!bestPost || bestPost.score < MIN_POPULAR_SCORE) {
      continue;
    }

    const authorDoc = await db.collection('users').doc(bestPost.authorId).get();
    const authorName = getUserDisplayName((authorDoc.data() as UserDoc) ?? {}, 'Un ami');

    const message = bestPost.summary
      ? `${authorName} fait parler de lui avec ${bestPost.score} réactions : ${bestPost.summary}`
      : `${authorName} fait parler de lui avec ${bestPost.score} réactions.`;

    await sendOneSignalNotification({
      playerId,
      title: 'Post populaire chez vos amis',
      message,
      data: {
        type: 'post_populaire',
        journeeId: bestPost.id,
        authorId: bestPost.authorId,
      },
    });
  }
}

async function notifyRecommendations(): Promise<void> {
  const users = await loadUsers();
  const graph = await loadFriendshipGraph();

  for (const user of users) {
    if (!hasNotificationEnabled(user.data, 'recommandations')) {
      continue;
    }

    const playerId = user.data.oneSignalPlayerId;
    if (!playerId) {
      continue;
    }

    const directFriends = graph.get(user.id) ?? new Set<string>();
    if (directFriends.size === 0) {
      continue;
    }

    const recommendations = buildFriendRecommendations(graph, user.id);
    if (recommendations.length === 0) {
      continue;
    }

    const topRecommendationIds = recommendations.map((item) => item.id);
    const recommendedUsers = await Promise.all(
      topRecommendationIds.map(async (recommendedId) => {
        const doc = await db.collection('users').doc(recommendedId).get();
        return {
          id: recommendedId,
          data: (doc.data() as UserDoc | undefined) ?? {},
        };
      }),
    );

    const topNames = recommendedUsers
      .map((entry) => getUserDisplayName(entry.data, 'Un ami'))
      .slice(0, 3);

    await sendOneSignalNotification({
      playerId,
      title: "Recommandations d'amis",
      message: `Vous pourriez connaître ${topNames.join(', ')}.`,
      data: {
        type: 'recommandations',
        suggestions: topRecommendationIds.join(','),
      },
    });
  }
}

export const sendMemoriesNotifications = onSchedule(
  {
    schedule: SCHEDULE,
    timeZone: TIME_ZONE,
    secrets: [oneSignalAppId, oneSignalRestApiKey],
  },
  async () => {
    await notifyMemories();
  },
);

export const sendPopularPostNotifications = onSchedule(
  {
    schedule: SCHEDULE,
    timeZone: TIME_ZONE,
    secrets: [oneSignalAppId, oneSignalRestApiKey],
  },
  async () => {
    await notifyPopularPosts();
  },
);

export const sendRecommendationNotifications = onSchedule(
  {
    schedule: SCHEDULE,
    timeZone: TIME_ZONE,
    secrets: [oneSignalAppId, oneSignalRestApiKey],
  },
  async () => {
    await notifyRecommendations();
  },
);

const AI_RATE_LIMIT_PER_HOUR_FREE = 15;
const AI_RATE_LIMIT_PER_HOUR_VIP = 100;

export const processNotificationQueue = onDocumentCreated(
  {
    document: 'notification_queue/{notifId}',
    secrets: [oneSignalAppId, oneSignalRestApiKey],
  },
  async (event) => {
    const snap = event.data;
    if (!snap) return;
    const data = snap.data();
    if (!data) return;

    const { senderId, senderName: rawSenderName, receiverId, notifType, extraData } = data;

    // Suppression immédiate du document queue après lecture
    await snap.ref.delete();

    if (!receiverId) return;

    try {
      // 1. Récupérer l'émetteur vérifié depuis Firestore (ne jamais faire confiance au nom fourni par le client)
      let senderName = 'Quelqu\'un';
      if (senderId) {
        const senderDoc = await db.collection('users').doc(senderId).get();
        if (senderDoc.exists) {
          const senderData = senderDoc.data() as UserDoc | undefined;
          senderName = getUserDisplayName(senderData ?? {}, 'Quelqu\'un');
        }
      }

      // 2. Récupérer le destinataire
      const receiverDoc = await db.collection('users').doc(receiverId).get();
      const receiverData = receiverDoc.data() as UserDoc | undefined;
      if (!receiverData || !receiverData.oneSignalPlayerId) return;

      // 3. Vérifier les préférences
      if (notifType && !hasNotificationEnabled(receiverData, notifType)) {
        return;
      }

      // 4. Générer le titre et le contenu côté serveur pour éviter les injections de faux messages
      let title = 'Notification Daytalia';
      let message = `${senderName} a interagi avec vous.`;

      switch (notifType) {
        case 'demande_amis':
          title = "Demande d'ami";
          message = `${senderName} vous a envoyé une demande d'ami.`;
          break;
        case 'amis_retour':
          title = "Demande acceptée !";
          message = `${senderName} a accepté votre demande d'ami.`;
          break;
        case 'commentaires':
          title = "Nouveau commentaire";
          message = `${senderName} a commenté votre journée.`;
          break;
        case 'reactions':
          title = "Nouvelle réaction";
          message = `${senderName} a réagi à votre journée.`;
          break;
        case 'mentions_tags':
          title = "Nouvelle mention";
          message = `${senderName} vous a mentionné.`;
          break;
        case 'post_amis':
          title = "Nouvelle journée !";
          message = `${senderName} a partagé sa journée.`;
          break;
      }

      await sendOneSignalNotification({
        playerIds: [receiverData.oneSignalPlayerId],
        title,
        message,
        data: {
          type: notifType || 'general',
          ...(extraData || {}),
        },
      });
    } catch (error) {
      console.error('Erreur de traitement notification dans la file:', error);
    }
  },
);

export const generateAiCompletion = onCall(
  {
    secrets: [siliconFlowApiKey],
  },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError('unauthenticated', 'Vous devez être connecté.');
    }

    const userId = request.auth.uid;
    const {
      actionType,
      messages,
      temperature,
      max_tokens,
      response_format,
      model: requestedModel
    } = request.data ?? {};

    // 🛡️ SÉCURITÉ 0 : Validation stricte des types d'actions autorisés (anti-proxy abusif)
    const ALLOWED_ACTION_TYPES = [
      'autobiographie',
      'souvenir_analysis',
      'analyse_complete_journee',
      'general'
    ];
    if (!actionType || !ALLOWED_ACTION_TYPES.includes(actionType)) {
      throw new HttpsError('invalid-argument', 'Action IA non autorisée.');
    }

    // 🛡️ SÉCURITÉ 1 : Validation du tableau de messages
    if (!messages || !Array.isArray(messages) || messages.length === 0) {
      throw new HttpsError('invalid-argument', 'Messages invalides.');
    }

    if (messages.length > 25) {
      throw new HttpsError('invalid-argument', 'Trop de messages dans la requête (max 25).');
    }

    // 1. Récupération garantie et sécurisée du statut VIP
    const userDocRef = db.collection('users').doc(userId);
    const userSnap = await userDocRef.get();
    const userData = userSnap.data() || {};
    const isVip = userData.isVip === true;

    // 🛡️ SÉCURITÉ 2 : Limitation stricte de la taille du prompt (Input Tokens)
    // 25 000 caractères ≈ 6 000 tokens (Gratuit) | 65 000 caractères ≈ 16 000 tokens (VIP)
    const MAX_PROMPT_CHARS = isVip ? 65000 : 25000;
    let totalPromptChars = 0;

    for (const msg of messages) {
      if (!msg || typeof msg.content !== 'string' || typeof msg.role !== 'string') {
        throw new HttpsError('invalid-argument', 'Format de message invalide.');
      }
      totalPromptChars += msg.content.length;
    }

    if (totalPromptChars > MAX_PROMPT_CHARS) {
      throw new HttpsError(
        'invalid-argument',
        `Prompt trop volumineux (${totalPromptChars} caractères). La limite autorisée est de ${MAX_PROMPT_CHARS} caractères.`
      );
    }

    // 2. VÉRIFICATION SERVEUR DU COOLDOWN AUTOBIOGRAPHIE (14 jours)
    if (actionType === 'autobiographie' && !isVip) {
      const lastAutobio = userData.lastAutobiographyUpdate?.toDate();
      if (lastAutobio) {
        const diffDays = (Date.now() - lastAutobio.getTime()) / (1000 * 60 * 60 * 24);
        if (diffDays < 14) {
          const remainingDays = Math.ceil(14 - diffDays);
          throw new HttpsError(
            'permission-denied',
            `Cooldown non expiré. Vous devez attendre encore ${remainingDays} jour(s) ou passer VIP.`
          );
        }
      }
    }

    // 3. VÉRIFICATION SERVEUR DE LA LIMITE D'ANALYSE DES SOUVENIRS
    if (actionType === 'souvenir_analysis' && !isVip) {
      const today = new Date().toISOString().slice(0, 10);
      const usageDocRef = db.collection('daily_usage').doc(`${userId}_${today}`);
      const usageSnap = await usageDocRef.get();

      if (usageSnap.exists && (usageSnap.data()?.souvenirAnalysisCount || 0) >= 1) {
        throw new HttpsError(
          'permission-denied',
          'Limite quotidienne de 1 analyse par jour atteinte. Passez VIP pour analyser sans limite.'
        );
      }
    }

    // 4. RATE LIMITING HORAIRE
    const now = Date.now();
    const oneHourAgo = now - 60 * 60 * 1000;
    const rateLimitDocRef = db.collection('rate_limits').doc(`ai_${userId}`);

    await db.runTransaction(async (transaction) => {
      const snap = await transaction.get(rateLimitDocRef);
      const data = snap.data() || { timestamps: [] };
      const recentCalls: number[] = (data.timestamps || []).filter((ts: number) => typeof ts === 'number' && ts > oneHourAgo);

      const limit = isVip ? AI_RATE_LIMIT_PER_HOUR_VIP : AI_RATE_LIMIT_PER_HOUR_FREE;
      if (recentCalls.length >= limit) {
        throw new HttpsError(
          'resource-exhausted',
          `Limite horaire atteinte (${limit}/h). Réessayez plus tard.`
        );
      }

      recentCalls.push(now);
      transaction.set(rateLimitDocRef, { timestamps: recentCalls }, { merge: true });
    });

    // 5. CHOIX DU MODÈLE SELON LE RANG
    const vipModels = [
      'deepseek-ai/DeepSeek-V3',
      'deepseek-ai/DeepSeek-R1',
    ];
    const freeModels = [
      'Qwen/Qwen2.5-7B-Instruct',
      'THUDM/glm-4-9b-chat',
      'mistralai/Mistral-Nemo-Instruct-2407',
    ];

    let model = 'Qwen/Qwen2.5-7B-Instruct';
    if (isVip) {
      const allowedVip = [...vipModels, ...freeModels];
      model = (requestedModel && allowedVip.includes(requestedModel))
        ? requestedModel
        : 'deepseek-ai/DeepSeek-V3';
    } else {
      // Les non-VIP ne peuvent JAMAIS accéder aux modèles VIP
      model = (requestedModel && freeModels.includes(requestedModel))
        ? requestedModel
        : 'Qwen/Qwen2.5-7B-Instruct';
    }

    const apiKey = siliconFlowApiKey.value();
    if (!apiKey) {
      throw new HttpsError('failed-precondition', 'Clé API SiliconFlow non configurée.');
    }

    // 🛡️ SÉCURITÉ 3 : Plafonnement strict des tokens de sortie (Output Tokens)
    const safeMaxTokens = Math.min(typeof max_tokens === 'number' ? max_tokens : 1000, 4096);

    const payload: Record<string, unknown> = {
      model,
      messages,
      temperature: Math.max(0, Math.min(typeof temperature === 'number' ? temperature : 0.7, 1.5)),
      max_tokens: safeMaxTokens,
      stream: false,
    };

    if (response_format) {
      payload.response_format = response_format;
    }

    try {
      const response = await fetch('https://api.siliconflow.com/v1/chat/completions', {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          Authorization: `Bearer ${apiKey}`,
        },
        body: JSON.stringify(payload),
      });

      if (!response.ok) {
        const errorText = await response.text();
        console.error(`SiliconFlow API error ${response.status}: ${errorText}`);
        throw new HttpsError('internal', `Erreur API IA (${response.status}): ${errorText}`);
      }

      const json = (await response.json()) as { choices?: Array<{ message?: { content?: string } }> };
      const content = json.choices?.[0]?.message?.content ?? '';

      // Mise à jour automatique des dates après succès
      if (actionType === 'autobiographie' && !isVip) {
        await userDocRef.update({
          lastAutobiographyUpdate: admin.firestore.FieldValue.serverTimestamp(),
        });
      }

      if (actionType === 'souvenir_analysis' && !isVip) {
        const today = new Date().toISOString().slice(0, 10);
        await db.collection('daily_usage').doc(`${userId}_${today}`).set({
          souvenirAnalysisCount: admin.firestore.FieldValue.increment(1),
          timestamp: admin.firestore.FieldValue.serverTimestamp(),
        }, { merge: true });
      }

      return { content, ...json };
    } catch (error: any) {
      if (error instanceof HttpsError) throw error;
      console.error('Error calling SiliconFlow API:', error);
      throw new HttpsError('internal', error?.message || 'Échec de génération IA');
    }
  },
);

// Désactivé : Le client Flutter incrémente likeCount de manière atomique (jusqu'à 5 likes par jour).
// Ce trigger écrasait ce cumul avec le simple décompte des documents utilisateurs distincts.
/*
export const onUserLikeChanged = onDocumentCreated(
  'users/{userId}/likes/{likerId}',
  async (event) => {
    const userId = event.params.userId;
    if (!userId) return;
    try {
      const likesSnap = await db.collection('users').doc(userId).collection('likes').count().get();
      await db.collection('users').doc(userId).update({
        likeCount: likesSnap.data().count,
      });
    } catch (error) {
      console.error(`Erreur mise à jour likeCount pour ${userId}:`, error);
    }
  },
);
*/

export const findContactsOnApp = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError('unauthenticated', 'Utilisateur non authentifié.');
  }

  const phoneNumbers: string[] = request.data?.phoneNumbers || [];
  if (!Array.isArray(phoneNumbers) || phoneNumbers.length === 0) {
    return { users: [] };
  }

  // Limite de 200 numéros max par requête pour éviter le scraping massif
  const limitedNumbers = phoneNumbers.slice(0, 200);
  const matchedUsers: Array<{ id: string; name: string; username: string; profilePicUrl: string; phoneNumber: string }> = [];

  // Traitement par lots de 30 (limite Firestore whereIn)
  for (let i = 0; i < limitedNumbers.length; i += 30) {
    const batch = limitedNumbers.slice(i, i + 30);
    const snap = await db.collection('users')
      .where('phoneNumber', 'in', batch)
      .get();

    for (const doc of snap.docs) {
      if (doc.id === request.auth.uid) continue;
      const data = doc.data();
      matchedUsers.push({
        id: doc.id,
        name: data.name || '',
        username: data.username || '',
        profilePicUrl: data.profileImageUrl || data.profilePicUrl || '',
        phoneNumber: data.phoneNumber || '',
      });
    }
  }

  return { users: matchedUsers };
});

export const revenueCatWebhook = onRequest({ secrets: [revenueCatAuthHeader] }, async (req, res) => {
  const authHeader = req.headers.authorization?.trim();
  const secret = revenueCatAuthHeader.value()?.trim();

  const cleanAuth = authHeader?.replace(/^Bearer\s+/i, '');
  const cleanSecret = secret?.replace(/^Bearer\s+/i, '');

  if (!cleanAuth || (authHeader !== secret && cleanAuth !== cleanSecret)) {
    res.status(401).send("Unauthorized");
    return;
  }

  const event = req.body?.event;
  if (!event) {
    res.status(400).send("No event");
    return;
  }

  const userId = event.app_user_id;
  if (!userId) {
    res.status(400).send("No app_user_id");
    return;
  }

  const userRef = db.collection("users").doc(userId);

  // CANCELLATION signifie seulement que l'auto-renouvellement est coupé.
  // L'accès VIP ne doit être révoqué qu'à l'EXPIRATION réelle.
  if (event.type === "EXPIRATION") {
    await userRef.set({ isVip: false }, { merge: true });
  } else if (event.type === "INITIAL_PURCHASE" || event.type === "RENEWAL" || event.type === "UNCANCELLATION") {
    await userRef.set({ isVip: true }, { merge: true });
  }

  res.status(200).send({ received: true });
});

export const deleteUserAccount = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError('unauthenticated', 'Non authentifié.');
  }

  const uid = request.auth.uid;

  try {
    // 1. Supprimer les journées
    const jDocs = await db.collection('journees').where('userId', '==', uid).get();
    for (const doc of jDocs.docs) {
      await doc.ref.delete();
    }

    // 2. Supprimer les souvenirs
    const sDocs = await db.collection('souvenirs').where('userId', '==', uid).get();
    for (const doc of sDocs.docs) {
      await doc.ref.delete();
    }

    // 3. Supprimer les capsules temporelles
    const capDocs = await db.collection('time_capsules').where('userId', '==', uid).get();
    for (const doc of capDocs.docs) {
      await doc.ref.delete();
    }

    // 4. Supprimer les sous-collections de l'utilisateur (chapters, themes, categories, private_journees)
    const subcollections = ['chapters', 'themes_biographiques', 'categories_elements', 'private_journees'];
    for (const sub of subcollections) {
      const subDocs = await db.collection('users').doc(uid).collection(sub).get();
      for (const doc of subDocs.docs) {
        await doc.ref.delete().catch(() => { });
      }
    }

    // 5. Supprimer le pseudo
    const userDoc = await db.collection('users').doc(uid).get();
    const username = userDoc.data()?.username;
    if (username) {
      await db.collection('usernames').doc(username.toLowerCase()).delete().catch(() => { });
    }

    // 6. Supprimer le document utilisateur
    await db.collection('users').doc(uid).delete();

    // 7. Supprimer le compte Firebase Auth
    await admin.auth().deleteUser(uid);

    return { success: true };
  } catch (error: any) {
    console.error(`Erreur suppression compte ${uid}:`, error);
    throw new HttpsError('internal', 'Impossible de supprimer le compte.');
  }
});


