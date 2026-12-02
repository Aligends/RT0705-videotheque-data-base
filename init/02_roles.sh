#!/bin/sh
# Crée le compte PostgreSQL utilisé par l'API, avec le moins de droits possible.
#
# Le compte POSTGRES_USER (propriétaire, super-utilisateur) ne sert qu'à
# l'initialisation, aux sauvegardes et à l'administration. L'API se connecte
# avec « videotheque_api », qui ne peut ni créer, ni modifier, ni supprimer
# de table, et ne peut qu'ajouter et lire des lignes dans le journal d'audit.
set -eu

: "${API_DB_PASSWORD:?La variable API_DB_PASSWORD doit être définie}"

psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" \
     -v base="$POSTGRES_DB" -v mdp="$API_DB_PASSWORD" <<'SQL'
CREATE ROLE videotheque_api LOGIN PASSWORD :'mdp'
    NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION CONNECTION LIMIT 30;

-- Seuls les comptes explicitement autorisés peuvent se connecter aux bases.
REVOKE ALL ON DATABASE :"base" FROM PUBLIC;
REVOKE CONNECT ON DATABASE postgres FROM PUBLIC;
GRANT CONNECT ON DATABASE :"base" TO videotheque_api;

REVOKE CREATE ON SCHEMA public FROM PUBLIC;
GRANT USAGE ON SCHEMA public TO videotheque_api;

GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO videotheque_api;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO videotheque_api;

-- Journal d'audit en ajout seul : une API compromise ne peut pas effacer ses traces.
REVOKE UPDATE, DELETE ON journal FROM videotheque_api;
-- Le suivi des migrations ne regarde que le compte propriétaire.
REVOKE ALL ON migrations FROM videotheque_api;

-- Garde-fous contre les requêtes ou transactions qui s'éternisent.
ALTER ROLE videotheque_api SET statement_timeout = '5s';
ALTER ROLE videotheque_api SET idle_in_transaction_session_timeout = '30s';
SQL
