#!/bin/sh
# Charge le jeu de données de démonstration, uniquement si DONNEES_DEMO=1.
# Ces données ne contiennent aucun compte utilisable : l'administrateur est
# créé par l'API à partir de ADMIN_EMAIL et ADMIN_MOT_DE_PASSE.
set -eu

if [ "${DONNEES_DEMO:-0}" = "1" ]; then
    psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" \
         -f /demo/donnees_demo.sql
    echo "Données de démonstration chargées."
else
    echo "DONNEES_DEMO différent de 1 : la base démarre vide."
fi
