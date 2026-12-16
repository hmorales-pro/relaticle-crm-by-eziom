# Bienvenue sur votre CRM

Ce guide vous accompagne pour vos premiers jours. Votre CRM est hébergé en France (OVH), sur un serveur
dédié à votre entreprise : vos données ne sont mélangées à celles d'aucun autre client.

## 1. Première connexion

1. Ouvrez l'adresse transmise par Eziom (par exemple `https://crm.votre-entreprise.fr`).
2. Saisissez votre adresse e-mail, cliquez sur **Continuer**, puis entrez le mot de passe provisoire reçu.
3. Changez-le tout de suite : avatar en haut à droite, **Profil**, **Mot de passe**.
4. Conseillé : activez la double authentification ou une clé d'accès (passkey) dans le même menu.

## 2. Votre espace

Le menu de gauche donne accès à :

- **Entreprises** : vos clients et prospects. L'attribut **SIREN** sert aussi à éviter les doublons à l'import.
- **Personnes** : vos interlocuteurs, rattachés à une entreprise.
- **Opportunités** : vos affaires en cours, affichées en **pipeline** : Nouveau, Qualifié, Devis envoyé,
  Gagnée, Perdue. Faites glisser une carte d'une colonne à l'autre pour changer son étape.
- **Tâches** et **Notes** : vos relances et comptes rendus, rattachables à toute fiche.

Les colonnes se règlent dans **Paramètres de la vue**. Les étapes du pipeline et les attributs personnalisés
se règlent par un administrateur, page **Attributs personnalisés** des paramètres de l'espace.

## 3. Importer vos données

Depuis **Entreprises**, **Personnes** ou **Opportunités** : bouton **Importer / Exporter**, puis
**Importer**. L'assistant se déroule en quatre étapes : téléverser le fichier CSV, associer les colonnes,
vérifier, importer. Importez d'abord les entreprises, puis les personnes, puis les opportunités.

Conseils :
- associez une colonne unique (SIREN pour les entreprises, e-mail pour les personnes) pour que réimporter
  un fichier mette à jour les fiches au lieu de les dupliquer ;
- 10 000 lignes et 10 Mo au maximum par fichier.

Eziom peut faire l'import initial pour vous à partir de vos fichiers Excel ou d'un export de votre ancien outil.

## 4. Inviter votre équipe

**Inviter des membres** en bas du menu. Trois rôles :

| Rôle | Peut |
|---|---|
| Administrateur | tout, y compris gérer les membres, les attributs personnalisés et le pipeline, et supprimer définitivement |
| Membre | créer et modifier des fiches, les supprimer vers la corbeille |
| Lecteur | consulter seulement |

## 5. Rela, l'assistant IA (si votre formule l'inclut)

Posez une question en langage courant depuis l'accueil : « Quelles opportunités sont à l'étape Devis envoyé
depuis plus de 15 jours ? ». Rela vous propose toujours ses modifications avant de les enregistrer.

## 6. Vos données vous appartiennent

- Export CSV à tout moment depuis chaque liste (**Importer / Exporter**).
- Sauvegarde automatique chaque nuit, chiffrée, conservée selon votre formule.
- Le logiciel est open source : en fin de contrat, Eziom vous remet votre base et vos fichiers, sans frais.

## 7. Besoin d'aide

Écrivez à Eziom (adresse de support indiquée dans votre contrat), avec si possible une capture d'écran et
l'adresse de la page concernée.

---
Votre CRM est basé sur Relaticle, un CRM open source. Eziom n'est ni affilié à Relaticle, Inc., ni soutenu
par elle. Version de votre instance : vX.Y.Z-eziom.N (indiquée dans votre contrat). Code source de cette
version : la couche Eziom, https://github.com/hmorales-pro/relaticle-crm-by-eziom/tree/vX.Y.Z-eziom.N, et
Relaticle, https://github.com/relaticle/relaticle/tree/vX.Y.Z (même X.Y.Z).
