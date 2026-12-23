# Modifications apportées à Geary 44.1

Les sections 1 à 29 datent d'avant le [changement de nom](#30-geary-devient-epistola) : elles parlent de Geary, de `org.gnome.Geary` et de `~/.cache/geary`, devenus Epistola, `io.github.mrp1xel.Epistola` et `~/.cache/epistola`.

Ce document décrit ce qui a été modifié par rapport au paquet officiel d'Ubuntu `geary 44.1-2build2`, et pourquoi.

- [1. Afficher les trois panneaux sur un écran étroit](#1-afficher-les-trois-panneaux-sur-un-écran-étroit)
- [2. Redimensionner les panneaux par glisser-déposer](#2-redimensionner-les-panneaux-par-glisser-déposer)
- [3. Emails vides : le correctif des polices](#3-emails-vides--le-correctif-des-polices)
- [5. Bouton « Se désabonner »](#5-bouton--se-désabonner-)
- [6. Archiver ou supprimer au survol](#6-archiver-ou-supprimer-au-survol)
- [7. Boîtes intelligentes](#7-boîtes-intelligentes)
- [8. Traductions](#8-traductions)
- [9. Recherche : résultats corrects et mis à jour en temps réel](#9-recherche--résultats-corrects-et-mis-à-jour-en-temps-réel)
- [10. Détails de l'en-tête](#10-détails-de-len-tête)
- [11. Étoile jaune](#11-étoile-jaune)
- [12. Tag « Important » et filtre de la liste](#12-tag--important--et-filtre-de-la-liste)
- [13. Couleur des dossiers et des boîtes intelligentes](#13-couleur-des-dossiers-et-des-boîtes-intelligentes)
- [14. Logo de l'expéditeur](#14-logo-de-lexpéditeur)
- [15. Police d'écriture](#15-police-décriture)
- [16. Vidéos YouTube et cartes Google Maps](#16-vidéos-youtube-et-cartes-google-maps)
- [17. Ajout d'un compte Gmail ou Outlook](#17-ajout-dun-compte-gmail-ou-outlook)
- [18. Nouvel email dans sa propre fenêtre](#18-nouvel-email-dans-sa-propre-fenêtre)
- [19. Boîte unifiée « Tous les non lus »](#19-boîte-unifiée--tous-les-non-lus-)
- [20. Correction de la boîte unifiée](#20-correction-de-la-boîte-unifiée)
- [21. Liste des emails à la Apple Mail](#21-liste-des-emails-à-la-apple-mail)
- [22. Compteurs et réorganisation des boîtes intelligentes](#22-compteurs-et-réorganisation-des-boîtes-intelligentes)
- [23. Réorganiser les dossiers par glisser-déposer](#23-réorganiser-les-dossiers-par-glisser-déposer)
- [24. Boîtes intelligentes vides au démarrage, image de glissement, bulles](#24-boîtes-intelligentes-vides-au-démarrage-image-de-glissement-bulles)
- [25. Plantage au déplacement d'un dossier, compteurs incomplets](#25-plantage-au-déplacement-dun-dossier-compteurs-incomplets)
- [26. Boîtes intelligentes modernisées, thèmes de couleurs](#26-boîtes-intelligentes-modernisées-thèmes-de-couleurs)
- [27. « Tous les non lus » vide malgré un compteur, emails anciens jamais chargés](#27--tous-les-non-lus--vide-malgré-un-compteur-emails-anciens-jamais-chargés)
- [28. Signatures, comptes repliés au lancement](#28-signatures-comptes-repliés-au-lancement)
- [29. Email refusé : ne plus bloquer la boîte d'envoi](#29-email-refusé--ne-plus-bloquer-la-boîte-denvoi)
- [30. Geary devient Epistola](#30-geary-devient-epistola)
- [31. Suivi des colis](#31-suivi-des-colis)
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

## 5. Bouton « Se désabonner »

Inspiré de la bannière d'Apple Mail pour les listes de diffusion.

**Principe** : presque toutes les newsletters contiennent l'en-tête standard `List-Unsubscribe` ([RFC 2369](https://www.rfc-editor.org/rfc/rfc2369)). Il donne une ou plusieurs adresses de désinscription entre chevrons :

```
List-Unsubscribe: <mailto:unsub@liste.exemple?subject=unsubscribe>, <https://exemple.com/u/abc>
```

**Modifications** :

- `src/engine/rfc822/rfc822-message.vala` : deux nouvelles propriétés en lecture seule, `list_unsubscribe` et `list_unsubscribe_post`. Elles lisent les en-têtes du message GMime.
- `src/client/conversation-viewer/conversation-message.vala` :
  - `get_unsubscribe_uri()` extrait les adresses entre chevrons et préfère un lien **web** (`https://` ou `http://`) à un `mailto:`, parce qu'il fonctionne sans envoyer d'email ;
  - `update_unsubscribe_info_bar()`, appelée dans `load_message_body()`, ajoute une `Components.InfoBar` avec un bouton « Se désabonner » et une croix de fermeture ;
  - le bouton passe l'adresse à `on_link_activated()`, comme un lien cliqué dans le message. Un lien web s'ouvre alors dans le navigateur et un `mailto:` ouvre le compositeur de Geary, déjà rempli.

**Limite** : la désinscription « en un clic » ([RFC 8058](https://www.rfc-editor.org/rfc/rfc8058), en-tête `List-Unsubscribe-Post`), qui envoie une requête POST sans ouvrir de page, n'est pas encore utilisée. L'en-tête est déjà lu pour le permettre plus tard.

---

## 6. Archiver ou supprimer au survol

Inspiré des boutons qu'Apple Mail affiche au survol des messages.

Geary 44 affiche déjà, au survol d'une ligne, deux boutons à gauche : « lu / non lu » et « suivi ». Ils utilisent la classe CSS `conversation-ephemeral-button`, invisible sauf au survol.

**Modifications** :

- `src/client/conversation-list/conversation-list-row.vala` : `add_hover_actions()` ajoute une colonne à droite de la ligne, avec les mêmes styles :
  - **Archiver** (`mail-archive-symbolic`), seulement si le dossier implémente `Geary.FolderSupport.Archive`. C'est la même règle que celle qui active l'action Archiver de la fenêtre ;
  - **Mettre à la corbeille** (`user-trash-symbolic`), seulement si `Application.Controller.does_folder_support_trash()` l'autorise ;
  - un clic émet le nouveau signal `move_requested(row, ARCHIVE | TRASH)`.
- `src/client/conversation-list/conversation-list-view.vala` : nouveau signal `move_conversations_special(conversations, destination)`. Si la ligne survolée fait partie de la sélection, l'action porte sur toute la sélection, sinon sur cette seule conversation. C'est le même comportement que les boutons existants.
- `src/client/application/application-main-window.vala` : `on_move_conversations_special()` appelle `controller.move_conversations_special()`. C'est la même fonction que les actions Archiver et Corbeille de la barre d'outils, donc l'annulation (Ctrl+Z) fonctionne aussi.

---

## 7. Boîtes intelligentes

Inspiré des « boîtes aux lettres intelligentes » d'Apple Mail.

**Principe** : une boîte intelligente est une **recherche enregistrée**, avec un nom et une requête dans la syntaxe de la barre de recherche de Geary. On a choisi de ne pas en faire de vrais dossiers virtuels dans l'arbre des dossiers : l'arbre (`FolderList.Tree`) ne manipule que des `Geary.Folder` du moteur, et y ajouter un nouveau type aurait demandé de modifier beaucoup de code. Un clic remplit simplement la barre de recherche, ce qui réutilise tout le moteur de recherche existant.

**Modifications** :

- Nouveau fichier `src/client/components/components-smart-mailboxes.vala`, classe `Components.SmartMailboxes` :
  - un en-tête repliable « Boîtes intelligentes » avec un bouton **+** ;
  - une `Gtk.ListBox` avec une ligne par boîte : une icône, le nom, et une croix de suppression visible au survol ;
  - un clic émet `search_requested(query)` ;
  - le bouton **+** ouvre une boîte de dialogue avec deux champs, Nom et Recherche. Le second est pré-rempli avec la recherche en cours ;
  - au premier lancement, deux boîtes sont créées : « Non lus » (`is:unread`) et « Suivis » (`is:starred`).
- `desktop/org.gnome.Geary.gschema.xml` : deux nouvelles clés.

  | Clé | Type | Rôle |
  |---|---|---|
  | `smart-mailboxes` | `a(ss)` | Liste de paires (nom, requête) |
  | `smart-mailboxes-initialized` | booléen | Vrai une fois les boîtes par défaut créées, pour ne pas les recréer si vous les supprimez |

  On peut aussi les modifier en ligne de commande :

  ```bash
  gsettings get org.gnome.Geary smart-mailboxes
  gsettings set org.gnome.Geary smart-mailboxes "[('Banque', 'from:banque'), ('Factures', 'subject:facture')]"
  ```

- `src/client/application/application-main-window.vala` : la section est ajoutée sous la liste des dossiers (`folder_box`), au-dessus de la barre d'état. Un clic appelle `show_search_bar(query)`.
- `ui/geary.css` : la croix de suppression n'apparaît qu'au survol d'une ligne.

---

## 8. Traductions

Les nouveaux textes sont écrits en anglais dans le code, comme le reste de Geary, et traduits en français dans `po/fr.po` (section « Local patch (geary-customized) »). « Archive conversation » existait déjà dans Geary : sa traduction est réutilisée.

---

## 9. Recherche : résultats corrects et mis à jour en temps réel

Fichier : `src/engine/app/app-search-folder.vala`, classe `Geary.App.SearchFolder`.

**Bug corrigé : une recherche sans résultat gardait l'ancienne liste.** `do_search_async()` ne retirait les anciens résultats que si la nouvelle recherche trouvait au moins un email (`if (id_results != null)`). Quand on passait d'une recherche qui trouvait des emails à une recherche qui n'en trouvait aucun, la liste continuait d'afficher les anciens. Ce bug est présent dans Geary 44.1 d'origine, aussi pour la barre de recherche normale. Le retrait des anciens résultats est maintenant fait dans tous les cas, avec un ensemble vide si rien n'est trouvé.

**Mise à jour en temps réel.** Le dossier de recherche écoutait les emails ajoutés et supprimés, mais pas les changements de drapeaux. Il écoute maintenant `Account.email_flags_changed` :

- `on_account_email_flags_changed()` transmet à `refresh()` **tous** les emails modifiés, pas seulement ceux déjà dans les résultats, pour qu'un email qui se met à correspondre puisse être ajouté ;
- `refresh()` relance la requête limitée à ces emails (`local_search_async(..., search_ids)`) ;
- les emails affichés qui ne correspondent plus sont retirés, et ceux qui correspondent désormais sont ajoutés ;
- exception : un email qui vient de passer à **lu** n'est pas retiré tout de suite. Ouvrir un email le marque comme lu, et il ne doit pas disparaître de « Non lus » (`is:unread`) pendant qu'on le lit. Il sera retiré à la prochaine exécution de la recherche. Cette exception ne vaut que pour les recherches qui contiennent `is:unread` (`query_has_unread_term()`) : dans « Suivis », un email déjà lu dont on retire l'étoile disparaît bien tout de suite ;
- comme les autres mises à jour, le tout est protégé par `result_mutex` et annulé si la recherche change entre-temps.

**Requêtes normalisées.** Dans les boîtes intelligentes, `normalize_query()` supprime l'espace tapée après un opérateur (`from: alice` devient `from:alice`). Sans ça, la barre de recherche lit `from:` comme un mot ordinaire.

---

## 10. Détails de l'en-tête

Inspiré du menu « Afficher › Message › Tous les en-têtes » d'Apple Mail.

Fichier : `src/client/conversation-viewer/conversation-message.vala`.

- `add_header_details()`, appelée dans `load_message_body()`, ajoute un `Gtk.Expander` **Détails de l'en-tête** sous la grille des en-têtes, dans `header_revealer`. Il n'est donc visible que lorsque l'email est déplié.
- Le dépliant contient une grille de champs sélectionnables (copiables) : date complète (`%c`, heure locale), `Return-Path`, `Message-ID`, `X-Mailer` ou `User-Agent`, et le résumé de l'authentification. Un champ absent n'est pas affiché.
- `summarise_authentication()` lit l'en-tête `Authentication-Results` et en extrait le premier résultat de chaque méthode (`spf=`, `dkim=`, `dmarc=`, `arc=`). Exemple : `DKIM : pass · SPF : pass · DMARC : pass`.
- Un second dépliant, **En-tête complet**, affiche l'en-tête brut (`RFC822.Message.get_header()`) en police à chasse fixe, dans une zone défilante de 300 px au maximum, avec un bouton **Copier**.

---

## 11. Étoile jaune

- `ui/geary.css` : l'étoile des lignes marquées (`row.conversation-list.starred .flagged-button`) et celle de l'email ouvert sont dessinées en `#f5c211`, le jaune de la palette GNOME.
- `ui/conversation-email.ui` : classe CSS `geary-starred-button` ajoutée au bouton « Retirer l'étoile » de l'email ouvert, pour pouvoir le colorer.

---

## 12. Tag « Important » et filtre de la liste

**Le drapeau.** Geary ne connaissait que quelques drapeaux (non lu, étoile, brouillon…).

- `src/engine/api/geary-email-flags.vala` : nouveau drapeau `EmailFlags.IMPORTANT` et `is_important()`.
- `src/engine/imap/message/imap-message-flag.vala` et `src/engine/imap/api/imap-email-flags.vala` : il correspond au mot-clé IMAP `$label1`, dans les deux sens (lecture des drapeaux du serveur, envoi des modifications). C'est le mot-clé du tag « Important » de Thunderbird, pour que les deux logiciels se comprennent.
- `src/engine/app/app-conversation.vala` : `Conversation.is_important()`.
- `src/client/util/util-email.vala` : opérateur de recherche `is:important`.
- `src/client/application/application-controller.vala` : `mark_conversations()` accepte le nouveau drapeau.

**L'interface.**

- `application-main-window.vala` : actions `mark-conversation-important` et `mark-conversation-unimportant`, activées selon la sélection comme pour l'étoile.
- `conversation-list-view.vala` : entrée « Marquer comme important » ou « Retirer le tag Important » dans le menu contextuel.
- `conversation-list-row.vala` : bouton **!** (`mail-mark-important-symbolic`) sous l'étoile, dans la colonne de gauche. Il apparaît au survol, et reste visible en rouge (`#e01b24`) sur les lignes importantes (classe `important`).

**Le filtre.**

- Nouveau fichier `src/client/components/components-conversation-list-filter-bar.vala` : rangée de quatre boutons-icônes liés (`Gtk.RadioButton` en mode bouton), placée au-dessus de la liste dans `application-main-window.vala`. L'étoile est jaune et le ! rouge. Elle émet `filter_changed`.
- `conversation-list-view.vala` : `set_filter_mode()` pose une fonction de filtre sur la `Gtk.ListBox`.
  - Le filtre est strict, y compris pour la conversation ouverte. En changeant de filtre, une conversation ouverte qui ne correspond pas est masquée et désélectionnée.
  - Exception : la conversation ouverte alors qu'elle correspondait au filtre (`filter_pinned`) reste visible pendant la lecture, par exemple quand l'ouvrir la marque comme lue avec le filtre « Non lus ». Elle est masquée dès qu'une autre est ouverte ou que le filtre change. Le filtre est réévalué quand la sélection change.
  - Chaque ligne appelle `changed()` quand ses drapeaux changent, pour être réévaluée aussitôt.
  - Geary charge les conversations au fil du défilement. Quand le filtre laisse moins de 25 lignes visibles, `maybe_load_more_filtered()` demande les conversations suivantes, jusqu'à 2000, et s'arrête quand plus rien n'arrive.

---

## 13. Couleur des dossiers et des boîtes intelligentes

- Nouveau fichier `src/client/components/components-folder-colors.vala`, classe `Components.FolderColors`, partagée par toute l'application.
  - Les couleurs sont enregistrées dans la clé GSettings `folder-colors` (`a{ss}`), par dossier (`folder:<compte>:<chemin>`) et par boîte intelligente (`smart:<nom>`). Le bleu par défaut, `#3584e4`, n'est pas enregistré.
  - `get_icon()` dessine l'icône symbolique dans la couleur voulue (`Gtk.IconInfo.load_symbolic`), avec un cache.
  - `choose()` ouvre un `Gtk.ColorChooserDialog`, avec un bouton **Par défaut**.
- `src/client/sidebar/sidebar-tree.vala` : la fonction de rendu des icônes remplace l'icône d'un dossier par sa version colorée, sauf sur la ligne sélectionnée.
- `folder-list-abstract-folder-entry.vala` : les dossiers implémentent `Sidebar.Contextable`, pour le menu contextuel **Couleur…**.
- `folder-list-tree.vala` : la liste est redessinée quand une couleur change.
- `components-smart-mailboxes.vala` : icône colorée et clic droit **Couleur…** sur chaque boîte.

---

## 14. Logo de l'expéditeur

Inspiré d'Apple Mail, qui affiche les logos BIMI.

Nouveau fichier : `src/client/components/components-sender-logos.vala`, classe `Components.SenderLogos`.

- **Domaine** : `base_domain()` prend le domaine enregistrable (`Soup.tld_get_base_domain`), donc `news.example.co.uk` donne `example.co.uk`. Les fournisseurs d'adresses personnelles sont ignorés (`PERSONAL_DOMAINS`).
- **Recherche**, sur le seul domaine de l'expéditeur :
  1. enregistrement DNS BIMI `default._bimi.<domaine>`, qui donne l'adresse du logo SVG officiel ;
  2. les icônes déclarées par la page d'accueil (`<link rel="icon">`, `apple-touch-icon`…), de la plus grande à la plus petite, d'après l'attribut `sizes` (un SVG compte comme très grand) ;
  3. `https://<domaine>/apple-touch-icon.png`, puis la même adresse avec `www.` ;
  4. `https://<domaine>/favicon.ico`.

  La première image d'au moins 32 × 32 pixels est retenue. Les téléchargements sont limités à 512 Ko et 6 secondes, et une réponse qui n'est pas une image est ignorée.
- **Image** : le logo est centré sur un carré blanc de 96 pixels, avec une marge pour ne pas être coupé par l'avatar rond.
- **Cache** : `~/.cache/geary/sender-logos/<domaine>.png`, ou `<domaine>.none` si rien n'a été trouvé, réessayé après 7 jours. Deux emails du même domaine ouverts en même temps ne font qu'une recherche.
- **Sécurité** : `is_authenticated()` lit **tous** les en-têtes `Authentication-Results` (un serveur peut en ajouter un par vérification), réunis par `RFC822.Message.get_all_header_values()`. Les commentaires entre parenthèses sont retirés d'abord : celui de Cloudflare, `(2048-bit key; secure)`, contient un point-virgule qui coupait le résultat en deux. Le logo n'est affiché que si `dmarc=pass` (avec `header.from` du même domaine), ou à défaut `dkim=pass` signé par le même domaine. `is_own_domain()` accepte aussi le domaine de l'adresse du compte et celui de son serveur IMAP : le courrier interne du fournisseur n'a souvent pas ces en-têtes.
- `conversation-message.vala` : `update_sender_logo()`, appelée quand le corps du message est chargé, remplace l'image de l'avatar (`Hdy.Avatar.loadable_icon`) si le contact n'a pas de photo. `load_contacts()` réapplique le logo si les contacts se chargent après.
- Réglage GSettings `load-sender-logos` (activé par défaut).

---

## 15. Police d'écriture

Nouveau fichier : `src/client/components/components-font-settings.vala`, classe `Components.FontSettings`, partagée par l'application.

- **Réglages** : clés GSettings `custom-font-family` (vide = police du bureau) et `custom-font-size` (0 = taille du bureau). `combine()` remplace la famille et la taille dans une description de police du bureau.
- **Interface** : `apply_to_interface()`, appelée au démarrage dans `application-client.vala`, règle `Gtk.Settings.gtk-font-name`. Si le bureau la réécrit (quand sa propre police change), elle est réappliquée.
- **Emails** : dans `components-web-view.vala`, la propriété `document_font`, liée à la police de document du bureau, passe par `combine()` avant de régler la police par défaut de WebKit. Les vues se mettent à jour quand le choix change. Le compositeur, qui est aussi une `WebView`, suit le même réglage.
- **Téléchargement** : `download()` interroge l'API CSS de Google Fonts (`fonts.googleapis.com/css2`) pour les graisses 400 et 700, en italique quand il existe, avec un agent utilisateur simple qui obtient des fichiers TrueType et non WOFF. Seuls les fichiers de `fonts.gstatic.com` sont téléchargés (8 Mo au maximum chacun), dans `~/.local/share/fonts/geary/<police>/`. Ensuite `fc-cache` est lancé, et `gtk-fontconfig-timestamp` est mis à jour pour que GTK et Pango voient la police sans redémarrer.
- **Préférences** : `components-preferences-window.vala` ajoute un groupe **Police d'écriture** à la page Préférences, avec trois lignes :
  - **Police** : liste déroulante avec la police du bureau, `FontSettings.SUGGESTED` (marquées « à télécharger » si absentes, téléchargées quand on les choisit) et **Autre police installée…** (`Gtk.FontChooserDialog` limité aux familles) ;
  - **Taille** ;
  - **Télécharger depuis Google Fonts** : champ de saisie et bouton. Le résultat ou l'erreur s'affiche sous le titre.

---

## 16. Vidéos YouTube et cartes Google Maps

**Détection** : nouveau fichier `src/client/components/components-media-links.vala`, espace de noms `Components.MediaLinks`.

- `find()` parcourt le corps de l'email (HTML ou texte) à la recherche d'adresses web, retire la ponctuation finale, et garde les vidéos et cartes sans doublon, 3 au maximum.
- `classify()` reconnaît :
  - YouTube : `youtube.com/watch?v=`, `youtu.be/`, `/shorts/`, `/embed/`, `/live/`, `/v/`, sur `youtube.com`, `m.`, `music.` et `youtube-nocookie.com`. L'identifiant doit faire 11 caractères. Le départ `t=` ou `start=` (`90`, `90s`, `1m30s`) est repris. Le lecteur est `https://www.youtube-nocookie.com/embed/<id>?rel=0&start=…` ;
  - Google Maps : paramètre `q=` ou `query=`, chemins `/maps/place/<lieu>`, `/maps/search/<recherche>` et `/@lat,lng,zoomz`. La carte est `https://maps.google.com/maps?q=…&z=…&output=embed`, que Google redirige vers sa page d'intégration officielle. Les itinéraires `/maps/dir/` sont ignorés ;
  - les liens courts `maps.app.goo.gl` et `goo.gl/maps`, résolus au moment de l'affichage.

**Affichage** : nouveau fichier `src/client/components/components-media-embed.vala`, classe `Components.MediaEmbed`.

- Un titre (« Vidéo YouTube » ou « Carte Google Maps ») et un lien **Ouvrir dans le navigateur**.
- Un `WebKit.WebView` à part, pas celui de l'email, avec un contexte web **éphémère** partagé par tous les lecteurs : aucun cookie ni stockage n'est conservé. JavaScript y est activé (le lecteur en a besoin), le stockage local HTML5 désactivé, la lecture ne démarre qu'au clic.
- La vidéo est chargée directement, avec l'en-tête `Referer: https://localhost/` : YouTube refuse les intégrations sans référent (« erreur 153 »), et WebKit n'envoie pas de référent au cadre d'une page chargée depuis une chaîne. La carte, elle, est chargée dans un `<iframe>` d'une petite page HTML d'origine `https://localhost/`.
- `decide_policy` : une ouverture de fenêtre, ou un clic qui remplacerait la page, est ignoré et ouvert dans le navigateur.
- La molette fait défiler la conversation, en modifiant directement sa barre de défilement, sauf avec Ctrl. Une première version renvoyait une copie de l'événement à la fenêtre de la conversation : la libération de la copie détruisait cette fenêtre et faisait planter Geary.
- Taille : la vidéo prend la largeur disponible, 640 pixels au maximum (`Hdy.Clamp`), et sa hauteur en est déduite au format 16:9. La vue web ne demande aucune largeur, pour que sa taille ne détermine jamais la largeur qu'on lui donne, et les premières allocations, vides, sont ignorées : sinon la vidéo restait réduite à quelques pixels. La carte fait 320 pixels de haut sur toute la largeur.
- Liens courts : suivis sans redirection automatique (5 sauts au plus) jusqu'à une adresse Google Maps complète. Sinon, un message indique que la carte ne peut pas être affichée.

**Décodeur** : sans `gstreamer1.0-libav`, le moteur web ne peut lire ni l'AAC ni l'Opus en streaming (MSE). Le lecteur YouTube s'arrête alors sur l'erreur interne `html5.missingapi` et reste noir. `debian/control` ajoute donc `Recommends: gstreamer1.0-libav`.

**Intégration** : `conversation-message.vala`, `add_media_embeds()`, appelée après le chargement du corps, place les lecteurs sous la vue web de l'email.

**Réglages** : clés GSettings `embed-media` et `embed-media-autoload`, toutes deux activées par défaut. Elles apparaissent dans un groupe **Vidéos et cartes** de la page Préférences. Sans chargement automatique, un bouton **Afficher la vidéo** ou **Afficher la carte** charge chaque lecteur.

---

## 17. Ajout d'un compte Gmail ou Outlook

Geary ajoute les comptes Gmail et Outlook via les « Comptes en ligne » de GNOME. Il demandait aux Paramètres d'ouvrir directement « ajouter un compte Google » (commande `launch-panel` avec les arguments `add`, `google`). Les Paramètres de GNOME 46 fournis avec Zorin OS 18 se ferment aussitôt avec cette commande : rien ne s'affichait.

`accounts-manager.vala` : `add_goa_account()` ouvre maintenant le panneau **Comptes en ligne** sans argument, et c'est vous qui y choisissez **Google** ou **Microsoft**. `open_goa_settings()` accepte une action nulle pour cela. Une fois le compte ajouté dans GNOME, Geary le détecte tout seul.

---

## 18. Nouvel email dans sa propre fenêtre

`application-main-window.vala`, `show_composer()` : un nouvel email, qui ne répond à aucun email et n'en transfère aucun (`context_type == NONE`), s'ouvre dans une fenêtre indépendante au lieu de prendre la place de la conversation. Les réponses et les transferts restent intégrés à la conversation.

`composer-window.vala` : la position « centrée » est fixée **avant** l'affichage de la fenêtre. Fixée après, comme dans le code d'origine, elle était ignorée et la fenêtre s'ouvrait à un endroit quelconque.

---

## 19. Boîte unifiée « Tous les non lus »

Une entrée fixe **Tous les non lus**, en tête de la section Boîtes intelligentes, réunit les emails non lus de tous les comptes dans une seule liste.

- **Recherche** (`application-main-window.vala`, `show_unified_unread()`) : pour chaque compte, un dossier de recherche `Geary.App.SearchFolder` avec la requête `is:unread`, et son propre `ConversationMonitor`. Ils profitent des correctifs des boîtes intelligentes : mise à jour en temps réel, et l'email en cours de lecture reste affiché.
- **Liste fusionnée** (`conversation-list-model.vala`, `conversation-list-view.vala`) : le modèle de la liste accepte plusieurs moniteurs (`Model.merged`, `set_monitors`) et trie ensemble leurs conversations par date. « Charger plus » s'applique à tous.
- **Identification du compte** (`conversation-list-row.vala`, `show_account()`) : chaque ligne a une **barre de couleur** à gauche et une **étiquette** au nom du compte avant l'expéditeur ; l'adresse du compte s'affiche au survol de l'étiquette. Les couleurs viennent de `components-account-colors.vala` : une palette de 8 couleurs, attribuées dans l'ordre d'ajout des comptes, pour que chaque compte garde la sienne.
- **Le bon compte pour chaque action** : à l'ouverture d'un email, la fenêtre bascule sur le compte de cet email, pour que les réponses partent du bon compte. Les boutons au survol (archiver, corbeille, étoile, Important) agissent sur le dossier du compte de chaque conversation (`group_by_folder()`).
- **Titre** : « Tous les non lus », sous-titre « Tous les comptes ». Choisir un dossier quitte la boîte unifiée et libère ses recherches (`stop_unified()`).
- Sa couleur se change d'un clic droit, comme les autres boîtes.

---

## 20. Correction de la boîte unifiée

La boîte « Tous les non lus » (section 19) cherchait `is:unread` sur **tout le compte**, hors Brouillons/Spam/Corbeille. Sur un compte Gmail, cela remonte aussi les libellés que la personne ne regarde jamais : une règle de filtrage peut classer et archiver automatiquement des emails (ici un libellé « no reply », 934 messages non lus), et Gmail recopie le même message, avec le même indicateur non lu, dans « Tous les messages » et « Important ». La boîte de réception, elle, restait bien vide.

`application-main-window.vala`, `show_unified_unread()` : au lieu d'une recherche `is:unread` par compte, un `ConversationMonitor` est ouvert sur la **vraie boîte de réception** de chaque compte (`AccountContext.inbox`), et le filtre **Non lus** déjà existant (section « Liste filtrée », l'icône au-dessus de la liste) s'applique dessus. La personne peut encore choisir un autre filtre (Suivis, Important) ou revenir à Tous une fois dans la boîte unifiée ; `Components.ConversationListFilterBar.set_active_mode()` met l'icône correspondante en surbrillance sans qu'un clic soit nécessaire.

---

## 21. Liste des emails à la Apple Mail

Présentation de la liste des conversations inspirée d'Apple Mail (fichiers `ui/geary.css` et `conversation-list-row.vala`, `conversation-list-row.ui`) :

- **Expéditeur toujours en gras** ; l'objet est toujours en demi-gras ; seul un **petit point** (`media-record-symbolic`, 10px, coloré dans la couleur d'accentuation du thème) distingue un message non lu, au lieu d'un objet en gras conditionnel et d'une icône d'enveloppe.
  - *Depuis la 1.0.2* : l'expéditeur et l'objet ne sont en gras que si le message est non lu.
- **Aperçu sur 2 lignes**, toujours affiché à la même opacité adoucie (0,65), au lieu d'une ligne qui s'assombrissait seulement si non lu.
- **Ligne sélectionnée** : un fond plein et arrondi (`border-radius: 10px`, marge de 1px/6px) rempli de la couleur d'accentuation du thème (`@theme_selected_bg_color`), texte en blanc — la « carte » bleue d'Apple Mail, dans la couleur du thème choisi par la personne (testé avec le thème Zorin Green : la carte est verte, pas bleue, ce qui est voulu).
- Une **ligne de séparation fine** entre les messages (`alpha(currentColor, 0.08)`), au lieu de s'en remettre entièrement au thème système.
- La colonne des icônes de gauche passe de 36 à 22 pixels, l'étoile (déjà jaune) et le point ne restent visibles que non lu/suivi/survol, comme avant.
- **Non fait** : l'icône de pièce jointe. Geary ne garde pas, pour chaque message de la liste, une information bon marché « a une pièce jointe » : il faudrait récupérer la structure du message (IMAP BODYSTRUCTURE) pour chaque email de chaque conversation affichée, un changement du moteur bien plus large que cosmétique. Je ne l'ai pas fait ici.
- Vérifié avec une maquette hors écran, chargeant le CSS réel sur une mise en page équivalente, avant de livrer le paquet.

---

## 22. Compteurs et réorganisation des boîtes intelligentes

**Compteurs** : chaque boîte intelligente (et la boîte unifiée) affiche maintenant son nombre total de messages et, dans une pastille, son nombre de non lus (masquée s'il est nul).

- Pour la boîte unifiée (section 19), les nombres viennent directement des propriétés de la vraie boîte de réception de chaque compte (`email_total`/`email_unread`), additionnées. Recalculés à chaque rafraîchissement de la barre d'en-tête (`update_headerbar()`), et à l'arrivée d'un nouveau compte.
- Pour chaque boîte intelligente, `application-main-window.vala` ouvre **deux `Geary.App.SearchFolder`** sur le compte courant : un avec la requête de la boîte, un avec la même requête suivie de `is:unread`. Ils utilisent la même mécanique que la recherche normale (`Util.Email.SearchExpressionFactory`), se tiennent à jour tout seuls (le moteur les recalcule à chaque changement d'indicateur ou de message), et sont reconstruits quand le compte sélectionné change (`rebuild_mailbox_counts()`, un numéro de génération évite qu'un calcul obsolète n'écrase un calcul plus récent si le compte change vite).
- `components-smart-mailboxes.vala` expose `get_entries()`, `set_mailbox_counts()`, `set_unified_counts()` et `clear_mailbox_counts()` ; chaque ligne garde ses deux étiquettes de compte (`total_label`, `unread_label`) via `set_data`.
- Les comptes affichés sont ceux du compte **actuellement sélectionné**, comme la recherche elle-même : changer de compte change les nombres.

**Réorganisation par glisser-déposer** : les boîtes intelligentes (pas la boîte unifiée, toujours en tête) se déplacent par glisser-déposer, grâce au mécanisme de glisser-déposer standard de GTK (`Gtk.drag_source_set`/`Gtk.drag_dest_set`, cible interne `GEARY_SMART_MAILBOX_ROW`). Déposer une boîte sur une autre la place à cet endroit ; le nouvel ordre est aussitôt écrit dans la clé GSettings `smart-mailboxes`, ce qui déclenche `reload()` puis `entries_changed()`, et donc un nouveau calcul des compteurs.

- Correctif : une ligne de liste GTK n'a pas de fenêtre propre et ne peut pas démarrer un glissement. Le contenu de chaque ligne est donc placé dans une `Gtk.EventBox`, qui sert de source ; pendant le glissement, l'image de la ligne suit le pointeur. Les données déposées sont lues avec leur longueur (elles ne sont pas terminées par un zéro).
- Portée des boîtes intelligentes (choix de l'utilisateur) : elles rassemblent **tous les comptes** et cherchent **dans tous les dossiers**, sauf Brouillons, Spam et Corbeille (les exclusions habituelles de la recherche de Geary). Un email présent dans plusieurs libellés Gmail (et dans « Tous les messages ») n'est compté qu'une fois.
- Pour chaque boîte et chaque compte, `application-main-window.vala` garde deux `Geary.App.SearchFolder` (la requête, et la requête suivie de `is:unread`). Les nombres affichés sont la somme sur les comptes. Cliquer sur la boîte ouvre la première de ces recherches de chaque compte, fusionnées dans une seule liste avec la couleur du compte sur chaque email (le même mécanisme que la boîte « Tous les non lus », généralisé dans `show_merged()`). La liste et les compteurs viennent donc des mêmes recherches et concordent toujours.
- Les nombres portent sur les emails que Geary a déjà téléchargés sur l'ordinateur, comme la recherche elle-même.
- La boîte « Tous les non lus » n'affiche plus que son nombre de non-lus : son total (tous les emails des boîtes de réception) prêtait à confusion.
- **Ligne de dépôt** : pendant le glissement d'une boîte intelligente, une ligne de la couleur d'accentuation montre où elle sera placée (au-dessus ou au-dessous de la boîte survolée, selon la moitié de la ligne). Classes CSS `geary-drop-above`/`geary-drop-below`.
- **Compteurs en direct** : les recherches de comptage ne gardent plus un email qui vient d'être lu dans les résultats « non lus » (`SearchFolder.keep_read_email = false`), donc le nombre baisse dès la lecture. Ouvrir une boîte intelligente crée ses propres recherches, qui gardent ce comportement, pour qu'un email ne disparaisse pas de la liste pendant qu'on le lit. Le nombre de « Tous les non lus » suit les boîtes de réception de tous les comptes, pas seulement celle du compte sélectionné.

## 23. Réorganiser les dossiers par glisser-déposer

Les dossiers de la colonne de gauche (dossiers spéciaux comme les dossiers et libellés créés par l'utilisateur) se déplacent par glisser-déposer, **à l'intérieur d'un même compte et d'un même niveau** : on ne peut pas faire passer un dossier d'un compte à un autre ni dans un autre dossier, ce qui reviendrait à le déplacer sur le serveur. Une ligne montre où le dossier sera placé, et seulement là où il peut aller.

- `sidebar-tree.vala` : le `Gtk.TreeView` de la barre latérale active une source de glissement seulement quand on appuie sur une ligne déplaçable (`can_reorder()`), avec une cible interne `GEARY_SIDEBAR_ROW`. Pendant le glissement, `set_drag_dest_row(BEFORE/AFTER)` dessine la ligne d'insertion ; au dépôt, `reorder_entry()` est appelé. Le glisser-déposer des conversations vers un dossier fonctionne comme avant.
- **Comptes entiers** : en faisant glisser le nom d'un compte (le titre de son bloc), on déplace tout le bloc. La section « Boîtes de réception » suit le même ordre. L'ordre est enregistré dans la clé `account-order`, distincte de l'ordre interne des comptes pour que leur couleur ne change pas.
- Une boîte intelligente limitée aux non-lus (`is:unread`) n'affiche plus que sa pastille : son total était le même nombre, qui baissait à la lecture.
- `folder-list-tree.vala` : implémente ces trois méthodes pour les dossiers d'un même compte et d'un même parent.
- `folder-list-folder-order.vala` (nouveau) : l'ordre choisi est enregistré dans la nouvelle clé GSettings `folder-order` (liste de clés « identifiant du compte + chemin du dossier »). Les comparateurs de `folder-list-account-branch.vala` le consultent en premier ; les dossiers jamais déplacés gardent l'ordre habituel, après ceux qui l'ont été. Le curseur change et la boîte se déplace une fois déposée, mais rien n'indique à l'avance où elle atterrira.
- Vérifié avec une maquette hors écran du rendu des lignes et de leurs compteurs.

---

## 24. Boîtes intelligentes vides au démarrage, image de glissement, bulles

- **Boîtes intelligentes vides** : au démarrage, les comptes déjà ouverts sont ajoutés par `add_account()` sans passer par `on_account_available`, donc aucune recherche n'était lancée tant qu'on ne modifiait pas la liste des boîtes. `add_account()` les planifie désormais (`queue_rebuild_mailbox_counts()`). Une recherche créée après le chargement des dossiers exclut aussi Corbeille, Spam et Brouillons déjà connus (correctif dans le constructeur de `SearchFolder`).
- **Image de glissement** : une petite étiquette arrondie et translucide avec le nom (`Sidebar.Tree.drag_icon()`), à la place de l'image opaque de la ligne.
- **Bulles** : les compteurs de la colonne des dossiers (`count-badge.vala`) et des boîtes intelligentes (`.geary-bubble`) sont ronds, de la couleur d'accentuation, avec un léger reflet. Sur la ligne sélectionnée, les couleurs sont inversées.

---

## 25. Plantage au déplacement d'un dossier, compteurs incomplets

- **Plantage** : déposer un dossier fermait Geary. `FolderOrder.set_order()` passait à `set_strv()` le tableau de `Gee.to_array()`, qui n'est pas terminé par un nul. La liste est maintenant construite élément par élément. Le déplacement des comptes n'était pas touché.
- **Compteurs incomplets** : les recherches du compte Gmail partaient avant l'ouverture de sa base (« Database not open ») et n'étaient pas relancées. Un compte n'est désormais cherché qu'une fois sa boîte de réception connue, et `on_folders_available` relance le calcul quand un autre compte devient prêt.
- **Ligne de dépôt des dossiers** : un trait de la couleur d'accentuation, au-dessus ou au-dessous du dossier survolé.
- Vérifié dans Geary sur un serveur X séparé (déplacement d'un dossier, compteurs), et le trait sur un banc d'essai de la colonne.

---

## 26. Boîtes intelligentes modernisées, thèmes de couleurs

- **Boîtes intelligentes** : lignes arrondies, alignées sur la liste des dossiers et de même style, icône selon la recherche (étoile, enveloppe, personne, loupe), nombres tous alignés à droite dans des pastilles. La boîte ouverte est surlignée (`SmartMailboxes.set_active()`). La croix de suppression au survol, qui décalait les nombres, est remplacée par **clic droit → Supprimer**. L'infobulle donne le nombre de messages et de non lus au lieu de la requête.
- **Thèmes** : `components-interface-theme.vala` (palettes, application, aperçus) et `ui/interface-theme.css` (règles communes, écrites avec cinq couleurs). Clé GSettings `interface-theme`, vide pour suivre le bureau. Les couleurs sont posées sur Adwaita, présent partout, pour un résultat identique quel que soit le thème du bureau.
- **Handy et le nom du thème** : libhandy remet le thème du bureau dès que `gtk-theme-name` change. Ses gestionnaires sont bloqués pendant le changement, et le thème est réappliqué s'il est remis plus tard.
- **Compteur de « Tous les non lus »** : il disparaissait quand la liste était reconstruite (ajout, déplacement). Il est maintenant remis en place.
- Pour ajouter un thème : une ligne dans `PALETTES`.
- Vérifié dans Geary sur un serveur X séparé : changement en direct, démarrage avec un thème, retour au thème du bureau, préférences, menu, lecture et rédaction.

---

## 27. « Tous les non lus » vide malgré un compteur, emails anciens jamais chargés

- **Cause** (bug de Geary d'origine) : `FillWindowOperation` demandait les emails plus anciens avec `FORCE_UPDATE`. Cette option saute l'étape qui cherche la position du plus ancien email affiché : le serveur renvoyait donc les 20 plus récents, déjà connus, et le chargement s'arrêtait. Les non lus plus anciens que la période de téléchargement (14 jours) n'apparaissaient jamais. Le défilement dans un dossier ordinaire était touché aussi.
- **Chargement** : la demande part maintenant du plus ancien email connu et s'arrête quand le serveur n'a plus rien. `NO_UNREAD_UPDATE` évite de compter deux fois les non lus.
- **Filtre Non lus** : chaque compte est chargé jusqu'à ce que tous les non lus annoncés par le serveur soient trouvés, sans parcourir les boîtes qui n'en ont pas.
- **Synchronisation** : les emails anciens ne sont plus retirés d'un dossier affiché à l'écran.
- **Sélection automatique** : elle n'ouvre plus un email masqué par le filtre. Avec le filtre Non lus, rien ne s'ouvre tout seul, car l'email ouvert serait marqué comme lu.
- Vérifié avec de vrais comptes sur un serveur X séparé : les non lus annoncés sont tous affichés, et leur nombre ne change pas à l'ouverture de la liste.

---

## 28. Signatures, comptes repliés au lancement

**Signatures.** Geary n'avait qu'une signature par compte, sans moyen d'en changer pendant l'écriture. Le nouveau fichier `src/client/components/components-signatures.vala` contient la liste des signatures, la fenêtre d'édition et la page *Signatures* des Préférences. Trois clés GSettings les enregistrent :

| Clé | Contenu |
|---|---|
| `signatures` | identifiant, nom et HTML de chaque signature |
| `signature-common` | la signature de toutes les adresses |
| `signature-by-address` | le choix propre à une adresse ; vide pour « aucune » |

`Composer.Widget.update_signature()` prend, dans l'ordre : le choix de l'adresse, la signature réglée dans le compte (celle de Geary, qui fonctionne toujours), puis la signature commune. Le bouton *Signature* de `ui/composer-editor.ui` appelle la fonction `updateSignature` de `ui/composer-web-view.js`, qui remplace le bloc de signature. Elle crée ce bloc s'il manque, par exemple dans un brouillon écrit avec un autre logiciel. La signature d'un brouillon rouvert n'est plus écrasée.

**Comptes repliés.** `Sidebar.Branch` a une nouvelle option, `START_COLLAPSED`, utilisée par `FolderList.AccountBranch` : le bloc reste fermé quand ses dossiers sont ajoutés. Un compte ouvert le reste quand on déplace les comptes.

*Correction (1.0.2)* : au lancement, la boîte de réception du premier compte peut être sélectionnée avant que les autres comptes soient chargés. La section « Boîtes de réception » n'existe pas encore, donc la sélection ouvrait le bloc du compte. Quand la section apparaît, `FolderList.Tree.move_selection_to_inboxes()` y déplace la sélection et referme le bloc.

*Retour depuis une boîte intelligente (1.0.2)* : `Sidebar.Tree` se souvenait du dernier dossier sélectionné même après `deselect_folder()`, donc le choisir à nouveau n'était pas signalé. `clear_selection()` l'oublie. De plus, `MainWindow.selected_folder` vaut l'un des dossiers réunis quand une boîte intelligente est ouverte : `select_folder()` ne l'ignore plus dans ce cas.

## 29. Email refusé : ne plus bloquer la boîte d'envoi

Quand le serveur refusait un email, Geary considérait tout le service d'envoi en panne et s'arrêtait. Les emails suivants restaient dans la boîte d'envoi, et l'email refusé était réessayé en premier à chaque lancement.

Un refus définitif (code 5xx) de l'expéditeur, d'un destinataire ou du contenu donne maintenant l'erreur `SmtpError.MESSAGE_REJECTED`, sauf les codes qui concernent la session ou l'authentification. `Smtp.ClientService` laisse alors l'email dans la boîte d'envoi, émet `email_rejected` et passe au suivant. `Application.Controller` affiche la raison dans la fenêtre et dans une notification. Un email sans destinataire est traité de la même façon.

Les refus temporaires (4xx) et les problèmes de connexion se comportent comme avant.

**Fermeture du message (1.0.2).** La croix de `Components.InfoBar` émet seulement `response`, et rien n'écoutait celui de ce message. `MainWindow.show_info_bar()` masque maintenant le message fermé. De plus, `Components.InfoBarStack` gardait en mémoire un message qui se masquait lui-même, ce qui empêchait les suivants de s'afficher : il le retire désormais.

## 30. Geary devient Epistola

**Noms.** Le programme, le paquet et les dossiers s'appellent `epistola`, et l'identifiant de l'application est `io.github.mrp1xel.Epistola`. Rien n'est partagé avec Geary, donc les deux s'installent ensemble. Les noms internes du code (`Geary.*`, `geary.css`, `/org/gnome/Geary` pour les ressources) sont gardés : ils ne se voient pas, et facilitent la reprise de corrections de Geary. Les traductions suivent le nouveau nom, et les mentions de l'équipe de Geary restent.

**Reprise des données de Geary**, au premier lancement seulement (`src/client/util/util-migrate.vala`) :

- *Réglages* : le schéma GSettings n'a plus de chemin fixe, ce qui permet de lire avec lui ceux de Geary dans `/org/gnome/Geary/`. Seules les valeurs modifiées sont copiées, sauf `run-in-background`, qui demande aussi un fichier de démarrage.
- *Comptes et emails* : `~/.config/geary` et `~/.local/share/geary` sont copiés si Epistola n'a encore aucun compte. La base est d'abord copiée sous un autre nom : une copie interrompue n'est donc jamais prise pour une copie complète. Si Geary est ouvert, ses bases ne peuvent pas être copiées sans risque ; elles sont ignorées et les emails se téléchargent à nouveau.
- *Mots de passe* : `SecretMediator` lit ceux de Geary dans le trousseau et les enregistre sous le nom d'Epistola. Ceux de Geary restent.

Vérifié avec de faux comptes sur une session séparée, Geary fermé puis ouvert : comptes, mots de passe et signatures repris, emails repris quand Geary est fermé, et fichiers de Geary identiques avant et après.

**Copie de dossiers.** `recursive_copy()`, une fonction de Geary, s'arrêtait dès qu'un attribut ne pouvait pas être copié (`standard::size` par exemple) et laissait un dossier vide. Elle continue maintenant.

**Icônes des boutons.** Elles s'installent dans `/usr/share/epistola/icons` et non dans le dossier commun : leurs noms sont ceux des icônes de Geary, et `dpkg` aurait refusé d'installer les deux paquets.

**Icône.** Le logo est celui d'[epistola-android](https://github.com/MrP1xel/epistola-android), avec une version monochrome pour les notifications. Depuis la 1.2.1, c'est une enveloppe beige sans cadre, installée en SVG et en PNG de 16 à 512 pixels. Dans le SVG, le « E » est dessiné et non écrit : son aspect ne dépend donc pas des polices installées.

**Fenêtre « À propos » (1.1.1).** Le bouton **Nouveautés** ouvre `Dialogs.ChangelogDialog`, qui affiche `CHANGELOG.md`. Le fichier est inclus dans le programme à la compilation : il n'y a donc rien d'autre à mettre à jour à chaque version.

**Fermeture de la connexion IMAP (1.1.1).** Un serveur peut répondre avant la fin de l'appel asynchrone qui a envoyé la commande. Fermer la connexion à ce moment échouait (« Stream has outstanding operation »), ce qui faisait parfois échouer les tests du moteur. `Imap.Serializer` attend maintenant la fin de l'envoi avant de fermer. Ce défaut vient de Geary.

## 31. Suivi des colis

Le code est dans `src/client/parcels/` :

- `parcel-notice.vala` lit un email. L'expéditeur (son vrai domaine, pas le nom affiché) et l'objet suffisent à savoir s'il parle d'un colis et à quelle étape. Le corps donne le numéro de commande ou de suivi, et la date. « Demain » ou « vendredi » se comptent depuis la réception de l'email. **Pour ajouter un transporteur**, une ligne dans `senders` suffit.
- `parcel.vala` regroupe les emails : même numéro et même produit, car une commande peut partir en plusieurs colis. Le nom du produit est comparé par son début, car Amazon le coupe dans les objets.
- `parcels-store.vala` garde les colis à jour, avec un dossier de recherche par compte (`Geary.App.SearchFolder`). Le corps n'est lu que pour les emails reconnus, dans la base locale, et une seule fois.
- `parcels-pane.vala` contient la pastille de la liste et la boîte « Colis ».

La boîte « Colis » prend la place de la liste des emails, qui reste chargée mais cachée : l'email ouvert garde ainsi tous ses boutons. L'ouverture automatique du premier email y est désactivée, car elle marquerait comme lu un email que personne n'a choisi.

`SearchFolder.show_matches` évite de surligner « amazon.fr » dans les emails ouverts depuis cette boîte.

Les tests sont dans `test/client/parcels/parcels-test.vala`. Les objets et phrases d'Amazon viennent d'une configuration publique pour Home Assistant (Dam29830/ha-ma-maison-cards) ; ceux des transporteurs sont des formules générales, à compléter avec de vrais emails.

## 4. Empaquetage

- Le code part du source Ubuntu `geary_44.1-2build2.dsc`, téléchargé depuis `archive.ubuntu.com` (sommes SHA-256 vérifiées), au commit `19af281`. Le patch Ubuntu `Support-GNOME-42-dark-theme-preference.patch` y est déjà appliqué.
- Le paquet `epistola` est un paquet natif (`3.0 (native)`), avec ses propres numéros de version. `debian/changelog` garde les entrées de Geary à la suite.
- L'intégration à Apport, qui envoyait les rapports de plantage au projet Geary, est retirée.

---

## Fichiers modifiés

La liste complète des différences avec le source d'Ubuntu s'obtient avec :

```bash
git diff --stat 19af281 HEAD
```
