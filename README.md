# geary-customized

Une version modifiée du client mail [Geary](https://gitlab.gnome.org/GNOME/geary) 44.1 pour Ubuntu 24.04 « noble » et ses dérivées (Zorin OS 18, Linux Mint 22…). Elle part du paquet officiel d'Ubuntu (`44.1-2build2`) et y ajoute :

**Affichage**
- les **trois panneaux** (dossiers, liste, email ouvert) côte à côte dès 1150 px de large environ, au lieu de 1700, et **redimensionnables** à la souris ;
- une **liste des emails façon Apple Mail**, avec le [logo de l'expéditeur](#logo-de-lexpéditeur) ;
- neuf [thèmes de couleurs](#thème-de-couleurs), clairs et sombres, et le choix de la [police d'écriture](#police-décriture) ;
- la [couleur de chaque dossier](#couleur-des-dossiers-et-des-boîtes-intelligentes) au choix.

**Organisation**
- des [boîtes intelligentes](#boîtes-intelligentes), qui sont des recherches enregistrées sur tous les comptes, avec leurs compteurs ;
- une boîte [« Tous les non lus »](#boîte-unifiée--tous-les-non-lus-) qui réunit tous les comptes ;
- les boîtes, les dossiers et les comptes [déplaçables par glisser-déposer](#réorganiser-les-dossiers) ;
- un [tag « Important » et des filtres](#tag--important--et-filtre-de-la-liste) au-dessus de la liste.

**Lecture et rédaction**
- les [vidéos YouTube et les cartes Google Maps](#vidéos-youtube-et-cartes-google-maps) affichées dans l'email ;
- un bouton pour [se désabonner](#se-désabonner-dune-newsletter), et [archiver ou supprimer](#archiver-ou-supprimer-depuis-la-liste) depuis la liste ;
- les [détails de l'en-tête](#détails-de-len-tête) ;
- le [nouvel email dans sa propre fenêtre](#nouvel-email-dans-sa-propre-fenêtre) ;
- des [signatures automatiques](#signatures), communes ou propres à chaque adresse, à changer d'un clic pendant l'écriture.

**Corrections de Geary** : les emails anciens se chargent à nouveau depuis le serveur, et la recherche se met à jour en temps réel.

Le dépôt fournit aussi un correctif pour un autre problème : **les emails qui s'affichent vides** quand certaines polices WOFF sont installées. Voir [plus bas](#les-emails-saffichent-vides).

Les nouveautés de chaque version sont dans le [changelog](CHANGELOG.md), et le détail technique dans [docs/CHANGEMENTS.md](docs/CHANGEMENTS.md).

---

## Sommaire

- [Installer le paquet déjà compilé (le plus simple)](#installer-le-paquet-déjà-compilé)
- [Compiler soi-même depuis les sources](#compiler-soi-même-depuis-les-sources)
- [Utilisation](#utilisation)
- [Les emails s'affichent vides](#les-emails-saffichent-vides)
- [Mises à jour automatiques](#mises-à-jour-automatiques)
- [Revenir à la version officielle](#revenir-à-la-version-officielle)
- [Organisation du dépôt](#organisation-du-dépôt)

---

## Installer le paquet déjà compilé

Le paquet est compilé pour **Ubuntu 24.04 (noble), architecture amd64**. Pour une autre version d'Ubuntu, [compilez-le vous-même](#compiler-soi-même-depuis-les-sources).

### Le plus récent : depuis les Releases

Un robot recompile le paquet automatiquement à chaque nouvelle version de Geary publiée par Ubuntu, et à chaque modification de ce dépôt (voir [Mises à jour automatiques](#mises-à-jour-automatiques)). Le paquet le plus récent se trouve dans la **[dernière Release](https://github.com/MrP1xel/geary-customized/releases/latest)**.

Téléchargez le fichier `geary_…_amd64.deb`, puis, dans le dossier où il a été téléchargé :

```bash
pkill -x geary
sudo apt-mark unhold geary
sudo apt install ./geary_*_amd64.deb
sudo apt-mark hold geary
```

### Ou : le paquet inclus dans le dépôt

Le dossier [`paquets/`](paquets/) contient la version `+3panes2`, compilée à la main. Elle est plus ancienne que celles des Releases.

#### 1. Récupérer le dépôt

```bash
git clone https://github.com/MrP1xel/geary-customized.git
cd geary-customized
```

Sans `git`, vous pouvez télécharger directement le paquet `.deb` depuis le dossier [`paquets/`](paquets/) sur GitHub, avec le bouton « Download raw file ».

#### 2. Vérifier le paquet (facultatif)

```bash
sha256sum paquets/geary_44.1-2build2+3panes2_amd64.deb
```

Le résultat doit être :

```
6937b7f21c170b195880f39284b6f523b909a2e58639ed74d81676849b8523d9
```

#### 3. Installer

Fermez Geary, puis installez le paquet :

```bash
pkill -x geary
sudo apt install ./paquets/geary_44.1-2build2+3panes2_amd64.deb
```

Le `./` devant le chemin est obligatoire, sinon `apt` cherche un paquet portant ce nom dans les dépôts.

#### 4. Empêcher Ubuntu d'écraser cette version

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

### Se désabonner d'une newsletter

Quand un email provient d'une liste de diffusion, une barre « Ce message provient d'une liste de diffusion » apparaît en haut, avec un bouton **Se désabonner** :

- si la liste propose un lien web, il s'ouvre dans votre navigateur pour confirmer la désinscription ;
- sinon, Geary prépare l'email de désinscription. Il ne reste qu'à l'envoyer.

La croix ferme la barre sans rien faire.

### Archiver ou supprimer depuis la liste

Au survol d'un email dans la liste, deux boutons apparaissent à droite : **Archiver** et **Mettre à la corbeille**. Ils agissent sur cet email sans avoir besoin de l'ouvrir. Si plusieurs emails sont sélectionnés et que vous survolez l'un d'eux, ils agissent sur toute la sélection.

Le bouton Archiver n'apparaît que si le compte a un dossier d'archives.

### Boîtes intelligentes

Sous la liste des dossiers, la section **Boîtes intelligentes** contient des recherches enregistrées. Un clic affiche les emails trouvés dans tous vos comptes. Deux boîtes sont créées au premier lancement : **Non lus** (`is:unread`) et **Suivis** (`is:starred`).

- **Ajouter** : cliquez sur **+**. Le champ « Recherche » est pré-rempli avec la recherche en cours. Il utilise la même syntaxe que la barre de recherche :

  | Opérateur | Exemple | Trouve |
  |---|---|---|
  | `is:unread`, `is:read`, `is:starred` | `is:unread` | Les emails non lus, lus, suivis |
  | `from:` | `from:banque` | Les emails d'un expéditeur |
  | `to:`, `cc:`, `bcc:` | `to:moi@exemple.fr` | Les emails envoyés à une adresse |
  | `subject:` | `subject:facture` | Un mot dans l'objet |
  | `attachment:` | `attachment:pdf` | Un nom de pièce jointe |
  | `body:` | `body:rendez-vous` | Un mot dans le texte |

  Les opérateurs se combinent, par exemple `is:unread from:banque`.
- **Supprimer** : clic droit sur la boîte → **Supprimer cette boîte intelligente**. Les emails ne sont pas touchés.
- **Replier la section** : cliquez sur son titre.
- **Mise à jour en temps réel** : si vous retirez l'étoile d'un email affiché dans « Suivis », il disparaît aussitôt de la liste. À l'inverse, un email qui se met à correspondre à la recherche y apparaît tout de suite. Exception, comme dans Apple Mail : un email qui vient d'être **lu** reste affiché dans « Non lus » jusqu'à ce que vous rechangiez de boîte. Sinon, il disparaîtrait pendant que vous le lisez.

### Détails de l'en-tête

Sous l'expéditeur et les destinataires d'un email ouvert, cliquez sur **Détails de l'en-tête** pour afficher :

- la **date complète**, avec les secondes ;
- l'**adresse de retour** (`Return-Path`), c'est-à-dire l'adresse réelle d'envoi ;
- l'**identifiant du message** (`Message-ID`) ;
- le **logiciel d'envoi** (`X-Mailer` ou `User-Agent`) ;
- le résultat de l'**authentification** SPF, DKIM et DMARC, qui aide à repérer les emails usurpés ;
- l'**en-tête complet**, dans un second dépliant, avec un bouton **Copier**.

---

### Tag « Important » et filtre de la liste

- **Marquer un email comme important** : survolez-le dans la liste et cliquez sur le **!**, sous l'étoile, ou faites un clic droit → **Marquer comme important**. Le **!** reste affiché en rouge sur les emails importants.
- Le tag est enregistré **sur le serveur**, avec le mot-clé IMAP `$label1`. C'est celui du tag « Important » de Thunderbird : il est donc partagé avec Thunderbird et avec vos autres ordinateurs.
- **Filtrer la liste** : une rangée de quatre icônes, en haut de la liste des emails, affiche **toutes** les conversations (liste), les **non lues** (enveloppe), les **suivies** (étoile jaune) ou les **importantes** (! rouge). L'icône active reste enfoncée. Le filtre s'applique à tous les emails, y compris celui qui est ouvert : s'il ne correspond pas, il est masqué et fermé. Seule exception : l'email ouvert alors qu'il correspondait au filtre reste affiché pendant que vous le lisez, par exemple dans « Non lus », jusqu'à ce que vous en ouvriez un autre. L'email ouvert reste visible même s'il ne correspond plus au filtre, par exemple quand il vient d'être lu.
- Dans la recherche et les boîtes intelligentes, `is:important` trouve les emails importants.

### Étoile jaune

L'étoile des emails suivis s'affiche en jaune, dans la liste et dans l'email ouvert.

### Couleur des dossiers et des boîtes intelligentes

Les icônes des dossiers et des boîtes intelligentes sont bleues par défaut. Pour en changer : **clic droit** sur le dossier ou la boîte → **Couleur…**. Le bouton **Par défaut** remet le bleu. L'icône du dossier sélectionné garde la couleur du thème, pour rester lisible sur le fond de sélection.

### Logo de l'expéditeur

Dans un email ouvert, la bulle avec les initiales de l'expéditeur est remplacée par le **logo de son entreprise** quand Geary en trouve un. Sinon, la bulle reste.

- Le logo n'est affiché que si l'email est **authentifié** pour le domaine de l'expéditeur (DMARC ou DKIM valide, d'après les en-têtes `Authentication-Results` ajoutés par votre serveur). Un email usurpé ne peut donc pas emprunter le logo d'une banque. Exception : les emails de votre propre fournisseur (par exemple Infomaniak) ou de votre propre domaine, livrés en interne sans ces en-têtes, sont acceptés.
- Les adresses personnelles (Gmail, Outlook, Orange, Free…) gardent leurs initiales : le logo du fournisseur ne dirait rien de l'expéditeur.
- Une photo de contact, si vous en avez une, reste prioritaire.
- **Vie privée** : pour trouver le logo, Geary contacte **le domaine de l'expéditeur lui-même**, jamais un service tiers. Il lit d'abord le logo BIMI officiel publié dans le DNS, puis les icônes déclarées par la page d'accueil du site, puis les icônes aux adresses habituelles (`apple-touch-icon.png`, `favicon.ico`). Si un domaine n'a aucune icône d'au moins 32 pixels, la bulle reste. Le résultat est gardé en cache dans `~/.cache/geary/sender-logos`, et chaque domaine est contacté au plus une fois par semaine. Le domaine voit donc votre adresse IP une fois, mais pas quel email vous avez ouvert.
- Pour désactiver les logos :

  ```bash
  gsettings set org.gnome.Geary load-sender-logos false
  ```

### Compteurs et réorganisation des boîtes intelligentes

Chaque boîte intelligente affiche son **nombre total de messages** et, dans une bulle colorée, son **nombre de non lus**. « Tous les non lus » et les boîtes de non lus n'affichent que la bulle. Les boîtes intelligentes rassemblent tous les comptes et cherchent dans tous les dossiers, sauf Brouillons, Spam et Corbeille. Les boîtes intelligentes (pas la boîte unifiée, toujours en tête) se **réorganisent par glisser-déposer** : le nouvel ordre est conservé.

### Réorganiser les dossiers

Les comptes entiers (en faisant glisser leur nom), les dossiers et les libellés de la colonne de gauche se déplacent par **glisser-déposer** ; un dossier reste dans son compte et à son niveau. Une ligne montre où ils seront placés, et l'ordre choisi est conservé.

### Liste des emails façon Apple Mail

La liste des conversations reprend la présentation d'Apple Mail : expéditeur toujours en gras, objet en demi-gras, aperçu gris sur 2 lignes, un petit point pour le non-lu, et une ligne sélectionnée en carte arrondie dans la couleur du thème. La pièce jointe n'a pas d'icône dédiée : Geary ne garde pas cette information à moindre coût pour chaque message de la liste.

### Boîte unifiée « Tous les non lus »

En tête de la section **Boîtes intelligentes**, l'entrée **Tous les non lus** réunit les emails non lus de **tous vos comptes** dans une seule liste. Chaque email y porte une **barre de couleur** et une **étiquette au nom de son compte** ; passez la souris sur l'étiquette pour voir l'adresse. Répondre, archiver ou supprimer agit toujours sur le compte de l'email. Les non lus anciens sont cherchés sur le serveur : la première ouverture peut prendre une dizaine de secondes. Aucun email ne s'ouvre tout seul dans cette liste, car il serait marqué comme lu.

### Nouvel email dans sa propre fenêtre

Un nouvel email s'ouvre dans une **fenêtre indépendante, au milieu de l'écran**. Les réponses et les transferts restent intégrés à la conversation.

### Signatures

Ouvrez **Menu → Préférences → Signatures**.

- **Vos signatures** : créez-en autant que vous voulez, avec du gras, de l'italique, des couleurs et des liens. Le crayon les modifie, la corbeille les supprime.
- **Automatique** : *Toutes les adresses* donne la signature commune. En dessous, chaque adresse peut garder la signature commune, en avoir une autre ou n'en avoir aucune.

Pendant l'écriture d'un email, le bouton **Signature**, en bas à droite, remplace la signature en place par une autre, ou l'enlève. Votre choix est gardé si vous changez ensuite d'expéditeur. Tout ce que vous aviez modifié à la main dans la signature remplacée est perdu.

Un brouillon rouvert garde la signature avec laquelle il a été enregistré.

### Email refusé par le serveur

Si le serveur refuse un email, une barre en bas de la fenêtre explique pourquoi et les emails suivants partent normalement. Gmail refuse par exemple les pièces jointes `.apk` et `.exe` : envoyez plutôt un lien. L'email refusé reste dans la **Boîte d'envoi** ; supprimez-le, sinon Geary réessaiera à son prochain lancement.

### Comptes repliés au lancement

Au lancement, les dossiers de chaque compte sont repliés. Cliquez sur le nom du compte ou sur sa flèche pour les afficher. La section *Boîtes de réception* reste ouverte.

### Vidéos YouTube et cartes Google Maps

Quand un email contient un lien vers une vidéo YouTube ou une carte Google Maps, le lecteur ou la carte s'affiche **sous le texte de l'email**, jusqu'à 3 par email. Un lien **Ouvrir dans le navigateur** est toujours disponible.

- Liens reconnus : `youtube.com/watch?v=…` (avec le moment de départ `t=`), `youtu.be/…`, `youtube.com/shorts/…`, `/embed/…`, `/live/…` ; `google.com/maps/place/…`, `google.com/maps/@lat,lng,…`, `maps.google.com/?q=…`, `google.com/maps/search/…`, et les liens courts `maps.app.goo.gl/…`. Les itinéraires (`/maps/dir/…`) ne peuvent pas être intégrés sans clé d'API Google : ils restent de simples liens.
- Les liens « déguisés » des newsletters, qui passent par un site de suivi des clics, ne sont pas reconnus.
- Faire défiler la molette au-dessus du lecteur fait défiler l'email ; **Ctrl + molette** agit sur la carte (zoom). Les liens cliqués dans le lecteur s'ouvrent dans le navigateur.
- **Décodeur requis** : le lecteur YouTube a besoin du paquet `gstreamer1.0-libav` (décodage AAC et H.264). Sans lui, la vidéo reste un carré noir. Le paquet de Geary modifié le recommande : `apt` l'installe en même temps, sauf si vous avez désactivé les recommandations.
- **Vie privée** : les vidéos passent par `youtube-nocookie.com`, et le lecteur tourne dans un moteur web séparé de l'email, sans cookies conservés. Mais afficher une vidéo ou une carte contacte YouTube ou Google, comme une image distante. Dans **Préférences → Vidéos et cartes**, vous pouvez désactiver la fonction, ou désactiver **Les charger à l'ouverture de l'email** : un bouton **Afficher la vidéo** ou **Afficher la carte** les charge alors à la demande.

### Thème de couleurs

Dans **Menu → Préférences**, la section **Thème de couleurs** change les couleurs de toute l'interface de Geary, tout de suite et sans toucher au reste du bureau. Chaque thème est présenté par un petit aperçu :

- **Thème du bureau** (par défaut) : Geary suit le thème du système.
- **Clairs** : Azur, Émeraude, Lavande, Corail, Sable.
- **Sombres** : Graphite, Nuit, Forêt, Aubergine.

Le contenu des emails garde ses propres couleurs, sur fond blanc, même avec un thème sombre.

### Police d'écriture

Dans **Menu → Préférences**, la section **Police d'écriture** change la police de l'interface et des emails qui n'imposent pas la leur. Les emails HTML qui choisissent leur propre police la gardent.

- **Police** : la police du bureau, une liste de polices proposées, ou **Autre police installée…** pour choisir parmi toutes celles de l'ordinateur. Les polices proposées qui ne sont pas encore installées sont marquées **(à télécharger)** : il suffit de les choisir pour qu'elles soient téléchargées et appliquées.
- **Taille** : la taille du bureau, ou de 9 à 20 points.
- **Télécharger depuis Google Fonts** : tapez le nom de n'importe quelle police de [fonts.google.com](https://fonts.google.com), par exemple `Poppins`, puis **Télécharger**. Elle est installée et appliquée.

Les polices téléchargées vont dans `~/.local/share/fonts/geary/`, au format TrueType uniquement : le format WOFF bloque l'affichage des emails (voir plus bas). Google Fonts n'est contacté que quand vous lancez un téléchargement. Si une police nouvellement téléchargée ne s'applique pas tout de suite aux emails, relancez Geary.

Polices proposées : Cantarell, Ubuntu, Noto Sans, DejaVu Sans, Inter, Roboto, Open Sans, Lato, Source Sans 3, Nunito, IBM Plex Sans, Fira Sans, Atkinson Hyperlegible (très lisible), Lexend, OpenDyslexic (pour la dyslexie), Merriweather et Lora (avec empattements).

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

## Mises à jour automatiques

Tant que le paquet est bloqué (`apt-mark hold`), Ubuntu ne met plus Geary à jour, **mises à jour de sécurité comprises**. Pour ne pas rester bloqué sur une vieille version, une GitHub Action ([`.github/workflows/build-geary.yml`](.github/workflows/build-geary.yml)) recompile le paquet tout seul.

### Quand se lance-t-elle ?

- **Tous les jours à 05:17 UTC** : elle regarde si Ubuntu 24.04 propose une nouvelle version de Geary, y compris dans `noble-updates` et `noble-security`.
- **À chaque push sur `main`** qui touche au code (les changements de documentation ne la déclenchent pas).
- **À la main** : onglet *Actions* → *Compiler Geary modifié* → *Run workflow*. La case « Recompiler même si ce paquet existe déjà » force une nouvelle compilation.

### Ce qu'elle fait

1. Elle calcule **le patch des modifications** : la différence entre le commit `19af281` (source Ubuntu d'origine) et la branche `main`, sans `debian/`, la documentation, `paquets/`, `extras/` et `.github/`. **Toute modification future du code est donc incluse automatiquement**, sans rien configurer.
2. Elle télécharge le **source Geary le plus récent d'Ubuntu 24.04** (`apt-get source geary`).
3. Elle vérifie qu'une Release n'existe pas déjà pour ce couple « version Ubuntu + patch ». Le nom de la Release a la forme `geary-<version Ubuntu>-p<empreinte du patch>`. S'il existe déjà, elle s'arrête : rien n'a changé.
4. Sinon, elle applique le patch, numérote le paquet `<version Ubuntu>+3panes<N>`, le compile et publie une **Release** avec le `.deb` et sa somme `SHA256SUMS`.

Le numéro `N` augmente à chaque compilation. Le nouveau paquet est donc toujours vu par `apt` comme plus récent que le précédent.

### Si ça échoue

Si une nouvelle version de Geary modifie les mêmes lignes que nos modifications, le patch ne s'applique plus. Le robot ouvre alors une **issue** « La compilation automatique de Geary a échoué », et GitHub vous envoie un email. Il faut alors adapter les modifications à la main à la nouvelle version.

### Mettre à jour son ordinateur

Le robot publie les paquets, mais **ne les installe pas** sur votre ordinateur. Pour savoir si une nouvelle Release est sortie, cliquez sur *Watch* → *Custom* → *Releases* en haut de la page GitHub du dépôt : GitHub vous préviendra par email. Installez-la ensuite comme indiqué dans [Le plus récent : depuis les Releases](#le-plus-récent--depuis-les-releases).

### Tester le script sur son ordinateur

Le script [`.github/scripts/build-geary.sh`](.github/scripts/build-geary.sh) fonctionne aussi en local, à condition d'avoir activé les dépôts de sources (`deb-src`) et installé `devscripts` :

```bash
export BASE_COMMIT=19af2813ec74de43ad8e310c41e02c3e38b185c8 BUILD_NUMBER=100
.github/scripts/build-geary.sh prepare   # télécharge le source et calcule le patch
.github/scripts/build-geary.sh build     # applique le patch et compile dans _build/out/
```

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
| `paquets/` | Paquet `.deb` `+3panes2` compilé à la main (les suivants sont dans les Releases) |
| `.github/` | Compilation automatique (workflow et script) |
| `extras/fontconfig/` | Correctif pour les emails qui s'affichent vides |
| `CHANGELOG.md` | Nouveautés de chaque version publiée |
| `docs/CHANGEMENTS.md` | Description détaillée des modifications |
| `README.upstream.md` | README d'origine du projet Geary |

### Historique Git

| Commit | Contenu |
|---|---|
| `19af281` | Import du source officiel Ubuntu `geary 44.1-2build2`, sans modification |
| `84a18a3` | Réduction des largeurs des panneaux (3 panneaux à 1440 px) |
| `9699a5b` | Redimensionnement par glisser-déposer |
| `2350ea2` | Documentation, paquet compilé et correctif des polices WOFF |
| `741cf44` | Compilation automatique quotidienne du paquet .deb |
| `c57ab51` | Se désabonner, actions au survol et boîtes intelligentes |
| `f175c3e` | Boîtes intelligentes : vider la liste quand la recherche ne trouve rien |
| `f3c69a0` | Recherche en temps réel et détails de l'en-tête |
| `44bba6e` | Recherche : garder « Non lus » stable pendant la lecture |
| `08b754b` | Logo de l'expéditeur, couleurs des dossiers, étoile jaune, tag Important et filtre |
| `8c60678` | Logos plus fiables et filtres en icônes |
| `d6c690a` | Police d'écriture dans les Préférences |
| `970389a` | Filtre de la liste : ne plus garder l'email ouvert s'il ne correspond pas |
| `1a1396e` | Vidéos YouTube et cartes Google Maps dans les emails |
| `05d13e9` | Vidéos YouTube : envoyer le référent exigé par YouTube |
| `ae96ba0` | Vidéos YouTube : corriger la taille du lecteur |
| `d9f9ede` | Comptes Gmail et Outlook : ouvrir le panneau Comptes en ligne |
| `eae0e72` | Vidéos et cartes : corriger le plantage au défilement |
| `9bfeefb` | Nouvel email en fenêtre centrée et boîte unifiée des non lus |
| `dc50604` | Vidéos YouTube : recommander gstreamer1.0-libav |
| `7ae97ad` | Boîte unifiée : utiliser les vraies boîtes de réception |
| `232a56d` | Boîtes intelligentes : compteurs et réorganisation par glisser-déposer |
| `0d475b3` | Boîtes intelligentes : glisser-déposer réparé, limitées à la boîte de réception |
| `e11d0f3` | Boîtes intelligentes : tous les comptes, tous les dossiers |
| `b449a84` | Boîtes intelligentes et dossiers : ligne de dépôt, compteurs en direct, dossiers déplaçables |
| `f7922a9` | Comptes déplaçables par glisser-déposer, compteur unique pour les non-lus |
| `455d3a0` | Boîtes intelligentes au démarrage, glissement translucide, compteurs en bulles |
| `159742f` | Corriger le plantage au déplacement d'un dossier et les compteurs incomplets |
| `80d81a4` | Boîtes intelligentes modernisées, thèmes de couleurs dans les Préférences |
| `ad42bd0` | Charger les emails anciens : « Tous les non lus » n'est plus vide |
| `5b6ca1c` | Documentation : résumé des fonctions, sommaire et fichiers modifiés à jour |
| `0d0a71c` | Signatures communes ou par adresse, comptes repliés au lancement |

Pour voir toutes les modifications par rapport à la version d'Ubuntu :

```bash
git diff 19af281 main -- src ui desktop
```

---

## Licence

Geary est distribué sous licence **GNU LGPL 2.1 ou ultérieure** (voir [`COPYING`](COPYING)). Les modifications de ce dépôt sont distribuées sous la même licence.
