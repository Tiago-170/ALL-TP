# TP-Mistral

Petite interface web qui envoie un message à l'API Mistral et affiche la
réponse du modèle.

## Fonctionnement

1. Saisissez un message dans le champ de texte et cliquez sur **envoyer**.
2. `assets/main.js` envoie une requête `POST` à l'API Chat Completions de
   Mistral.
3. La réponse du modèle est affichée dans la page.

La requête utilise le modèle `ministral-14b-2512` et transmet le message avec
le rôle `user`. Les erreurs de requête sont consignées dans la console du
navigateur.

## Configuration

L'application importe `apiKey` depuis `assets/env.js`. Ce fichier local est
ignoré par Git afin de ne pas versionner la clé.

1. Copiez `assets/env.example.js` sous le nom `assets/env.js`.
2. Remplacez la valeur d'exemple par une clé API Mistral valide.

Exemple de contenu de `assets/env.js` :

```js
export const apiKey = "VOTRE_CLE_API_MISTRAL";
```

Ne publiez jamais une vraie clé dans Git. **Attention :** comme l'application
appelle Mistral directement depuis le navigateur, la clé est accessible aux
personnes qui utilisent la page. Cette architecture convient à un exercice
local, mais pas à une application déployée ; en production, les appels à l'API
doivent passer par un serveur qui conserve la clé côté serveur.

## Lancement

Aucune dépendance à installer. Après avoir créé `assets/env.js`, servez le
dossier avec un serveur HTTP statique et ouvrez la page via ce serveur. Par
exemple :

```bash
python -m http.server 8000
```

Ouvrez ensuite <http://localhost:8000>. Le navigateur doit avoir accès à
Internet pour contacter l'API Mistral.

## Structure

```text
TP-Mistral/
├── index.html
├── .gitignore
├── README.md
└── assets/
    ├── env.example.js  # Modèle de configuration sans clé réelle
    ├── env.js          # Configuration locale ignorée par Git
    ├── main.js         # Appel à l'API et affichage de la réponse
    └── style.css       # Styles de la page
```
