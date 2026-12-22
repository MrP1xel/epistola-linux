# Changelog

Les nouveautés de cette version modifiée de Geary, de la plus récente à la plus ancienne. Chaque section correspond à un paquet publié dans les [Releases](https://github.com/MrP1xel/geary-customized/releases). Le détail technique est dans [docs/CHANGEMENTS.md](docs/CHANGEMENTS.md).

## À venir

### Corrigé
- Un email refusé par le serveur, par exemple avec une pièce jointe `.apk` vers Gmail, ne bloque plus les suivants dans la boîte d'envoi. Un message explique le refus.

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
