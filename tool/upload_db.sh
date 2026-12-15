#!/usr/bin/env bash
# One place to build the offline databases and/or upload them (GitHub Releases
# + Vercel Blob, what the app downloads). Usage: ./tool/upload_db.sh, then pick.
# Upload details: tool/upload_db/README.md
#
# Building a database = fetch from BaniDB, mark headings, (Shabads only) build
# the voice index and check every page against BaniDB. A build that fails
# stops here, so a broken database is never uploaded.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DB="$ROOT/assets/database"

build_shabads() {
  echo -e "\n=== Building Shabads database (takes a while) ==="
  (cd "$ROOT" && dart run bin/sync_shabads.dart \
    && dart run bin/mark_headings.dart "$DB/shabads_offline.sqlite" \
    && dart run bin/build_voice_index.dart \
    && dart run bin/verify_db.dart "$DB/shabads_offline.sqlite")
}

build_nitnem() {
  echo -e "\n=== Building Nitnem database ==="
  (cd "$ROOT" && dart run bin/sync_banis.dart \
    && dart run bin/mark_headings.dart "$DB/nitnem_offline.sqlite")
}

# $1 = upload menu number (1 Shabads, 2 Nitnem, 3 both); empty = show the menu.
upload() {
  cd "$ROOT/tool/upload_db"
  if [ ! -d node_modules ]; then
    echo "First run: installing the upload libraries…"
    npm install --no-fund --no-audit --silent
  fi
  node upload_db.mjs "${1:-}"
}

cat <<'MENU'

Gurbani Sagar: build and upload offline data
  1  Build Shabads database
  2  Build Nitnem database
  3  Build both databases
  4  Build + upload Shabads database
  5  Build + upload Nitnem database
  6  Build + upload both databases (everything)
  7  Upload only (choose what in the next menu: databases / voice model)
  8  Cancel
MENU
read -rp "Press 1-8 and Enter: " choice
case "$choice" in
  1) build_shabads ;;
  2) build_nitnem ;;
  3) build_shabads && build_nitnem ;;
  4) build_shabads && upload 1 ;;
  5) build_nitnem && upload 2 ;;
  6) build_shabads && build_nitnem && upload 3 ;;
  7) upload ;;
  *) echo "Cancelled." ;;
esac
