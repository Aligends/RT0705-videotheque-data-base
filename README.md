# RT0705 – Vidéothèque : base de données

Stockage de l'application de gestion de vidéothèque (projet RT0705).
Le sujet évoque un « stockage JSON » ; l'ambiguïté est levée ainsi :
**les données sont stockées dans une base PostgreSQL** et **tous les échanges
entre services se font en JSON** (c'est l'API REST qui traduit).

Seule l'API REST (dépôt `RT0705-videotheque-api`) se connecte à cette base,
avec un compte à droits restreints.

## Contenu

| Fichier | Rôle |
|---|---|
| `Dockerfile` | image `postgres:16-alpine` embarquant les scripts d'initialisation |
| `init/01_schema.sql` | tables, contraintes, index |
| `init/02_roles.sh` | compte `videotheque_api` à droits restreints, utilisé par l'API |
| `init/03_demo.sh` | charge les données de démonstration si `DONNEES_DEMO=1` |
| `migrations/` | mises à niveau d'une base déjà créée (`001_liens_externes.sql` : bande-annonce et article Wikipédia) |
| `scripts/migrer.sh` | applique les migrations et complète la démonstration ; installé dans l'image sous le nom `migrer` |
| `demo/donnees_demo.sql` | 60 films avec leurs liens externes (affiches, articles Wikipédia, 11 bandes-annonces), 123 avis, 7 prêts ; aucun compte utilisable |
| `docker-compose.yml` | lancement de la base seule |

## Modèle de données

```
utilisateurs         (id, nom, email, mot_de_passe, role, actif, version_jeton,
                      derniere_connexion, date_creation)
tentatives_connexion (id, email, date_tentative)
genres               (id, nom)
films                (id, titre, titre_original, annee, realisateur, duree_min,
                      synopsis, support, format, emplacement, affiche_url,
                      bande_annonce_url, wikipedia_url,
                      ajoute_par -> utilisateurs.id, date_ajout)
film_genres          (film_id -> films.id, genre_id -> genres.id)       association n-n
avis                 (film_id -> films.id, utilisateur_id -> utilisateurs.id,
                      note, commentaire, date_avis)
prets                (id, film_id -> films.id, emprunteur, date_pret,
                      date_retour_prevue, date_retour, commentaire)
journal              (id, date_action, utilisateur_id -> utilisateurs.id,
                      utilisateur_nom, action, cible, details)
```

Règles portées par la base :

- `films.support` vaut `physique` ou `numerique` ; `films.annee` est entre 1888 et 2100 ;
- les liens externes `films.affiche_url` et `films.bande_annonce_url` commencent par `https://`,
  `films.wikipedia_url` mène à un article de Wikipédia (`https://….wikipedia.org/…`) ;
- `utilisateurs.role` vaut `admin` ou `membre` ; l'adresse e-mail est unique et en minuscules ;
- `avis.note` est entre 0 et 10 ; un utilisateur a au plus un avis par film ;
- le nom d'un genre est unique sans tenir compte de la casse ;
- un film n'a qu'**un seul prêt en cours** (index unique partiel sur `prets`) ;
- les dates de retour ne précèdent pas la date du prêt ;
- supprimer un film supprime ses avis, ses prêts et ses associations de genres ;
- supprimer un compte supprime ses avis, conserve ses films et garde son nom dans le journal.

## Comptes PostgreSQL

| Compte | Usage | Droits |
|---|---|---|
| `POSTGRES_USER` (`videotheque`) | initialisation, administration, sauvegardes | propriétaire de la base |
| `videotheque_api` | connexions de l'API | lecture et écriture des lignes uniquement |

Le compte de l'API ne peut ni créer, ni modifier, ni supprimer de table, ni lire
de fichier du serveur. Sur la table `journal`, il ne peut qu'ajouter et lire des
lignes : une API compromise ne peut pas effacer ses traces. Ses requêtes sont
interrompues au bout de 5 secondes.

## Utilisation

La base se lance normalement avec le reste de l'application, depuis le dépôt de
l'API. Pour la lancer seule (développement, tests de l'API hors Docker), copier
`.env.example` en `.env`, y choisir les deux mots de passe, puis :

```bash
docker compose up -d --build
```

```bash
docker compose exec db psql -U videotheque -d videotheque -c "SELECT titre, annee FROM films;"
```

Les scripts de `init/` ne sont joués qu'à la création du volume. Pour repartir
d'une base neuve :

```bash
docker compose down -v
```

## Mettre à niveau une base existante

Une base déjà créée garde ses données quand le code évolue. Avec l'application
complète, le service `migration` du dépôt de l'API lance la commande `migrer` de
cette image à chaque démarrage, avant l'API, avec le compte propriétaire :

1. chaque fichier de `migrations/` est appliqué une seule fois, dans l'ordre ;
2. si `DONNEES_DEMO=1`, les données de démonstration sont rejouées quand leur
   version change : les films, membres, avis et prêts manquants sont ajoutés.

Rien n'est effacé ni dupliqué. Un film de démonstration est reconnu à son titre
et à son année ; une valeur déjà remplie, modifiée à la main, n'est pas écrasée ;
un prêt de démonstration n'est ajouté que pour un film qui n'en a aucun. La table
`migrations` garde la trace de ce qui a été appliqué. Une base créée avec la
première démonstration (12 films) passe ainsi à 60 films, avec leurs liens externes.

Pour faire évoluer le schéma : ajouter un fichier numéroté
`migrations/002_description.sql`, écrit pour pouvoir être rejoué sans erreur
(`ADD COLUMN IF NOT EXISTS`…), et reporter le même changement dans
`init/01_schema.sql` pour les nouvelles bases. Une migration ne se défait pas
automatiquement : faire une sauvegarde avant de mettre à niveau
(`scripts/sauvegarde.sh` du dépôt de l'API).

Les données de démonstration ne contiennent aucun compte utilisable : leurs six
membres fictifs sont désactivés et n'ont pas de mot de passe. L'administrateur est
créé par l'API, à partir des variables `ADMIN_EMAIL` et `ADMIN_MOT_DE_PASSE`.

Les affiches sont des liens vers les images de Wikipédia (`upload.wikimedia.org`) :
elles appartiennent à leurs ayants droit et ne sont pas copiées dans ce dépôt. Le
navigateur doit pouvoir joindre ce site pour les afficher ; sinon, le site montre
l'initiale du titre à la place.
