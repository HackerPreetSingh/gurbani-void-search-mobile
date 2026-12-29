# Upload the app's files to GitHub Releases + Vercel

Uploads the databases and the offline voice model to **both** places the app
downloads from (GitHub first, Vercel as backup). Same file names, so the app
needs no change after an upload. Older app versions only know Vercel, which is
why Vercel is always updated too.

| Menu | File | From |
|---|---|---|
| Shabads database | `shabads_offline.sqlite` | `assets/database/` |
| Nitnem database | `nitnem_offline.sqlite` | `assets/database/` |
| Offline voice model | `ggml-surt-small-v3-q8_0.bin` (264 MB) | `assets/voice_model/` (git-ignored) |
| Collections (predefined Prakarans) | `predefined_prakarans.json` | `assets/prakarans/` |

**Collections in one step:** `./tool/upload_db.sh 8` checks the JSON
(`bin/check_prakarans.dart`: every Shabad against the Shabads DB, titles filled in,
next version set when it differs from the online copy) and uploads it. Nothing
changed → nothing is uploaded. Option 9 first imports the Mac app's Collections tab
(optional).

## One-time setup

1. Node 20+ (`node -v`).
2. `tool/upload_db/.env` (git-ignored, never committed) with:
   ```
   BLOB_READ_WRITE_TOKEN=…   # Vercel → Storage → your Blob store
   GITHUB_TOKEN=…            # GitHub fine-grained token: this repo, Contents: Read and write
   ```

## Use

From the repo root:

```bash
./tool/upload_db.sh        # menu: build / upload / publish Collections
./tool/upload_db.sh 8      # skip the menu (here: publish Collections)
```

Menu 7 (upload only) shows:

```
Upload to GitHub Releases + Vercel
  1  Shabads database        (shabads_offline.sqlite)
  2  Nitnem database         (nitnem_offline.sqlite)
  3  Both databases
  4  Offline voice model     (ggml-surt-small-v3-q8_0.bin, 264 MB)
  5  Everything
  6  Predefined Prakarans    (predefined_prakarans.json)
  7  Cancel
```

Press a number and Enter. Everything else happens by itself.

## What happens after you pick

1. **Checks, before any upload** — databases open and pass SQLite
   `quick_check` (shabads also needs the voice index); the voice model is a ggml
   file with exactly the size and SHA-256 in `app_constants.dart`
   (`voiceModelBytes`, `voiceModelSha256`). Both tokens work and point at the
   places the app uses (`_githubReleaseBase`, `_vercel…Url`). The GitHub
   release (`offline-data`) is created on first use.
2. **Upload** to GitHub (under a temporary name, swapped in when complete, so
   the old file stays downloadable meanwhile), then to Vercel (60-second cache).
3. **Verify** by downloading each file back from both and comparing SHA-256
   (GitHub can answer 404 for a minute after the rename; the check retries).
4. **Update `db_version.json`** on both (sha256, size, time, voice index
   version) — for the app's future "new data available" check.

Databases are also uploaded **gzip-compressed** (`<name>.gz`, about 4x smaller).
Before uploading, the script checks the `.gz` unpacks to exactly the same file.
`db_version.json` lists it as `gz: {sha256, size}`; the app downloads that and
unpacks it (falls back to the plain file, which stays online for older app
versions). See `docs/flows/app/db_download.md`.

A new voice model? Update `voiceModelFile`, `voiceModelBytes` and
`voiceModelSha256` in `app_constants.dart` first; the script refuses a model
the app would reject.
