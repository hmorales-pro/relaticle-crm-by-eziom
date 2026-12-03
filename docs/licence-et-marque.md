# Licence et marque : règles de conduite

Lu dans `LICENSE`, `INTEGRATION-EXCEPTION.md` et `.github/TRADEMARK.md` (version du 1er novembre 2026).
Ce n'est pas un avis juridique ; en cas de doute, s'arrêter et demander.

## Le code

| Élément | Licence | Conséquence pour Eziom |
|---|---|---|
| Relaticle (tout sauf `packages/Cloud`) | AGPL-3.0 + exception d'intégration | notre fork, y compris `eziom/`, reste AGPL et public |
| `packages/Cloud` | propriétaire Relaticle | exclu de l'image par le `.dockerignore` amont ; ne jamais l'activer (`RELATICLE_CLOUD`) |
| `eziom-connectors` | au choix d'Eziom | autorisé tant qu'il ne parle au CRM que par l'API REST, le MCP ou OAuth |

**Exception d'intégration** : un programme qui échange avec Relaticle uniquement par ses interfaces
d'intégration (API REST, serveur MCP, OAuth) et ne contient pas de code Relaticle n'est pas une œuvre
dérivée. Du code chargé dans le processus Relaticle (paquet Laravel, plugin) n'en bénéficie pas. Lire la base
de données directement n'est pas couvert non plus. D'où la règle : connecteurs dans un service séparé,
réseau uniquement.

**AGPL, article 13** : les utilisateurs d'une version modifiée offerte par le réseau doivent pouvoir obtenir
son code source. Notre fork est public sur GitHub et le lien figure dans le guide d'onboarding. L'interface
ne l'affiche pas encore (voir les questions ouvertes de la fiche de l'offre).

## La marque « Relaticle »

Ce que dit la politique de marque :
- héberger Relaticle pour des clients extérieurs **sous le nom ou le logo Relaticle** demande une autorisation
  écrite de Relaticle, Inc. ;
- sans autorisation : l'offre porte notre propre nom et logo, « Relaticle » n'apparaît ni comme nom de
  produit dans le marketing, ni dans les e-mails que nous contrôlons ;
- tant que Relaticle ne permet pas de changer le nom affiché par configuration, on peut le laisser là où
  l'application l'affiche d'elle-même (nous l'avons constaté dans le menu et le pied de la page de connexion) ;
- toujours permis : « basé sur Relaticle, CRM open source, non affilié à Relaticle, Inc. ».

Appliqué ici :
- nom commercial de l'offre : à choisir par Eziom (proposition : « CRM Eziom ») ;
- `APP_NAME` et `MAIL_FROM_NAME` de chaque instance : le nom du client ou « CRM », jamais « Relaticle » ;
- mention d'origine factuelle dans le guide client et le contrat ;
- ne pas acheter de mots-clés « Relaticle » en publicité.
