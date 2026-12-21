# geary-customized

Une version modifiée du client mail [Geary](https://gitlab.gnome.org/GNOME/geary) 44.1 pour Ubuntu 24.04 « noble » et ses dérivées (Zorin OS 18, Linux Mint 22…). Elle part du paquet officiel d'Ubuntu (`44.1-2build2`) et ajoute deux choses :

1. **Les trois panneaux** (dossiers, liste des emails, email ouvert) restent côte à côte sur les écrans étroits, à partir d'environ 1150 px de large. La version d'origine demande environ 1700 px.
2. **Vous pouvez redimensionner les panneaux** en faisant glisser les séparateurs entre eux. Geary mémorise les largeurs choisies.

Le dépôt fournit aussi un correctif pour un autre problème : **les emails qui s'affichent vides** quand certaines polices WOFF sont installées. Voir [plus bas](#les-emails-saffichent-vides).

Les changements sont décrits en détail dans [docs/CHANGEMENTS.md](docs/CHANGEMENTS.md).

---

## Sommaire

- [Installer le paquet déjà compilé (le plus simple)](#installer-le-paquet-déjà-compilé)
- [Compiler soi-même depuis les sources](#compiler-soi-même-depuis-les-sources)
- [Utilisation](#utilisation)
- [Les emails s'affichent vides](#les-emails-saffichent-vides)
- [Mises à jour d'Ubuntu](#mises-à-jour-dubuntu)
- [Revenir à la version officielle](#revenir-à-la-version-officielle)
- [Organisation du dépôt](#organisation-du-dépôt)

---

## Installer le paquet déjà compilé

Le paquet est compilé pour **Ubuntu 24.04 (noble), architecture amd64**. Pour une autre version d'Ubuntu, [compilez-le vous-même](#compiler-soi-même-depuis-les-sources).

### 1. Récupérer le dépôt

```bash
git clone https://github.com/MrP1xel/geary-customized.git
cd geary-customized
```

Sans `git`, vous pouvez télécharger directement le paquet `.deb` depuis le dossier [`paquets/`](paquets/) sur GitHub, avec le bouton « Download raw file ».

### 2. Vérifier le paquet (facultatif)

```bash
sha256sum paquets/geary_44.1-2build2+3panes2_amd64.deb
```

Le résultat doit être :

```
6937b7f21c170b195880f39284b6f523b909a2e58639ed74d81676849b8523d9
```

### 3. Installer

Fermez Geary, puis installez le paquet :

```bash
pkill -x geary
sudo apt install ./paquets/geary_44.1-2build2+3panes2_amd64.deb
```

Le `./` devant le chemin est obligatoire, sinon `apt` cherche un paquet portant ce nom dans les dépôts.

### 4. Empêcher Ubuntu d'écraser cette version

```bash
sudo apt-mark hold geary
```

Sans cette commande, la prochaine mise à jour de Geary publiée par Ubuntu remplacera la version modifiée.

Relancez ensuite Geary depuis le menu des applications.

---

## Compiler soi-même depuis les sources

Compter environ 5 minutes de compilation et quelques centaines de Mo d'outils de développement.

### 1. Récupérer le dépôt

```bash
git clone https://github.com/MrP1xel/geary-customized.git
cd geary-customized
```

### 2. Installer les outils de compilation

```bash
sudo apt install --no-install-recommends --mark-auto build-essential devscripts debhelper itstool libappstream-glib-dev libenchant-2-dev libfolks-dev libgcr-3-dev libgee-0.8-dev libgirepository1.0-dev libgmime-3.0-dev libgsound-dev libgspell-1-dev libgoa-1.0-dev libgtk-3-dev libhandy-1-dev libjson-glib-dev libpeas-dev libmessaging-menu-dev libsecret-1-dev libsqlite3-dev libstemmer-dev libunwind-dev libwebkit2gtk-4.1-dev libxml2-dev libytnef0-dev meson valac
```

`--mark-auto` permet de les désinstaller facilement ensuite avec `sudo apt autoremove`.

### 3. Compiler le paquet

À la racine du dépôt :

```bash
DEB_BUILD_PROFILES=nocheck DEB_BUILD_OPTIONS="nocheck parallel=$(nproc)" dpkg-buildpackage -b -us -uc
```

- `-b` : fabrique uniquement le paquet binaire.
- `-us -uc` : ne signe pas le paquet.
- `nocheck` : saute les tests automatiques, qui demandent un serveur graphique virtuel.

Le paquet est créé **dans le dossier parent** : `../geary_44.1-2build2+3panes2_amd64.deb`.

### 4. Installer

```bash
pkill -x geary
sudo apt install ../geary_44.1-2build2+3panes2_amd64.deb
sudo apt-mark hold geary
```

### 5. Faire le ménage (facultatif)

```bash
git clean -fdx        # supprime les fichiers de compilation du dépôt
sudo apt autoremove   # retire les outils de développement
```

---

## Utilisation

- **Fenêtre assez large** (environ 1150 px ou plus, par exemple maximisée sur un écran de 1440 × 810) : les trois panneaux sont côte à côte.
- **Redimensionner** : passez la souris sur le séparateur entre deux panneaux. Le curseur devient ↔. Cliquez et faites glisser.
  - Le séparateur de gauche règle la largeur de la colonne des dossiers.
  - Le séparateur de droite règle la largeur de la liste des emails.
  - Le panneau de lecture prend toute la place restante. Il garde toujours au moins 560 px, pour que Geary ne replie pas l'affichage.
- **Largeurs mémorisées** : elles sont reprises au lancement suivant. Pour revenir aux largeurs par défaut :

  ```bash
  gsettings reset org.gnome.Geary folder-list-pane-width
  gsettings reset org.gnome.Geary conversation-list-pane-width
  ```

- **Fenêtre étroite** : Geary repasse en un seul panneau à la fois, comme la version d'origine.

---

## Les emails s'affichent vides

**Symptôme** : la liste des emails s'affiche, mais la zone de lecture reste blanche quand on clique sur un email. Le processus `WebKitWebProcess` tourne à 100 % du processeur.

**Cause** : un bug de WebKitGTK, le moteur qui affiche le contenu des emails. Il se bloque quand des polices au format **WOFF** sont installées sur le système. Sur Zorin OS, c'est le cas des polices OpenDyslexic du paquet `fonts-opendyslexic`. Ce paquet est une dépendance du système, il ne faut pas le désinstaller.

**Correctif** : demander au système d'ignorer les polices WOFF. Les versions OTF des mêmes polices restent disponibles.

```bash
mkdir -p ~/.config/fontconfig/conf.d
cp extras/fontconfig/99-reject-woff.conf ~/.config/fontconfig/conf.d/
fc-cache -f
```

Fermez ensuite Geary **complètement**, en terminant aussi son moteur d'affichage, puis relancez-le :

```bash
pkill -x geary; pkill -f WebKitWebProcess
```

Pour vérifier que plus aucune police WOFF n'est utilisée, la commande suivante doit afficher `0` :

```bash
fc-list --format '%{file}\n' | grep -ci -E '\.woff2?$'
```

Ce correctif ne dépend pas de la version modifiée de Geary. Il fonctionne aussi avec la version officielle.

---

## Mises à jour d'Ubuntu

Tant que le paquet est bloqué (`apt-mark hold`), Ubuntu ne met plus Geary à jour, **mises à jour de sécurité comprises**. Pour voir si une nouvelle version officielle existe :

```bash
apt list -a geary
```

Si une nouvelle version sort, appliquez les modifications de ce dépôt à son code source :

```bash
git format-patch 19af281..84a18a3 --stdout > /tmp/3panes.patch    # 3 panneaux
git format-patch 84a18a3..9699a5b --stdout > /tmp/resize.patch    # redimensionnement
```

Ces patchs s'appliquent ensuite avec `patch -p1` sur le source de la nouvelle version.

---

## Revenir à la version officielle

```bash
sudo apt-mark unhold geary
sudo apt install --reinstall --allow-downgrades geary=44.1-2build2
```

Si la version `44.1-2build2` n'est plus proposée, `sudo apt install --allow-downgrades geary` installe la version officielle actuelle.

Pour retirer aussi le correctif des polices :

```bash
rm ~/.config/fontconfig/conf.d/99-reject-woff.conf && fc-cache -f
```

---

## Organisation du dépôt

| Chemin | Contenu |
|---|---|
| `src/`, `ui/`, `desktop/`… | Code source de Geary 44.1 avec les modifications |
| `debian/` | Empaquetage Debian/Ubuntu (le `changelog` porte la version `+3panes2`) |
| `paquets/` | Paquet `.deb` déjà compilé pour Ubuntu 24.04 amd64 |
| `extras/fontconfig/` | Correctif pour les emails qui s'affichent vides |
| `docs/CHANGEMENTS.md` | Description détaillée des modifications |
| `README.upstream.md` | README d'origine du projet Geary |

### Historique Git

| Commit | Contenu |
|---|---|
| `19af281` | Import du source officiel Ubuntu `geary 44.1-2build2`, sans modification |
| `84a18a3` | Réduction des largeurs des panneaux (3 panneaux à 1440 px) |
| `9699a5b` | Redimensionnement par glisser-déposer |

Pour voir toutes les modifications par rapport à la version d'Ubuntu :

```bash
git diff 19af281 9699a5b -- src ui desktop
```

---

## Licence

Geary est distribué sous licence **GNU LGPL 2.1 ou ultérieure** (voir [`COPYING`](COPYING)). Les modifications de ce dépôt sont distribuées sous la même licence.
