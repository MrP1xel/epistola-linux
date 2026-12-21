# Modifications apportées à Geary 44.1

Ce document décrit ce qui a été modifié par rapport au paquet officiel d'Ubuntu `geary 44.1-2build2`, et pourquoi.

- [1. Afficher les trois panneaux sur un écran étroit](#1-afficher-les-trois-panneaux-sur-un-écran-étroit)
- [2. Redimensionner les panneaux par glisser-déposer](#2-redimensionner-les-panneaux-par-glisser-déposer)
- [3. Emails vides : le correctif des polices](#3-emails-vides--le-correctif-des-polices)
- [4. Empaquetage](#4-empaquetage)
- [Fichiers modifiés](#fichiers-modifiés)

---

## 1. Afficher les trois panneaux sur un écran étroit

Version du paquet : `44.1-2build2+3panes1`, commit `84a18a3`.

### Le problème

La fenêtre principale de Geary 44 est « adaptative ». Elle utilise deux `HdyLeaflet` de la bibliothèque libhandy, imbriqués l'un dans l'autre :

```
outer_leaflet
├── inner_leaflet
│   ├── folder_box               (dossiers)
│   ├── séparateur
│   └── conversation_list_box    (liste des emails)
├── séparateur
└── conversation_viewer_box      (email ouvert)
```

Un `HdyLeaflet` se **replie** quand la fenêtre est plus étroite que la somme des largeurs **naturelles** de ses enfants. Une fois replié, il n'affiche plus qu'un enfant à la fois. Chaque panneau de Geary déclare sa largeur naturelle en redéfinissant `get_preferred_width()` :

| Panneau | Classe | Largeur naturelle d'origine |
|---|---|---|
| Dossiers | `FolderList.Tree` | 500 px |
| Liste des emails | `ConversationList.View` | 500 px |
| Lecture | `ConversationViewer` | 700 px |

Les trois panneaux ont donc besoin d'environ **1700 px**. Sur un écran de 1440 px, `outer_leaflet` se replie. On voit alors les dossiers et la liste, et un clic sur un email remplace la liste par son contenu.

### La modification

Les largeurs naturelles ont été réduites :

| Panneau | Fichier | Avant (min / naturelle) | Après (min / naturelle) |
|---|---|---|---|
| Dossiers | `src/client/folder-list/folder-list-tree.vala` | 300 / 500 | 150 / 200 |
| Liste | `src/client/conversation-list/conversation-list-view.vala` | 300 / 500 | 250 / 380 |
| Lecture | `src/client/conversation-viewer/conversation-viewer.vala` | 300 / 700 | 300 / 560 |

Le total passe à environ **1140 px**, plus les séparateurs. Les trois panneaux tiennent à partir d'environ 1150 px de large. En dessous, le comportement adaptatif d'origine est conservé.

---

## 2. Redimensionner les panneaux par glisser-déposer

Version du paquet : `44.1-2build2+3panes2`, commit `9699a5b`.

### Le problème

Contrairement à un `GtkPaned`, un `HdyLeaflet` ne permet pas de redimensionner ses enfants à la souris. Les séparateurs de Geary sont de simples `GtkSeparator` décoratifs. Quand la fenêtre n'est pas repliée, le leaflet donne à chaque enfant sa largeur naturelle, et la place restante va aux enfants marqués `hexpand`.

Remplacer les leaflets par des `GtkPaned` aurait fait perdre le comportement adaptatif, ainsi que tout le code de navigation qui en dépend (`folded`, `visible_child_name`…). La solution retenue garde les leaflets et rend **réglable la largeur naturelle** des panneaux.

### Nouveau fichier : `src/client/components/components-pane-bin.vala`

Il contient deux nouvelles classes.

**`Components.PaneBin`** (hérite de `Gtk.Bin`) est un conteneur à un seul enfant :

- Sa propriété `pane_width` fixe la largeur naturelle qu'il annonce. La modifier appelle `queue_resize()`, et le leaflet redonne alors cette largeur au panneau.
- Sa largeur minimale reste celle de son contenu (`get_child_minimum_width()`). Un panneau ne peut donc pas être réduit au point d'écraser ses boutons ou sa barre de titre.

**`Components.PaneHandle`** (hérite de `Gtk.EventBox`) est la poignée de redimensionnement :

- Elle contient le séparateur d'origine, avec 2 px de marge de chaque côté. La zone de saisie fait ainsi 5 px de large au lieu de 1.
- Elle affiche le curseur `col-resize` (↔) au survol.
- Un `Gtk.GestureDrag` suit le glisser. Le déplacement est calculé en **coordonnées écran** (`get_root_coords`), et non par rapport à la poignée : la poignée bouge pendant le glisser, ce qui ferait trembler le redimensionnement.
- Elle émet `resize_requested(width)` pendant le glisser et `resize_finished()` au relâchement. Elle gère aussi les langues écrites de droite à gauche (RTL).

### `ui/application-main-window.ui`

- `folder_box` est enveloppé dans un `ComponentsPaneBin` (`folder_pane`), et `conversation_list_box` dans un autre (`conversation_list_pane`). Les noms d'enfant du leaflet (`folder_list`, `conversation_list`) passent sur ces nouveaux conteneurs. Le reste du code, qui utilise ces noms, fonctionne donc sans changement.
- Les deux `GtkSeparator` (`folder_separator`, `conversations_separator`) sont enveloppés dans un `ComponentsPaneHandle` (`folder_pane_handle`, `conversation_list_pane_handle`).
- `inner_leaflet` passe de `hexpand=True` à `hexpand=False`. La place restante va alors entièrement au panneau de lecture, et les deux panneaux de gauche gardent exactement la largeur choisie.

### `src/client/application/application-main-window.vala`

- Ajout des références `[GtkChild]` vers les deux `PaneBin` et les deux `PaneHandle`.
- Nouvelle méthode `setup_pane_resizing()`, appelée depuis `setup_layout()`. Elle :
  - lit les largeurs enregistrées dans GSettings ;
  - relie chaque poignée à son panneau ;
  - enregistre la nouvelle largeur dans GSettings au relâchement de la souris.
- Nouvelle méthode `resize_pane()`, qui borne la largeur demandée :
  - **au minimum**, la largeur minimale du contenu du panneau ;
  - **au maximum**, la largeur disponible moins l'autre panneau, moins les deux poignées, moins **560 px réservés au panneau de lecture**. Sans cette limite, élargir un panneau ferait dépasser la somme des largeurs naturelles, et le leaflet se replierait en plein glisser.
  - Si l'un des leaflets est replié (fenêtre étroite), la poignée ne fait rien.

### `desktop/org.gnome.Geary.gschema.xml`

Deux nouvelles clés GSettings :

| Clé | Type | Défaut | Rôle |
|---|---|---|---|
| `folder-list-pane-width` | entier | 200 | Largeur de la colonne des dossiers |
| `conversation-list-pane-width` | entier | 380 | Largeur de la liste des emails |

Elles se lisent et se modifient avec `gsettings` :

```bash
gsettings get   org.gnome.Geary folder-list-pane-width
gsettings set   org.gnome.Geary folder-list-pane-width 250
gsettings reset org.gnome.Geary folder-list-pane-width
```

### `src/client/meson.build`

Ajout de `components/components-pane-bin.vala` à la liste des sources.

---

## 3. Emails vides : le correctif des polices

Fichier : `extras/fontconfig/99-reject-woff.conf`. Ce n'est pas une modification de Geary.

### Le problème

Quand on clique sur un email, son contenu ne s'affiche pas. Le diagnostic a montré que :

- la connexion IMAP fonctionne et le contenu est bien téléchargé (journal `geary --debug`) ;
- le processus `WebKitWebProcess`, qui dessine le contenu de l'email, tourne **en boucle à 100 % du processeur** sans jamais rien afficher ;
- désactiver l'accélération graphique ne change rien (`WEBKIT_DISABLE_DMABUF_RENDERER`, `WEBKIT_DISABLE_COMPOSITING_MODE`, `LIBGL_ALWAYS_SOFTWARE`). Ce n'est donc pas un problème de pilote graphique.

La cause est un bug connu de WebKitGTK ([WebKit bug 326509](https://bugs.webkit.org/show_bug.cgi?id=326509)) : le moteur se bloque dans fontconfig quand des polices **WOFF** sont installées. Sur Zorin OS 18, le paquet `fonts-opendyslexic`, dont dépend `fonts-zorin-os-core`, installe quatre fichiers `.woff` dans `/usr/share/fonts/woff/opendyslexic/`.

### Le correctif

Une règle fontconfig propre à l'utilisateur rejette ces fichiers :

```xml
<selectfont>
  <rejectfont>
    <glob>/usr/share/fonts/woff/*</glob>
    <glob>*.woff</glob>
    <glob>*.woff2</glob>
  </rejectfont>
</selectfont>
```

Le motif avec le chemin complet (`/usr/share/fonts/woff/*`) est nécessaire : dans nos tests, `*.woff` seul ne suffisait pas. Rien n'est perdu, car le paquet fournit aussi les mêmes polices au format OTF, qui restent utilisées.

---

## 4. Empaquetage

- Le dépôt part du source Ubuntu `geary_44.1-2build2.dsc`, téléchargé depuis `archive.ubuntu.com` (sommes SHA-256 vérifiées).
- Le patch Ubuntu `Support-GNOME-42-dark-theme-preference.patch` est déjà appliqué dans l'arborescence. `debian/patches/series` est donc vide, pour que `dpkg-buildpackage` ne tente pas de l'appliquer une seconde fois.
- `debian/changelog` comporte deux nouvelles entrées : `44.1-2build2+3panes1` et `44.1-2build2+3panes2`. Le suffixe `+3panesN` rend la version **plus récente** que l'officielle `44.1-2build2`. `apt` la considère donc comme une mise à jour, mais une future version officielle (par exemple `44.1-2ubuntu1`) la remplacera, d'où le `apt-mark hold`.

---

## Fichiers modifiés

```
debian/changelog                                       |  14 +
debian/patches/series                                  |   2 +-
desktop/org.gnome.Geary.gschema.xml                    |  12 +
src/client/application/application-main-window.vala    |  62 +
src/client/components/components-pane-bin.vala         | 144 + (nouveau)
src/client/conversation-list/conversation-list-view.vala |  4 +-
src/client/conversation-viewer/conversation-viewer.vala  |  2 +-
src/client/folder-list/folder-list-tree.vala           |   4 +-
src/client/meson.build                                 |   1 +
ui/application-main-window.ui                          |  38 +-
```
