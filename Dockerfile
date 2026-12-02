# Tiers stockage : PostgreSQL avec le schéma, les rôles et les données de démonstration.
FROM postgres:16-alpine

# Les scripts de ce dossier sont exécutés, par ordre alphabétique,
# uniquement lors de la première initialisation du volume de données :
#   01_schema.sql  tables, contraintes, index
#   02_roles.sh    compte à droits restreints pour l'API (API_DB_PASSWORD)
#   03_demo.sh     données de démonstration si DONNEES_DEMO=1
COPY init/ /docker-entrypoint-initdb.d/
COPY demo/ /demo/
# Mise à niveau d'une base déjà créée : la commande « migrer » applique les
# fichiers de /migrations et complète la démonstration (service « migration »).
COPY migrations/ /migrations/
COPY scripts/migrer.sh /usr/local/bin/migrer
RUN chmod 755 /docker-entrypoint-initdb.d/*.sh /usr/local/bin/migrer

# Contrôle en TCP : pendant l'initialisation, le serveur temporaire n'écoute
# que sur son socket local, la base n'est donc déclarée prête qu'une fois
# les scripts d'initialisation terminés.
HEALTHCHECK --interval=5s --timeout=3s --retries=12 \
    CMD pg_isready -h 127.0.0.1 -U "$POSTGRES_USER" -d "$POSTGRES_DB" || exit 1
