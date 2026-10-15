# Cloud Functions Daytalia

Ce sous-projet contient les fonctions serveur sécurisées pour Daytalia :

- **File d'attente de notifications (`processNotificationQueue`)** : Envoi des push OneSignal via Firestore sans exposer la clé REST au client.
- **Proxy IA sécurisé (`generateAiCompletion`)** : Traitement des complétions d'IA (DeepSeek / Gemini) avec vérification de l'authentification, du statut VIP et gestion sécurisée de la clé d'API.
- **Tâches planifiées (Cron quotidien)** :
  - Memories (ce jour-là)
  - Post populaire chez les amis
  - Recommandations d'amis

## Installation

```bash
cd functions
npm install
```

## Configuration des Secrets Firebase

Configurer les secrets via la CLI Firebase (ou la console Google Cloud Secret Manager) :

```bash
firebase functions:secrets:set ONESIGNAL_APP_ID
firebase functions:secrets:set ONESIGNAL_REST_API_KEY
firebase functions:secrets:set DEEPSEEK_API_KEY
```

## Build

```bash
npm run build
```

## Déploiement

```bash
npm run deploy
```

