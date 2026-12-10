#!/bin/sh
# Commande « migrer » de l'image : met la base au niveau de ce dépôt, sans rien
# effacer (schéma, droits du compte de l'API, démonstration). Voir migrer.js.
#
# Lancée par le service « migration » de docker compose à chaque démarrage,
# après la base et avant l'API.
set -eu

# mongosh écrit un petit fichier de configuration dans le dossier personnel :
# il va en mémoire, le système de fichiers du conteneur étant en lecture seule.
export HOME=/tmp
exec mongosh --nodb --quiet --norc /opt/videotheque/scripts/migrer.js
