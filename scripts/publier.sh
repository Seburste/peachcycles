#!/bin/bash
# Met en ligne depuis le Mac (Claude lancé sur le Mac, dans ~/peachcycles).
# Le Mac n'a pas d'accès en écriture à GitHub : il passe par le VPS (compte « peach »), qui pousse sur
# GitHub avec sa clé de déploiement puis lance peach-deployer.
#   Mac ──git push──> VPS ~/peachcycles, branche « depuis-mac » ──merge ff──> main ──push──> GitHub
#                                                                           └──> sudo peach-deployer
# Usage (après git commit) : scripts/publier.sh
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"

[ -z "$(git status --porcelain)" ] || { echo "REFUS : des modifications ne sont pas enregistrées (git commit d'abord)."; exit 1; }
[ "$(git rev-parse --abbrev-ref HEAD)" = main ] || { echo "REFUS : il faut être sur la branche main."; exit 1; }
git remote get-url vps >/dev/null 2>&1 || git remote add vps peach:peachcycles

git fetch -q origin main
git merge-base --is-ancestor origin/main HEAD \
  || { echo "REFUS : GitHub a des changements plus récents. Faire « git pull --ff-only » puis recommencer."; exit 1; }

# Branche de transit sur le VPS : on la remplace à chaque envoi (ce n'est pas main, ni GitHub).
git push -q vps "+HEAD:refs/heads/depuis-mac"

ssh -o BatchMode=yes peach 'set -e
cd ~/peachcycles
[ -z "$(git status --porcelain)" ] || { echo "REFUS : le dossier du VPS contient des modifications. Prévenir Seb."; exit 1; }
git pull -q --ff-only
git merge -q --ff-only depuis-mac
git push -q origin main
sudo -n /usr/local/sbin/peach-deployer'

git fetch -q origin main
