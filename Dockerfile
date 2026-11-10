# Tiers stockage : PostgreSQL avec le schéma et les données de la vidéothèque.
FROM postgres:16-alpine

# Les scripts de ce dossier sont exécutés, par ordre alphabétique,
# uniquement lors de la première initialisation du volume de données.
COPY init/ /docker-entrypoint-initdb.d/

HEALTHCHECK --interval=5s --timeout=3s --retries=10 \
    CMD pg_isready -U "$POSTGRES_USER" -d "$POSTGRES_DB" || exit 1
