import * as admin from 'firebase-admin';
import * as crypto from 'crypto';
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
const brevoApiKey = defineSecret('BREVO_API_KEY');

const BREVO_API_URL = 'https://api.brevo.com/v3/smtp/email';
const BREVO_FROM_EMAIL = 'support.parrel@gmail.com';
const BREVO_FROM_NAME = 'Daytalia';

function parseSenderAddress(rawFrom?: string): { name: string; email: string } {
  const trimmed = (rawFrom || '').trim();
  const match = trimmed.match(/^"?([^"<]+)"?\s*<([^>]+)>$/);
  if (match) {
    return {
      name: match[1].trim() || BREVO_FROM_NAME,
      email: match[2].trim(),
    };
  }
  if (trimmed.includes('@')) {
    return { name: BREVO_FROM_NAME, email: trimmed };
  }
  return { name: BREVO_FROM_NAME, email: BREVO_FROM_EMAIL };
}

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
  const allUsers: Array<{ id: string; data: UserDoc }> = [];
  let lastDoc: admin.firestore.QueryDocumentSnapshot | null = null;
  const pageSize = 1000;

  while (true) {
    let q = db.collection('users').orderBy(admin.firestore.FieldPath.documentId()).limit(pageSize);
    if (lastDoc) {
      q = q.startAfter(lastDoc);
    }
    const snapshot = await q.get();
    if (snapshot.empty) break;

    for (const doc of snapshot.docs) {
      allUsers.push({ id: doc.id, data: doc.data() as UserDoc });
    }
    if (snapshot.docs.length < pageSize) break;
    lastDoc = snapshot.docs[snapshot.docs.length - 1];
  }

  return allUsers;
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

  const notifPromises: Array<Promise<void>> = [];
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

    notifPromises.push(
      sendOneSignalNotification({
        playerId: userData.oneSignalPlayerId,
        title: 'Memories - Ce jour-là',
        message,
        data: {
          type: 'memories',
          journeeId: journeeDoc.id,
        },
      }),
    );
  }
  for (let i = 0; i < notifPromises.length; i += 20) {
    await Promise.allSettled(notifPromises.slice(i, i + 20));
  }
}

async function notifyPopularPosts(): Promise<void> {
  const cutoff = Date.now() - POPULAR_POST_LOOKBACK_DAYS * 24 * 60 * 60 * 1000;
  const popularSnap = await db
    .collection('journees')
    .where('date', '>=', admin.firestore.Timestamp.fromMillis(cutoff))
    .where('estPublic', '==', true)
    .limit(500)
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

export const notifyUnlockedTimeCapsules = onSchedule(
  {
    schedule: 'every day 09:00',
    timeZone: 'Europe/Paris',
    secrets: [oneSignalAppId, oneSignalRestApiKey],
  },
  async () => {
    const now = admin.firestore.Timestamp.now();
    const readyCapsules = await db
      .collection('time_capsules')
      .where('unlockDate', '<=', now)
      .where('notified', '==', false)
      .limit(200)
      .get();

    for (const doc of readyCapsules.docs) {
      const data = doc.data();
      const userId = data.userId;
      if (!userId) continue;

      const userDoc = await db.collection('users').doc(userId).get();
      const playerId = userDoc.data()?.oneSignalPlayerId;

      if (playerId) {
        await sendOneSignalNotification({
          playerId,
          title: 'Capsule Temporelle ⏳',
          message: 'Une capsule temporelle que vous aviez scellée est prête à être ouverte !',
          data: { type: 'time_capsule', capsuleId: doc.id },
        });
      }

      await doc.ref.update({ notified: true });
    }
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
      const receiverData = receiverDoc.data() as (UserDoc & { blockedUsers?: string[] }) | undefined;
      if (!receiverData || !receiverData.oneSignalPlayerId) return;

      // Vérifier si l'émetteur est bloqué par le destinataire
      if (senderId && Array.isArray(receiverData.blockedUsers) && receiverData.blockedUsers.includes(senderId)) {
        return;
      }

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
      model: requestedModel,
      deferCooldown,
    } = request.data ?? {};

    // 🛡️ SÉCURITÉ 0 : Validation stricte des types d'actions autorisés (anti-proxy abusif)
    const ALLOWED_ACTION_TYPES = [
      'autobiographie',
      'souvenir_analysis',
      'analyse_complete_journee',
      'qol_analysis',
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

    // 2b. VÉRIFICATION SERVEUR DU COOLDOWN QUALITÉ DE VIE (7 jours)
    if (actionType === 'qol_analysis' && !isVip) {
      const lastQol = userData.lastIaAnalysisUpdate?.toDate();
      if (lastQol) {
        const diffDays = (Date.now() - lastQol.getTime()) / (1000 * 60 * 60 * 24);
        if (diffDays < 7) {
          const remainingDays = Math.ceil(7 - diffDays);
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

    const apiKey = siliconFlowApiKey.value()?.trim();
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
        if (response.status === 401 || errorText.includes('30014')) {
          throw new HttpsError(
            'failed-precondition',
            'La clé API SiliconFlow (SILICONFLOW_API_KEY) sur le serveur Firebase est expirée ou invalide (code 30014).'
          );
        }
        throw new HttpsError('internal', `Erreur API IA (${response.status}): ${errorText}`);
      }

      const json = (await response.json()) as { choices?: Array<{ message?: { content?: string } }> };
      const content = json.choices?.[0]?.message?.content ?? '';

      // Mise à jour automatique des dates après succès
      if (actionType === 'autobiographie' && !isVip && deferCooldown !== true) {
        await userDocRef.update({
          lastAutobiographyUpdate: admin.firestore.FieldValue.serverTimestamp(),
        });
      }

      if (actionType === 'qol_analysis' && !isVip) {
        await userDocRef.update({
          lastIaAnalysisUpdate: admin.firestore.FieldValue.serverTimestamp(),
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

export const confirmAutobiographyUpdate = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError('unauthenticated', 'Vous devez être connecté.');
  }
  const userId = request.auth.uid;
  const userDocRef = db.collection('users').doc(userId);
  const userSnap = await userDocRef.get();
  if (userSnap.exists && userSnap.data()?.isVip !== true) {
    await userDocRef.update({
      lastAutobiographyUpdate: admin.firestore.FieldValue.serverTimestamp(),
    });
  }
  return { success: true };
});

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

  // Limite de 1000 numéros max par requête
  const limitedNumbers = phoneNumbers.slice(0, 1000);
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
  } else if (
    event.type === "INITIAL_PURCHASE" ||
    event.type === "RENEWAL" ||
    event.type === "UNCANCELLATION" ||
    event.type === "TRANSFER" ||
    event.type === "NON_RENEWING_PURCHASE" ||
    event.type === "PRODUCT_CHANGE"
  ) {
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
    const storageBucket = admin.storage().bucket();
    const deleteStorageUrls = async (urls: unknown) => {
      if (!Array.isArray(urls)) return;
      for (const url of urls) {
        if (typeof url !== 'string' || !url.includes('/o/')) continue;
        try {
          const encodedPath = url.split('/o/')[1]?.split('?')[0];
          if (encodedPath) {
            const filePath = decodeURIComponent(encodedPath);
            await storageBucket.file(filePath).delete({ ignoreNotFound: true });
          }
        } catch (err) {
          console.warn('Storage delete warning:', err);
        }
      }
    };

    // 1. Supprimer les journées (+ sous-collection comments + médias Storage)
    const jDocs = await db.collection('journees').where('userId', '==', uid).get();
    for (const doc of jDocs.docs) {
      const data = doc.data();
      await deleteStorageUrls(data.photoUrls);
      await deleteStorageUrls(data.videoUrls);
      await db.recursiveDelete(doc.ref);
    }

    // 2. Supprimer les souvenirs (+ sous-collection comments + médias Storage)
    const sDocs = await db.collection('souvenirs').where('userId', '==', uid).get();
    for (const doc of sDocs.docs) {
      const data = doc.data();
      await deleteStorageUrls(data.photoUrls);
      await deleteStorageUrls(data.videoUrls);
      await db.recursiveDelete(doc.ref);
    }

    // 3. Supprimer les capsules temporelles
    const capDocs = await db.collection('time_capsules').where('userId', '==', uid).get();
    for (const doc of capDocs.docs) {
      await db.recursiveDelete(doc.ref);
    }

    // 4. Supprimer les amitiés et demandes d'amis
    const friendDocs = await db.collection('friends').where('users', 'array-contains', uid).get();
    for (const doc of friendDocs.docs) {
      await doc.ref.delete().catch(() => { });
    }
    const sentReqDocs = await db.collection('friend_requests').where('senderId', '==', uid).get();
    for (const doc of sentReqDocs.docs) {
      await doc.ref.delete().catch(() => { });
    }
    const receivedReqDocs = await db.collection('friend_requests').where('receiverId', '==', uid).get();
    for (const doc of receivedReqDocs.docs) {
      await doc.ref.delete().catch(() => { });
    }

    // 5. Supprimer le pseudo et les médias de profil
    const userDoc = await db.collection('users').doc(uid).get();
    const userData = userDoc.data();
    const username = userData?.username;
    if (username) {
      await db.collection('usernames').doc(username.toLowerCase()).delete().catch(() => { });
    }
    if (userData?.photoUrl) {
      await deleteStorageUrls([userData.photoUrl]);
    }
    await storageBucket.deleteFiles({ prefix: `users/${uid}/` }).catch(() => { });

    // 6. Supprimer récursivement le document utilisateur et toutes ses sous-collections imbriquées
    // (chapters, themes_biographiques/sous_themes/extraits, categories_elements/elements, private_journees, likes, private_security)
    await db.recursiveDelete(db.collection('users').doc(uid));

    // 7. Supprimer le compte Firebase Auth
    await admin.auth().deleteUser(uid);

    return { success: true };
  } catch (error: any) {
    console.error(`Erreur suppression compte ${uid}:`, error);
    throw new HttpsError('internal', 'Impossible de supprimer le compte.');
  }
});

// 1. CHANGEMENT DE NOM D'UTILISATEUR (1 FOIS TOUS LES 30 JOURS)
export const updateUsername = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError('unauthenticated', 'Vous devez être connecté.');
  }

  const uid = request.auth.uid;
  const rawUsername = request.data?.newUsername;

  if (!rawUsername || typeof rawUsername !== 'string') {
    throw new HttpsError('invalid-argument', 'Nom d\'utilisateur invalide.');
  }

  const newUsername = rawUsername.trim().toLowerCase();
  const usernameRegex = /^[a-zA-Z0-9_]{3,20}$/;

  if (!usernameRegex.test(newUsername)) {
    throw new HttpsError(
      'invalid-argument',
      'Le pseudo doit faire entre 3 et 20 caractères et ne contenir que des lettres, chiffres ou _'
    );
  }

  const userDocRef = db.collection('users').doc(uid);
  const userSnap = await userDocRef.get();
  if (!userSnap.exists) {
    throw new HttpsError('not-found', 'Utilisateur introuvable.');
  }

  const userData = userSnap.data() || {};
  const currentUsername = (userData.username || '').toLowerCase();

  if (currentUsername === newUsername) {
    return { success: true, message: 'Le pseudo est identique.' };
  }

  // Vérification de la période de 30 jours
  const lastChange = userData.lastUsernameChange?.toDate();
  if (lastChange) {
    const diffDays = (Date.now() - lastChange.getTime()) / (1000 * 60 * 60 * 24);
    if (diffDays < 30) {
      const remainingDays = Math.ceil(30 - diffDays);
      throw new HttpsError(
        'permission-denied',
        `Vous devez attendre encore ${remainingDays} jour(s) avant de pouvoir changer de pseudo.`
      );
    }
  }

  // Vérifier si le pseudo est déjà pris
  const newUsernameDoc = await db.collection('usernames').doc(newUsername).get();
  if (newUsernameDoc.exists && newUsernameDoc.data()?.uid !== uid) {
    throw new HttpsError('already-exists', 'Ce pseudo est déjà pris.');
  }

  // Recalcul des mots-clés de recherche
  const name = userData.name || '';
  const searchKeywords = new Set<string>();
  const addSubstrings = (input: string) => {
    const clean = input.toLowerCase().replace(/[^\w\s]/g, '').trim();
    for (let i = 1; i <= clean.length; i++) searchKeywords.add(clean.substring(0, i));
    const words = clean.split(/\s+/);
    for (const w of words) {
      for (let i = 1; i <= w.length; i++) searchKeywords.add(w.substring(0, i));
    }
  };
  addSubstrings(newUsername);
  addSubstrings(name);

  const batch = db.batch();

  // Supprimer l'ancien pseudo
  if (currentUsername) {
    batch.delete(db.collection('usernames').doc(currentUsername));
  }

  // Attribuer le nouveau
  batch.set(db.collection('usernames').doc(newUsername), { uid });

  // Mettre à jour l'utilisateur
  batch.update(userDocRef, {
    username: newUsername,
    searchKeywords: Array.from(searchKeywords),
    lastUsernameChange: admin.firestore.FieldValue.serverTimestamp(),
  });

  await batch.commit();
  return { success: true, username: newUsername };
});

// 2. MISE À JOUR OU DÉFINITION DU MOT DE PASSE DU COMPTE
export const updateUserPassword = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError('unauthenticated', 'Vous devez être connecté.');
  }

  const newPassword = request.data?.newPassword;
  if (!newPassword || typeof newPassword !== 'string' || newPassword.length < 6) {
    throw new HttpsError('invalid-argument', 'Le mot de passe doit comporter au moins 6 caractères.');
  }

  try {
    await admin.auth().updateUser(request.auth.uid, {
      password: newPassword,
    });
    return { success: true };
  } catch (error: any) {
    throw new HttpsError('internal', error?.message || 'Erreur lors du changement de mot de passe.');
  }
});

// 3. ENVOI DU CODE OTP POUR LIAISON / MODIFICATION D'EMAIL
export const sendEmailBindingOtp = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError('unauthenticated', 'Non authentifié.');
  }

  const email = (request.data?.email || '').trim().toLowerCase();
  const emailRegex = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
  if (!email || !emailRegex.test(email)) {
    throw new HttpsError('invalid-argument', 'Adresse e-mail invalide.');
  }

  // Vérifier qu'aucun autre compte n'utilise déjà cet e-mail
  const existingUser = await db.collection('users').where('email', '==', email).limit(1).get();
  if (!existingUser.empty && existingUser.docs[0].id !== request.auth.uid) {
    throw new HttpsError('already-exists', 'Cette adresse e-mail est déjà associée à un autre compte.');
  }

  // Génération du code OTP 6 chiffres
  const code = crypto.randomInt(100000, 999999).toString();
  const expiresAt = admin.firestore.Timestamp.fromMillis(Date.now() + 15 * 60 * 1000); // 15 min

  await db.collection('users').doc(request.auth.uid).collection('private_security').doc('email_bind').set({
    pendingEmail: email,
    code,
    expiresAt,
    createdAt: admin.firestore.FieldValue.serverTimestamp(),
  });

  // Déclenche l'envoi du mail via la collection 'mail' (extension Firebase Trigger Email ou SMTP)
  await db.collection('mail').add({
    to: email,
    message: {
      subject: 'Code de vérification de votre adresse e-mail - Daytalia',
      text: `Votre code de vérification pour associer votre adresse e-mail à Daytalia est : ${code}. Il expire dans 15 minutes.`,
      html: `<h2>Daytalia</h2><p>Voici votre code de vérification pour associer votre adresse e-mail :</p><h3>${code}</h3><p>Ce code expire dans 15 minutes.</p>`,
    },
  });

  return { success: true };
});

// 4. VALIDATION DU CODE OTP ET LIAISON D'EMAIL
export const verifyAndBindEmail = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError('unauthenticated', 'Non authentifié.');
  }

  const code = (request.data?.code || '').trim();
  const docRef = db.collection('users').doc(request.auth.uid).collection('private_security').doc('email_bind');
  const snap = await docRef.get();

  if (!snap.exists) {
    throw new HttpsError('not-found', 'Aucune demande de vérification en cours.');
  }

  const data = snap.data()!;
  if (data.code !== code) {
    throw new HttpsError('invalid-argument', 'Code de vérification incorrect.');
  }

  if (Date.now() > data.expiresAt.toMillis()) {
    throw new HttpsError('deadline-exceeded', 'Le code de vérification a expiré.');
  }

  const verifiedEmail = data.pendingEmail;

  // Mise à jour de Firestore et Firebase Auth
  await db.collection('users').doc(request.auth.uid).update({
    email: verifiedEmail,
    emailVerified: true,
  });

  try {
    await admin.auth().updateUser(request.auth.uid, {
      email: verifiedEmail,
      emailVerified: true,
    });
  } catch (_) { }

  await docRef.delete();
  return { success: true, email: verifiedEmail };
});

// 5. ENVOI DU CODE OTP DE CONNEXION PAR EMAIL
export const sendEmailLoginOtp = onCall(async (request) => {
  const email = (request.data?.email || '').trim().toLowerCase();
  if (!email) {
    throw new HttpsError('invalid-argument', 'Veuillez saisir votre adresse e-mail.');
  }

  // Vérifier qu'un utilisateur possède cet email vérifié
  const snap = await db.collection('users').where('email', '==', email).limit(1).get();
  if (snap.empty) {
    throw new HttpsError('not-found', 'Aucun compte associé à cette adresse e-mail.');
  }

  const code = crypto.randomInt(100000, 999999).toString();
  const expiresAt = admin.firestore.Timestamp.fromMillis(Date.now() + 10 * 60 * 1000);

  await db.collection('email_login_otps').doc(email).set({
    code,
    uid: snap.docs[0].id,
    expiresAt,
    createdAt: admin.firestore.FieldValue.serverTimestamp(),
  });

  await db.collection('mail').add({
    to: email,
    message: {
      subject: 'Votre code de connexion Daytalia',
      text: `Votre code de connexion à Daytalia est : ${code}. Il expire dans 10 minutes.`,
      html: `<h2>Connexion Daytalia</h2><p>Voici votre code de connexion sécurisé :</p><h2 style="color: #2563EB;">${code}</h2><p>Ce code expire dans 10 minutes.</p>`,
    },
  });

  return { success: true };
});

// 6. VÉRIFICATION DU CODE OTP ET GÉNÉRATION D'UN TOKEN DE CONNEXION
export const verifyEmailLoginOtp = onCall(async (request) => {
  const email = (request.data?.email || '').trim().toLowerCase();
  const code = (request.data?.code || '').trim();

  const otpDoc = await db.collection('email_login_otps').doc(email).get();
  if (!otpDoc.exists) {
    throw new HttpsError('not-found', 'Aucun code demandé pour cet e-mail.');
  }

  const data = otpDoc.data()!;
  const attempts = (data.attempts as number | undefined) ?? 0;
  if (attempts >= 5) {
    await otpDoc.ref.delete();
    throw new HttpsError('resource-exhausted', 'Trop de tentatives incorrectes. Veuillez demander un nouveau code.');
  }

  if (data.code !== code) {
    const nextAttempts = attempts + 1;
    if (nextAttempts >= 5) {
      await otpDoc.ref.delete();
      throw new HttpsError('resource-exhausted', 'Trop de tentatives incorrectes. Veuillez demander un nouveau code.');
    }
    await otpDoc.ref.update({ attempts: nextAttempts });
    throw new HttpsError('invalid-argument', 'Code de connexion incorrect.');
  }

  if (Date.now() > data.expiresAt.toMillis()) {
    throw new HttpsError('deadline-exceeded', 'Ce code a expiré.');
  }

  const uid = data.uid;
  await otpDoc.ref.delete();

  // Création du custom token pour authentifier directement Flutter
  const customToken = await admin.auth().createCustomToken(uid);
  return { customToken };
});

// 7. CHANGEMENT DE NUMÉRO DIRECT DÉSACTIVÉ (Sécurité : exige une vérification OTP via verifyAndApplyPhoneChange)
export const updateUserPhoneNumber = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError('unauthenticated', 'Non authentifié.');
  }
  throw new HttpsError(
    'failed-precondition',
    'Utilisez la procédure de changement de numéro avec vérification OTP.'
  );
});

// 8. Étape A : Recherche de l'ancien numéro et envoi du code par mail si un email est présent
export const preparePhoneChange = onCall(async (request) => {
  const oldPhone = (request.data?.oldPhoneNumber || '').trim();
  if (!oldPhone) {
    throw new HttpsError('invalid-argument', 'Ancien numéro manquant.');
  }

  const snap = await db.collection('users').where('phoneNumber', '==', oldPhone).limit(1).get();
  if (snap.empty) {
    throw new HttpsError('not-found', 'Aucun compte associé à cet ancien numéro.');
  }

  const userDoc = snap.docs[0];
  const userData = userDoc.data();
  const email = (userData.email || '').trim().toLowerCase();
  const hasEmail = Boolean(email && userData.emailVerified === true);

  let maskedEmail: string | null = null;
  if (hasEmail) {
    // Masquage pour affichage sécurisé (ex: c***@gmail.com)
    const [user, domain] = email.split('@');
    maskedEmail = `${user.charAt(0)}***@${domain}`;

    // Génération et envoi de l'OTP par email
    const emailCode = crypto.randomInt(100000, 999999).toString();
    const expiresAt = admin.firestore.Timestamp.fromMillis(Date.now() + 15 * 60 * 1000);

    await userDoc.ref.collection('private_security').doc('phone_change_otp').set({
      code: emailCode,
      expiresAt,
      createdAt: admin.firestore.FieldValue.serverTimestamp(),
    });

    await db.collection('mail').add({
      to: email,
      message: {
        subject: 'Sécurité Daytalia - Code de confirmation pour changement de numéro',
        text: `Votre code de validation pour changer votre numéro de téléphone est : ${emailCode}. Il expire dans 15 minutes.`,
        html: `<h2>Changement de numéro Daytalia</h2><p>Une demande de changement de numéro a été initiée. Voici votre code :</p><h2 style="color:#2563EB;">${emailCode}</h2><p>Ce code expire dans 15 minutes.</p>`,
      },
    });
  }

  return {
    found: true,
    hasEmail,
    maskedEmail,
  };
});

// 9. Étape B : Vérification stricte des identifiants, de l'email ou de l'empreinte appareil
export const verifyAndApplyPhoneChange = onCall(async (request) => {
  const {
    oldPhoneNumber,
    newPhoneNumber,
    username,
    fullName,
    birthDate, // format YYYY-MM-DD
    emailOtpCode,
    deviceFingerprint,
  } = request.data || {};

  if (!oldPhoneNumber || !newPhoneNumber || !username || !fullName || !birthDate) {
    throw new HttpsError('invalid-argument', 'Veuillez remplir tous les champs obligatoires.');
  }

  // 1. Récupération du compte lié à l'ancien numéro
  const snap = await db.collection('users').where('phoneNumber', '==', oldPhoneNumber).limit(1).get();
  if (snap.empty) {
    throw new HttpsError('not-found', 'Compte introuvable pour cet ancien numéro.');
  }

  const userDoc = snap.docs[0];
  const userData = userDoc.data();
  const uid = userDoc.id;

  // 2. Vérification que le nouveau numéro n'est pas déjà pris
  const newPhoneSnap = await db.collection('users').where('phoneNumber', '==', newPhoneNumber).limit(1).get();
  if (!newPhoneSnap.empty && newPhoneSnap.docs[0].id !== uid) {
    throw new HttpsError('already-exists', 'Ce nouveau numéro est déjà associé à un autre compte.');
  }

  // 3. Vérification de la concordance du pseudo
  const storedUsername = (userData.username || '').trim().toLowerCase();
  if (storedUsername !== username.trim().toLowerCase()) {
    throw new HttpsError('permission-denied', 'Le nom d\'utilisateur ne correspond pas au compte.');
  }

  // 4. Vérification de la concordance du nom / prénom (match exact normalisé)
  const cleanInputName = fullName.trim().toLowerCase().replace(/\s+/g, ' ');
  const storedName = (userData.name || `${userData.firstName || ''} ${userData.lastName || ''}`).trim().toLowerCase().replace(/\s+/g, ' ');
  if (cleanInputName.length < 3 || storedName !== cleanInputName) {
    throw new HttpsError('permission-denied', 'Le nom et prénom ne correspondent pas à ce compte.');
  }

  // 5. Vérification de la date de naissance (insensible aux décalages de fuseau horaire)
  const storedBirthDate = (userData.birthDate as admin.firestore.Timestamp)?.toDate();
  if (!storedBirthDate) {
    throw new HttpsError('failed-precondition', 'Date de naissance non enregistrée sur le profil.');
  }
  const [inYear, inMonth, inDay] = String(birthDate).split('-').map(Number);
  const pad = (n: number) => n.toString().padStart(2, '0');
  const targetStr = `${inYear}-${pad(inMonth)}-${pad(inDay)}`;

  const utcStr = `${storedBirthDate.getUTCFullYear()}-${pad(storedBirthDate.getUTCMonth() + 1)}-${pad(storedBirthDate.getUTCDate())}`;
  const localStr = `${storedBirthDate.getFullYear()}-${pad(storedBirthDate.getMonth() + 1)}-${pad(storedBirthDate.getDate())}`;
  const parisStr = new Intl.DateTimeFormat('en-CA', {
    timeZone: 'Europe/Paris',
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
  }).format(storedBirthDate);

  const isBirthMatch = targetStr === utcStr || targetStr === localStr || targetStr === parisStr;

  if (!isBirthMatch) {
    throw new HttpsError('permission-denied', 'La date de naissance ne correspond pas.');
  }

  // 6. Contrôle de sécurité (Email OTP VS Empreinte Appareil)
  const userEmail = (userData.email || '').trim().toLowerCase();
  const hasAssociatedEmail = Boolean(userEmail && userData.emailVerified === true);

  if (hasAssociatedEmail) {
    // CAS A : Email présent -> Exige le code OTP reçu par email
    if (!emailOtpCode) {
      throw new HttpsError('invalid-argument', 'Veuillez saisir le code de vérification reçu sur votre adresse e-mail.');
    }

    const otpDoc = await userDoc.ref.collection('private_security').doc('phone_change_otp').get();
    if (!otpDoc.exists) {
      throw new HttpsError('not-found', 'Aucun code e-mail en attente. Veuillez recommencer.');
    }

    const otpData = otpDoc.data()!;
    const attempts = (otpData.attempts as number | undefined) ?? 0;
    if (attempts >= 5) {
      await otpDoc.ref.delete();
      throw new HttpsError('resource-exhausted', 'Trop de tentatives incorrectes. Veuillez recommencer.');
    }

    if (otpData.code !== emailOtpCode.trim()) {
      const nextAttempts = attempts + 1;
      if (nextAttempts >= 5) {
        await otpDoc.ref.delete();
        throw new HttpsError('resource-exhausted', 'Trop de tentatives incorrectes. Veuillez recommencer.');
      }
      await otpDoc.ref.update({ attempts: nextAttempts });
      throw new HttpsError('permission-denied', 'Le code de vérification e-mail est incorrect.');
    }

    if (Date.now() > otpData.expiresAt.toMillis()) {
      throw new HttpsError('deadline-exceeded', 'Le code e-mail a expiré.');
    }

    // Supprimer le code OTP après usage
    await otpDoc.ref.delete();
  } else {
    // CAS B : Aucun email lié -> Vérification de l'empreinte d'appareil (device fingerprint)
    const storedDevice = (userData.deviceFingerprint || '').trim();
    const currentDevice = (deviceFingerprint || '').trim();

    if (!storedDevice || storedDevice !== currentDevice) {
      throw new HttpsError(
        'permission-denied',
        'DEVICE_MISMATCH:Pour des raisons de sécurité, veuillez réaliser cette procédure sur votre ancien appareil. Si vous ne l\'avez plus, contactez le support à contact@daytalia.com.'
      );
    }
  }

  // 7. Validation et application du nouveau numéro
  await userDoc.ref.update({
    phoneNumber: newPhoneNumber,
    deviceFingerprint: deviceFingerprint || userData.deviceFingerprint || null,
    accountBlocked: false,
    recoveryStatus: 'none',
    updatedAt: admin.firestore.FieldValue.serverTimestamp(),
  });

  try {
    await admin.auth().updateUser(uid, { phoneNumber: newPhoneNumber });
  } catch (err) {
    console.warn(`Impossible de mettre à jour le téléphone dans Auth pour ${uid}:`, err);
  }

  // Génération d'un token pour connecter directement l'utilisateur
  const customToken = await admin.auth().createCustomToken(uid);
  return { success: true, customToken };
});

// 10. ENVOI DES E-MAILS VIA BREVO HTTP API (code e-mail, liaison d'e-mail, changement de numéro)
export const processMailQueue = onDocumentCreated(
  {
    document: 'mail/{mailId}',
    secrets: [brevoApiKey],
  },
  async (event) => {
    const snap = event.data;
    if (!snap) return;

    const data = snap.data() as {
      to?: string | string[];
      from?: string;
      message?: {
        subject?: string;
        text?: string;
        html?: string;
      };
    };

    const toList = (Array.isArray(data.to) ? data.to : data.to ? [data.to] : [])
      .map((addr) => String(addr || '').trim())
      .filter((addr) => addr.includes('@'));
    const message = data.message;
    if (toList.length === 0 || !message || (!message.text && !message.html)) {
      await snap.ref.update({
        delivery: {
          state: 'ERROR',
          error: 'Missing "to" or "message" payload.',
          endTime: admin.firestore.FieldValue.serverTimestamp(),
        },
      });
      return;
    }

    const apiKey = brevoApiKey.value()?.trim();
    if (!apiKey) {
      await snap.ref.update({
        delivery: {
          state: 'ERROR',
          error: 'Secret BREVO_API_KEY non configuré.',
          endTime: admin.firestore.FieldValue.serverTimestamp(),
        },
      });
      return;
    }

    const sender = parseSenderAddress(data.from);
    const payload: Record<string, unknown> = {
      sender,
      to: toList.map((email) => ({ email })),
      subject: message.subject || 'Notification Daytalia',
    };
    if (message.html) payload.htmlContent = message.html;
    if (message.text) payload.textContent = message.text;

    try {
      const response = await fetch(BREVO_API_URL, {
        method: 'POST',
        headers: {
          accept: 'application/json',
          'api-key': apiKey,
          'content-type': 'application/json',
        },
        body: JSON.stringify(payload),
      });

      if (!response.ok) {
        const errText = await response.text();
        throw new Error(`Brevo API ${response.status}: ${errText}`);
      }

      const result = (await response.json()) as { messageId?: string };

      await snap.ref.update({
        delivery: {
          state: 'SUCCESS',
          info: { messageId: result.messageId || null, accepted: toList, provider: 'brevo-api' },
          endTime: admin.firestore.FieldValue.serverTimestamp(),
        },
      });
    } catch (error: any) {
      console.error('Erreur envoi API Brevo:', error);
      await snap.ref.update({
        delivery: {
          state: 'ERROR',
          error: error?.message || String(error),
          endTime: admin.firestore.FieldValue.serverTimestamp(),
        },
      });
    }
  },
);

// 11. ALERTE MODÉRATION LORS D'UN NOUVEAU SIGNALEMENT (SLA 24h)
export const onReportCreated = onDocumentCreated(
  'reports/{reportId}',
  async (event) => {
    const snap = event.data;
    if (!snap) return;
    const data = snap.data() || {};
    const reportId = event.params.reportId;

    const reporterId = String(data.reporterUserId || 'inconnu');
    const reportedUserId = String(data.reportedUserId || data.targetUserId || 'inconnu');
    const contentType = String(data.contentType || data.type || 'non précisé');
    const contentId = String(data.contentId || data.journeeId || 'n/a');
    const reason = String(data.reason || 'non précisé');

    await db.collection('mail').add({
      to: 'contact@daytalia.com',
      message: {
        subject: `[Modération Daytalia] Nouveau signalement (${reportId})`,
        text:
          `Un nouveau signalement a été créé dans Firestore.\n\n` +
          `ID : ${reportId}\n` +
          `Type : ${contentType}\n` +
          `ID contenu : ${contentId}\n` +
          `Auteur du signalement : ${reporterId}\n` +
          `Utilisateur signalé : ${reportedUserId}\n` +
          `Motif : ${reason}\n`,
        html:
          `<h2>Nouveau signalement Daytalia</h2>` +
          `<ul>` +
          `<li><strong>ID :</strong> ${reportId}</li>` +
          `<li><strong>Type :</strong> ${contentType}</li>` +
          `<li><strong>ID contenu :</strong> ${contentId}</li>` +
          `<li><strong>Auteur du signalement :</strong> ${reporterId}</li>` +
          `<li><strong>Utilisateur signalé :</strong> ${reportedUserId}</li>` +
          `<li><strong>Motif :</strong> ${reason}</li>` +
          `</ul>` +
          `<p>Rappel SLA : traiter ce signalement sous 24 heures.</p>`,
      },
    });
  },
);

// 12. EMAILS TRANSACTIONNELS VIA BREVO HTTP API (Mot de passe oublié & Vérification)
async function sendDaytaliaBrevoEmail(params: {
  to: string;
  subject: string;
  htmlContent: string;
  textContent: string;
}): Promise<void> {
  const apiKey = brevoApiKey.value()?.trim();
  if (!apiKey) {
    throw new HttpsError('failed-precondition', 'Secret BREVO_API_KEY non configuré.');
  }
  const response = await fetch(BREVO_API_URL, {
    method: 'POST',
    headers: {
      accept: 'application/json',
      'api-key': apiKey,
      'content-type': 'application/json',
    },
    body: JSON.stringify({
      sender: { name: BREVO_FROM_NAME, email: BREVO_FROM_EMAIL },
      to: [{ email: params.to }],
      subject: params.subject,
      htmlContent: params.htmlContent,
      textContent: params.textContent,
    }),
  });
  if (!response.ok) {
    const errText = await response.text();
    console.error(`[Brevo] Erreur API ${response.status}:`, errText);
    throw new HttpsError('internal', `Échec d'envoi Brevo (${response.status}).`);
  }
}

export const sendPasswordResetEmailBrevo = onCall(
  {
    cors: true,
    maxInstances: 10,
    secrets: [brevoApiKey],
  },
  async (request) => {
    const email = String(request.data?.email || '').trim().toLowerCase().slice(0, 254);
    if (!email || !email.includes('@')) {
      throw new HttpsError('invalid-argument', 'Adresse e-mail invalide.');
    }

    const emailHash = crypto.createHash('sha256').update(email).digest('hex');
    const throttleRef = db.collection('emailRateLimits').doc(`reset_${emailHash}`);
    await db.runTransaction(async (t) => {
      const snap = await t.get(throttleRef);
      const lastSent = snap.exists && snap.data()?.lastSentAt?.toMillis
        ? snap.data()!.lastSentAt.toMillis()
        : 0;
      if (Date.now() - lastSent < 60000) {
        throw new HttpsError('resource-exhausted', 'Veuillez patienter une minute avant de renvoyer un e-mail de réinitialisation.');
      }
      t.set(throttleRef, {
        lastSentAt: admin.firestore.FieldValue.serverTimestamp(),
      }, { merge: true });
    });

    try {
      const resetLink = await admin.auth().generatePasswordResetLink(email);
      await sendDaytaliaBrevoEmail({
        to: email,
        subject: 'Réinitialisation de ton mot de passe Daytalia',
        htmlContent: `<h2>Daytalia</h2><p>Tu as demandé à réinitialiser ton mot de passe. Clique sur le bouton ci-dessous :</p><p><a href="${resetLink}" style="display:inline-block;background:#0F3B46;color:#ffffff;text-decoration:none;padding:12px 24px;border-radius:10px;font-weight:600;">Réinitialiser mon mot de passe</a></p><p>Si tu n'es pas à l'origine de cette demande, ignore simplement cet e-mail.</p>`,
        textContent: `Réinitialise ton mot de passe Daytalia en ouvrant ce lien : ${resetLink}`,
      });
      return { success: true, provider: 'brevo' };
    } catch (err: any) {
      if (err?.code === 'auth/user-not-found') {
        return { success: true, provider: 'brevo' };
      }
      console.error(`[sendPasswordResetEmailBrevo] Erreur pour ${email}:`, err);
      if (err instanceof HttpsError) throw err;
      throw new HttpsError('internal', "Impossible d'envoyer l'e-mail de réinitialisation.");
    }
  },
);

export const sendVerificationEmailBrevo = onCall(
  {
    cors: true,
    maxInstances: 10,
    secrets: [brevoApiKey],
  },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError('unauthenticated', 'Connexion requise.');
    }
    const uid = request.auth.uid;
    const userRef = db.collection('users').doc(uid);
    const userRecord = await admin.auth().getUser(uid);
    if (!userRecord.email) {
      throw new HttpsError('failed-precondition', 'Aucune adresse e-mail associée à ce compte.');
    }
    if (userRecord.emailVerified) {
      return { success: true, alreadyVerified: true };
    }

    await db.runTransaction(async (t) => {
      const snap = await t.get(userRef);
      const lastSent = snap.exists && snap.data()?.lastVerificationEmailAt?.toMillis
        ? snap.data()!.lastVerificationEmailAt.toMillis()
        : 0;
      if (Date.now() - lastSent < 45000) {
        throw new HttpsError('resource-exhausted', 'Veuillez patienter avant de renvoyer un e-mail de vérification.');
      }
      t.set(userRef, {
        lastVerificationEmailAt: admin.firestore.FieldValue.serverTimestamp(),
      }, { merge: true });
    });

    try {
      const verifyLink = await admin.auth().generateEmailVerificationLink(userRecord.email);
      await sendDaytaliaBrevoEmail({
        to: userRecord.email,
        subject: 'Vérifie ton adresse e-mail Daytalia',
        htmlContent: `<h2>Daytalia</h2><p>Bienvenue sur Daytalia ! Confirme ton adresse e-mail :</p><p><a href="${verifyLink}" style="display:inline-block;background:#0F3B46;color:#ffffff;text-decoration:none;padding:12px 24px;border-radius:10px;font-weight:600;">Vérifier mon adresse e-mail</a></p>`,
        textContent: `Confirme ton adresse e-mail Daytalia en ouvrant ce lien : ${verifyLink}`,
      });
      return { success: true, provider: 'brevo' };
    } catch (err: any) {
      console.error(`[sendVerificationEmailBrevo] Erreur pour ${uid}:`, err);
      if (err instanceof HttpsError) throw err;
      throw new HttpsError('internal', "Impossible d'envoyer l'e-mail de vérification.");
    }
  },
);



