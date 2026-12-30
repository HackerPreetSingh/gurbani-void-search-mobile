#!/usr/bin/env bash
# One place to build the offline databases and/or upload them (GitHub Releases
# + Vercel Blob, what the app downloads). Usage: ./tool/upload_db.sh, then pick.
# Upload details: tool/upload_db/README.md
# A menu number as argument skips the menu: ./tool/upload_db.sh 8 publishes the Collections.
#
# Building a database = fetch from BaniDB, mark headings, add the missing Vishrams
# (Dasam Granth, Vaaran) from Shabad OS (bin/add_vishrams.dart), (Shabads only) build
# the voice index, add the "contains" search index (bin/add_search_index.dart)
# and (Shabads only) check every page against BaniDB. A build that fails
# stops here, so a broken database is never uploaded.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DB="$ROOT/assets/database"

build_shabads() {
  echo -e "\n=== Building Shabads database (takes a while) ==="
  (cd "$ROOT" && dart run bin/sync_shabads.dart \
    && dart run bin/mark_headings.dart "$DB/shabads_offline.sqlite" \
    && dart run bin/add_vishrams.dart "$DB/shabads_offline.sqlite" \
    && dart run bin/build_voice_index.dart \
    && dart run bin/add_search_index.dart "$DB/shabads_offline.sqlite" \
    && dart run bin/verify_db.dart "$DB/shabads_offline.sqlite")
}

build_nitnem() {
  echo -e "\n=== Building Nitnem database ==="
  (cd "$ROOT" && dart run bin/sync_banis.dart \
    && dart run bin/mark_headings.dart "$DB/nitnem_offline.sqlite" \
    && dart run bin/add_vishrams.dart "$DB/nitnem_offline.sqlite" \
    && dart run bin/add_search_index.dart "$DB/nitnem_offline.sqlite")
}

# Collections (predefined Prakarans): assets/prakarans/predefined_prakarans.json is the
# source of truth. Edit it (or ask the coding assistant to), then publish: the check
# validates every Shabad against the Shabads DB, fills in titles, sets the next
# version when something changed, and the file is uploaded to both hosts.
publish_prakarans() {
  echo -e "\n=== Publish Collections (assets/prakarans/predefined_prakarans.json) ==="
  local status=0
  (cd "$ROOT" && dart run bin/check_prakarans.dart) || status=$?
  if [ "$status" -eq 3 ]; then
    return 0 # same as online
  elif [ "$status" -ne 0 ]; then
    return "$status"
  fi
  upload 6
  echo "Phones get it the next time Prakarans is opened. Commit assets/prakarans/ so new installs start with it."
}

# Nanakshahi calendar (SGPC Jantri): tool/calendar/sammat_*.txt is the source (one file per
# year, see tool/calendar/README.md). The build checks them, computes the dates, writes the
# JSON + the app's built-in copy + a review list, then (after a yes) uploads to both hosts.
publish_calendar() {
  echo -e "\n=== Publish Nanakshahi calendar (tool/calendar/sammat_*.txt) ==="
  local status=0
  (cd "$ROOT" && dart run bin/build_calendar.dart) || status=$?
  if [ "$status" -eq 3 ]; then
    return 0 # same as online
  elif [ "$status" -ne 0 ]; then
    return "$status"
  fi
  echo "Please check temp/calendar/review_sammat_*.md against the Jantri first."
  read -rp "Upload the calendar now? (y/n) " yes
  if [ "$yes" != "y" ]; then echo "Not uploaded."; return 0; fi
  upload 7
  echo "Phones get it the next time the Calendar tab is opened. Commit tool/calendar/ and lib/features/calendar/data/calendar_builtin.g.dart."
}

# Optional: take the Collections from the Mac app's Collections tab instead (edit
# there, quit the app), write them to the JSON, then publish as above.
import_from_mac() {
  echo -e "\n=== Import Collections from the Mac app ==="
  local status=0
  (cd "$ROOT" && dart run bin/export_prakarans.dart) || status=$?
  if [ "$status" -ne 0 ] && [ "$status" -ne 3 ]; then return "$status"; fi
  publish_prakarans
}

# $1 = upload menu number (1 Shabads, 2 Nitnem, 3 both, 6 Prakarans, 7 calendar); empty = show the menu.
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
  7  Upload only (choose what in the next menu: databases / voice model / Prakarans)
  8  Publish Collections (check assets/prakarans/predefined_prakarans.json -> upload)
  9  Import Collections from the Mac app's Collections tab, then publish (optional)
  10 Publish Nanakshahi calendar (check tool/calendar/sammat_*.txt -> review list -> upload)
  0  Cancel
MENU
if [ $# -gt 0 ]; then choice="$1"; echo "Choice: $choice"; else read -rp "Press 0-10 and Enter: " choice; fi
case "$choice" in
  1) build_shabads ;;
  2) build_nitnem ;;
  3) build_shabads && build_nitnem ;;
  4) build_shabads && upload 1 ;;
  5) build_nitnem && upload 2 ;;
  6) build_shabads && build_nitnem && upload 3 ;;
  7) upload ;;
  8) publish_prakarans ;;
  9) import_from_mac ;;
  10) publish_calendar ;;
  *) echo "Cancelled." ;;
esac
