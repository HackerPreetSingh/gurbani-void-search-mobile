# Collections backups

Copies of `assets/prakarans/predefined_prakarans.json` as they were online before a big change.
Not used by the app (not an asset).

- `predefined_prakarans_v5_online_2026-12-22.json`: version 5 (262 entries), downloaded from
  GitHub Releases on 2026-12-22 just before version 6 (Kirtan Topics from 5 PDFs, 5997 entries)
  was published. Same as the file in git at commit 2a9fa97.

To go back: copy it over `assets/prakarans/predefined_prakarans.json`, then
`./tool/upload_db.sh 8` (the check sets the next version number, so phones apply it and remove
the Shabads/folders that are no longer in the file; a folder holding the user's own Shabads is
kept, see `docs/flows/shabad/prakaran.md`).
