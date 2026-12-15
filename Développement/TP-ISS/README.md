# TP-ISS

Petite application web qui affiche une carte interactive centrée sur la position
actuelle de la Station spatiale internationale (ISS). Sa position est récupérée
avec l'API Open Notify et représentée par une icône sur une carte Leaflet.

## Fonctionnalités

- Récupération de la position de l'ISS au chargement de la page.
- Affichage d'une carte interactive centrée sur cette position.
- Ajout d'un marqueur représentant l'ISS, actualisé par une nouvelle requête
  toutes les 20 secondes.

## Technologies utilisées

- HTML, CSS et JavaScript avec modules ES.
- [Leaflet](https://leafletjs.com/) pour la carte.
- [Open Notify](http://api.open-notify.org/iss-now.json) pour les coordonnées
  de l'ISS.
- Tuiles cartographiques fournies par OpenStreetMap Suisse.

Une connexion Internet est nécessaire pour charger les bibliothèques, les
tuiles de la carte et les données de position.

## Lancement

Le projet ne nécessite pas d'installation de dépendances. Il est prévu pour
être servi comme un site statique. Depuis ce dossier, lancez par exemple un
serveur HTTP local, puis ouvrez `index.html` dans votre navigateur.

> **À corriger avant le lancement :** les références aux ressources dans
> `index.html` et `asstes/main.js` utilisent le dossier `assets/`, mais le
> dossier du projet s'appelle actuellement `asstes/`. Alignez ces chemins avec
> le nom réel du dossier pour charger les feuilles de style, le JavaScript et
> l'icône de l'ISS.

L'API est appelée en HTTP. Selon le navigateur et la façon dont la page est
servie, les règles de contenu mixte peuvent empêcher la requête depuis une page
en HTTPS.

## Structure du projet

```text
TP-ISS/
├── index.html
├── README.md
└── asstes/
    ├── main.js
    ├── reset.css
    ├── style.css
    └── img/
        └── iss.svg
```