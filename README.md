<img src="docs/icon.svg" width="96" alt="">

# Epistola pour Linux

**Un logiciel de messagerie libre pour le bureau Linux**, basé sur [Geary](https://gitlab.gnome.org/GNOME/geary) 44.1. *Epistola* veut dire « la lettre » en latin.

**[Télécharger la dernière version (.deb)](https://github.com/MrP1xel/epistola-linux/releases/latest)** · [Installer](#installer) · [Compiler soi-même](#compiler-soi-même) · [Changelog](CHANGELOG.md) · [Version Android](https://github.com/MrP1xel/epistola-android)

![Epistola : dossiers, conversations et lecture](docs/capture.png)

> **Epistola et Geary.** Epistola est une version modifiée de [Geary](https://gitlab.gnome.org/GNOME/geary), le client de messagerie libre pour GNOME. La plus grande partie du code est celle de Geary, et l'historique des modifications est conservé dans ce dépôt. **Epistola n'est affiliée ni au projet Geary, ni à GNOME**, et n'est pas approuvée par eux : signalez les problèmes d'Epistola [ici](https://github.com/MrP1xel/epistola-linux/issues), pas à Geary. Voir [Crédits](#crédits).

## Ce qu'Epistola ajoute à Geary

**Affichage**
- les **trois panneaux** (dossiers, liste, email ouvert) côte à côte dès 1150 px de large environ, au lieu de 1700, et **redimensionnables** à la souris ;
- une **liste des emails façon Apple Mail**, avec le [logo de l'expéditeur](#logo-de-lexpéditeur) ;
- neuf [thèmes de couleurs](#thème-de-couleurs), clairs et sombres, et le choix de la [police d'écriture](#police-décriture) ;
- la [couleur de chaque dossier](#couleur-des-dossiers-et-des-boîtes-intelligentes) au choix.

**Organisation**
- des [boîtes intelligentes](#boîtes-intelligentes), qui sont des recherches enregistrées sur tous les comptes, avec leurs compteurs ;
- une boîte [« Tous les non lus »](#boîte-unifiée--tous-les-non-lus-) qui réunit tous les comptes ;
- le [suivi des colis](#suivi-des-colis) d'Amazon et des transporteurs, dans la liste et dans une boîte « Colis » ;
- les boîtes, les dossiers et les comptes [déplaçables par glisser-déposer](#réorganiser-les-dossiers) ;
- un [tag « Important » et des filtres](#tag--important--et-filtre-de-la-liste) au-dessus de la liste.

**Lecture et rédaction**
- les [vidéos YouTube et les cartes Google Maps](#vidéos-youtube-et-cartes-google-maps) affichées dans l'email ;
- un bouton pour [se désabonner](#se-désabonner-dune-newsletter), et [archiver ou supprimer](#archiver-ou-supprimer-depuis-la-liste) depuis la liste ;
- les [détails de l'en-tête](#détails-de-len-tête) ;
- le [nouvel email dans sa propre fenêtre](#nouvel-email-dans-sa-propre-fenêtre) ;
- des [signatures automatiques](#signatures), communes ou propres à chaque adresse, à changer d'un clic pendant l'écriture.

**Corrections** : les emails anciens se chargent à nouveau depuis le serveur, la recherche se met à jour en temps réel, et un email refusé ne bloque plus la boîte d'envoi.

Le [changelog](CHANGELOG.md) liste toutes les différences avec Geary, et [docs/CHANGEMENTS.md](docs/CHANGEMENTS.md) les explique en détail.

## Installer

Le paquet est compilé pour **Ubuntu 24.04 et ses dérivées** (Zorin OS 18, Linux Mint 22…), sur PC 64 bits (amd64). Pour un autre système, [compilez-le vous-même](#compiler-soi-même).

1. Ouvrez la [dernière Release](https://github.com/MrP1xel/epistola-linux/releases/latest) et téléchargez `epistola_…_amd64.deb`.
2. Dans le dossier du téléchargement, lancez :

   ```bash
   sudo apt install ./epistola_*_amd64.deb
   ```

   Le `./` est obligatoire, sinon `apt` cherche le paquet dans les dépôts d'Ubuntu.
3. Lancez **Epistola** depuis le menu des applications.

Pour vérifier le fichier, téléchargez aussi `SHA256SUMS` dans le même dossier :

```bash
sha256sum -c SHA256SUMS
```

### Vous utilisez déjà Geary

Epistola s'installe **à côté** de Geary, sans le remplacer. **Fermez Geary** avant le premier lancement d'Epistola : elle reprend alors vos comptes, vos mots de passe, vos réglages et vos emails déjà téléchargés. Ce sont des copies, rien n'est modifié dans Geary.

- La copie des emails prend autant de place que dans Geary, et peut durer un moment.
- Si Geary est ouvert, seuls les comptes, les mots de passe et les réglages sont repris. Les emails sont téléchargés à nouveau depuis le serveur.
- L'option « Vérifier s'il y a de nouveaux messages après la fermeture » n'est pas reprise : réactivez-la dans les Préférences.
- Les deux applications peuvent ensuite rester installées. Pour retirer Geary : `sudo apt remove geary`.

### Mettre à jour

Installez le nouveau paquet de la même façon. Pour être prévenu des nouvelles versions, cliquez sur *Watch* → *Custom* → *Releases* sur la page GitHub. Epistola ne reçoit pas automatiquement les corrections publiées par Ubuntu pour Geary.

### Désinstaller

```bash
sudo apt remove epistola
```

Vos comptes et vos emails téléchargés restent dans `~/.config/epistola` et `~/.local/share/epistola`.

---

## Compiler soi-même

Comptez environ 5 minutes de compilation sur un PC récent.

### 1. Récupérer le code

```bash
git clone https://github.com/MrP1xel/epistola-linux.git
cd epistola-linux
```

### 2. Installer les outils

Sur Ubuntu 24.04 et ses dérivées :

```bash
sudo apt install --no-install-recommends build-essential devscripts debhelper itstool libappstream-glib-dev libenchant-2-dev libfolks-dev libgcr-3-dev libgee-0.8-dev libgirepository1.0-dev libgmime-3.0-dev libgsound-dev libgspell-1-dev libgoa-1.0-dev libgtk-3-dev libhandy-1-dev libjson-glib-dev libpeas-dev libmessaging-menu-dev libsecret-1-dev libsqlite3-dev libstemmer-dev libunwind-dev libwebkit2gtk-4.1-dev libxml2-dev libytnef0-dev meson valac
```

### 3. Compiler et installer le paquet

```bash
DEB_BUILD_PROFILES=nocheck DEB_BUILD_OPTIONS="nocheck parallel=$(nproc)" dpkg-buildpackage -b -us -uc
sudo apt install ../epistola_*_amd64.deb
```

`dpkg-buildpackage` crée le paquet **dans le dossier parent**. `nocheck` saute les tests automatiques, `-us -uc` évite de signer le paquet.

### Sans paquet, sur une autre distribution

Installez les équivalents des bibliothèques ci-dessus, puis :

```bash
meson setup build -Dprofile=release --prefix=/usr/local
ninja -C build
sudo ninja -C build install
```

Je n'ai pas testé cette méthode sur d'autres distributions. Les dépendances sont détaillées dans la [documentation de Geary](docs/geary/BUILDING.md).

### Publier une version

Changez le numéro dans `meson.build` et `debian/changelog`, complétez `CHANGELOG.md`, puis poussez un tag :

```bash
git tag v1.0.1
git push origin main v1.0.1
```

[GitHub Actions](.github/workflows/release.yml) compile alors le paquet, lance les tests et publie la Release.

---

## Utilisation

- **Fenêtre assez large** (environ 1150 px ou plus, par exemple maximisée sur un écran de 1440 × 810) : les trois panneaux sont côte à côte.
- **Redimensionner** : passez la souris sur le séparateur entre deux panneaux. Le curseur devient ↔. Cliquez et faites glisser.
  - Le séparateur de gauche règle la largeur de la colonne des dossiers.
  - Le séparateur de droite règle la largeur de la liste des emails.
  - Le panneau de lecture prend toute la place restante. Il garde toujours au moins 560 px, pour qu'Epistola ne replie pas l'affichage.
- **Largeurs mémorisées** : elles sont reprises au lancement suivant. Pour revenir aux largeurs par défaut :

  ```bash
  gsettings reset io.github.mrp1xel.Epistola:/io/github/mrp1xel/Epistola/ folder-list-pane-width
  gsettings reset io.github.mrp1xel.Epistola:/io/github/mrp1xel/Epistola/ conversation-list-pane-width
  ```

- **Fenêtre étroite** : Epistola repasse en un seul panneau à la fois, comme la version d'origine.

### Se désabonner d'une newsletter

Quand un email provient d'une liste de diffusion, une barre « Ce message provient d'une liste de diffusion » apparaît en haut, avec un bouton **Se désabonner** :

- si la liste propose un lien web, il s'ouvre dans votre navigateur pour confirmer la désinscription ;
- sinon, Epistola prépare l'email de désinscription. Il ne reste qu'à l'envoyer.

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

Dans un email ouvert, la bulle avec les initiales de l'expéditeur est remplacée par le **logo de son entreprise** quand Epistola en trouve un. Sinon, la bulle reste.

- Le logo n'est affiché que si l'email est **authentifié** pour le domaine de l'expéditeur (DMARC ou DKIM valide, d'après les en-têtes `Authentication-Results` ajoutés par votre serveur). Un email usurpé ne peut donc pas emprunter le logo d'une banque. Exception : les emails de votre propre fournisseur (par exemple Infomaniak) ou de votre propre domaine, livrés en interne sans ces en-têtes, sont acceptés.
- Les adresses personnelles (Gmail, Outlook, Orange, Free…) gardent leurs initiales : le logo du fournisseur ne dirait rien de l'expéditeur.
- Une photo de contact, si vous en avez une, reste prioritaire.
- **Vie privée** : pour trouver le logo, Epistola contacte **le domaine de l'expéditeur lui-même**, jamais un service tiers. Il lit d'abord le logo BIMI officiel publié dans le DNS, puis les icônes déclarées par la page d'accueil du site, puis les icônes aux adresses habituelles (`apple-touch-icon.png`, `favicon.ico`). Si un domaine n'a aucune icône d'au moins 32 pixels, la bulle reste. Le résultat est gardé en cache dans `~/.cache/geary/sender-logos`, et chaque domaine est contacté au plus une fois par semaine. Le domaine voit donc votre adresse IP une fois, mais pas quel email vous avez ouvert.
- Pour désactiver les logos :

  ```bash
  gsettings set io.github.mrp1xel.Epistola:/io/github/mrp1xel/Epistola/ load-sender-logos false
  ```

### Compteurs et réorganisation des boîtes intelligentes

Chaque boîte intelligente affiche son **nombre total de messages** et, dans une bulle colorée, son **nombre de non lus**. « Tous les non lus » et les boîtes de non lus n'affichent que la bulle. Les boîtes intelligentes rassemblent tous les comptes et cherchent dans tous les dossiers, sauf Brouillons, Spam et Corbeille. Les boîtes intelligentes (pas la boîte unifiée, toujours en tête) se **réorganisent par glisser-déposer** : le nouvel ordre est conservé.

### Réorganiser les dossiers

Les comptes entiers (en faisant glisser leur nom), les dossiers et les libellés de la colonne de gauche se déplacent par **glisser-déposer** ; un dossier reste dans son compte et à son niveau. Une ligne montre où ils seront placés, et l'ordre choisi est conservé.

### Liste des emails façon Apple Mail

La liste des conversations reprend la présentation d'Apple Mail : expéditeur et objet en gras pour les emails non lus, aperçu gris sur 2 lignes, un petit point pour le non-lu, et une ligne sélectionnée en carte arrondie dans la couleur du thème. La pièce jointe n'a pas d'icône dédiée : Epistola ne garde pas cette information à moindre coût pour chaque message de la liste.

### Boîte unifiée « Tous les non lus »

En tête de la section **Boîtes intelligentes**, l'entrée **Tous les non lus** réunit les emails non lus de **tous vos comptes** dans une seule liste. Chaque email y porte une **barre de couleur** et une **étiquette au nom de son compte** ; passez la souris sur l'étiquette pour voir l'adresse. Répondre, archiver ou supprimer agit toujours sur le compte de l'email. Les non lus anciens sont cherchés sur le serveur : la première ouverture peut prendre une dizaine de secondes. Aucun email ne s'ouvre tout seul dans cette liste, car il serait marqué comme lu.

### Suivi des colis

Les emails de livraison affichent une pastille à la place de l'aperçu : l'état actuel du colis, le jour prévu et quatre traits pour les étapes (commandé, expédié, en livraison, livré).

La boîte **Colis**, sous « Tous les non lus », réunit les colis de tous vos comptes, la prochaine livraison en premier. Les emails d'une même commande sont regroupés : cliquez sur un colis pour ouvrir le dernier, ou sur une étape pour ouvrir le sien. Les colis livrés, annulés ou sans nouvelles depuis 30 jours passent dans **Historique**, qui remonte à 120 jours.

Sont reconnus : Amazon, Colissimo, La Poste, Chronopost, Mondial Relay, Relais Colis, Colis Privé, DPD, GLS, UPS, DHL, FedEx et TNT. Tout est lu dans vos emails, sur votre ordinateur : Epistola ne contacte ni Amazon ni les transporteurs.

### Nouvel email dans sa propre fenêtre

Un nouvel email s'ouvre dans une **fenêtre indépendante, au milieu de l'écran**. Les réponses et les transferts restent intégrés à la conversation.

### Signatures

Ouvrez **Menu → Préférences → Signatures**.

- **Vos signatures** : créez-en autant que vous voulez, avec du gras, de l'italique, des couleurs et des liens. Le crayon les modifie, la corbeille les supprime.
- **Automatique** : *Toutes les adresses* donne la signature commune. En dessous, chaque adresse peut garder la signature commune, en avoir une autre ou n'en avoir aucune.

Pendant l'écriture d'un email, le bouton **Signature**, en bas à droite, remplace la signature en place par une autre, ou l'enlève. Votre choix est gardé si vous changez ensuite d'expéditeur. Tout ce que vous aviez modifié à la main dans la signature remplacée est perdu.

Un brouillon rouvert garde la signature avec laquelle il a été enregistré.

### Email refusé par le serveur

Si le serveur refuse un email, une barre en bas de la fenêtre explique pourquoi et les emails suivants partent normalement. Gmail refuse par exemple les pièces jointes `.apk` et `.exe` : envoyez plutôt un lien. L'email refusé reste dans la **Boîte d'envoi** ; supprimez-le, sinon Epistola réessaiera à son prochain lancement.

### Comptes repliés au lancement

Au lancement, les dossiers de chaque compte sont repliés. Cliquez sur le nom du compte ou sur sa flèche pour les afficher. La section *Boîtes de réception* reste ouverte.

### Vidéos YouTube et cartes Google Maps

Quand un email contient un lien vers une vidéo YouTube ou une carte Google Maps, le lecteur ou la carte s'affiche **sous le texte de l'email**, jusqu'à 3 par email. Un lien **Ouvrir dans le navigateur** est toujours disponible.

- Liens reconnus : `youtube.com/watch?v=…` (avec le moment de départ `t=`), `youtu.be/…`, `youtube.com/shorts/…`, `/embed/…`, `/live/…` ; `google.com/maps/place/…`, `google.com/maps/@lat,lng,…`, `maps.google.com/?q=…`, `google.com/maps/search/…`, et les liens courts `maps.app.goo.gl/…`. Les itinéraires (`/maps/dir/…`) ne peuvent pas être intégrés sans clé d'API Google : ils restent de simples liens.
- Les liens « déguisés » des newsletters, qui passent par un site de suivi des clics, ne sont pas reconnus.
- Faire défiler la molette au-dessus du lecteur fait défiler l'email ; **Ctrl + molette** agit sur la carte (zoom). Les liens cliqués dans le lecteur s'ouvrent dans le navigateur.
- **Décodeur requis** : le lecteur YouTube a besoin du paquet `gstreamer1.0-libav` (décodage AAC et H.264). Sans lui, la vidéo reste un carré noir. Le paquet d'Epistola le recommande : `apt` l'installe en même temps, sauf si vous avez désactivé les recommandations.
- **Vie privée** : les vidéos passent par `youtube-nocookie.com`, et le lecteur tourne dans un moteur web séparé de l'email, sans cookies conservés. Mais afficher une vidéo ou une carte contacte YouTube ou Google, comme une image distante. Dans **Préférences → Vidéos et cartes**, vous pouvez désactiver la fonction, ou désactiver **Les charger à l'ouverture de l'email** : un bouton **Afficher la vidéo** ou **Afficher la carte** les charge alors à la demande.

### Thème de couleurs

Dans **Menu → Préférences**, la section **Thème de couleurs** change les couleurs de toute l'interface d'Epistola, tout de suite et sans toucher au reste du bureau. Chaque thème est présenté par un petit aperçu :

- **Thème du bureau** (par défaut) : Epistola suit le thème du système.
- **Clairs** : Azur, Émeraude, Lavande, Corail, Sable.
- **Sombres** : Graphite, Nuit, Forêt, Aubergine.

Le contenu des emails garde ses propres couleurs, sur fond blanc, même avec un thème sombre.

### Police d'écriture

Dans **Menu → Préférences**, la section **Police d'écriture** change la police de l'interface et des emails qui n'imposent pas la leur. Les emails HTML qui choisissent leur propre police la gardent.

- **Police** : la police du bureau, une liste de polices proposées, ou **Autre police installée…** pour choisir parmi toutes celles de l'ordinateur. Les polices proposées qui ne sont pas encore installées sont marquées **(à télécharger)** : il suffit de les choisir pour qu'elles soient téléchargées et appliquées.
- **Taille** : la taille du bureau, ou de 9 à 20 points.
- **Télécharger depuis Google Fonts** : tapez le nom de n'importe quelle police de [fonts.google.com](https://fonts.google.com), par exemple `Poppins`, puis **Télécharger**. Elle est installée et appliquée.

Les polices téléchargées vont dans `~/.local/share/fonts/geary/`, au format TrueType uniquement : le format WOFF bloque l'affichage des emails (voir plus bas). Google Fonts n'est contacté que quand vous lancez un téléchargement. Si une police nouvellement téléchargée ne s'applique pas tout de suite aux emails, relancez Epistola.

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

Fermez ensuite Epistola **complètement**, en terminant aussi son moteur d'affichage, puis relancez-le :

```bash
pkill -x epistola; pkill -f WebKitWebProcess
```

Pour vérifier que plus aucune police WOFF n'est utilisée, la commande suivante doit afficher `0` :

```bash
fc-list --format '%{file}\n' | grep -ci -E '\.woff2?$'
```

Ce correctif fonctionne aussi avec Geary.

---

## Crédits

Epistola n'existerait pas sans [Geary](https://gitlab.gnome.org/GNOME/geary). Merci à ses auteurs : la Yorba Foundation, la Software Freedom Conservancy, Michael Gratton, l'équipe de développement de Geary et tous les contributeurs du projet GNOME. Les listes complètes sont dans [AUTHORS](AUTHORS) et [THANKS](THANKS), et le détail dans [CREDITS.md](CREDITS.md).

## Licence

Epistola est distribuée sous **GNU LGPL, version 2.1 ou ultérieure**, la même licence que Geary. Le texte complet est dans [LICENSE](LICENSE). Vous pouvez utiliser, modifier et redistribuer l'application selon ses termes. Elle est fournie **sans aucune garantie**.

Le logo d'Epistola est une création originale, sous la même licence. Les autres icônes gardent la leur : voir [COPYING.icons](COPYING.icons).

## Organisation du dépôt

| Chemin | Contenu |
|---|---|
| `src/`, `ui/`, `desktop/`… | Code source |
| `debian/` | Empaquetage |
| `.github/workflows/` | Compilation et publication des versions |
| `extras/fontconfig/` | Correctif pour les emails qui s'affichent vides |
| `CHANGELOG.md` | Nouveautés, version par version |
| `docs/CHANGEMENTS.md` | Description détaillée des modifications |
| `docs/geary/` | Documents d'origine du projet Geary |
