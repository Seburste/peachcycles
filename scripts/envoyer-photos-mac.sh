#!/bin/bash
# Crée sur le Bureau du Mac une icône « Envoyer au site Peach » : on y fait glisser des photos,
# elles sont converties en JPEG (2000 px au plus) puis envoyées dans ~/arrivee/ sur le VPS.
# Prérequis : le raccourci « ssh peach » (scripts/config-mac.sh) déjà en place.
# À lancer dans le Terminal du Mac :
#   curl -fsSL https://raw.githubusercontent.com/Seburste/peachcycles/main/scripts/envoyer-photos-mac.sh | bash
set -euo pipefail

[ "$(uname)" = Darwin ] || { echo "Ce script est prévu pour un Mac."; exit 1; }
grep -qE '^Host peach$' "$HOME/.ssh/config" 2>/dev/null || {
  echo "Le raccourci « peach » manque : lancez d'abord scripts/config-mac.sh (voir PASSATION.md)."; exit 1; }

DOSSIER="$HOME/Library/Application Support/PeachPhotos"
APP="$HOME/Desktop/Envoyer au site Peach.app"
mkdir -p "$DOSSIER"

# 1. Le petit programme qui convertit et envoie une photo
cat > "$DOSSIER/envoyer.sh" <<'FIN'
#!/bin/bash
set -euo pipefail
src="$1"
base=$(basename "$src"); base="${base%.*}"
nom=$(printf '%s' "$base" | iconv -f UTF-8 -t ASCII//TRANSLIT 2>/dev/null | tr -d "'\"^\`~" \
      | tr 'A-Z' 'a-z' | tr -cs 'a-z0-9' '-' | sed 's/^-*//;s/-*$//') || true
[ -n "$nom" ] || nom=photo
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
sips -s format jpeg -s formatOptions 82 -Z 2000 "$src" --out "$tmp/$nom.jpg" >/dev/null \
  || { echo "« $(basename "$src") » n'est pas une image reconnue."; exit 1; }
scp -q -o BatchMode=yes -o ConnectTimeout=20 "$tmp/$nom.jpg" peach:arrivee/ \
  || { echo "Envoi impossible (connexion au serveur)."; exit 1; }
echo "$nom.jpg"
FIN
chmod 755 "$DOSSIER/envoyer.sh"

# 2. L'icône sur le Bureau (application AppleScript sur laquelle on dépose les photos)
cat > "$DOSSIER/icone.applescript" <<'FIN'
on open lesFichiers
	set outil to quoted form of (POSIX path of (path to application support folder from user domain) & "PeachPhotos/envoyer.sh")
	set envoyees to ""
	set erreurs to ""
	repeat with f in lesFichiers
		try
			set envoyees to envoyees & return & (do shell script "/bin/bash " & outil & " " & quoted form of (POSIX path of f))
		on error msg
			set erreurs to erreurs & return & msg
		end try
	end repeat
	if erreurs is "" then
		display dialog "C'est envoyé ! Dites à Claude ce qu'il faut faire de :" & return & envoyees buttons {"OK"} default button 1 with title "Site Peach"
	else
		display dialog "Problème :" & erreurs & return & return & "Envoyées :" & envoyees buttons {"OK"} default button 1 with icon caution with title "Site Peach"
	end if
end open

on run
	display dialog "Faites glisser une ou plusieurs photos sur cette icône pour les envoyer au site." buttons {"OK"} default button 1 with title "Site Peach"
end run
FIN
rm -rf "$APP"
osacompile -o "$APP" "$DOSSIER/icone.applescript"

echo
echo "C'est prêt : l'icône « Envoyer au site Peach » est sur votre Bureau."
echo "Faites-y glisser vos photos, puis dites à Claude ce qu'il faut en faire."
