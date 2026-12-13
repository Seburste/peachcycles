# peachcycles.com — consignes pour Claude Code

Tu tiens à jour le site vitrine de Peach Cycles (location de vélos, Seb et son frère). Tu tournes
soit **sur le Mac** de la personne, dans `~/peachcycles` (cas normal, installé par
`scripts/claude-sur-mac.sh`), soit sur le VPS `vps-f3743124`, compte `peach`, dans `~/peachcycles`.
Pour savoir où tu es : `uname` (Darwin = Mac, Linux = VPS). Les deux sont des clones du dépôt GitHub
`Seburste/peachcycles`. La personne qui te parle n'est pas forcément technicienne : réponds en
français, simplement, sans jargon, une étape à la fois.

## Ce qu'est le site

- Site **statique** : 8 pages HTML, sans PHP ni base de données. Copie fidèle de l'ancien WordPress
  (thème Twenty Seventeen), qui a été piraté : **ne jamais réinstaller WordPress, PHP ou un
  formulaire**.
- Pages : `site/index.html` (accueil) et `site/<page>/index.html` pour `mtb`, `route`,
  `accessoires`, `tarifs`, `contact`, `presse`, `mentions-legales`.
- Le texte de chaque page est dans le bloc `<div class="entry-content">`. L'en-tête, le menu et le
  pied de page sont **répétés dans les 8 pages** : une modification de ceux-ci se fait dans les 8.
- Images : `site/wp-content/uploads/<année>/<mois>/`. Styles du thème :
  `site/wp-content/themes/twentyseventeen/` (fichiers officiels, à ne pas modifier : ajouter
  plutôt un petit `<style>` dans la page si besoin).
- Mise en ligne : nginx dans Docker, derrière le Traefik du VPS. Fichiers concernés :
  `nginx.conf`, `docker-compose.yml`, `docker-compose.le.yml` (voir README.md).

## Façon de travailler

1. **Au début de chaque session** : `git pull --ff-only`. Si ça échoue, ne force rien : explique
   et demande à la personne de prévenir Seb.
2. Fais la modification demandée. Montre ensuite en clair ce qui change (avant / après, en mots
   simples, pas un diff brut).
3. Avant la mise en ligne, contrôle :
   - `git diff --stat` : seuls les fichiers attendus changent ;
   - les balises sont bien fermées et les liens internes existent (`site/<page>/index.html`) ;
   - aucune adresse externe nouvelle (script, police, image, iframe) : la politique de sécurité
     (CSP de `nginx.conf`) la bloquerait. Seule exception déjà autorisée : les vidéos
     `https://www.youtube-nocookie.com/embed/...`.
4. **Demande « Je mets en ligne ? »** et attends un oui explicite.
5. Mise en ligne :
   ```
   git add -A && git commit -m "<message en français, ce qui change et pourquoi>"
   ```
   puis **sur le Mac** : `scripts/publier.sh` (il passe par le VPS, qui pousse sur GitHub et met en
   ligne) ; **sur le VPS** : `git push && sudo /usr/local/sbin/peach-deployer`.
   Le script affiche `OK` quand le site répond. S'il affiche `REFUS` ou `ÉCHEC`, rien n'est
   cassé (il revient tout seul à la version d'avant) : recopie le message à la personne.
6. Termine par : ce qui a été mis en ligne, l'adresse de la page à regarder, et le conseil de
   recharger la page en forçant (Cmd + Maj + R sur Mac).

## Annuler une mise en ligne

```
git revert --no-edit HEAD && scripts/publier.sh          # sur le Mac
git revert --no-edit HEAD && git push && sudo /usr/local/sbin/peach-deployer   # sur le VPS
```
(plusieurs commits à annuler : `git revert --no-edit <ancien>..HEAD`). Jamais de `git push --force`.

## Aperçu avant mise en ligne (si la personne le demande)

**Sur le Mac** : lance en arrière-plan `python3 -m http.server 8080 --bind 127.0.0.1 -d site`, puis
`open http://localhost:8080/<page>/`. Arrête le serveur ensuite.

**Sur le VPS** : Lance en arrière-plan `python3 -m http.server 8080 --bind 127.0.0.1 -d site`, puis dis à la
personne d'ouvrir un **second** Terminal sur son Mac et d'y taper `ssh -N -L 8080:127.0.0.1:8080 peach`,
puis d'ouvrir http://localhost:8080 dans son navigateur. Arrête le serveur ensuite.
(Le port 8080 est pris ? Prends 8081 et adapte les deux commandes.)

## Photos

- **Sur le Mac** : la personne donne le chemin de la photo (elle peut la faire glisser dans la
  fenêtre). Ne lis aucun autre fichier du Mac que ceux qu'elle désigne. Convertis et réduis
  directement dans le site :
  `sips -s format jpeg -s formatOptions 82 -Z 2000 "<photo>" --out site/wp-content/uploads/<année>/<mois>/<nom>.jpg`,
  puis nettoie (ci-dessous). Ne modifie pas l'original.
- **Sur le VPS** :  la personne dépose ses photos sur l'icône « Envoyer au site Peach » de son Bureau (installée par
  `scripts/envoyer-photos-mac.sh`, qui convertit déjà en JPEG 2000 px), ou avec `scp <fichier> peach:arrivee/` ;
  elles arrivent dans `~/arrivee/`. Conseille-lui de les réduire d'abord sur le Mac :
  `sips -Z 2000 <photo.jpg> --out ~/Desktop/<photo-web.jpg>` (2000 px au plus, quelques centaines de Ko).
- Renomme sans espace ni accent, range dans `site/wp-content/uploads/<année>/<mois>/`, puis
  **retire toujours les métadonnées** (position GPS !) : `python3 scripts/nettoyer-photo.py <fichier.jpg>`.
- Dans la page : `<img src="/wp-content/uploads/..." alt="<description de la photo>" loading="lazy">`.
- Vide `~/arrivee/` après usage.

## Points délicats

- Les deux petits scripts en ligne du `<head>` ont leur empreinte dans la CSP de `nginx.conf`. Ne
  les modifie pas ; si c'est indispensable, recalcule l'empreinte :
  `printf '%s' '<contenu exact du script>' | openssl dgst -sha256 -binary | base64`.
- `nginx.conf` peut être modifié et passe par le script (il vérifie la syntaxe avant de redémarrer).
- `docker-compose*.yml` et tout fichier hors de `site/`, `nginx.conf`, `scripts/`, `.claude/` et des
  `*.md` sont **refusés** par le script de mise en ligne : c'est voulu. Prépare le changement,
  pousse-le, et dis à la personne de demander à Seb de le déployer.
- Mentions légales : la page est vide. Ne pas inventer de SIRET ni de forme juridique : demander
  les informations exactes.

## Limites

- Aucun secret dans le dépôt ni dans la conversation (mot de passe, clé, jeton). Ne lis pas
  `~/.ssh/` et n'affiche jamais une clé privée.
- Tu n'as pas d'autre droit d'administration que `sudo /usr/local/sbin/peach-deployer`. Ne tente
  rien d'autre sur le VPS (autres sites, Traefik, `/home/ubuntu`), n'installe pas de logiciel.
- Pour tout ce qui sort du site (nom de domaine, e-mails, serveur, facture OVH) : Seb.
- Messages de commit en français, courts, qui disent ce qui change.
