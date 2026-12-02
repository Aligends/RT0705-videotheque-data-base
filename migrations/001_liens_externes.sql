-- Migration 001 (décembre 2026) : liens externes des films.
-- Ajoute la bande-annonce et l'article Wikipédia à côté de l'affiche.
-- Sans effet sur une base créée avec le schéma actuel, qui a déjà ces colonnes.
ALTER TABLE films ADD COLUMN IF NOT EXISTS bande_annonce_url VARCHAR(500)
    CHECK (bande_annonce_url LIKE 'https://%');
ALTER TABLE films ADD COLUMN IF NOT EXISTS wikipedia_url VARCHAR(500)
    CHECK (wikipedia_url ~ '^https://[a-z0-9.-]+\.wikipedia\.org/');
