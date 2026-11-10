# Tiers stockage : PostgreSQL avec le schéma, les rôles et les données de démonstration.
FROM postgres:16-alpine

# Les scripts de ce dossier sont exécutés, par ordre alphabétique,
# uniquement lors de la première initialisation du volume de données :
#   01_schema.sql  tables, contraintes, index
#   02_roles.sh    compte à droits restreints pour l'API (API_DB_PASSWORD)
#   03_demo.sh     données de démonstration si DONNEES_DEMO=1
COPY init/ /docker-entrypoint-initdb.d/
COPY demo/ /demo/
RUN chmod 755 /docker-entrypoint-initdb.d/*.sh

HEALTHCHECK --interval=5s --timeout=3s --retries=12 \
    CMD pg_isready -U "$POSTGRES_USER" -d "$POSTGRES_DB" || exit 1
