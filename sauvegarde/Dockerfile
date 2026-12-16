# Image de sauvegarde Eziom : pg_dump (même version majeure que la base) + restic (chiffrement AES-256,
# déduplication, rétention) vers un stockage objet S3 compatible (OVH Object Storage, bucket distinct).
# Reconstruite le 2026-12-16 : redater chaque trimestre pour reprendre les correctifs (docs/mise-a-jour.md §4).
FROM postgres:17-alpine
RUN apk add --no-cache restic tzdata curl tini
ENV TZ=Europe/Paris
COPY --chmod=755 sauvegarder.sh /usr/local/bin/sauvegarder
COPY --chmod=755 restaurer.sh /usr/local/bin/restaurer
COPY --chmod=755 sante.sh /usr/local/bin/sante
COPY --chmod=755 demarrer.sh /usr/local/bin/demarrer
ENTRYPOINT ["/sbin/tini", "--"]
CMD ["/usr/local/bin/demarrer"]
