#!/bin/sh
# Charge le jeu de données de démonstration, uniquement si DONNEES_DEMO=1.
# Ces données ne contiennent aucun compte utilisable : l'administrateur est
# créé par l'API à partir de ADMIN_EMAIL et ADMIN_MOT_DE_PASSE.
set -eu

if [ "${DONNEES_DEMO:-0}" = "1" ]; then
    psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" \
         -f /demo/donnees_demo.sql
    # Même nom que dans migrer.sh : le service « migration » ne les rejouera pas.
    psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" \
         -c "INSERT INTO migrations (nom) VALUES ('demo-$(sha256sum /demo/donnees_demo.sql | cut -c1-12)')"
    echo "Données de démonstration chargées."
else
    echo "DONNEES_DEMO différent de 1 : la base démarre vide."
fi
