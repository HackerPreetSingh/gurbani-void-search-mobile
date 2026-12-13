#!/usr/bin/env bash
# Uploads assets/database/*.sqlite to Vercel Blob (overwrites what the app downloads).
# Usage: ./tool/upload_db.sh    — then pick 1 shabads, 2 nitnem, 3 both, 4 cancel.
# Details: tool/upload_db/README.md
set -euo pipefail
cd "$(dirname "$0")/upload_db"
if [ ! -d node_modules ]; then
  echo "First run: installing the Vercel Blob library…"
  npm install --no-fund --no-audit --silent
fi
exec node upload_db.mjs
