# RT0705 – Vidéothèque : base de données

Stockage de l'application de gestion de vidéothèque (projet RT0705).
Le sujet évoque un « stockage JSON » ; l'ambiguïté est levée ainsi :
**les données sont stockées dans une base PostgreSQL** et **tous les échanges
entre services se font en JSON** (c'est l'API REST qui traduit).

Seule l'API REST (dépôt `RT0705-videotheque-api`) se connecte à cette base.

## Contenu

| Fichier | Rôle |
|---|---|
| `Dockerfile` | Image `postgres:16-alpine` embarquant les scripts d'initialisation |
| `init/01_schema.sql` | Création des tables, contraintes et index |
| `init/02_donnees.sql` | Jeu de données de démonstration |
| `docker-compose.yml` | Lancement de la base seule |

## Modèle de données

```
utilisateurs (id, nom, email, mot_de_passe, date_creation)
genres       (id, nom)
films        (id, titre, titre_original, annee, realisateur, duree_min, synopsis,
              support, format, emplacement, note, vu, affiche_url,
              ajoute_par -> utilisateurs.id, date_ajout)
film_genres  (film_id -> films.id, genre_id -> genres.id)      association n-n
prets        (id, film_id -> films.id, emprunteur, date_pret,
              date_retour_prevue, date_retour, commentaire)
```

Règles portées par la base :

- `films.support` vaut `physique` ou `numerique` ;
- `films.note` est comprise entre 0 et 10, `films.annee` entre 1888 et 2100 ;
- le nom d'un genre est unique sans tenir compte de la casse ;
- un film n'a qu'**un seul prêt en cours** (index unique partiel sur `prets`) ;
- supprimer un film supprime ses prêts et ses associations de genres.

## Utilisation

```bash
docker compose up -d --build
```

```bash
docker compose exec db psql -U videotheque -d videotheque -c "SELECT titre, annee FROM films;"
```

Compte de démonstration : `demo@videotheque.local` / `videotheque`.

Les scripts de `init/` ne sont joués qu'à la création du volume. Pour repartir
d'une base neuve :

```bash
docker compose down -v
```
