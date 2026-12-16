# Licence et marque : règles de conduite

Lu dans `LICENSE`, `INTEGRATION-EXCEPTION.md` et `.github/TRADEMARK.md` du dépôt de Relaticle (version du
1er novembre 2026, inchangés en v3.17.1).
Ce n'est pas un avis juridique ; en cas de doute, s'arrêter et demander.

## Le code

| Élément | Licence | Conséquence pour Eziom |
|---|---|---|
| Relaticle (tout sauf `packages/Cloud`) | AGPL-3.0 + exception d'intégration | utilisé tel quel, par son image officielle |
| Ce dépôt (couche Eziom) | AGPL-3.0 (`LICENSE`) | reste public : le provisioning tourne dans le processus Relaticle et utilise ses classes |
| `packages/Cloud` | propriétaire Relaticle | absent de l'image officielle ; ne jamais l'activer (`RELATICLE_CLOUD`) |
| `eziom-connectors` | au choix d'Eziom | autorisé tant qu'il ne parle au CRM que par l'API REST, le MCP ou OAuth |

**Exception d'intégration** : un programme qui échange avec Relaticle uniquement par ses interfaces
d'intégration (API REST, serveur MCP, OAuth) et ne contient pas de code Relaticle n'est pas une œuvre
dérivée. Du code chargé dans le processus Relaticle (paquet Laravel, plugin) n'en bénéficie pas. Lire la base
de données directement n'est pas couvert non plus. D'où la règle : connecteurs dans un service séparé,
réseau uniquement.

**AGPL, article 13** : les utilisateurs d'une version modifiée offerte par le réseau doivent pouvoir obtenir
son code source. Par prudence, l'image Eziom est traitée comme une version modifiée : sa source est le code
de Relaticle à l'étiquette épinglée (public chez Relaticle) plus ce dépôt (public). Les deux liens figurent
dans le guide d'onboarding. L'interface ne les affiche pas encore (voir les questions ouvertes de la fiche de
l'offre). Rendre ce dépôt privé serait une question de frontière de licence : demander à un juriste avant.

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
