# Créer une instance client

Objectif : instance en ligne, HTTPS, administrateur et gabarit en place, sauvegardes actives, en moins
d'une heure. Mesuré en local le 3 décembre 2026 : 35 secondes du `up` à une instance saine et provisionnée ;
le reste du temps est le DNS et les accès à demander au client.

## Avant de commencer (à demander au client)

- le sous-domaine voulu (ex. `crm.client.fr`) et l'accès à sa zone DNS, ou quelqu'un pour créer l'enregistrement ;
- l'adresse e-mail du premier administrateur et le nom de l'entreprise ;
- un compte SMTP d'envoi (ou une boîte créée chez OVH) ;
- le gabarit : `standard` ou `devis-jalons`.

## 1. Préparer les variables (5 min)

```bash
scripts/nouvelle-instance.sh --client acme --domaine crm.acme.fr --admin jeanne@acme.fr \
    --nom "Jeanne Martin" --espace "Acme" --gabarit standard --version v3.17.1-eziom.1
```

Le fichier `~/.eziom/instances/acme.env` contient tous les secrets tirés au hasard (clé d'application, base,
Redis, clés Passport, mot de passe restic). Compléter `MAIL_USERNAME`, `MAIL_PASSWORD`,
`BACKUP_S3_ACCESS_KEY` et `BACKUP_S3_SECRET_KEY`, puis **copier le fichier dans le coffre-fort Eziom** :
sans `RESTIC_PASSWORD`, les sauvegardes sont illisibles.

SMTP : le fichier part d'une boîte OVH (`ssl0.ovh.net`). Avec Brevo : `MAIL_HOST=smtp-relay.brevo.com`, port 587,
`MAIL_USERNAME` = identifiant SMTP et `MAIL_PASSWORD` = clé SMTP (Brevo > SMTP & API > SMTP). L'adresse
`MAIL_FROM_ADDRESS` doit appartenir à un domaine authentifié dans Brevo (enregistrements DNS fournis par Brevo).

Les clés S3 sont obligatoires : sans elles, Dokploy refuse de lancer le compose. Créer le stockage (étape 2)
avant le premier Deploy.

## 2. Stockage des sauvegardes (5 min)

Dans l'espace OVH Public Cloud des sauvegardes (distinct du serveur de l'instance) :
un conteneur Object Storage `eziom-sauvegardes` (région GRA), et un utilisateur S3 dédié au client si possible.
Le dépôt restic `s3:https://s3.gra.io.cloud.ovh.net/eziom-sauvegardes/acme` est créé au premier démarrage.

## 3. DNS (5 min, puis propagation)

Enregistrement `A` (et `AAAA`) de `crm.acme.fr` vers l'adresse du serveur Dokploy.

## 4. Dokploy (10 min)

1. Nouveau projet `acme`.
2. Service **Compose**, source Git : dépôt `hmorales-pro/relaticle-crm-by-eziom`, branche `main`,
   chemin `dokploy/docker-compose.yml`.
3. Onglet **Environment** : coller le contenu de `acme.env`.
4. Onglet **Domains** : `crm.acme.fr`, service `app`, port `8080`, HTTPS avec Let's Encrypt.
5. **Deploy**. Suivre les journaux du service `app` : migrations, puis lignes `[eziom-provision]`.

Le mot de passe de l'administrateur, si `EZIOM_ADMIN_PASSWORD` est vide, apparaît une seule fois dans ces
journaux (`mot de passe généré`). Le transmettre au client par un canal sûr ; il le change à la première connexion.

## 5. Vérifier (5 min)

```bash
docker exec <conteneur app> php eziom/provisioning/provision.php --jeton-temporaire   # jeton valable 1 h
scripts/test-fumee.sh https://crm.acme.fr <jeton>
docker exec <conteneur sauvegarde> sh -c '. /var/lib/sauvegarde/env; sauvegarder'   # première sauvegarde
```

Tous les services doivent être `healthy` dans Dokploy. Envoyer un e-mail de test (mot de passe oublié) pour
valider le SMTP.

## 6. Optionnel

- **Données existantes** : import CSV par l'interface (Entreprises > Importer / Exporter) ou
  `scripts/importer-csv.py` (format dans `donnees-test/`).
- **Connecteurs** : `provision.php --jeton-connecteurs` crée le compte technique et affiche son jeton (read +
  update, 365 jours), à mettre dans le service `eziom-connectors` du projet. Son image est privée : une fois
  par serveur, Dokploy > Registry > ajouter `ghcr.io`, utilisateur GitHub et jeton classique limité à
  `read:packages` (GitHub > Settings > Developer settings > Personal access tokens), puis choisir ce registre
  dans le service.
- **Membres** : invitations depuis l'interface (rôles Administrateur, Membre, Lecteur ; Relaticle ne permet pas
  d'en créer d'autres).
- **IA** : `OLLAMA_*` ou `SELF_HOSTED_AI_*` (voir la fiche de l'offre).

## Désactiver le provisioning

Une fois l'instance remise au client, `EZIOM_PROVISION_ON_BOOT=false` évite de recréer l'administrateur
si le client l'a supprimé volontairement. Le provisioning reste sans risque s'il tourne : il complète sans
écraser. Les étapes du pipeline ne sont posées qu'une fois (marqueur `eziom/etapes-pipeline-posees` dans le
volume des fichiers) : ensuite le client les règle lui-même. Pour reposer celles du gabarit, supprimer ce
marqueur puis redémarrer `app`.
