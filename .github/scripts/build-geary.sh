#!/usr/bin/env bash
#
# Recompile le paquet Geary d'Ubuntu avec les modifications de ce dépôt.
#
# Usage : build-geary.sh prepare|build
#
#   prepare  Calcule le patch des modifications, télécharge le source
#            Geary le plus récent d'Ubuntu, et écrit dans $GITHUB_OUTPUT
#            (ou sur la sortie standard) :
#              upstream_version, patch_hash, tag, package_version
#   build    Applique le patch au source, change la version du paquet
#            et compile le .deb dans $WORK_DIR/out/.
#
# Variables d'environnement :
#   BASE_COMMIT    Commit qui contient le source Ubuntu d'origine, non
#                  modifié (les modifications sont le diff entre ce
#                  commit et HEAD).
#   WORK_DIR       Dossier de travail (défaut : ./_build).
#   BUILD_NUMBER   Numéro de compilation, pour la version du paquet.
#   SOURCE_DIR     (facultatif) Source Geary déjà extrait, au lieu de le
#                  télécharger avec apt-get source.

set -euo pipefail

MODE="${1:?usage: $0 prepare|build}"
REPO_DIR="$(git rev-parse --show-toplevel)"
WORK_DIR="$(realpath -m "${WORK_DIR:-$REPO_DIR/_build}")"
BASE_COMMIT="${BASE_COMMIT:?BASE_COMMIT doit être défini}"
OUTPUT="${GITHUB_OUTPUT:-/dev/stdout}"

# Fichiers du dépôt qui ne font pas partie des modifications de Geary.
EXCLUDES=(
  ':(exclude)debian'
  ':(exclude)docs'
  ':(exclude)paquets'
  ':(exclude)extras'
  ':(exclude).github'
  ':(exclude).gitignore'
  ':(exclude)README.md'
  ':(exclude)README.upstream.md'
)

log() { echo "==> $*" >&2; }

# Remplace les caractères interdits dans un nom de tag git.
sanitize() { echo "$1" | sed 's/:/_/g; s/~/-/g'; }

prepare() {
  mkdir -p "$WORK_DIR"

  log "Calcul du patch des modifications ($BASE_COMMIT..HEAD)"
  git -C "$REPO_DIR" diff --no-renames "$BASE_COMMIT" HEAD -- . "${EXCLUDES[@]}" \
    > "$WORK_DIR/custom.diff"
  if [ ! -s "$WORK_DIR/custom.diff" ]; then
    echo "Erreur : aucune modification trouvée par rapport à $BASE_COMMIT" >&2
    exit 1
  fi
  local hash
  hash="$(sha256sum "$WORK_DIR/custom.diff" | cut -c1-8)"
  log "Fichiers modifiés :"
  grep '^diff --git' "$WORK_DIR/custom.diff" | sed 's#diff --git a/\([^ ]*\) .*#    \1#' >&2

  local src
  if [ -n "${SOURCE_DIR:-}" ]; then
    src="$(realpath "$SOURCE_DIR")"
  else
    log "Téléchargement du source Geary d'Ubuntu"
    rm -rf "$WORK_DIR/src"
    mkdir -p "$WORK_DIR/src"
    (cd "$WORK_DIR/src" && apt-get source --only-source geary >&2)
    src="$(find "$WORK_DIR/src" -mindepth 1 -maxdepth 1 -type d -name 'geary-*' | head -1)"
  fi
  [ -d "$src/debian" ] || { echo "Erreur : source introuvable dans $src" >&2; exit 1; }
  ln -sfn "$src" "$WORK_DIR/source"

  local upstream
  upstream="$(cd "$src" && dpkg-parsechangelog -S Version)"
  log "Version Ubuntu : $upstream"

  {
    echo "upstream_version=$upstream"
    echo "patch_hash=$hash"
    echo "tag=geary-$(sanitize "$upstream")-p$hash"
  } >> "$OUTPUT"
}

build() {
  local src="$WORK_DIR/source"
  [ -d "$src/debian" ] || { echo "Erreur : lancer « prepare » d'abord" >&2; exit 1; }
  src="$(realpath "$src")"

  local upstream number version
  upstream="$(cd "$src" && dpkg-parsechangelog -S Version)"
  number="${BUILD_NUMBER:-1}"
  version="${upstream}+3panes${number}"

  log "Application des modifications"
  if ! patch -d "$src" -p1 --forward --no-backup-if-mismatch --batch \
       < "$WORK_DIR/custom.diff"; then
    echo "Erreur : les modifications ne s'appliquent plus au source $upstream." >&2
    echo "Il faut les adapter à la main à cette nouvelle version." >&2
    exit 2
  fi

  log "Nouvelle version du paquet : $version"
  (
    cd "$src"
    DEBEMAIL="${DEBEMAIL:-geary-customized@users.noreply.github.com}" \
    DEBFULLNAME="${DEBFULLNAME:-geary-customized}" \
      dch --newversion "$version" --distribution "$(dpkg-parsechangelog -S Distribution)" \
          --force-distribution \
          "Recompilation automatique avec les modifications de geary-customized (patch ${PATCH_HASH:-?})."
  )

  log "Compilation"
  (
    cd "$src"
    DEB_BUILD_PROFILES=nocheck \
    DEB_BUILD_OPTIONS="nocheck parallel=$(nproc)" \
      dpkg-buildpackage -b -us -uc
  )

  mkdir -p "$WORK_DIR/out"
  cp "$(dirname "$src")"/geary_*.deb "$WORK_DIR/out/"
  (cd "$WORK_DIR/out" && sha256sum ./*.deb > SHA256SUMS)
  echo "package_version=$version" >> "$OUTPUT"
  log "Paquet créé :"
  ls -l "$WORK_DIR/out" >&2
}

case "$MODE" in
  prepare) prepare ;;
  build) build ;;
  *) echo "usage: $0 prepare|build" >&2; exit 64 ;;
esac
