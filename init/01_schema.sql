-- RT0705 - Vidéothèque : schéma de la base de données (PostgreSQL 16)
-- Exécuté automatiquement, par le propriétaire de la base, au premier
-- démarrage du conteneur (dossier /docker-entrypoint-initdb.d).

-- Recherche insensible aux accents (« amelie » trouve « Amélie »).
CREATE EXTENSION IF NOT EXISTS unaccent;

-- ---------------------------------------------------------------------
-- Comptes
-- ---------------------------------------------------------------------
CREATE TABLE utilisateurs (
    id                  INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    nom                 VARCHAR(100) NOT NULL,
    email               VARCHAR(255) NOT NULL UNIQUE CHECK (email = lower(email)),
    mot_de_passe        TEXT         NOT NULL,          -- empreinte (scrypt), jamais en clair
    role                VARCHAR(10)  NOT NULL DEFAULT 'membre'
                                     CHECK (role IN ('admin', 'membre')),
    actif               BOOLEAN      NOT NULL DEFAULT TRUE,  -- faux : en attente ou désactivé
    version_jeton       INTEGER      NOT NULL DEFAULT 0,     -- incrémentée pour révoquer les jetons
    derniere_connexion  TIMESTAMPTZ,
    date_creation       TIMESTAMPTZ  NOT NULL DEFAULT now()
);

-- Échecs de connexion récents, par adresse saisie (que le compte existe ou
-- non) : sert au verrouillage temporaire contre les essais de mots de passe.
CREATE TABLE tentatives_connexion (
    id              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    email           VARCHAR(255) NOT NULL,
    date_tentative  TIMESTAMPTZ  NOT NULL DEFAULT now()
);
CREATE INDEX tentatives_connexion_email_idx ON tentatives_connexion (email, date_tentative);

-- ---------------------------------------------------------------------
-- Catalogue
-- ---------------------------------------------------------------------
CREATE TABLE genres (
    id   INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    nom  VARCHAR(50) NOT NULL
);
-- Unicité insensible à la casse : « Drame » et « drame » sont le même genre.
CREATE UNIQUE INDEX genres_nom_unique ON genres (lower(nom));

CREATE TABLE films (
    id                 INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    titre              VARCHAR(255) NOT NULL,
    titre_original     VARCHAR(255),
    annee              SMALLINT     CHECK (annee BETWEEN 1888 AND 2100),
    realisateur        VARCHAR(255),
    duree_min          SMALLINT     CHECK (duree_min > 0),
    synopsis           TEXT,
    -- Un film est soit sur support physique, soit un fichier numérique.
    support            VARCHAR(10)  NOT NULL CHECK (support IN ('physique', 'numerique')),
    format             VARCHAR(30),                 -- DVD, Blu-ray, VHS, MKV, MP4...
    emplacement        VARCHAR(255),                -- étagère ou chemin du fichier
    -- Liens externes : la base ne stocke que les adresses, jamais les images ni
    -- les vidéos. Le navigateur les charge directement depuis leur site d'origine.
    affiche_url        VARCHAR(500) CHECK (affiche_url LIKE 'https://%'),
    bande_annonce_url  VARCHAR(500) CHECK (bande_annonce_url LIKE 'https://%'),
    wikipedia_url      VARCHAR(500) CHECK (wikipedia_url ~ '^https://[a-z0-9.-]+\.wikipedia\.org/'),
    ajoute_par         INTEGER      REFERENCES utilisateurs (id) ON DELETE SET NULL,
    date_ajout         TIMESTAMPTZ  NOT NULL DEFAULT now()
);
CREATE INDEX films_titre_idx ON films (lower(titre));
CREATE INDEX films_annee_idx ON films (annee);
CREATE INDEX films_ajoute_par_idx ON films (ajoute_par);

-- Association n-n entre films et genres.
CREATE TABLE film_genres (
    film_id   INTEGER NOT NULL REFERENCES films (id)  ON DELETE CASCADE,
    genre_id  INTEGER NOT NULL REFERENCES genres (id) ON DELETE CASCADE,
    PRIMARY KEY (film_id, genre_id)
);
CREATE INDEX film_genres_genre_idx ON film_genres (genre_id);

-- Avis d'un utilisateur sur un film. Une ligne signifie « j'ai vu ce film » ;
-- la note et le commentaire sont facultatifs.
CREATE TABLE avis (
    film_id         INTEGER     NOT NULL REFERENCES films (id)        ON DELETE CASCADE,
    utilisateur_id  INTEGER     NOT NULL REFERENCES utilisateurs (id) ON DELETE CASCADE,
    note            SMALLINT    CHECK (note BETWEEN 0 AND 10),
    commentaire     TEXT,
    date_avis       TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (film_id, utilisateur_id)
);
CREATE INDEX avis_utilisateur_idx ON avis (utilisateur_id);

-- ---------------------------------------------------------------------
-- Prêts des films sur support physique
-- ---------------------------------------------------------------------
CREATE TABLE prets (
    id                  INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    film_id             INTEGER      NOT NULL REFERENCES films (id) ON DELETE CASCADE,
    emprunteur          VARCHAR(100) NOT NULL,
    date_pret           DATE         NOT NULL DEFAULT CURRENT_DATE,
    date_retour_prevue  DATE,
    date_retour         DATE,                       -- NULL tant que le film n'est pas rendu
    commentaire         TEXT,
    CHECK (date_retour_prevue IS NULL OR date_retour_prevue >= date_pret),
    CHECK (date_retour IS NULL OR date_retour >= date_pret)
);
CREATE INDEX prets_film_idx ON prets (film_id);
-- Un film ne peut avoir qu'un seul prêt en cours à la fois.
CREATE UNIQUE INDEX prets_un_seul_en_cours ON prets (film_id) WHERE date_retour IS NULL;

-- ---------------------------------------------------------------------
-- Journal d'audit : qui a fait quoi, et quand.
-- L'API peut y ajouter et y lire des lignes, jamais les modifier ni les
-- supprimer (voir 02_roles.sh).
-- ---------------------------------------------------------------------
CREATE TABLE journal (
    id               BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    date_action      TIMESTAMPTZ  NOT NULL DEFAULT now(),
    utilisateur_id   INTEGER      REFERENCES utilisateurs (id) ON DELETE SET NULL,
    utilisateur_nom  VARCHAR(100),                  -- conservé si le compte est supprimé
    action           VARCHAR(40)  NOT NULL,
    cible            VARCHAR(300),
    details          TEXT
);
CREATE INDEX journal_date_idx ON journal (date_action DESC);
CREATE INDEX journal_action_idx ON journal (action);

-- ---------------------------------------------------------------------
-- Mises à jour appliquées à la base (migrations/ et données de
-- démonstration) : le service « migration » n'applique chacune qu'une fois.
-- ---------------------------------------------------------------------
CREATE TABLE migrations (
    nom           VARCHAR(100) PRIMARY KEY,
    appliquee_le  TIMESTAMPTZ  NOT NULL DEFAULT now()
);
