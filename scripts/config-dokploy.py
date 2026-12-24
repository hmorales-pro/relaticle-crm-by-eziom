#!/usr/bin/env python3
"""Configuration Dokploy d'une nouvelle instance, en base64, à coller dans Dokploy :
projet > Create Service > Import > « Configuration (Base64) ».

Elle ne contient AUCUN secret : la clé d'application, les mots de passe de la base, de Redis et de restic
sont des générateurs (${base64:32}, ${hash:64}) que Dokploy tire lui-même au moment de l'import. Les clés
OAuth de Passport sont générées par l'image au premier démarrage. Restent à saisir dans Dokploy :
SMTP, clés S3 des sauvegardes et, si absente ici, l'adresse du premier administrateur.

À importer UNE SEULE FOIS par instance : un nouvel import remplace tout l'onglet Environment, secrets
compris, et l'instance ne s'ouvrirait plus (voir docs/nouvelle-instance.md).

Usage :
  python3 scripts/config-dokploy.py --client acme --domaine crm.acme.fr [--admin jeanne@acme.fr]
      [--nom "Jeanne Martin"] [--espace "Acme"] [--gabarit standard|devis-jalons] [--smtp ovh|brevo]
      [--version vX.Y.Z-eziom.N] [--bucket eziom-sauvegardes] [--decoder]
"""
import argparse
import base64
import json
import pathlib
import re
import subprocess
import sys

RACINE = pathlib.Path(__file__).resolve().parent.parent
S3 = "https://s3.gra.io.cloud.ovh.net"
SMTP = {
    "ovh": ("ssl0.ovh.net", "boîte OVH : adresse complète et mot de passe de la boîte"),
    "brevo": ("smtp-relay.brevo.com", "Brevo > SMTP & API > SMTP : identifiant SMTP et clé SMTP"),
}


def erreur(message):
    print(message, file=sys.stderr)
    sys.exit(2)


def texte_sur(valeur, nom):
    # Pas de guillemet, de $, d'antislash ni de retour à la ligne : la valeur passe telle quelle dans le .env.
    if re.search(r'["$\\\n\r`]', valeur):
        erreur(f"--{nom} : guillemets, $, antislash et retours à la ligne refusés")
    return valeur


def version_par_defaut():
    try:
        return subprocess.run(
            ["git", "-C", str(RACINE), "describe", "--tags", "--abbrev=0", "--match", "v*-eziom.*"],
            check=True, capture_output=True, text=True,
        ).stdout.strip()
    except (subprocess.CalledProcessError, FileNotFoundError):
        return ""


def main():
    p = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    p.add_argument("--client", required=True)
    p.add_argument("--domaine", required=True)
    p.add_argument("--admin", default="")
    p.add_argument("--nom", default="")
    p.add_argument("--espace", default="")
    p.add_argument("--gabarit", default="standard", choices=["standard", "devis-jalons"])
    p.add_argument("--smtp", default="ovh", choices=sorted(SMTP))
    p.add_argument("--version", default="")
    p.add_argument("--bucket", default="eziom-sauvegardes")
    p.add_argument("--decoder", action="store_true", help="affiche aussi le contenu décodé (relecture)")
    a = p.parse_args()

    if not re.fullmatch(r"[a-z0-9][a-z0-9-]{1,40}", a.client):
        erreur("--client : identifiant court en minuscules (ex. acme)")
    if not re.fullmatch(r"[a-z0-9.-]+\.[a-z]{2,}", a.domaine):
        erreur("--domaine : nom de domaine (ex. crm.acme.fr)")
    if a.admin and not re.fullmatch(r"[^@\s\"$\\`#]+@[^@\s\"$\\`#]+\.[a-z]{2,}", a.admin):
        erreur("--admin : adresse e-mail du premier administrateur")
    if not re.fullmatch(r"[a-z0-9][a-z0-9.-]{2,62}", a.bucket):
        erreur("--bucket : nom de conteneur S3")
    nom = texte_sur(a.nom, "nom")
    espace = texte_sur(a.espace, "espace") or "CRM"
    version = a.version or version_par_defaut()
    if not re.fullmatch(r"v\d+\.\d+\.\d+-eziom\.\d+", version):
        erreur("--version : version publiée vX.Y.Z-eziom.N (aucune étiquette trouvée dans le dépôt)")
    if version == "v3.17.1-eziom.1":
        erreur("--version : v3.17.1-eziom.1 ne génère pas les clés OAuth ; prendre une version plus récente "
               "(ou scripts/nouvelle-instance.sh, qui les tire sur le poste)")
    hote_smtp, aide_smtp = SMTP[a.smtp]
    expediteur = "crm@" + (a.domaine[4:] if a.domaine.startswith("crm.") else a.domaine)

    env = [
        f"# Instance {a.client}, importée dans Dokploy. NE PAS RÉIMPORTER : un nouvel import régénère tous les secrets.",
        "# Copier ce contenu, une fois l'import fait, dans le coffre-fort Eziom : sans RESTIC_PASSWORD, sauvegardes illisibles.",
        f"EZIOM_VERSION={version}",
        f"EZIOM_INSTANCE={a.client}",
        f'APP_NAME="{espace}"',
        f"APP_URL=https://{a.domaine}",
        "APP_KEY=base64:${base64:32}",
        "APP_LOCALE=fr",
        f"TRUSTED_HOSTS=localhost,{a.domaine}",
        "PASSKEYS_USER_HANDLE_SECRET=${base64:32}",
        "DB_PASSWORD=${hash:64}",
        "REDIS_PASSWORD=${hash:64}",
        "# Clés OAuth (Passport) : générées par l'image au premier démarrage, dans le volume des fichiers.",
        "",
        "# À REMPLIR si vide, entre les guillemets : adresse du premier administrateur (son mot de passe s'affiche une fois dans les journaux de app).",
        f'EZIOM_ADMIN_EMAIL="{a.admin}"',
        f'EZIOM_ADMIN_NAME="{nom}"',
        f'EZIOM_WORKSPACE_NAME="{espace}"',
        f"EZIOM_GABARIT={a.gabarit}",
        "EZIOM_ADMIN_PASSWORD=",
        "",
        f"# À REMPLIR entre les guillemets (sinon Dokploy coupe au premier #) : SMTP ({aide_smtp}). L'expéditeur doit être validé chez le fournisseur.",
        f"MAIL_HOST={hote_smtp}",
        "MAIL_PORT=587",
        "MAIL_ENCRYPTION=tls",
        'MAIL_USERNAME=""',
        'MAIL_PASSWORD=""',
        f"MAIL_FROM_ADDRESS={expediteur}",
        f'MAIL_FROM_NAME="{espace}"',
        "",
        "# À REMPLIR entre les guillemets : clés S3 OVH des sauvegardes (sans elles, Dokploy refuse de lancer le compose).",
        f"RESTIC_REPOSITORY=s3:{S3}/{a.bucket}/{a.client}",
        "RESTIC_PASSWORD=${hash:64}",
        'BACKUP_S3_ACCESS_KEY=""',
        'BACKUP_S3_SECRET_KEY=""',
        "BACKUP_S3_REGION=gra",
        "BACKUP_HEURE=03:15",
        "BACKUP_ALERTE_URL=",
    ]

    # TOML lu par Dokploy (paquet « toml ») : chaînes JSON = chaînes TOML de base valides.
    toml = "\n".join([
        "[variables]",
        "",
        "[config]",
        "env = [",
        *[f"  {json.dumps(ligne, ensure_ascii=False)}," for ligne in env],
        "]",
        "",
        "[[config.domains]]",
        'serviceName = "app"',
        "port = 8080",
        f"host = {json.dumps(a.domaine)}",
        "",
    ])
    compose = (RACINE / "dokploy" / "docker-compose.yml").read_text(encoding="utf-8")
    charge = json.dumps({"compose": compose, "config": toml}, ensure_ascii=False)
    print(base64.b64encode(charge.encode("utf-8")).decode("ascii"))
    if a.decoder:
        print("\n--- config décodée (relecture) ---\n" + toml, file=sys.stderr)


if __name__ == "__main__":
    main()
