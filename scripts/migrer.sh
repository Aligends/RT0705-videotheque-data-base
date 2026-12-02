#!/bin/sh
# Met une base existante au niveau de ce dépôt, sans rien effacer.
#
# Lancé par le service « migration » de docker compose à chaque démarrage, après
# la base et avant l'API, avec le compte propriétaire de la base :
#   1. applique, dans l'ordre, chaque fichier de /migrations pas encore appliqué ;
#   2. si DONNEES_DEMO=1, rejoue les données de démonstration quand leur version
#      a changé : les films, avis et prêts manquants sont ajoutés, sans doublon
#      et sans écraser une valeur modifiée à la main.
# La table « migrations » garde la trace de ce qui a été appliqué.
set -eu

export PGHOST="${PGHOST:-db}" PGDATABASE="$POSTGRES_DB" PGUSER="$POSTGRES_USER" PGPASSWORD="$POSTGRES_PASSWORD"
export PGOPTIONS="-c client_min_messages=warning"   # pas d'avis « existe déjà » dans le journal

# Au premier lancement, la base peut encore être en cours d'initialisation.
essais=0
until pg_isready -q; do
    essais=$((essais + 1))
    [ "$essais" -lt 60 ] || { echo "La base ne répond pas." >&2; exit 1; }
    sleep 1
done

psql -v ON_ERROR_STOP=1 -q -c "CREATE TABLE IF NOT EXISTS migrations (
    nom          VARCHAR(100) PRIMARY KEY,
    appliquee_le TIMESTAMPTZ  NOT NULL DEFAULT now())"

# appliquer <nom> <fichier> : applique le fichier une seule fois, en une transaction.
# Les commandes passent par l'entrée standard : psql n'y remplace :'nom' qu'ainsi.
appliquer() {
    deja=$(psql -tA -v nom="$1" <<'SQL'
SELECT 1 FROM migrations WHERE nom = :'nom';
SQL
)
    if [ -z "$deja" ]; then
        psql -v ON_ERROR_STOP=1 -q -v nom="$1" -v fichier="$2" <<'SQL'
BEGIN;
\i :fichier
INSERT INTO migrations (nom) VALUES (:'nom');
COMMIT;
SQL
        echo "Appliqué : $1"
    fi
}

for fichier in /migrations/*.sql; do
    appliquer "$(basename "$fichier" .sql)" "$fichier"
done

if [ "${DONNEES_DEMO:-0}" = "1" ]; then
    appliquer "demo-$(sha256sum /demo/donnees_demo.sql | cut -c1-12)" /demo/donnees_demo.sql
fi
echo "Base à jour."
