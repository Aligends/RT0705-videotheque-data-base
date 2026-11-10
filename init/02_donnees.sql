-- RT0705 - Vidéothèque : jeu de données de démonstration.

-- Compte de démonstration : demo@videotheque.local / videotheque
INSERT INTO utilisateurs (nom, email, mot_de_passe) VALUES
    ('Démo', 'demo@videotheque.local',
     'pbkdf2:sha256:1000000$nuMBrkiXkVPz1QLd$615fef3251866a831f608b5672254f37a37cb3db204e0a1e759d1c2be1d71535');

INSERT INTO genres (nom) VALUES
    ('Action'), ('Animation'), ('Aventure'), ('Comédie'), ('Drame'),
    ('Fantastique'), ('Policier'), ('Science-fiction'), ('Thriller');

INSERT INTO films (titre, titre_original, annee, realisateur, duree_min, synopsis,
                   support, format, emplacement, note, vu, ajoute_par) VALUES
    ('Le Voyage de Chihiro', 'Sen to Chihiro no kamikakushi', 2001, 'Hayao Miyazaki', 125,
     'Chihiro, dix ans, se retrouve prisonnière d''un monde peuplé d''esprits.',
     'physique', 'Blu-ray', 'Étagère A1', 10, TRUE, 1),
    ('Blade Runner', NULL, 1982, 'Ridley Scott', 117,
     'Los Angeles, 2019 : un ancien policier traque des réplicants en fuite.',
     'physique', 'DVD', 'Étagère A2', 9, TRUE, 1),
    ('Le Fabuleux Destin d''Amélie Poulain', NULL, 2001, 'Jean-Pierre Jeunet', 122,
     'Amélie, serveuse à Montmartre, décide de faire le bonheur des autres.',
     'physique', 'DVD', 'Étagère B1', 8, TRUE, 1),
    ('Inception', NULL, 2010, 'Christopher Nolan', 148,
     'Un voleur s''infiltre dans les rêves pour y dérober des secrets.',
     'numerique', 'MKV', '/media/films/inception.mkv', 9, TRUE, 1),
    ('Parasite', 'Gisaengchung', 2019, 'Bong Joon-ho', 132,
     'Une famille pauvre s''immisce peu à peu dans le quotidien d''une famille riche.',
     'numerique', 'MP4', '/media/films/parasite.mp4', NULL, FALSE, 1),
    ('Mad Max: Fury Road', NULL, 2015, 'George Miller', 120,
     'Dans un désert post-apocalyptique, Max s''allie à l''impératrice Furiosa.',
     'physique', 'Blu-ray', 'Étagère A1', 8, TRUE, 1),
    ('Les Tontons flingueurs', NULL, 1963, 'Georges Lautner', 105,
     'Un ancien truand hérite des affaires louches d''un ami d''enfance.',
     'physique', 'DVD', 'Étagère B2', NULL, FALSE, 1),
    ('Interstellar', NULL, 2014, 'Christopher Nolan', 169,
     'Des explorateurs franchissent un trou de ver pour sauver l''humanité.',
     'numerique', 'MKV', '/media/films/interstellar.mkv', 9, TRUE, 1);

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
    ('Interstellar', 'Science-fiction'), ('Interstellar', 'Drame')
) AS v (titre, genre)
JOIN films  f ON f.titre = v.titre
JOIN genres g ON g.nom   = v.genre;

-- Un prêt rendu et un prêt en cours.
INSERT INTO prets (film_id, emprunteur, date_pret, date_retour_prevue, date_retour)
SELECT id, 'Camille', CURRENT_DATE - 40, CURRENT_DATE - 26, CURRENT_DATE - 30
FROM films WHERE titre = 'Blade Runner';

INSERT INTO prets (film_id, emprunteur, date_pret, date_retour_prevue, commentaire)
SELECT id, 'Karim', CURRENT_DATE - 5, CURRENT_DATE + 9, 'Prêté avec le boîtier collector'
FROM films WHERE titre = 'Mad Max: Fury Road';
