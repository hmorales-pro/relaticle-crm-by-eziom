#!/usr/bin/env python3
"""Import idempotent d'entreprises, de personnes et d'opportunités depuis des CSV, par l'API REST.

Usage :
  RELATICLE_URL=https://crm.client.fr RELATICLE_TOKEN=... \
    python3 eziom/scripts/importer-csv.py eziom/donnees-test

Le dossier contient entreprises.csv, personnes.csv et opportunites.csv (voir eziom/donnees-test).
Relancé, l'import met à jour les fiches au lieu de les dupliquer :
entreprises retrouvées par SIREN, personnes par e-mail, opportunités par nom exact.
Le jeton doit avoir les droits read, create et update (provision.php --jeton-temporaire).
Seule la bibliothèque standard de Python est utilisée. Respecte la limite de 60 écritures par minute.
"""
import csv
import json
import os
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

BASE = os.environ.get("RELATICLE_URL", "").rstrip("/")
TOKEN = os.environ.get("RELATICLE_TOKEN", "")


def api(method, path, body=None, tries=5):
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(
        f"{BASE}/api/v1/{path}",
        data=data,
        method=method,
        headers={
            "Authorization": f"Bearer {TOKEN}",
            "Accept": "application/json",
            "Content-Type": "application/json",
        },
    )
    for attempt in range(tries):
        try:
            with urllib.request.urlopen(req, timeout=30) as resp:
                raw = resp.read()
                return json.loads(raw) if raw else {}
        except urllib.error.HTTPError as err:
            if err.code == 429 or err.code >= 500:
                wait = int(err.headers.get("Retry-After") or 2 ** attempt)
                print(f"  ... {err.code}, nouvel essai dans {wait} s")
                time.sleep(wait)
                continue
            detail = err.read().decode(errors="replace")[:500]
            raise SystemExit(f"Erreur {err.code} sur {method} {path} : {detail}")
    raise SystemExit(f"Abandon après {tries} essais : {method} {path}")


def lire(dossier, nom):
    chemin = os.path.join(dossier, nom)
    if not os.path.exists(chemin):
        return []
    with open(chemin, newline="", encoding="utf-8") as f:
        return list(csv.DictReader(f))


def options_etape():
    options, page = {}, 1
    while True:
        res = api("GET", f"custom-attributes?entity_type=opportunity&per_page=100&page={page}")
        for champ in res["data"]:
            attr = champ["attributes"]
            if attr["entity_type"] == "opportunity" and attr["code"] == "stage":
                options = {o["label"]: o["value"] for o in attr["options"]}
        if page >= res["meta"]["last_page"]:
            return options
        page += 1


def nombre(valeur):
    valeur = (valeur or "").strip().replace(" ", "").replace(",", ".")
    if not valeur:
        return None
    return int(float(valeur)) if float(valeur).is_integer() else float(valeur)


def main():
    if not BASE or not TOKEN or len(sys.argv) != 2:
        raise SystemExit(__doc__)
    dossier = sys.argv[1]
    entreprises, personnes = {}, {}

    print("Entreprises")
    for ligne in lire(dossier, "entreprises.csv"):
        champs = {"siren": ligne["siren"]}
        if ligne.get("domaine"):
            champs["domains"] = [ligne["domaine"]]
        res = api("POST", "companies/upsert", {
            "match": {"field": "siren", "value": ligne["siren"]},
            "name": ligne["nom"],
            "custom_attributes": champs,
        })
        entreprises[ligne["siren"]] = res["data"]["id"]
        print(f"  {ligne['nom']} -> {res['data']['id']}")

    print("Personnes")
    for ligne in lire(dossier, "personnes.csv"):
        champs = {"emails": [ligne["email"]]}
        if ligne.get("telephone"):
            champs["phone_number"] = [ligne["telephone"]]
        if ligne.get("poste"):
            champs["job_title"] = ligne["poste"]
        corps = {"match": {"field": "emails", "value": ligne["email"]}, "name": ligne["nom"], "custom_attributes": champs}
        if ligne.get("siren_entreprise") in entreprises:
            corps["company_id"] = entreprises[ligne["siren_entreprise"]]
        res = api("POST", "people/upsert", corps)
        personnes[ligne["email"]] = res["data"]["id"]
        print(f"  {ligne['nom']} -> {res['data']['id']}")

    lignes = lire(dossier, "opportunites.csv")
    if lignes:
        print("Opportunités")
        etapes = options_etape()
        for ligne in lignes:
            champs = {}
            if ligne.get("etape"):
                if ligne["etape"] not in etapes:
                    raise SystemExit(f"Étape inconnue « {ligne['etape']} » (connues : {', '.join(etapes)})")
                champs["stage"] = etapes[ligne["etape"]]
            for code in ("reference_devis", "cgv_version", "jalons_plan"):
                if ligne.get(code):
                    champs[code] = ligne[code]
            for code in ("montant_total_ht", "delai_recette_jours"):
                if nombre(ligne.get(code)) is not None:
                    champs[code] = nombre(ligne[code])
            corps = {"name": ligne["nom"], "custom_attributes": champs}
            if ligne.get("siren_entreprise") in entreprises:
                corps["company_id"] = entreprises[ligne["siren_entreprise"]]
            if ligne.get("email_contact") in personnes:
                corps["contact_id"] = personnes[ligne["email_contact"]]

            filtre = urllib.parse.quote(ligne["nom"])
            existantes = api("GET", f"opportunities?filter[name][$eq]={filtre}")["data"]
            if existantes:
                res = api("PATCH", f"opportunities/{existantes[0]['id']}", corps)
                print(f"  {ligne['nom']} -> {res['data']['id']} (mise à jour)")
            else:
                res = api("POST", "opportunities", corps)
                print(f"  {ligne['nom']} -> {res['data']['id']} (créée)")

    print("Import terminé.")


if __name__ == "__main__":
    main()
