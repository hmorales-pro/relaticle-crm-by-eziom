# Outillage Eziom

Tout ce qu'il faut pour déployer, sauvegarder, mettre à jour et personnaliser une instance CRM par client,
sur OVH avec Dokploy. Le CRM est un fork de [Relaticle](https://github.com/relaticle/relaticle) (AGPL-3.0).

Règle de ce dossier : **aucun fichier du cœur de Relaticle n'est modifié**. Tout l'outillage vit ici, dans
`eziom/`, plus un workflow GitHub (`.github/workflows/eziom-image.yml`). La liste est tenue à jour dans
[FICHIERS-MODIFIES.md](FICHIERS-MODIFIES.md).

## Branches

| Branche | Contenu |
|---|---|
| `upstream` | Relaticle tel quel, avancé uniquement en avance rapide sur une étiquette amont |
| `eziom` | `upstream` + ce dossier. Les versions publiées sont étiquetées `vX.Y.Z-eziom.N` |

## Arborescence

| Chemin | Rôle |
|---|---|
| `dokploy/docker-compose.yml` | compose d'une instance client : app, worker, worker-chat, scheduler, db, redis, sauvegarde |
| `docker/` | couche d'image Eziom (provisioning au démarrage), au-dessus du `Dockerfile` amont non modifié |
| `provisioning/provision.php` | provisioning idempotent : administrateur, espace de travail, gabarit, jetons |
| `gabarits/` | configurations de départ : `standard` (pipeline PME, SIREN), `devis-jalons` (attributs Espace client) |
| `sauvegarde/` | image de sauvegarde : pg_dump + restic chiffré vers OVH Object Storage, restauration |
| `scripts/` | création d'instance, construction d'image, test de fumée, import CSV, mise à jour amont |
| `donnees-test/` | client fictif (5 entreprises, 6 personnes, 5 opportunités) |
| `tests/` | banc d'essai local (`instance-locale.sh`) et tests E2E Playwright |
| `docs/` | procédures et documents commerciaux |

## Documents

- [Créer une instance client](docs/nouvelle-instance.md) (objectif : en ligne en moins d'une heure)
- [Runbook d'exploitation](docs/runbook.md) : surveillance, sauvegardes, restauration, incidents
- [Mises à jour et retour arrière](docs/mise-a-jour.md)
- [Guide d'onboarding client](docs/onboarding-client.md) (à remettre au client)
- [Fiche de l'offre](docs/offre.md)
- [Licence et marque](docs/licence-et-marque.md)
- [Recette du 16 décembre 2026](docs/recette-2026-12-16.md) : v3.17.1, ce qui a été testé, avec les résultats
- [Recette du 3 décembre 2026](docs/recette-2026-12-03.md) : v3.14.1, version précédente

## Démarrage rapide en local

```bash
# 1. Construire l'image (amont + couche Eziom)
EZIOM_AUTORISER_SALE=1 eziom/scripts/construire-image.sh dev
docker tag ghcr.io/hmorales-pro/relaticle-crm-by-eziom:dev eziom-crm:local
docker build -t eziom-sauvegarde:test eziom/sauvegarde

# 2. Démarrer une instance complète (secrets de test générés dans eziom/tests/.local/)
eziom/tests/instance-locale.sh up      # http://localhost:8080, admin@exemple.fr / MotDePasseDeTest-2026

# 3. Jeton temporaire, import du client fictif, test de fumée
docker exec eziom-test-app-1 php eziom/provisioning/provision.php --jeton-temporaire
RELATICLE_URL=http://localhost:8080 RELATICLE_TOKEN=<jeton> python3 eziom/scripts/importer-csv.py eziom/donnees-test
eziom/scripts/test-fumee.sh http://localhost:8080 <jeton>

# 4. Tests E2E
cd eziom/tests/e2e && npm install && E2E_JETON=<jeton> npm test
```

Le service de connecteurs propre aux clients (exemple : opportunité gagnée vers l'Espace client) vit dans
le dépôt privé `hmorales-pro/eziom-connectors` et ne parle au CRM que par l'API REST.
