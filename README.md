# RT0705 – Vidéothèque : base de données

Stockage de l'application de gestion de vidéothèque (projet RT0705).
Le sujet demande un « stockage JSON » et des échanges JSON entre les services :
**les données sont stockées dans MongoDB, sous forme de documents BSON** (du
JSON binaire, qui ajoute des types comme les entiers et les dates), et **tous
les échanges entre services se font en JSON**.

```
navigateur --HTTP(S)--> site web --JSON--> API REST --BSON--> MongoDB
```

Seule l'API REST (dépôt `RT0705-videotheque-api`) se connecte à cette base,
avec un compte à droits restreints.

## Contenu

| Fichier | Rôle |
|---|---|
| `Dockerfile` | image `mongo:8.0`, lancée sans JavaScript côté serveur, avec la description des collections, la démonstration et la commande `migrer` |
| `schema/*.json` | une collection par fichier : validateur JSON Schema, index, droits du compte de l'API |
| `scripts/migrer.js` | crée ou met à jour les collections, leurs index, le rôle et le compte de l'API, puis la démonstration ; lancé par la commande `migrer` (`scripts/migrer.sh`) |
| `scripts/demo.js` | chargement rejouable des données de démonstration |
| `demo/videotheque_demo.json` | 60 films avec leurs liens externes (affiches, articles Wikipédia, 11 bandes-annonces), 123 avis, 7 prêts ; aucun compte utilisable |
| `mongosh.conf` | client `mongosh` de l'image sans télémétrie ni journal sur disque |
| `docker-compose.yml` | lancement de la base seule |

## Modèle de données

Sept collections. Les identifiants sont des entiers (1, 2, 3…), tirés de la
collection `compteurs`, pour garder des adresses lisibles (`/films/6`).

```
utilisateurs          {_id, nom, email, mot_de_passe, role, actif, version_jeton,
                       derniere_connexion, date_creation}
tentatives_connexion  {_id, email, date_tentative}         effacées après 24 h
genres                {_id, nom}
films                 {_id, titre, titre_original, annee, realisateur, duree_min,
                       synopsis, support, format, emplacement, affiche_url,
                       bande_annonce_url, wikipedia_url,
                       genres: [noms de genres], ajoute_par -> utilisateurs._id, date_ajout,
                       avis:  [{utilisateur_id -> utilisateurs._id, note, commentaire, date_avis}],
                       prets: [{_id, emprunteur, date_pret, date_retour_prevue,
                                date_retour, commentaire}],
                       recherche: [titre, titre original et réalisateur sans accents]}
journal               {_id, date_action, utilisateur_id, utilisateur_nom, action,
                       cible, details}
compteurs             {_id: nom de la collection, seq}     dernier identifiant attribué
migrations            {_id: version appliquée, appliquee_le}
```

Un film est un seul document qui **contient ses avis et l'historique de ses
prêts**. Ils sont toujours lus avec leur film et n'appartiennent qu'à lui :
les règles « un avis par utilisateur » et « un seul prêt en cours » se vérifient
dans un seul document, et une écriture sur un document est atomique. Supprimer
un film supprime ses avis et ses prêts en une seule écriture. Exemple, tel que
`mongosh` l'affiche (synopsis raccourci, un seul avis) :

```js
{
  _id: 6,
  titre: 'Mad Max: Fury Road',
  titre_original: null,
  annee: 2015,
  realisateur: 'George Miller',
  duree_min: 120,
  synopsis: 'Dans un désert post-apocalyptique, Max s…',
  support: 'physique',
  format: 'Blu-ray',
  emplacement: 'Étagère A1',
  affiche_url: 'https://upload.wikimedia.org/wikipedia/en/6/6e/Mad_Max_Fury_Road.jpg',
  bande_annonce_url: 'https://www.youtube.com/watch?v=hEJnMQG9ev8',
  wikipedia_url: 'https://fr.wikipedia.org/wiki/Mad_Max:_Fury_Road',
  genres: [ 'Action', 'Aventure' ],
  ajoute_par: 2,
  date_ajout: ISODate('2026-06-26T14:41:43.181Z'),
  avis: [
    { utilisateur_id: 3, note: 8, commentaire: 'Deux heures de poursuite sans temps mort.',
      date_avis: ISODate('2026-11-29T14:41:43.181Z') }
  ],
  prets: [
    { _id: 6, emprunteur: 'Thomas', date_pret: ISODate('2026-12-03T00:00:00.000Z'),
      date_retour_prevue: ISODate('2026-12-17T00:00:00.000Z'), date_retour: null,
      commentaire: 'Prêté avec le boîtier collector' }
  ],
  recherche: [ 'mad max: fury road', 'george miller' ]
}
```

La collection `genres` est la liste de référence des genres ; un film porte
leurs noms. Les comptes sont désignés par leur identifiant (`ajoute_par`,
`avis.utilisateur_id`) : l'API va chercher leur nom au moment de la lecture.

Règles portées par la base : chaque collection a un validateur, vérifié à
chaque écriture (`validationLevel: strict`) ; un document non conforme est
refusé, et un champ inconnu aussi.

- `films.support` vaut `physique` ou `numerique` ; `films.annee` est entre 1888 et 2100 ;
- les liens `affiche_url` et `bande_annonce_url` commencent par `https://`,
  `wikipedia_url` mène à un article de Wikipédia (`https://….wikipedia.org/…`) ;
- `utilisateurs.role` vaut `admin` ou `membre` ; l'adresse e-mail est unique et en minuscules ;
- une note est entre 0 et 10 ; un utilisateur a au plus un avis par film ;
- le nom d'un genre est unique sans tenir compte de la casse (« Drame » et « drame ») ;
- un film a au plus **un prêt en cours** ;
- les dates de retour d'un prêt ne précèdent pas la date du prêt ;
- les tentatives de connexion sont effacées par MongoDB au bout de 24 heures (index TTL).

MongoDB n'a pas de clés étrangères : l'API maintient elle-même les références.
Supprimer un compte supprime ses avis, conserve ses films et garde son nom dans
le journal ; supprimer un genre le retire des films.

## Comptes MongoDB

| Compte | Usage | Droits |
|---|---|---|
| `videotheque` (mot de passe `MONGO_ROOT_PASSWORD`) | commande `migrer`, sauvegardes, administration | administrateur de MongoDB |
| `videotheque_api` (mot de passe `API_DB_PASSWORD`) | connexions de l'API | rôle `videotheque_api`, ci-dessous |

| Collection | Ce que l'API peut faire |
|---|---|
| `utilisateurs`, `films` | lire, ajouter, modifier, supprimer des documents |
| `genres`, `tentatives_connexion` | lire, ajouter, supprimer |
| `compteurs` | lire, ajouter, modifier |
| `journal` | lire et ajouter, **ni modifier ni supprimer** |
| `migrations` | rien |

Le compte de l'API ne peut ni créer ni supprimer de collection ou d'index, ni
changer ou contourner un validateur, ni lire une autre base. Sur `journal`, il ne
peut qu'ajouter et lire : une API compromise ne peut pas effacer ses traces.

Le serveur est lancé avec `--noscripting` : il n'exécute aucun JavaScript
(`$where`, `$function`, `$accumulator`, `mapReduce`). Une requête qui en contient
est refusée (`no globalScriptEngine in $where parsing`) : même avec le compte de
l'API, personne ne peut faire exécuter du code à la base ni l'occuper avec une
boucle. Les scripts `migrer` et de démonstration tournent dans `mongosh`, côté
client, et ne sont pas concernés.

Le mot de passe d'administration est fixé à la création du volume de données :
le changer ensuite dans `.env` ne le change pas dans MongoDB. Celui de l'API est
remis à la valeur de `API_DB_PASSWORD` à chaque passage de `migrer`.

## Utilisation

La base se lance normalement avec le reste de l'application, depuis le dépôt de
l'API, sur un réseau interne : elle n'est pas publiée. Pour la lancer seule
(développement, tests de l'API hors Docker), copier `.env.example` en `.env`, y
choisir les deux mots de passe, puis :

```bash
docker compose up -d --build
```

La base écoute alors sur `127.0.0.1:27017`, depuis la machine hôte seulement.
Ouvrir le client `mongosh` (il demande le mot de passe `MONGO_ROOT_PASSWORD`) :

```bash
docker compose exec db mongosh -u videotheque --authenticationDatabase admin videotheque
```

Quelques requêtes à y taper :

```js
db.films.find({}, {titre: 1, annee: 1}).sort({annee: 1})
db.films.find({prets: {$elemMatch: {date_retour: null}}}, {titre: 1, "prets.$": 1})
db.films.aggregate([{$unwind: "$genres"}, {$group: {_id: "$genres", films: {$sum: 1}}}, {$sort: {films: -1}}])
db.getCollectionInfos({name: "films"})[0].options.validator
```

Préparer une base vide pour les tests de l'API (voir son README) :

```bash
BASE=videotheque_test DONNEES_DEMO=0 docker compose run --rm migration
```

Pour repartir d'une base neuve (ce qui **efface** les données) :

```bash
docker compose down -v
```

## Mettre à niveau une base existante

Une base déjà créée garde ses données quand le code évolue. Avec l'application
complète, le service `migration` du dépôt de l'API lance la commande `migrer` de
cette image à chaque démarrage, avant l'API, avec le compte d'administration :

1. chaque collection décrite dans `schema/` est créée ou reçoit le validateur du
   fichier ; ses index sont alignés sur le fichier (index manquants créés, index
   modifiés reconstruits, index qui ne sont plus décrits supprimés) ;
2. le rôle `videotheque_api` reçoit exactement les droits du fichier, rien de plus ;
3. si `DONNEES_DEMO=1`, les données de démonstration sont rejouées quand leur
   fichier change : les films, membres, avis et prêts manquants sont ajoutés.

Aucun document n'est effacé ni dupliqué. Un film de démonstration est reconnu à
son titre et à son année ; une valeur déjà remplie, modifiée à la main, n'est pas
écrasée ; un prêt de démonstration n'est ajouté que pour un film qui n'en a
aucun. La collection `migrations` garde la trace des versions chargées.

Pour faire évoluer le schéma : modifier le fichier de la collection dans
`schema/` (validateur, index, droits) ; le changement s'applique au démarrage
suivant. MongoDB vérifie le validateur à chaque écriture, pas sur les documents
déjà stockés : un nouveau champ obligatoire doit d'abord être ajouté aux
documents existants (une étape `updateMany` dans `scripts/migrer.js`, notée dans
`migrations` pour n'être jouée qu'une fois), sinon leur prochaine modification
serait refusée. Faire une sauvegarde avant de mettre à niveau
(`scripts/sauvegarde.sh` du dépôt de l'API).

Les bases PostgreSQL des versions précédentes ne sont pas converties : pour
garder un catalogue, l'exporter en JSON depuis l'ancien site, puis l'importer
dans le nouveau (boutons « Exporter (JSON) » et « Importer » de la page des films).

Les données de démonstration ne contiennent aucun compte utilisable : leurs six
membres fictifs sont désactivés et n'ont pas de mot de passe. L'administrateur est
créé par l'API, à partir des variables `ADMIN_EMAIL` et `ADMIN_MOT_DE_PASSE`.

Les affiches sont des liens vers les images de Wikipédia (`upload.wikimedia.org`) :
elles appartiennent à leurs ayants droit et ne sont pas copiées dans ce dépôt. Le
navigateur doit pouvoir joindre ce site pour les afficher ; sinon, le site montre
l'initiale du titre à la place.
