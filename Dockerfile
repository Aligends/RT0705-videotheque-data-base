# Tiers stockage : MongoDB, base de documents BSON, avec le schéma de chaque
# collection, le compte à droits restreints de l'API et la démonstration.
FROM mongo:8.0

# Description des collections (validateur JSON Schema, index, droits de l'API),
# données de démonstration et commande « migrer » qui les applique.
COPY schema/ /opt/videotheque/schema/
COPY demo/ /opt/videotheque/demo/
COPY scripts/migrer.js scripts/demo.js /opt/videotheque/scripts/
COPY scripts/migrer.sh /usr/local/bin/migrer
COPY mongosh.conf /etc/mongosh.conf
RUN chmod 755 /usr/local/bin/migrer

# Cache de données limité à 256 Mo : le conteneur est plafonné à 512 Mo.
# --noscripting : le serveur n'exécute aucun JavaScript ($where, $function,
# $accumulator, mapReduce). Les migrations tournent dans mongosh, côté client.
CMD ["mongod", "--wiredTigerCacheSizeGB", "0.25", "--noscripting"]

# Contrôle sur l'adresse réseau du conteneur : pendant la première
# initialisation, le serveur temporaire n'écoute que sur 127.0.0.1, la base
# n'est donc déclarée prête qu'une fois le compte d'administration créé.
HEALTHCHECK --interval=5s --timeout=3s --retries=24 \
    CMD bash -c 'exec 3<>"/dev/tcp/$(hostname)/27017"' || exit 1
