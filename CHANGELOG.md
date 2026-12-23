# Changelog

Toutes les différences avec [Geary](https://gitlab.gnome.org/GNOME/geary) 44.1 (paquet Ubuntu `44.1-2build2`), de la plus récente à la plus ancienne. Le détail technique est dans [docs/CHANGEMENTS.md](docs/CHANGEMENTS.md), et les nouveautés de Geary lui-même dans [docs/geary/NEWS](docs/geary/NEWS).

## 1.2.1 (23 décembre 2026)

### Modifié
- Nouvelle icône : une enveloppe beige au sceau rouge, sans cadre.

## 1.2.0 (23 décembre 2026)

### Ajouté
- **Suivi des colis dans la liste** : les emails de livraison d'Amazon et des transporteurs affichent où en est le colis et le jour prévu (« Colis expédié · Livraison demain ») à la place de l'aperçu.
- Boîte **Colis** dans les boîtes intelligentes : les colis en cours de tous les comptes, par date de livraison, avec leurs étapes et leurs emails regroupés par commande. Les colis livrés vont dans l'historique.

### Corrigé
- Dans une fenêtre étroite, choisir une boîte intelligente affiche sa liste. Il fallait sinon y aller à la main.

## 1.1.1 (23 décembre 2026)

### Ajouté
- Bouton **Nouveautés** dans la fenêtre « À propos » : il ouvre la liste des changements de chaque version.
- MrP1xel dans les crédits, avec les liens vers GitHub et Twitter.

### Corrigé
- Erreur rare à la fermeture d'une connexion au serveur, quand il répondait très vite.

## 1.0.2 (23 décembre 2026)

### Modifié
- Dans la liste, l'expéditeur et l'objet ne sont en gras que pour les emails non lus.

### Corrigé
- Après une boîte intelligente, revenir à la boîte ouverte juste avant affiche de nouveau ses emails. La liste restait vide, ou gardait ceux de la boîte intelligente.
- Le filtre au-dessus de la liste revient sur « Tous » quand on quitte « Tous les non lus ».
- Tous les comptes sont repliés au lancement. Le premier restait parfois ouvert, quand les autres étaient plus longs à charger.
- La croix ferme maintenant le message affiché en bas de la fenêtre quand un email est refusé. Elle n'avait aucun effet.
- Après la fermeture d'un message d'erreur en bas de la fenêtre, les suivants s'affichent de nouveau.

## 1.0.0 : première version d'Epistola (23 décembre 2026)

### Ajouté
- Nouveau nom et nouveau logo, le même que celui d'[Epistola pour Android](https://github.com/MrP1xel/epistola-android).
- Installation à côté de Geary, avec reprise des comptes, mots de passe, réglages et emails au premier lancement.
- Paquet `.deb` compilé et publié à chaque version.

### Corrigé
- Un email refusé par le serveur, par exemple avec une pièce jointe `.apk` vers Gmail, ne bloque plus les suivants dans la boîte d'envoi. Un message explique le refus.

### Aussi inclus
- Tout ce qui suit, développé dans [geary-customized](https://github.com/MrP1xel/geary-customized) avant le changement de nom.

---

# Avant Epistola : geary-customized

## 22 décembre 2026 (soir) : signatures

### Ajouté
- Signatures dans les Préférences : une commune à toutes les adresses, ou une par adresse.
- Bouton **Signature** dans la fenêtre d'un nouvel email, pour remplacer ou enlever celle en place.
- Ce changelog.

### Modifié
- Les dossiers de chaque compte sont repliés au lancement.
- Un brouillon rouvert garde la signature avec laquelle il a été enregistré.

## 22 décembre 2026 (après-midi) : boîtes, thèmes et médias

Commits `1a1396e` à `5b6ca1c`.

### Ajouté
- Vidéos YouTube et cartes Google Maps affichées dans les emails.
- Boîte « Tous les non lus », qui réunit tous les comptes.
- Nombre d'emails et de non-lus sur les boîtes intelligentes, qui cherchent maintenant dans tous les comptes.
- Boîtes intelligentes, dossiers et comptes déplaçables par glisser-déposer.
- Neuf thèmes de couleurs dans les Préférences.

### Modifié
- Un nouvel email s'ouvre dans sa propre fenêtre, au milieu de l'écran.
- Liste des emails façon Apple Mail.
- Boîtes intelligentes et compteurs redessinés.

### Corrigé
- Ajout d'un compte Gmail ou Outlook.
- Emails anciens qui ne se chargeaient plus depuis le serveur, ce qui laissait « Tous les non lus » vide.
- Plantages au défilement sur une vidéo et au déplacement d'un dossier.

## 22 décembre 2026 (matin) : recherche et personnalisation

Commits `c57ab51` à `970389a`.

### Ajouté
- Bouton pour se désabonner d'une newsletter.
- Archiver ou supprimer depuis la liste, au survol.
- Boîtes intelligentes.
- Détails de l'en-tête d'un email.
- Logo de l'expéditeur, couleur des dossiers, étoile de suivi jaune.
- Tag « Important » et filtres en icônes au-dessus de la liste.
- Choix de la police d'écriture, y compris depuis internet.

### Corrigé
- Résultats de recherche incorrects ou pas mis à jour en temps réel.

## 21 décembre 2026 : première version

Commits `84a18a3` à `741cf44`.

### Ajouté
- Trois panneaux côte à côte sur les écrans de 1440 px, redimensionnables à la souris.
- Correctif pour les emails qui s'affichent vides à cause de certaines polices WOFF.
- Compilation automatique quotidienne du paquet `.deb`.
