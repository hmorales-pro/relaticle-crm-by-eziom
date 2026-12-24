# Créer une instance client

Objectif : instance en ligne, HTTPS, administrateur et gabarit en place, sauvegardes actives, en moins
d'une heure. Mesuré en local le 3 décembre 2026 : 35 secondes du `up` à une instance saine et provisionnée ;
le reste du temps est le DNS et les accès à demander au client.

## Avant de commencer (à demander au client)

- le sous-domaine voulu (ex. `crm.client.fr`) et l'accès à sa zone DNS, ou quelqu'un pour créer l'enregistrement ;
- l'adresse e-mail du premier administrateur et le nom de l'entreprise ;
- un compte SMTP d'envoi (ou une boîte créée chez OVH) ;
- le gabarit : `standard` ou `devis-jalons`.

## 1. Préparer la configuration (5 min)

**Recommandé : import Dokploy, sans aucun secret à manipuler.**

```bash
python3 scripts/config-dokploy.py --client acme --domaine crm.acme.fr --admin jeanne@acme.fr \
    --nom "Jeanne Martin" --espace "Acme" --gabarit standard --smtp ovh
```

Le script affiche une configuration en base64 (compose, variables, domaine) qui ne contient **aucun secret** :
la clé d'application et les mots de passe de la base, de Redis et de restic sont des générateurs que Dokploy
tire lui-même à l'import ; les clés OAuth (Passport) sont générées par l'image au premier démarrage, dans le
volume des fichiers. Sans ligne de commande, demander ce base64 à une session Claude : il peut transiter
n'importe où. `--decoder` affiche en plus le contenu pour relecture. La version est la dernière publiée
(`git fetch --tags` avant) ; `v3.17.1-eziom.1`, antérieure à la génération des clés, est refusée.

**Sans import** : `scripts/nouvelle-instance.sh` (mêmes options, sauf `--smtp`) écrit un fichier `.env` dont
les secrets sont tirés sur le poste, à coller dans l'onglet Environment d'un service Compose créé à la main
depuis Git (étape 4, variante).

SMTP : `--smtp ovh` part d'une boîte OVH (`ssl0.ovh.net`). Avec `--smtp brevo` : `smtp-relay.brevo.com`,
port 587, `MAIL_USERNAME` = identifiant SMTP et `MAIL_PASSWORD` = clé SMTP (Brevo > SMTP & API > SMTP).
L'adresse `MAIL_FROM_ADDRESS` doit appartenir à un domaine authentifié chez le fournisseur.

Les clés S3 sont obligatoires : sans elles, Dokploy refuse de lancer le compose. Créer le stockage (étape 2)
avant le premier Deploy.

## 2. Stockage des sauvegardes (5 min)

Dans l'espace OVH Public Cloud des sauvegardes (distinct du serveur de l'instance) :
un conteneur Object Storage `eziom-sauvegardes` (région GRA), et un utilisateur S3 dédié au client si possible.
Le dépôt restic `s3:https://s3.gra.io.cloud.ovh.net/eziom-sauvegardes/acme` est créé au premier démarrage.

## 3. DNS (5 min, puis propagation)

Enregistrement `A` (et `AAAA`) de `crm.acme.fr` vers l'adresse du serveur Dokploy.

## 4. Dokploy (10 min)

1. Nouveau projet `acme`, puis **Create Service > Import** : nom `crm`, coller le base64 dans
   « Configuration (Base64) », **Load**, relire (compose, domaine `crm.acme.fr` sur `app:8080`), **Import**.
2. Onglet **Environment** : remplir `EZIOM_ADMIN_EMAIL` s'il est vide, `MAIL_USERNAME`, `MAIL_PASSWORD`,
   `BACKUP_S3_ACCESS_KEY`, `BACKUP_S3_SECRET_KEY`, **entre les guillemets déjà posés** : sans guillemets,
   Dokploy coupe une valeur au premier `#` (un mot de passe `Ab#12x` deviendrait `Ab`). **Save**. Puis **copier tout l'onglet dans le
   coffre-fort Eziom** : sans `RESTIC_PASSWORD`, les sauvegardes sont illisibles ; sans `APP_KEY`, une
   restauration ailleurs aussi.
3. Onglet **Domains** : modifier `crm.acme.fr`, activer **HTTPS** avec Let's Encrypt (l'import le crée en HTTP).
4. Onglet **General**, source : passer de « Raw » à **Git**, dépôt
   `https://github.com/hmorales-pro/relaticle-crm-by-eziom.git`, branche **`main`**, Compose Path
   **`./dokploy/docker-compose.yml`**. Les évolutions du compose viendront ainsi du dépôt.
   **Jamais une autre branche** (`eziom`, `upstream`…) ni `./compose.yml` : ce sont les restes de l'ancien
   fork, avec le compose de Relaticle (image `relaticle:latest`, port 80 publié). Le Deploy remplacerait
   l'instance et échouerait sur `Bind for 0.0.0.0:80 failed`. Vérification : le journal du Deploy doit
   annoncer `-f ./dokploy/docker-compose.yml` et télécharger `relaticle-crm-by-eziom`.
5. **Deploy**. Suivre les journaux du service `app` : migrations, ligne `eziom-cles`, puis lignes
   `[eziom-provision]`.

**Ne jamais réimporter** une configuration dans un service existant : l'import remplace tout l'onglet
Environment par des secrets neufs, et l'instance ne lirait plus sa base ni ses données chiffrées.
Il supprime aussi les domaines du service (recréés sans HTTPS) et repasse la source en « Raw ». Après un
réimport accidentel : restaurer l'onglet Environment depuis le coffre-fort, puis refaire les points 3 et 4.

Variante sans import : service **Compose** créé à la main, source Git comme au point 4, onglet Environment =
contenu du fichier de `nouvelle-instance.sh`, domaine ajouté à la main (`app`, port `8080`, HTTPS).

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
  **Attention** : ce registre connecte tout le serveur à `ghcr.io`. Un jeton refusé (expiré, à grain fin,
  sans `read:packages`, utilisateur erroné) bloque alors **aussi les images publiques** : le Deploy du CRM
  échoue sur `error from registry: denied`. Corriger le jeton (bouton **Test** du registre), puis redéployer.
- **Membres** : invitations depuis l'interface (rôles Administrateur, Membre, Lecteur ; Relaticle ne permet pas
  d'en créer d'autres).
- **IA** : `OLLAMA_*` ou `SELF_HOSTED_AI_*` (voir la fiche de l'offre).

## Désactiver le provisioning

Une fois l'instance remise au client, `EZIOM_PROVISION_ON_BOOT=false` évite de recréer l'administrateur
si le client l'a supprimé volontairement. Le provisioning reste sans risque s'il tourne : il complète sans
écraser. Les étapes du pipeline ne sont posées qu'une fois (marqueur `eziom/etapes-pipeline-posees` dans le
volume des fichiers) : ensuite le client les règle lui-même. Pour reposer celles du gabarit, supprimer ce
marqueur puis redémarrer `app`.
