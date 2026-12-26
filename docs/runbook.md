# Runbook d'exploitation

Une instance = un projet Dokploy = un client. Services : `app`, `worker`, `worker-chat`, `scheduler`, `db`,
`redis`, `sauvegarde` (+ `connecteurs` et `connecteurs-planificateur` si le client a des connecteurs).

## Surveillance quotidienne

| Contrôle | Comment | Attendu |
|---|---|---|
| Santé des services | Dokploy, onglet Monitoring/Logs | tous `healthy` |
| Disponibilité | sonde externe (Uptime Kuma, OVH) sur `https://crm.client.fr/up` | HTTP 200 |
| Sauvegarde | service `sauvegarde` `healthy` (il devient `unhealthy` après 26 h sans sauvegarde réussie) ; `BACKUP_ALERTE_URL` reçoit les échecs | instantanés `base` et `fichiers` du jour |
| Connecteurs | journaux `connecteurs-planificateur` | pas de ligne `error` |

Ce que les contrôles couvrent : `app` vérifie `/up` **et** la base (le `/up` de Relaticle ne teste ni la base
ni Redis) ; `worker` et `worker-chat` vérifient qu'un `queue:work` tourne ; `scheduler` utilise le contrôle
de l'image.

## Sauvegardes

- Quand : chaque jour à `BACKUP_HEURE` (03:15, heure de Paris par défaut).
- Quoi : la base (`pg_dump` format custom, vérifié par `pg_restore --list` avant envoi) et le volume des
  fichiers envoyés (`storage/app`). Redis n'est pas sauvegardé : il ne contient que cache, sessions et files.
- Où : dépôt restic chiffré (AES-256) sur OVH Object Storage, région GRA, dans un projet distinct du serveur.
- Rétention proposée : 14 quotidiennes, 8 hebdomadaires, 12 mensuelles (`BACKUP_RETENTION`).
- Contrôle : `restic check` sur 5 % des données chaque jour, structure complète le dimanche.
- Sauvegarde à la demande : `docker exec <sauvegarde> sh -c '. /var/lib/sauvegarde/env; sauvegarder'`.
- Lister : `docker exec <sauvegarde> sh -c '. /var/lib/sauvegarde/env; restaurer --lister'`.

Le mot de passe restic de chaque client est dans le coffre-fort Eziom. **Sans lui, aucune restauration.**

## Restauration (action destructrice : accord écrit du client avant)

Testée le 3 décembre 2026 : suppression des volumes base et fichiers, restauration complète en 37 secondes,
comptages identiques, fichiers retrouvés, application et jetons d'API fonctionnels.

1. Arrêter ce qui écrit : Dokploy > arrêter `app`, `worker`, `worker-chat`, `scheduler` (garder `db`).
   En ligne de commande : `docker compose -p <projet> stop app worker worker-chat scheduler`.
2. Choisir l'instantané : `restaurer --lister` (par défaut, le plus récent).
3. Restaurer base et fichiers dans un conteneur ponctuel qui monte le volume des fichiers en écriture.
   Sur le serveur Dokploy (terminal root du VPS), depuis le dossier du compose. Vu sur crm.eziom.fr :
   `/etc/dokploy/compose/<app-name>/code`, avec l'environnement dans `dokploy/.env`. `<app-name>` est l'« App
   Name » du service (ex. `eziom-crm-blriyl`), affiché en tête du journal de Deploy.
   ```bash
   docker compose -p <app-name> --env-file dokploy/.env -f dokploy/docker-compose.yml run --rm --no-deps \
     -v <app-name>_storage:/restauration/storage --entrypoint sh sauvegarde \
     -c 'restaurer --confirmer'                 # ou --instantane <id>, --base-seule, --fichiers-seuls
   ```
   Le nom exact du volume se lit avec `docker volume ls | grep storage`. Sans `--instantane`, la base et les
   fichiers reviennent chacun à leur dernier instantané. Pour un instantané précis, la base et les fichiers ont
   **deux identifiants différents** (`restaurer --lister`, étiquettes `base` et `fichiers`) : lancer la commande
   deux fois, `--base-seule --instantane <id base>`, puis `--fichiers-seuls --instantane <id fichiers>`.
4. Redémarrer (Deploy dans Dokploy). Les migrations repassent (sans effet si la version n'a pas changé).
5. Test de fumée, puis vérification avec le client.

Restaurer sur une instance de test plutôt qu'en production : créer un projet Dokploy `acme-test` avec les
mêmes `RESTIC_*`, `BACKUP_S3_*`, `APP_KEY` (la clé déchiffre les données chiffrées par l'application) et
`EZIOM_INSTANCE` (les instantanés sont rangés sous ce nom), puis appliquer les étapes 3 et 4. Arrêter aussitôt
le service `sauvegarde` du projet de test, et le supprimer après le test : sinon il écrit chaque nuit dans le
dépôt restic de la production, sous le même nom, et la rétention mélange ses instantanés avec les vrais. **Répéter ce test chaque trimestre** et noter la date ici.

| Date | Instance | Instantané | Durée | Résultat |
|---|---|---|---|---|
| 2026-12-03 | test locale | du jour | 37 s | OK |
| 2026-12-16 | test locale (v3.17.1) | du jour | 4 s | OK, dump illisible refusé sans toucher la base |

## Mises à jour

Voir [mise-a-jour.md](mise-a-jour.md). Toujours : sauvegarde, changement de `EZIOM_VERSION`, test de fumée.

Le compose coupe la vérification de mise à jour de Relaticle (`RELATICLE_UPDATE_CHECK=false`) : le CRM
n'appelle pas relaticle.com. Les nouvelles versions arrivent par une PR Dependabot sur `docker/Dockerfile`,
fusionnée quand Eziom le décide.

## Incidents courants

| Symptôme | Piste |
|---|---|
| `app` en boucle de redémarrage | journaux : migration en échec, `APP_KEY` absente, base injoignable |
| E-mails non reçus | `MAIL_*` ; tester « mot de passe oublié » ; journaux `worker` (file `emails-priority`) |
| Import CSV bloqué « en cours » | `worker` arrêté ou en échec : ses journaux, puis redémarrage |
| Rela (assistant) ne répond pas | aucun fournisseur IA configuré, ou `worker-chat` arrêté |
| 401 dans les journaux des connecteurs | jeton expiré (365 j) : `provision.php --jeton-connecteurs`, mettre à jour `RELATICLE_API_TOKEN`, révoquer l'ancien dans Paramètres > Jetons d'accès |
| Opportunité gagnée jamais importée | table `synchronisations` du service de connecteurs (`statut`, `derniere_erreur`) ; import forcé : `php artisan connecteurs:espace-client --opportunite=<id>` |
| Page « 403 Spam detected » à la connexion | anti-robot : formulaire envoyé trop vite (scripts), recharger |
| `eziom-cles : … ne correspond pas` ou connecteur MCP refusé (jeton invalide) | paire OAuth incohérente dans `storage/app/eziom/` : supprimer `oauth-private.key` et `oauth-public.key` (le volume, pas une sauvegarde), redémarrer `app` ; une paire neuve est générée et les connexions OAuth existantes sont à refaire |
| `/sysadmin` | panneau d'administration de l'instance : créer le compte avec `php artisan sysadmin:create` (TOTP obligatoire) |

## Rotation des secrets

| Secret | Rotation |
|---|---|
| Jeton connecteurs | avant expiration (365 j) |
| `DB_PASSWORD`, `REDIS_PASSWORD` | sur incident ; changer aussi dans la base (`ALTER ROLE`) avant de redéployer |
| `APP_KEY` | jamais sans procédure : elle chiffre des données en base |
| Clés OAuth (Passport) | générées par l'image dans `storage/app/eziom/` si `PASSPORT_PRIVATE_KEY` est vide : les supprimer et redémarrer `app` ; tous les connecteurs OAuth sont à reconnecter |
| `RESTIC_PASSWORD` | `restic key add` puis `restic key remove`, jamais en remplaçant la variable seule |

## Fin de contrat (« sans frais de sortie »)

Remettre au client : un `pg_dump` de sa base, l'archive de ses fichiers, et la version exacte de l'image
(`EZIOM_VERSION`) ; tout est open source, il peut héberger lui-même. Puis supprimer le projet Dokploy et,
après le délai prévu au contrat, le dépôt restic du client.
