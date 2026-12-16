# Mises à jour et retour arrière

## 1. Passer à une nouvelle version de Relaticle (quand Eziom le décide)

Rien ne change sans nous : l'image part de la version de Relaticle épinglée dans `docker/Dockerfile`, avec
son digest. Dependabot ouvre une PR quand Relaticle publie une version : c'est une alerte, on la fusionne
quand on veut, ou on fait le changement à la main.

**Sans ligne de commande** : lire la PR Dependabot (étape 1 ci-dessous), la fusionner dans GitHub. L'image
est publiée toute seule (voir plus bas), puis on la teste sur une instance Dokploy de test avant de la
déployer chez les clients (section 2). Les étapes 2 à 4 servent à tester **avant** de fusionner.

1. Lire les notes de version et les migrations ajoutées :
   `https://github.com/relaticle/relaticle/compare/v3.17.1...v3.18.0` (dossier `database/migrations`). Une
   migration qui renomme ou supprime une colonne interdit le retour arrière par image (voir section 3).
   Un changement de l'API REST touche aussi `scripts/importer-csv.py`, les E2E et `eziom-connectors`.
2. Relever le digest de la nouvelle image :
   ```bash
   docker buildx imagetools inspect ghcr.io/relaticle/relaticle:3.18.0 | grep '^Digest'
   ```
3. Dans `docker/Dockerfile`, remplacer la ligne `FROM` par `ghcr.io/relaticle/relaticle:3.18.0@sha256:<digest>`.
4. Tester en local (Docker, Node 20 ou plus) :

```bash
EZIOM_AUTORISER_SALE=1 scripts/construire-image.sh v3.18.0-eziom.1
```

```bash
docker build -t eziom-sauvegarde:test sauvegarde
```

```bash
tests/instance-locale.sh up   # crée tests/.local/test.env au premier lancement
```

Dans `tests/.local/test.env`, mettre `EZIOM_IMAGE=ghcr.io/hmorales-pro/relaticle-crm-by-eziom` et
`EZIOM_VERSION=v3.18.0-eziom.1`, puis relancer `tests/instance-locale.sh up`. Jeton d'API valable une heure :

```bash
tests/instance-locale.sh compose exec app php eziom/provisioning/provision.php --jeton-temporaire
```

```bash
scripts/test-fumee.sh http://localhost:8080 <jeton>
```

```bash
cd tests/e2e && npm install && npx playwright install chromium && E2E_JETON=<jeton> npm test
```

### Publication : automatique

À chaque poussée ou fusion sur `main` qui touche la couche (`docker/`, `provisioning/`, `gabarits/`) ou
l'image de sauvegarde (`sauvegarde/`), le workflow `Publication automatique` calcule la version suivante
(`scripts/prochaine-version.sh`), publie l'image sur GHCR, puis pose l'étiquette. Le résumé de l'exécution,
onglet **Actions** de GitHub, donne la version publiée. Une modification de la doc seule ne publie rien.

- Nouvelle version de Relaticle : le suffixe repart à 1, `v3.18.0-eziom.1`.
- Modification Eziom seule : suffixe suivant, `v3.18.0-eziom.2`.
- Sauvegarde : correctif suivant, `sauvegarde-v1.0.1`. Une version majeure se pose à la main
  (étiquette `sauvegarde-v2.0.0`, publiée par le workflow `Eziom image`).

Publier ne déploie rien : chaque client change de version dans Dokploy (section 2). Une version publiée
n'est jamais remplacée ; une image ratée se corrige par la version suivante. Le bouton **Run workflow**
(Actions > Publication automatique) relance une publication qui aurait échoué.

Si un jour un correctif du cœur de Relaticle est indispensable avant sa publication : le proposer à Relaticle,
et en attendant construire une image depuis leurs sources à l'étiquette voulue, correctif appliqué, dans un
dépôt public (AGPL). Ce cas ne s'est pas encore présenté.

## 2. Déployer une version chez un client

1. Sauvegarde juste avant : `docker exec <sauvegarde> sh -c '. /var/lib/sauvegarde/env; sauvegarder'`.
   Noter l'identifiant de l'instantané (`restaurer --lister`).
2. Dokploy > projet > Compose > Environment : `EZIOM_VERSION=v3.18.0-eziom.1`. **Deploy**.
3. Les migrations tournent au démarrage du seul service `app` ; les workers attendent qu'il soit sain.
4. `scripts/test-fumee.sh https://crm.client.fr <jeton temporaire>`.

Coupure observée : environ 30 secondes, le temps de recréer les conteneurs.

## 3. Retour arrière (moins de 10 minutes)

Cas courant, version sans migration ou avec migrations additives :

1. Dokploy : remettre l'ancienne valeur de `EZIOM_VERSION`. **Deploy**.
2. Test de fumée.

Mesuré le 3 décembre 2026 : retour en 32 secondes, aucune donnée perdue, y compris une fiche créée
pendant que la nouvelle version tournait.

Si la version retirée contenait une migration **non compatible** avec l'ancienne version (colonne supprimée ou
renommée, visible dans la comparaison de l'étape 1.1), l'ancienne image peut échouer. Il faut alors
restaurer la sauvegarde prise à l'étape 2.1 (procédure dans le runbook) : les saisies faites depuis la mise
à jour sont perdues. Prévenir le client avant ce choix.

### Cas particulier : passage de v3.14.x à v3.17.x

Ce passage n'a pas de retour arrière par image. Trois migrations transforment la base :

- `2026_09_15_000000_rename_custom_fields_to_custom_attributes` renomme les tables, colonnes et index
  `custom_field*` en `custom_attribute*`, ainsi que les identifiants enregistrés dans les vues ;
- `2026_11_01_000003_convert_record_fields_to_relationships` convertit les champs « fiche » en liens ;
- `2026_11_01_000004_convert_seeded_status_fields_to_status_type` passe l'étape des opportunités en type
  `status`, dont chaque option porte une catégorie (pas commencé, commencé, terminé, annulé).

L'API change aussi : `custom_fields` devient `custom_attributes` (l'ancienne clé est refusée avec un 422) et
la route `custom-fields` devient `custom-attributes`. Conséquences :

1. Avant de déployer, mettre l'image de sauvegarde à une version qui contient la restauration par base
   recréée (`EZIOM_BACKUP_VERSION=1.0.0` ou plus, publiée par l'étiquette `sauvegarde-v1.0.0`) : l'ancien `pg_restore --clean` échoue sur le schéma v3.17.
2. Déployer le service de connecteurs v1.0.0 ou plus **dans la même fenêtre** : aucune version des
   connecteurs ne parle les deux API.
3. Le seul retour arrière est la restauration de la sauvegarde prise à l'étape 2.1. Prévenir le client
   que les saisies faites depuis la mise à jour seraient perdues.
4. Une instance déjà provisionnée garde les catégories posées par la migration. Les étapes françaises
   du gabarit (Nouveau, Qualifié, Devis envoyé) n'en reçoivent pas : les régler une fois sur l'attribut
   **Étape**, page **Attributs personnalisés** des paramètres de l'espace. Les instances créées en v3.17 les reçoivent du gabarit.

## 4. Mettre à jour l'image de sauvegarde ou le service de connecteurs

- Sauvegarde : publiée automatiquement à chaque modification de `sauvegarde/` sur `main` (section 1), puis
  `EZIOM_BACKUP_VERSION=X.Y.Z` dans Dokploy (ou `X` pour suivre la version majeure ; jamais le préfixe
  `sauvegarde-v`).
- Connecteurs : dépôt `eziom-connectors`, publiés automatiquement à chaque modification du code sur `main`
  (version de correctif suivante, `v1.0.1`), puis `CONNECTEURS_VERSION` dans le service Compose des connecteurs.
- `postgres:17-alpine` est une étiquette flottante : une fois par trimestre, mettre à jour la date de
  `sauvegarde/Dockerfile` (ligne `# Reconstruite le …`) depuis GitHub. La publication automatique sort le
  correctif suivant, avec les correctifs de PostgreSQL et d'Alpine.

## 5. Bascule unique : du fork à la couche (décembre 2026)

Jusqu'à v3.17.1, ce dépôt était une copie de Relaticle (branches `upstream` et `eziom`, dossier `eziom/`).
Depuis, `main` ne contient que la couche Eziom, et l'image part de l'image officielle. À faire une fois :

1. GitHub > Settings > General : branche par défaut `main`.
2. Fermer les PR Dependabot `composer` et `npm_and_yarn` héritées du fork : elles visent le code de
   Relaticle, qui n'est plus ici.
3. Dokploy, pour chaque projet : Compose > branche `main`, chemin `dokploy/docker-compose.yml` (avant :
   `eziom/dokploy/docker-compose.yml` sur `eziom`). Le contenu du compose ne change pas.
4. Premières versions : publiées par le workflow `Publication automatique` à l'arrivée de ce workflow sur
   `main` (`v3.17.1-eziom.1` et `sauvegarde-v1.0.0`). Ne jamais pousser d'étiquette depuis un clone de
   l'ancien fork : il contient les étiquettes de Relaticle et d'anciennes étiquettes posées sur `eziom`.
   GitHub > Packages : rendre publics `relaticle-crm-by-eziom` et `eziom-sauvegarde` (Package settings >
   Change visibility), ou donner à Dokploy un jeton `read:packages`.
5. Après accord : supprimer les branches `upstream`, `eziom`, `claude/eziom-outillage` et les deux branches
   `dependabot/…` héritées. L'historique de la couche est conservé sur `main`.
