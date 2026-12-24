# syntax=docker/dockerfile:1
# Couche Eziom au-dessus de l'image officielle de Relaticle, prise telle quelle.
# Construite par scripts/construire-image.sh ; changer de version : voir docs/mise-a-jour.md.
# Version et digest épinglés : une image republiée sous la même étiquette ne passe pas sans nous.
FROM ghcr.io/relaticle/relaticle:3.17.1@sha256:56322f601efe3466b87dd650998ee7c02fb0462fe741cfb2610951df9e6a944d

ARG EZIOM_VERSION=dev
ARG EZIOM_COMMIT=inconnu
ARG EZIOM_CREE=
ARG EZIOM_SOURCE=https://github.com/hmorales-pro/relaticle-crm-by-eziom
ARG RELATICLE_BASE=
ARG RELATICLE_DIGEST=

# Remplace les étiquettes héritées de Relaticle et de ServerSideUp, qui décriraient leur image et non la nôtre.
LABEL org.opencontainers.image.title="CRM Eziom (basé sur Relaticle)" \
      org.opencontainers.image.description="Image officielle de Relaticle, CRM open source, et couche Eziom. Non affilié à Relaticle, Inc." \
      org.opencontainers.image.source="${EZIOM_SOURCE}" \
      org.opencontainers.image.url="${EZIOM_SOURCE}" \
      org.opencontainers.image.documentation="${EZIOM_SOURCE}/tree/main/docs" \
      org.opencontainers.image.vendor="Eziom" \
      org.opencontainers.image.authors="Eziom" \
      org.opencontainers.image.revision="${EZIOM_COMMIT}" \
      org.opencontainers.image.version="${EZIOM_VERSION}" \
      org.opencontainers.image.created="${EZIOM_CREE}" \
      org.opencontainers.image.licenses="AGPL-3.0-only" \
      org.opencontainers.image.base.name="${RELATICLE_BASE}" \
      org.opencontainers.image.base.digest="${RELATICLE_DIGEST}"

USER root
COPY --chown=www-data:www-data provisioning /var/www/html/eziom/provisioning
COPY --chown=www-data:www-data gabarits /var/www/html/eziom/gabarits
COPY --chmod=755 docker/entrypoint.d/55-eziom-cles-passport.sh /etc/entrypoint.d/55-eziom-cles-passport.sh
COPY --chmod=755 docker/entrypoint.d/60-eziom-provision.sh /etc/entrypoint.d/60-eziom-provision.sh
USER www-data

ENV EZIOM_VERSION=${EZIOM_VERSION}
