#!/bin/bash
# Prépare le Mac pour lancer Claude directement sur le Mac (et non plus sur le VPS).
# Prérequis : le raccourci « ssh peach » (scripts/config-mac.sh) déjà en place.
# À lancer dans une fenêtre Terminal du Mac (pas connectée au VPS) :
#   ssh peach cat peachcycles/scripts/claude-sur-mac.sh | bash
# On peut le relancer sans risque : chaque étape déjà faite est sautée.
set -euo pipefail

[ "$(uname)" = Darwin ] || { echo "Ce script est prévu pour un Mac."; exit 1; }
DEPOT="$HOME/peachcycles"

# 1. Outils de base d'Apple (git, python3). Leur installation ouvre une fenêtre : on attend la fin.
if ! xcode-select -p >/dev/null 2>&1; then
  xcode-select --install >/dev/null 2>&1 || true
  echo "1. Une fenêtre d'Apple vient de s'ouvrir : cliquez sur « Installer » et attendez la fin."
  echo "   Ensuite, relancez exactement la même commande."
  exit 0
fi
echo "1. Outils Apple présents"

# 2. Le Terminal s'ouvre de nouveau sur le Mac (et plus directement sur le VPS)
defaults write com.apple.Terminal "Default Window Settings" -string "Basic"
defaults write com.apple.Terminal "Startup Window Settings" -string "Basic"
echo "2. Le Terminal s'ouvrira désormais sur le Mac"

# 3. Copie du site sur le Mac
if [ -d "$DEPOT/.git" ]; then
  git -C "$DEPOT" pull -q --ff-only || echo "   (mise à jour impossible : à voir avec Claude)"
  echo "3. Dossier du site déjà présent : $DEPOT"
else
  git clone -q https://github.com/Seburste/peachcycles.git "$DEPOT"
  echo "3. Dossier du site copié dans $DEPOT"
fi
git -C "$DEPOT" remote get-url vps >/dev/null 2>&1 || git -C "$DEPOT" remote add vps peach:peachcycles
git -C "$DEPOT" config user.name "Peachcycles (Mac)"
git -C "$DEPOT" config user.email site@peachcycles.com

# 4. Raccourci sur le Bureau : ouvre Claude dans le dossier du site
cat > "$HOME/Desktop/Peachcycles.command" <<'FIN'
#!/bin/zsh
cd ~/peachcycles && git pull -q --ff-only
export PATH="$HOME/.local/bin:$PATH"
exec claude
FIN
chmod +x "$HOME/Desktop/Peachcycles.command"
echo "4. Raccourci « Peachcycles » sur le Bureau : il ouvre Claude dans le dossier du site"

# 5. Claude
if command -v claude >/dev/null 2>&1 || [ -x "$HOME/.local/bin/claude" ]; then
  echo "5. Claude déjà installé"
else
  echo "5. Installation de Claude…"
  curl -fsSL https://claude.ai/install.sh | bash
fi

cat <<FIN

============================================================
TERMINÉ. Double-cliquez sur « Peachcycles » sur le Bureau.
La première fois, Claude vous demande de vous connecter à votre
compte Claude : suivez les indications à l'écran.
============================================================
FIN
