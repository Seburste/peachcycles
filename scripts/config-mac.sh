#!/bin/bash
# Configure un Mac pour modifier peachcycles.com avec Claude, sur le VPS (voir PASSATION.md, partie B).
# À lancer dans le Terminal du Mac :
#   curl -fsSL https://raw.githubusercontent.com/Seburste/peachcycles/main/scripts/config-mac.sh | bash
# Ne touche à aucune clé existante : crée une clé dédiée ~/.ssh/peach_ed25519.
set -euo pipefail

VPS=51.210.8.72
CLE="$HOME/.ssh/peach_ed25519"
PROFIL="$HOME/.ssh/Peachcycles.terminal"

[ "$(uname)" = Darwin ] || { echo "Ce script est prévu pour un Mac."; exit 1; }
mkdir -p "$HOME/.ssh" && chmod 700 "$HOME/.ssh"

# 1. Clé SSH dédiée (sans phrase de passe : elle n'ouvre que le compte limité « peach »)
if [ -f "$CLE" ]; then
  echo "1. Clé déjà présente : $CLE"
else
  ssh-keygen -q -t ed25519 -N "" -C "peach-$(whoami)@$(scutil --get ComputerName 2>/dev/null | tr ' ' '-')" -f "$CLE"
  echo "1. Clé créée : $CLE"
fi

# 2. Raccourci « ssh peach »
touch "$HOME/.ssh/config" && chmod 600 "$HOME/.ssh/config"
if grep -qE '^Host peach$' "$HOME/.ssh/config"; then
  echo "2. Raccourci « peach » déjà présent dans ~/.ssh/config"
else
  cat >> "$HOME/.ssh/config" <<FIN

Host peach
  HostName $VPS
  User peach
  IdentityFile $CLE
  IdentitiesOnly yes
  StrictHostKeyChecking accept-new
  ServerAliveInterval 30
FIN
  echo "2. Raccourci « peach » ajouté à ~/.ssh/config"
fi

# 3. Profil Terminal « Peachcycles » (ouvre directement la connexion), mis par défaut
cat > "$PROFIL" <<'FIN'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>name</key>
	<string>Peachcycles</string>
	<key>type</key>
	<string>Window Settings</string>
	<key>CommandString</key>
	<string>ssh peach</string>
	<key>ProfileCurrentVersion</key>
	<real>2.07</real>
</dict>
</plist>
FIN
open -a Terminal "$PROFIL"
sleep 2
defaults write com.apple.Terminal "Default Window Settings" -string "Peachcycles"
defaults write com.apple.Terminal "Startup Window Settings" -string "Peachcycles"
echo "3. Profil Terminal « Peachcycles » installé et mis par défaut"

# 4. Raccourci sur le Bureau (au cas où)
printf '#!/bin/zsh\nexec ssh peach\n' > "$HOME/Desktop/Peachcycles.command"
chmod +x "$HOME/Desktop/Peachcycles.command"
echo "4. Raccourci « Peachcycles » posé sur le Bureau"

pbcopy < "$CLE.pub"
cat <<FIN

============================================================
TERMINÉ. Il reste une seule chose :
envoie à Seb le texte qui vient d'être copié (Cmd + V dans un
message). C'est une clé PUBLIQUE, elle peut s'envoyer sans risque :

$(cat "$CLE.pub")

Une fenêtre « Peachcycles » vient de s'ouvrir : tant que Seb n'a
pas ajouté la clé, elle affiche « Permission denied ». C'est normal,
ferme-la. Quand Seb confirme, quitte le Terminal (Cmd + Q) et rouvre-le :
tu arrives directement sur le site, tape alors : claude
============================================================
FIN
