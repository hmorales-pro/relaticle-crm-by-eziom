# Mises à jour et retour arrière

## 1. Suivre Relaticle (fork)

```bash
eziom/scripts/maj-amont.sh v3.15.0
```

Le script avance `upstream` jusqu'à l'étiquette (avance rapide seulement), fusionne dans `eziom`, puis affiche :
- les fichiers du cœur modifiés par Eziom (liste vide attendue, voir `FICHIERS-MODIFIES.md`) ;
- les migrations ajoutées par la version (point d'attention pour le retour arrière, voir plus bas).

Lire le journal des modifications amont, puis tester en local :

```bash
EZIOM_AUTORISER_SALE=0 eziom/scripts/construire-image.sh v3.15.0-eziom.1
# dans eziom/tests/.local/test.env : EZIOM_IMAGE et EZIOM_VERSION de cette image
eziom/tests/instance-locale.sh up
eziom/scripts/test-fumee.sh http://localhost:8080 <jeton>
cd eziom/tests/e2e && E2E_JETON=<jeton> npm test
```

Si tout passe : `git push origin upstream eziom`, puis `git tag v3.15.0-eziom.1 && git push origin v3.15.0-eziom.1`.
Le workflow `Eziom image` publie `ghcr.io/hmorales-pro/relaticle-crm-by-eziom:v3.15.0-eziom.1`.
Une modification Eziom sans changement amont incrémente seulement le suffixe : `v3.15.0-eziom.2`.

## 2. Déployer une version chez un client

1. Sauvegarde juste avant : `docker exec <sauvegarde> sh -c '. /var/lib/sauvegarde/env; sauvegarder'`.
   Noter l'identifiant de l'instantané (`restaurer --lister`).
2. Dokploy > projet > Compose > Environment : `EZIOM_VERSION=v3.15.0-eziom.1`. **Deploy**.
3. Les migrations tournent au démarrage du seul service `app` ; les workers attendent qu'il soit sain.
4. `eziom/scripts/test-fumee.sh https://crm.client.fr <jeton temporaire>`.

Coupure observée : environ 30 secondes, le temps de recréer les conteneurs.

## 3. Retour arrière (moins de 10 minutes)

Cas courant, version sans migration ou avec migrations additives :

1. Dokploy : remettre l'ancienne valeur de `EZIOM_VERSION`. **Deploy**.
2. Test de fumée.

Mesuré le 3 décembre 2026 : retour en 32 secondes, aucune donnée perdue, y compris une fiche créée
pendant que la nouvelle version tournait.

Si la version retirée contenait une migration **non compatible** avec l'ancienne version (colonne supprimée ou
renommée, signalé par `maj-amont.sh` et le journal amont), l'ancienne image peut échouer. Il faut alors
restaurer la sauvegarde prise à l'étape 2.1 (procédure dans le runbook) : les saisies faites depuis la mise
à jour sont perdues. Prévenir le client avant ce choix.

## 4. Mettre à jour l'image de sauvegarde ou le service de connecteurs

- Sauvegarde : étiquette `sauvegarde-vX.Y.Z`, puis `EZIOM_BACKUP_VERSION` dans Dokploy.
- Connecteurs : dépôt `eziom-connectors`, `CONNECTEURS_VERSION` dans le service Compose des connecteurs.
