# CRM Eziom

Tout ce qu'il faut pour déployer, sauvegarder, mettre à jour et personnaliser une instance CRM par client,
sur OVH avec Dokploy. Le CRM est [Relaticle](https://github.com/relaticle/relaticle) (AGPL-3.0), basé sur
Relaticle, non affilié à Relaticle, Inc.

Ce dépôt ne contient pas Relaticle. L'image d'une instance part de **l'image officielle de Relaticle, prise
telle quelle** (`ghcr.io/relaticle/relaticle`, version et digest épinglés dans `docker/Dockerfile`), et y ajoute
la couche Eziom : provisioning au démarrage et gabarits. Changer de version de Relaticle est une décision
d'Eziom, prise quand elle le veut : voir [mises à jour](docs/mise-a-jour.md).

Les versions publiées sont étiquetées `vX.Y.Z-eziom.N` (X.Y.Z : version de Relaticle, N : version de la couche).
Elles sont publiées automatiquement à chaque modification de la couche sur `main` (docs/mise-a-jour.md).

## Arborescence

| Chemin | Rôle |
|---|---|
| `dokploy/docker-compose.yml` | compose d'une instance client : app, worker, worker-chat, scheduler, db, redis, sauvegarde |
| `docker/` | couche d'image Eziom (provisioning au démarrage), au-dessus de l'image officielle de Relaticle |
| `provisioning/provision.php` | provisioning idempotent : administrateur, espace de travail, gabarit, jetons |
| `gabarits/` | configurations de départ : `standard` (pipeline PME, SIREN), `devis-jalons` (attributs Espace client) |
| `sauvegarde/` | image de sauvegarde : pg_dump + restic chiffré vers OVH Object Storage, restauration |
| `scripts/` | création d'instance, construction d'image, test de fumée, import CSV |
| `donnees-test/` | client fictif (5 entreprises, 6 personnes, 5 opportunités) |
| `tests/` | banc d'essai local (`instance-locale.sh`) et tests E2E Playwright |
| `docs/` | procédures et documents commerciaux |

## Documents

- [Créer une instance client](docs/nouvelle-instance.md) (objectif : en ligne en moins d'une heure), par import Dokploy sans secret à manipuler
- [Runbook d'exploitation](docs/runbook.md) : surveillance, sauvegardes, restauration, incidents
- [Mises à jour et retour arrière](docs/mise-a-jour.md)
- [Guide d'onboarding client](docs/onboarding-client.md) (à remettre au client)
- [Fiche de l'offre](docs/offre.md)
- [Licence et marque](docs/licence-et-marque.md)
- [Recette du 16 décembre 2026](docs/recette-2026-12-16.md) : v3.17.1, ce qui a été testé, avec les résultats
- [Recette du 3 décembre 2026](docs/recette-2026-12-03.md) : v3.14.1, version précédente

## Démarrage rapide en local

```bash
# 1. Construire l'image (image officielle de Relaticle + couche Eziom)
EZIOM_AUTORISER_SALE=1 scripts/construire-image.sh dev
docker tag ghcr.io/hmorales-pro/relaticle-crm-by-eziom:dev eziom-crm:local
docker build -t eziom-sauvegarde:test sauvegarde

# 2. Démarrer une instance complète (secrets de test générés dans tests/.local/)
tests/instance-locale.sh up      # http://localhost:8080, admin@exemple.fr / MotDePasseDeTest-2026

# 3. Jeton temporaire, import du client fictif, test de fumée
docker exec eziom-test-app-1 php eziom/provisioning/provision.php --jeton-temporaire
RELATICLE_URL=http://localhost:8080 RELATICLE_TOKEN=<jeton> python3 scripts/importer-csv.py donnees-test
scripts/test-fumee.sh http://localhost:8080 <jeton>

# 4. Tests E2E
cd tests/e2e && npm install && npx playwright install chromium && E2E_JETON=<jeton> npm test
```

Le service de connecteurs propre aux clients (exemple : opportunité gagnée vers l'Espace client) vit dans
le dépôt privé `hmorales-pro/eziom-connectors` et ne parle au CRM que par l'API REST.
