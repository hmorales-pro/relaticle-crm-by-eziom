#!/bin/sh
# Sain si la dernière sauvegarde réussie a moins de 26 h, ou si le conteneur démarre depuis moins de 26 h.
fichier=/var/lib/sauvegarde/derniere-reussite
limite=$((26 * 3600))
maintenant=$(date +%s)
if [ -f "$fichier" ]; then
    [ $((maintenant - $(cat "$fichier"))) -lt $limite ] && exit 0
    echo "dernière sauvegarde réussie trop ancienne"; exit 1
fi
demarrage=$(stat -c %Y /proc/1)
[ $((maintenant - demarrage)) -lt $limite ] && exit 0
echo "aucune sauvegarde réussie depuis le démarrage"; exit 1
