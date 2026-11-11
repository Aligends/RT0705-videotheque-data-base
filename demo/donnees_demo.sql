-- RT0705 - Vidéothèque : jeu de données de démonstration (chargé si DONNEES_DEMO=1).

-- Membres fictifs, auteurs des avis de démonstration. Personne ne peut se
-- connecter avec ces comptes : ils sont désactivés et « ! » n'est l'empreinte
-- d'aucun mot de passe. Le domaine .invalid est réservé (RFC 2606).
INSERT INTO utilisateurs (nom, email, mot_de_passe, actif, date_creation, derniere_connexion) VALUES
    ('Camille', 'camille@demo.invalid', '!', FALSE, now() - INTERVAL '90 days', now() - INTERVAL '3 days'),
    ('Karim',   'karim@demo.invalid',   '!', FALSE, now() - INTERVAL '75 days', now() - INTERVAL '1 day'),
    ('Léa',     'lea@demo.invalid',     '!', FALSE, now() - INTERVAL '60 days', now() - INTERVAL '2 days');

INSERT INTO genres (nom) VALUES
    ('Action'), ('Animation'), ('Aventure'), ('Comédie'), ('Drame'),
    ('Fantastique'), ('Policier'), ('Science-fiction'), ('Thriller');

INSERT INTO films (titre, titre_original, annee, realisateur, duree_min, synopsis,
                   support, format, emplacement) VALUES
    ('Le Voyage de Chihiro', 'Sen to Chihiro no kamikakushi', 2001, 'Hayao Miyazaki', 125,
     'Chihiro, dix ans, se retrouve prisonnière d''un monde peuplé d''esprits.',
     'physique', 'Blu-ray', 'Étagère A1'),
    ('Blade Runner', NULL, 1982, 'Ridley Scott', 117,
     'Los Angeles, 2019 : un ancien policier traque des réplicants en fuite.',
     'physique', 'DVD', 'Étagère A2'),
    ('Le Fabuleux Destin d''Amélie Poulain', NULL, 2001, 'Jean-Pierre Jeunet', 122,
     'Amélie, serveuse à Montmartre, décide de faire le bonheur des autres.',
     'physique', 'DVD', 'Étagère B1'),
    ('Inception', NULL, 2010, 'Christopher Nolan', 148,
     'Un voleur s''infiltre dans les rêves pour y dérober des secrets.',
     'numerique', 'MKV', '/media/films/inception.mkv'),
    ('Parasite', 'Gisaengchung', 2019, 'Bong Joon-ho', 132,
     'Une famille pauvre s''immisce peu à peu dans le quotidien d''une famille riche.',
     'numerique', 'MP4', '/media/films/parasite.mp4'),
    ('Mad Max: Fury Road', NULL, 2015, 'George Miller', 120,
     'Dans un désert post-apocalyptique, Max s''allie à l''impératrice Furiosa.',
     'physique', 'Blu-ray', 'Étagère A1'),
    ('Les Tontons flingueurs', NULL, 1963, 'Georges Lautner', 105,
     'Un ancien truand hérite des affaires louches d''un ami d''enfance.',
     'physique', 'DVD', 'Étagère B2'),
    ('Interstellar', NULL, 2014, 'Christopher Nolan', 169,
     'Des explorateurs franchissent un trou de ver pour sauver l''humanité.',
     'numerique', 'MKV', '/media/films/interstellar.mkv'),
    ('Pulp Fiction', NULL, 1994, 'Quentin Tarantino', 154,
     'Les destins croisés de deux tueurs à gages, d''un boxeur et d''un couple de braqueurs.',
     'physique', 'DVD', 'Étagère B1'),
    ('Le Parrain', 'The Godfather', 1972, 'Francis Ford Coppola', 175,
     'L''ascension de Michael Corleone au sein d''une famille de la mafia new-yorkaise.',
     'physique', 'Blu-ray', 'Étagère A2'),
    ('Princesse Mononoké', 'Mononoke-hime', 1997, 'Hayao Miyazaki', 134,
     'Un jeune guerrier se retrouve au cœur d''une guerre entre les hommes et la forêt.',
     'numerique', 'MKV', '/media/films/mononoke.mkv'),
    ('La Haine', NULL, 1995, 'Mathieu Kassovitz', 98,
     'Vingt-quatre heures de la vie de trois amis après une nuit d''émeutes en banlieue.',
     'physique', 'DVD', 'Étagère B2');

INSERT INTO film_genres (film_id, genre_id)
SELECT f.id, g.id
FROM (VALUES
    ('Le Voyage de Chihiro', 'Animation'), ('Le Voyage de Chihiro', 'Fantastique'),
    ('Blade Runner', 'Science-fiction'), ('Blade Runner', 'Thriller'),
    ('Le Fabuleux Destin d''Amélie Poulain', 'Comédie'),
    ('Inception', 'Science-fiction'), ('Inception', 'Action'),
    ('Parasite', 'Drame'), ('Parasite', 'Thriller'),
    ('Mad Max: Fury Road', 'Action'), ('Mad Max: Fury Road', 'Aventure'),
    ('Les Tontons flingueurs', 'Comédie'), ('Les Tontons flingueurs', 'Policier'),
    ('Interstellar', 'Science-fiction'), ('Interstellar', 'Drame'),
    ('Pulp Fiction', 'Policier'), ('Pulp Fiction', 'Drame'),
    ('Le Parrain', 'Policier'), ('Le Parrain', 'Drame'),
    ('Princesse Mononoké', 'Animation'), ('Princesse Mononoké', 'Aventure'),
    ('La Haine', 'Drame')
) AS v (titre, genre)
JOIN films  f ON f.titre = v.titre
JOIN genres g ON g.nom   = v.genre;

INSERT INTO avis (film_id, utilisateur_id, note, commentaire, date_avis)
SELECT f.id, u.id, v.note, v.commentaire, now() - v.il_y_a
FROM (VALUES
    ('Le Voyage de Chihiro', 'Camille', 10, 'Un chef-d''œuvre, à revoir à tout âge.', INTERVAL '40 days'),
    ('Le Voyage de Chihiro', 'Léa',      9, NULL,                                      INTERVAL '12 days'),
    ('Blade Runner',         'Karim',    9, 'L''ambiance et la musique sont inégalées.', INTERVAL '30 days'),
    ('Blade Runner',         'Camille',  8, NULL,                                      INTERVAL '25 days'),
    ('Inception',            'Karim',    9, 'Demande toute son attention, et la mérite.', INTERVAL '20 days'),
    ('Inception',            'Léa',      8, NULL,                                      INTERVAL '18 days'),
    ('Mad Max: Fury Road',   'Léa',      8, 'Deux heures de poursuite sans temps mort.', INTERVAL '9 days'),
    ('Interstellar',         'Camille',  9, NULL,                                      INTERVAL '7 days'),
    ('Pulp Fiction',         'Karim',   10, 'Des dialogues qu''on connaît par cœur.',  INTERVAL '5 days'),
    ('Le Parrain',           'Camille', 10, NULL,                                      INTERVAL '3 days'),
    ('Le Fabuleux Destin d''Amélie Poulain', 'Léa', 8, 'Un film qui met de bonne humeur.', INTERVAL '2 days'),
    ('La Haine',             'Karim',    NULL, NULL,                                   INTERVAL '1 day')
) AS v (titre, auteur, note, commentaire, il_y_a)
JOIN films        f ON f.titre = v.titre
JOIN utilisateurs u ON u.nom   = v.auteur AND u.email LIKE '%@demo.invalid';

-- Un prêt rendu, un prêt en cours et un prêt en retard.
INSERT INTO prets (film_id, emprunteur, date_pret, date_retour_prevue, date_retour)
SELECT id, 'Nadia', CURRENT_DATE - 40, CURRENT_DATE - 26, CURRENT_DATE - 30
FROM films WHERE titre = 'Blade Runner';

INSERT INTO prets (film_id, emprunteur, date_pret, date_retour_prevue, commentaire)
SELECT id, 'Thomas', CURRENT_DATE - 5, CURRENT_DATE + 9, 'Prêté avec le boîtier collector'
FROM films WHERE titre = 'Mad Max: Fury Road';

INSERT INTO prets (film_id, emprunteur, date_pret, date_retour_prevue)
SELECT id, 'Inès', CURRENT_DATE - 30, CURRENT_DATE - 16
FROM films WHERE titre = 'Les Tontons flingueurs';
