# Fiche de l'offre : CRM clé en main, hébergé en France

Brouillon interne. Les tarifs et conditions marqués « à confirmer » sont des propositions.

## La promesse

Un CRM moderne (entreprises, personnes, pipeline d'opportunités, tâches, notes, import CSV, API, assistant IA
en option), en français, hébergé chez OVH en France, **une instance dédiée par client**. Le logiciel est open
source : pas d'enfermement, vos données vous suivent.

## Les trois formules

| | Autonome | Abonnement | Sur mesure |
|---|---|---|---|
| Prix | gratuit | Essentiel 49 € HT/mois, Pro 99 € HT/mois (à confirmer) | mise en place 500 à 1 500 € ; connecteurs au temps passé |
| Hébergement | par le client | Eziom, OVH France, instance dédiée | Eziom |
| Installation | documentation publique (dépôt + compose) | incluse, en ligne sous 1 jour ouvré | incluse |
| Sauvegardes | à la charge du client | quotidiennes, chiffrées, hors serveur | idem Pro |
| Mises à jour | à la charge du client | incluses, testées avant déploiement | incluses |
| Support | communauté | e-mail (Essentiel : J+2 ouvrés ; Pro : J+1) | selon contrat |
| Personnalisation | | gabarit standard (pipeline, attributs) | gabarit dédié, import des données, connecteurs |

Différences proposées entre Essentiel et Pro (à confirmer) :

| | Essentiel | Pro |
|---|---|---|
| Utilisateurs | jusqu'à 5 | jusqu'à 20 |
| Rétention des sauvegardes | 14 jours | 14 jours + 8 semaines + 12 mois |
| Test de restauration | annuel | trimestriel, compte rendu remis |
| Assistant IA | non | oui, fournisseur européen ou modèle hébergé |
| Synchronisation Gmail / Outlook | non | oui (clients OAuth Google et Microsoft à créer ; non testée ici) |

## Ce qui est déjà prêt techniquement

- Instance complète en moins d'une heure (35 s de démarrage mesurées, le reste est DNS et accès).
- Sauvegardes chiffrées vers un stockage distinct, restauration testée.
- Mise à jour en environ 30 s, testée avant déploiement. Le retour arrière se fait par image quand la version
  le permet, sinon par la sauvegarde prise juste avant.
- Interface en français ; pipeline et attributs personnalisés adaptés par gabarit.
- Connecteur d'exemple : opportunité gagnée vers projet et jalons dans l'Espace client Eziom.

## Coûts d'infrastructure (ordre de grandeur, à vérifier sur la grille OVH)

Une instance tourne avec un worker unique (au lieu d'Horizon) pour tenir sur un petit serveur. À mesurer en
charge réelle avant de fixer la densité : combien d'instances par VPS.

## Questions ouvertes et défauts proposés

| Sujet | Défaut proposé |
|---|---|
| Tarifs et conditions de la formule gratuite | gratuite = logiciel et documentation, sans hébergement ni support ; prix ci-dessus |
| Fournisseur IA par défaut | désactivé par défaut. Pro : Mistral via son API compatible OpenAI (`SELF_HOSTED_AI_URL=https://api.mistral.ai/v1`, non testé ici), ou Ollama sur un serveur GPU Eziom si le volume le justifie. Le chat de Relaticle n'a pas de pilote Mistral natif |
| Instance de démo | une instance partagée `demo.eziom.fr`, remise à zéro chaque nuit à partir de la sauvegarde de référence ; une instance par prospect seulement en phase de signature |
| Langue de l'interface | français par défaut (`APP_LOCALE=fr`) ; chaque utilisateur peut choisir la sienne |
| Rétention des sauvegardes | 14 quotidiennes, 8 hebdomadaires, 12 mensuelles |
| « Sans frais de sortie » | engagement écrit : base + fichiers remis sous 5 jours ouvrés, au format standard (PostgreSQL, CSV, fichiers), puis suppression des sauvegardes sous 30 jours |
| Appels sortants du CRM | aucun. Le remplissage IA des attributs (Relaticle 3.21) vise Anthropic par défaut : le compose l'oriente vers Ollama (`ENRICHMENT_AUTOFILL_PROVIDER`) et coupe l'enrichissement des fiches (`ENRICHMENT_LIVE=false`). La vérification de mise à jour de Relaticle (appel quotidien à relaticle.com avec l'identifiant d'instance et la version) est coupée par `RELATICLE_UPDATE_CHECK=false` dans le compose. Eziom choisit quand changer de version |
| Fuseau et devise | dates stockées en UTC (contrat de Relaticle), affichées dans le fuseau du navigateur de chaque utilisateur ; devise par défaut EUR |
| Nom commercial | ne pas utiliser « Relaticle » comme nom (politique de marque) : proposition « CRM Eziom » |
| Lien vers le code source dans l'interface (AGPL) | proposer à l'amont une option de configuration ; en attendant, lien dans le contrat et le guide client |
