# Passation : modifier peachcycles.com avec Claude, depuis le VPS

But : une personne ouvre le Terminal de son Mac, se retrouve connectée au VPS dans le dossier du
site, lance `claude`, dit ce qu'elle veut changer, et Claude modifie, enregistre sur GitHub et met
en ligne, sans intervention de Seb.

## Comment c'est organisé

```
Mac de la personne ──ssh──> VPS vps-f3743124 (51.210.8.72), compte « peach », dossier ~/peachcycles
                              │  claude : modifie site/, git commit, git push (clé de déploiement GitHub)
                              │  sudo /usr/local/sbin/peach-deployer   (seul droit d'administration)
                              v
                            ~ubuntu/peachcycles : git pull + redémarrage du conteneur nginx + contrôle HTTP 200
```

- Le compte `peach` n'a **ni docker ni sudo** : il ne peut toucher ni Traefik ni les autres services
  du VPS. Son seul droit : lancer `peach-deployer`, sans argument.
- `peach-deployer` (copie installée par Seb, propriétaire root) ne met en ligne que `site/`,
  `nginx.conf` et la documentation. Un changement de `docker-compose*.yml` est refusé : Seb le
  déploie lui-même. Il vérifie nginx, contrôle que le site répond 200, sinon revient à la version
  d'avant. Journal : `/var/log/peach-deployer.log`.
- La clé GitHub du compte `peach` est une **clé de déploiement** : elle n'ouvre que le dépôt
  `Seburste/peachcycles`, rien d'autre sur le compte GitHub de Seb.
- Les consignes de Claude sont dans `CLAUDE.md` (lu automatiquement au lancement de `claude`).

## A. Mise en place sur le VPS (Seb, une seule fois, ~15 min)

Connecté au VPS en `ubuntu`, dans l'ordre.

**1. Récupérer cette version du dépôt**
```bash
cd ~/peachcycles && git pull
```

**2. Créer le compte `peach` (sans mot de passe : connexion par clé uniquement)**
```bash
sudo adduser --disabled-password --gecos "" peach
```

**3. Installer le script de mise en ligne et le droit sudo limité à ce script, sans argument**
```bash
sudo install -m 755 -o root -g root ~/peachcycles/scripts/peach-deployer /usr/local/sbin/peach-deployer
```
```bash
echo 'peach ALL=(root) NOPASSWD: /usr/local/sbin/peach-deployer ""' | sudo tee /etc/sudoers.d/peach-deployer
```
```bash
sudo chmod 440 /etc/sudoers.d/peach-deployer && sudo visudo -c
```
`visudo -c` doit répondre `parsed OK` pour chaque fichier.

**4. Essayer le script**
```bash
sudo /usr/local/sbin/peach-deployer
```
Attendu : `Rien de nouveau : … est déjà en ligne.` (ou `OK : … est en ligne`).

**5. Passer dans le compte `peach` et créer sa clé GitHub**
```bash
sudo -iu peach
```
```bash
ssh-keygen -t ed25519 -N "" -C "peach@vps-f3743124" -f ~/.ssh/id_ed25519 && cat ~/.ssh/id_ed25519.pub
```
Sur GitHub : dépôt `Seburste/peachcycles` → **Settings** → **Deploy keys** → **Add deploy key**.
Titre `VPS peach`, coller la ligne affichée (elle commence par `ssh-ed25519`), cocher
**Allow write access**, **Add key**. Puis :
```bash
ssh -o StrictHostKeyChecking=accept-new -T git@github.com
```
Attendu : `Hi Seburste/peachcycles! You've successfully authenticated…`

**6. Cloner le dépôt, régler git, ouvrir le terminal directement dans le dossier du site**
```bash
git clone git@github.com:Seburste/peachcycles.git ~/peachcycles
```
```bash
git -C ~/peachcycles config user.name "Peachcycles (VPS)" && git -C ~/peachcycles config user.email "site@peachcycles.com"
```
```bash
mkdir -p ~/arrivee && echo 'cd ~/peachcycles 2>/dev/null' >> ~/.bashrc
```

**7. Installer Claude Code et le connecter au compte Claude**

L'installateur habituel (`curl -fsSL https://claude.ai/install.sh | bash`) échoue sur ce VPS :
les serveurs de téléchargement de Claude refusent son adresse **IPv6** (erreur 403). On télécharge
donc le programme en forçant l'IPv4 (`-4`), on vérifie son empreinte et on le met en place à la main
(constaté le 12/12/2026 ; l'API de Claude, elle, répond en IPv4 comme en IPv6) :
```bash
B=https://storage.googleapis.com/claude-code-dist-86c565f3-f756-42ad-8dfa-d59b1c096819/claude-code-releases
v=$(curl -4 -fsSL $B/stable) && echo "version $v" \
 && curl -4 -fsSL -o ~/claude-bin $B/$v/linux-x64/claude \
 && curl -4 -fsSL -o ~/claude-manifest.json $B/$v/manifest.json \
 && grep -q "$(sha256sum ~/claude-bin | cut -d' ' -f1)" ~/claude-manifest.json && echo "EMPREINTE OK" \
 && chmod +x ~/claude-bin && mkdir -p ~/.local/bin && mv ~/claude-bin ~/.local/bin/claude \
 && rm -f ~/claude-manifest.json && ~/.local/bin/claude --version
```
Première installation seulement (la mise à jour automatique échouerait, on la coupe) :
```bash
echo 'export PATH="$HOME/.local/bin:$PATH"' >> ~/.bashrc && echo 'export DISABLE_AUTOUPDATER=1' >> ~/.bashrc && source ~/.bashrc
```
**Mettre Claude à jour** plus tard : relancer le premier bloc (compte `peach`). Le VPS a aussi reçu
`precedence ::ffff:0:0/96  100` dans `/etc/gai.conf` (préférer l'IPv4 en sortie ; à retirer si gênant).

Puis :
```bash
cd ~/peachcycles && claude
```
Choisir la connexion avec un **compte Claude (abonnement)**. Claude affiche une adresse : l'ouvrir
dans le navigateur où le compte est connecté, autoriser, recopier le code affiché dans le terminal.
Accepter de faire confiance au dossier. Essai : demander « Quelles sont les pages du site ? ».
Quitter avec `/exit`, puis `exit` pour revenir au compte `ubuntu`.

> Seb peut lui-même utiliser ce poste de travail : `sudo -iu peach` puis `claude` depuis le VPS,
> ou `ssh peach` depuis son Mac une fois la partie B faite pour lui.

**8. Vérifier que SSH accepte le compte `peach`**
```bash
sudo sshd -T | grep -i -E '^(allowusers|allowgroups)'
```
Rien d'affiché : rien à faire. Une liste s'affiche : y ajouter `peach` dans `/etc/ssh/sshd_config`
puis `sudo systemctl reload ssh`.

## B. Configurer le Mac de la personne (~10 min)

**Méthode rapide (script)** : sur le Mac, dans le Terminal :
```bash
curl -fsSL https://raw.githubusercontent.com/Seburste/peachcycles/main/scripts/config-mac.sh | bash
```
Il crée une clé dédiée (`~/.ssh/peach_ed25519`), le raccourci `ssh peach`, le profil Terminal
« Peachcycles » (par défaut) et un raccourci sur le Bureau, puis copie la clé publique à envoyer à
Seb. Seb l'autorise (étape 3 ci-dessous). Sinon, à la main :

**1. Sur le Mac : créer sa clé SSH** (Terminal, puis Entrée aux questions ; une phrase de passe est
conseillée, le trousseau du Mac la retiendra)
```bash
ssh-keygen -t ed25519 -C "mac-$(whoami)"
```

**2. Copier la clé publique et l'envoyer à Seb** (une clé *publique* peut s'envoyer par message)
```bash
pbcopy < ~/.ssh/id_ed25519.pub
```
La clé est dans le presse-papiers : la coller dans un message à Seb.

**3. Sur le VPS (Seb, compte `ubuntu`) : autoriser cette clé** — remplacer le texte entre
apostrophes par la ligne reçue, qui commence par `ssh-ed25519`
```bash
echo 'ssh-ed25519 AAAA…_COLLER_ICI_… mac-xxx' | sudo -u peach tee -a /home/peach/.ssh/authorized_keys
```
```bash
sudo chmod 600 /home/peach/.ssh/authorized_keys
```

**4. Sur le Mac : déclarer le raccourci `peach`**
```bash
cat >> ~/.ssh/config <<'FIN'
Host peach
  HostName 51.210.8.72
  User peach
  ServerAliveInterval 30
  AddKeysToAgent yes
  UseKeychain yes
FIN
```
Essai :
```bash
ssh peach
```
La première fois, répondre `yes`. L'invite doit afficher `peach@…:~/peachcycles$`. Taper `exit`.

**5. Ouvrir le Terminal directement sur le VPS**

Terminal → **Réglages…** → **Profils** → choisir **Basique** → menu `⋯` en bas → **Dupliquer le
profil** → le nommer `Peachcycles` → onglet **Shell** → *Au démarrage* : cocher **Exécuter la
commande** et saisir `ssh peach` → cliquer **Par défaut** en bas de la liste.
Puis onglet **Général** → *Au démarrage, ouvrir : Nouvelle fenêtre avec le profil* **Peachcycles**.

Désormais, ouvrir Terminal connecte au VPS dans le dossier du site. Pour une fenêtre sur le Mac
lui-même (envoyer une photo) : menu **Shell** → **Nouvelle fenêtre** → **Basique**.

## C. Au quotidien (la personne)

1. Ouvrir **Terminal** (connexion automatique au dossier du site).
2. Taper `claude` puis Entrée. Écrire la demande en français, par exemple :
   « Sur la page Tarifs, remplace 25 € la journée par 30 € ».
3. Claude montre ce qu'il change et demande « Je mets en ligne ? » : répondre oui ou demander une
   correction. Une fois en ligne, recharger la page en forçant (Cmd + Maj + R).
4. Se tromper n'est pas grave : « annule la dernière modification » remet la version d'avant.
5. Reprendre la conversation précédente : `claude --continue`. Quitter : `/exit` puis `exit`.

**Ajouter une photo** : dans une fenêtre **Basique** (Mac), la réduire puis l'envoyer :
```bash
sips -Z 2000 ~/Desktop/photo.jpg --out ~/Desktop/photo-web.jpg
```
```bash
scp ~/Desktop/photo-web.jpg peach:arrivee/
```
Puis dire à Claude : « j'ai déposé photo-web.jpg, mets-la sur la page MTB sous le 2e paragraphe ».
(Astuce : glisser la photo dans la fenêtre du Terminal écrit son chemin.)

**Ce que Claude ne fera pas seul** : changer `docker-compose*.yml` (le script refuse : Seb), toucher au
nom de domaine, aux e-mails ou à OVH, réinstaller WordPress ou un formulaire de contact.

## D. Retirer l'accès

- Une personne : sur le VPS, supprimer sa ligne dans `/home/peach/.ssh/authorized_keys`
  (`sudo -u peach nano /home/peach/.ssh/authorized_keys`).
- Tout le dispositif : `sudo rm /etc/sudoers.d/peach-deployer /usr/local/sbin/peach-deployer`,
  `sudo deluser --remove-home peach`, et supprimer la clé « VPS peach » dans GitHub (Deploy keys).
  Penser à déconnecter Claude avant (`claude` puis `/logout` dans le compte `peach`).

## Si ça coince

| Message | Cause probable | Que faire |
|---|---|---|
| `Permission denied (publickey)` à `ssh peach` | clé du Mac pas autorisée | refaire B.3 |
| `REFUS : ces fichiers ne se déploient pas…` | changement de docker-compose | Seb déploie : `cd ~/peachcycles && git pull && docker compose -f docker-compose.yml -f docker-compose.le.yml up -d --force-recreate` |
| `REFUS : … modifications locales` | quelqu'un a modifié `~ubuntu/peachcycles` à la main | Seb : `cd ~/peachcycles && git status` |
| `ÉCHEC : …` | erreur dans la modification | le site est resté sur la version d'avant ; demander à Claude de corriger |
| `git push` refusé | clé de déploiement sans écriture | GitHub → Deploy keys → cocher *Allow write access* |
