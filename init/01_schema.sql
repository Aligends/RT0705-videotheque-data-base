-- RT0705 - Vidéothèque : schéma de la base de données (PostgreSQL 16)
-- Exécuté automatiquement au premier démarrage du conteneur
-- (dossier /docker-entrypoint-initdb.d).

CREATE TABLE utilisateurs (
    id             SERIAL PRIMARY KEY,
    nom            VARCHAR(100) NOT NULL,
    email          VARCHAR(255) NOT NULL UNIQUE,
    mot_de_passe   TEXT         NOT NULL,           -- empreinte (hash), jamais en clair
    date_creation  TIMESTAMPTZ  NOT NULL DEFAULT now()
);

CREATE TABLE genres (
    id   SERIAL PRIMARY KEY,
    nom  VARCHAR(50) NOT NULL
);
-- Unicité insensible à la casse : « Drame » et « drame » sont le même genre.
CREATE UNIQUE INDEX genres_nom_unique ON genres (lower(nom));

CREATE TABLE films (
    id              SERIAL PRIMARY KEY,
    titre           VARCHAR(255) NOT NULL,
    titre_original  VARCHAR(255),
    annee           SMALLINT     CHECK (annee BETWEEN 1888 AND 2100),
    realisateur     VARCHAR(255),
    duree_min       SMALLINT     CHECK (duree_min > 0),
    synopsis        TEXT,
    -- Un film est soit sur support physique, soit un fichier numérique.
    support         VARCHAR(10)  NOT NULL CHECK (support IN ('physique', 'numerique')),
    format          VARCHAR(30),                    -- DVD, Blu-ray, VHS, MKV, MP4...
    emplacement     VARCHAR(255),                   -- étagère ou chemin du fichier
    note            SMALLINT     CHECK (note BETWEEN 0 AND 10),
    vu              BOOLEAN      NOT NULL DEFAULT FALSE,
    affiche_url     TEXT,
    ajoute_par      INTEGER      REFERENCES utilisateurs (id) ON DELETE SET NULL,
    date_ajout      TIMESTAMPTZ  NOT NULL DEFAULT now()
);
CREATE INDEX films_titre_idx ON films (lower(titre));
CREATE INDEX films_annee_idx ON films (annee);

-- Association n-n entre films et genres.
CREATE TABLE film_genres (
    film_id   INTEGER NOT NULL REFERENCES films (id)  ON DELETE CASCADE,
    genre_id  INTEGER NOT NULL REFERENCES genres (id) ON DELETE CASCADE,
    PRIMARY KEY (film_id, genre_id)
);

-- Prêts des films sur support physique.
CREATE TABLE prets (
    id                  SERIAL PRIMARY KEY,
    film_id             INTEGER      NOT NULL REFERENCES films (id) ON DELETE CASCADE,
    emprunteur          VARCHAR(100) NOT NULL,
    date_pret           DATE         NOT NULL DEFAULT CURRENT_DATE,
    date_retour_prevue  DATE,
    date_retour         DATE,                       -- NULL tant que le film n'est pas rendu
    commentaire         TEXT,
    CHECK (date_retour IS NULL OR date_retour >= date_pret)
);
-- Un film ne peut avoir qu'un seul prêt en cours à la fois.
CREATE UNIQUE INDEX prets_un_seul_en_cours ON prets (film_id) WHERE date_retour IS NULL;
