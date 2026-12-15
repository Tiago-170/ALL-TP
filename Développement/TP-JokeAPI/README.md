# TP-JokeAPI

Application web en HTML et JavaScript qui récupère des blagues depuis
[JokeAPI](https://v2.jokeapi.dev/) et les affiche dans un tableau.

## Fonctionnalités

- Charge une première blague à l'ouverture de la page.
- Ajoute une blague au tableau avec le bouton **« une nouvelle blague ? »**.
- Affiche la catégorie, le texte de la blague et, pour les blagues en deux
  parties, la question (`Setup`) et la réponse (`Delivery`).
- Permet de supprimer une blague du tableau.

Les blagues et les suppressions sont conservées uniquement en mémoire pendant
la session : elles ne sont pas sauvegardées après le rechargement de la page.

## API utilisée

L'application envoie des requêtes `GET` vers :

```text
https://v2.jokeapi.dev/joke/Any?lang=fr&blacklistFlags=nsfw,religious,political,racist,sexist,explicit
```

Cette requête demande une blague de n'importe quelle catégorie, en français,
en excluant les indicateurs listés dans `blacklistFlags`. JokeAPI peut renvoyer
une blague en une partie (`joke`) ou en deux parties (`setup` et `delivery`).

## Lancement

Aucune dépendance à installer. Servez le dossier avec un serveur HTTP statique,
puis ouvrez la page à l'adresse fournie par ce serveur. Par exemple, avec
Python :

```bash
python -m http.server 8000
```

Puis ouvrez <http://localhost:8000>. Une connexion Internet est nécessaire pour
charger JokeAPI et Tailwind CSS depuis leurs CDN.

## Structure

```text
TP-JokeAPI/
├── index.html          # Page et structure de l'interface
├── README.md
└── assets/
    └── script.js       # Requêtes à l'API et gestion du tableau
```

Les erreurs de requête sont consignées dans la console du navigateur.
