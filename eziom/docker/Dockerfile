# syntax=docker/dockerfile:1
# Couche Eziom au-dessus de l'image construite par le Dockerfile amont (non modifié).
# Construite par eziom/scripts/construire-image.sh ; voir eziom/docs/mise-a-jour.md.
ARG BASE_IMAGE=relaticle-base:local
FROM ${BASE_IMAGE}

ARG EZIOM_VERSION=dev
ARG EZIOM_SOURCE=https://github.com/hmorales-pro/relaticle-crm-by-eziom

LABEL org.opencontainers.image.title="CRM Eziom (basé sur Relaticle)"
LABEL org.opencontainers.image.description="Fork Eziom de Relaticle, CRM open source. Non affilié à Relaticle, Inc."
LABEL org.opencontainers.image.source="${EZIOM_SOURCE}"
LABEL org.opencontainers.image.version="${EZIOM_VERSION}"
LABEL org.opencontainers.image.licenses="AGPL-3.0-only"

USER root
# Recopie l'outillage Eziom : l'image de base a pu être construite depuis un autre commit.
COPY --chown=www-data:www-data eziom/provisioning /var/www/html/eziom/provisioning
COPY --chown=www-data:www-data eziom/gabarits /var/www/html/eziom/gabarits
COPY --chmod=755 eziom/docker/entrypoint.d/60-eziom-provision.sh /etc/entrypoint.d/60-eziom-provision.sh
USER www-data

ENV EZIOM_VERSION=${EZIOM_VERSION}
