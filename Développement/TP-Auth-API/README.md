# TP-Auth-API

Petit serveur HTTP Node.js qui illustre plusieurs façons de protéger des routes
avec un en-tête d'authentification : valeur d'autorisation personnalisée,
Bearer token, authentification HTTP Basic et clé API.

## Fonctionnement

Le serveur est créé avec le module natif `http`. À chaque requête, `app.js`
extrait le chemin et les paramètres de l'URL, puis compare les en-têtes reçus
aux valeurs attendues. Les réponses sont du texte brut.

Le port est fixé à `8085`. Le serveur journalise le chemin demandé dans la
console.

## Démarrage

Prérequis : Node.js avec la fonction globale `btoa` disponible.

Depuis le dossier du projet, démarrez le serveur :

```bash
node app.js
```

Il écoute ensuite sur `http://localhost:8085`. Arrêtez-le avec `Ctrl+C`.

## Endpoints

| Route | Authentification attendue | Réponse si l'authentification est valide |
| --- | --- | --- |
| `/etape1?name=Tiago` | `Authorization: test` | `Bonjour Tiago !` |
| `/bearer-token` | `Authorization: Bearer test` | `Bearer` |
| `/basic-auth` | HTTP Basic avec `test:test` | `basic` |
| `/api-key` | `api-key: test` | `API key` |

Les appels ci-dessous utilisent `GET` ; le code actuel ne vérifie toutefois
pas la méthode HTTP. Pour `/etape1`, le paramètre `name` doit être exactement
`Tiago` pour obtenir le message de bienvenue. Avec une autre valeur, la route
répond quand même avec le statut `200`, mais renvoie un message de refus.

Toute authentification incorrecte ou toute route non reconnue renvoie le statut
`401` et le texte :

```text
erreur 401 : vous n'avez pas les permissions
```

## Exemples d'appels

```bash
curl -i -H "Authorization: test" \
  "http://localhost:8085/etape1?name=Tiago"

curl -i -H "Authorization: Bearer test" \
  "http://localhost:8085/bearer-token"

curl -i -u test:test \
  "http://localhost:8085/basic-auth"

curl -i -H "api-key: test" \
  "http://localhost:8085/api-key"
```

## Fichiers

- `app.js` : création du serveur, lecture des requêtes, vérification des
  authentifications et envoi des réponses.
- `img/` : captures d'écran liées au projet.

## Limites

Ce projet est une démonstration pédagogique, pas un mécanisme d'authentification
prêt pour la production. Les valeurs d'accès sont écrites en dur dans `app.js`,
les échanges ne sont pas chiffrés par HTTPS et les méthodes HTTP ne sont pas
filtrées.
