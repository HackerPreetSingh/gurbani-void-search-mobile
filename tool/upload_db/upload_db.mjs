#!/usr/bin/env node
// Uploads the app's downloadable files to BOTH hosts the app downloads from:
//   * GitHub Releases (release tag from _githubReleaseBase in app_constants.dart)
//   * Vercel Blob     (the _vercel…Url constants in app_constants.dart)
// Same file name => same URL, so no app change is needed after an upload.
//
// Run from the repo root:   ./tool/upload_db.sh
// A menu asks what to upload; everything else happens automatically.
//
// Needs in tool/upload_db/.env (git-ignored):
//   BLOB_READ_WRITE_TOKEN=…   Vercel Blob store token
//   GITHUB_TOKEN=…            fine-grained token, this repo, Contents: Read and write
//
// After you pick:
//   1. Checks, before anything is uploaded: each local file is sound (SQLite
//      quick_check + voice index for shabads; exact size + SHA-256 the app
//      expects for the voice model); both tokens work and point at the places
//      the app downloads from. Any failure stops everything.
//   2. Uploads each file to GitHub, then Vercel (replacing the old copy).
//   3. Downloads each one back from both and compares SHA-256 with the local file.
//   4. Updates db_version.json on both (sha256, size, time) for the app's
//      future "new data available" check.
// Databases are also uploaded gzip-compressed (`<name>.gz`, about 4x smaller; the
// app downloads that and unpacks it). Checked first: it must unpack to exactly the
// same file. db_version.json lists it as `gz: {sha256, size}` next to the plain file,
// which stays online for older app versions.

import { createHash } from 'node:crypto';
import { createReadStream, createWriteStream, existsSync, statSync, readFileSync, openSync, readSync, closeSync, mkdtempSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { pipeline } from 'node:stream/promises';
import { createGzip, createGunzip, constants as zlibConstants } from 'node:zlib';
import { execFileSync } from 'node:child_process';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { createInterface } from 'node:readline/promises';
import { Readable, Transform } from 'node:stream';
import { put, list } from '@vercel/blob';

const HERE = dirname(fileURLToPath(import.meta.url));
const REPO = resolve(HERE, '..', '..');
const CONSTANTS_FILE = join(REPO, 'lib/core/constants/app_constants.dart');
const CONSTANTS = readFileSync(CONSTANTS_FILE, 'utf8');
const MANIFEST_NAME = 'db_version.json';
const CACHE_SECONDS = 60; // Vercel minimum; default would be one month.
const GH_API = 'https://api.github.com';
const GH_HEADERS = {
  Accept: 'application/vnd.github+json',
  'X-GitHub-Api-Version': '2022-11-28',
  'User-Agent': 'gurbani-upload-tool',
};

const FILES = {
  shabads: {
    label: 'Shabads database',
    path: 'assets/database/shabads_offline.sqlite',
    vercelConstant: '_vercelShabadUrl',
    kind: 'sqlite',
    // The app's fuzzy voice search needs these; refuse to upload a DB without them.
    extraChecks: [
      { sql: "SELECT value FROM db_meta WHERE key='voice_index_version';", label: 'voice index' },
      { sql: 'SELECT count(*) FROM voice_trigrams;', label: 'voice trigrams', positive: true },
      { sql: 'SELECT count(*) FROM verses;', label: 'verses', positive: true },
      // "Contains" search index (bin/add_search_index.dart).
      { sql: 'SELECT count(*) FROM verses_fts;', label: 'contains index', positive: true },
    ],
  },
  nitnem: {
    label: 'Nitnem database',
    path: 'assets/database/nitnem_offline.sqlite',
    vercelConstant: '_vercelNitnemUrl',
    kind: 'sqlite',
    extraChecks: [
      { sql: 'SELECT count(*) FROM verses_fts;', label: 'contains index', positive: true },
    ],
  },
  voice: {
    label: 'Offline voice model',
    path: 'assets/voice_model/ggml-surt-small-v3-q8_0.bin',
    vercelConstant: '_vercelVoiceModelUrl',
    kind: 'voice',
  },
  // Written by bin/export_prakarans.dart (../upload_db.sh option 8).
  prakarans: {
    label: 'Predefined Prakarans',
    path: 'assets/prakarans/predefined_prakarans.json',
    vercelConstant: '_vercelPrakaransUrl',
    kind: 'json',
  },
  // Written by bin/build_calendar.dart (../upload_db.sh option 10).
  calendar: {
    label: 'Nanakshahi calendar',
    path: 'tool/calendar/nanakshahi_calendar.json',
    vercelConstant: '_vercelCalendarUrl',
    kind: 'json',
  },
};

const MENU = [
  ['Shabads database        (shabads_offline.sqlite)', ['shabads']],
  ['Nitnem database         (nitnem_offline.sqlite)', ['nitnem']],
  ['Both databases', ['shabads', 'nitnem']],
  ['Offline voice model     (ggml-surt-small-v3-q8_0.bin, 264 MB)', ['voice']],
  ['Everything', ['shabads', 'nitnem', 'voice']],
  ['Predefined Prakarans    (predefined_prakarans.json)', ['prakarans']],
  ['Nanakshahi calendar     (nanakshahi_calendar.json)', ['calendar']],
  ['Cancel', null],
];

// ---------------------------------------------------------------- helpers

const log = (msg = '') => console.log(msg);
const fail = (msg) => {
  console.error(`\n✗ ${msg}`);
  process.exit(1);
};
const mb = (bytes) => `${(bytes / 1e6).toFixed(1)} MB`;
const row = (label, value) => log(`  ${label.padEnd(16)}${value}`);

/** Value of a string/int constant in app_constants.dart (the app's real URLs). */
function constant(name) {
  const m = CONSTANTS.match(new RegExp(`\\b${name}\\s*=\\s*'([^']+)'`)) ||
    CONSTANTS.match(new RegExp(`\\b${name}\\s*=\\s*(\\d+)\\s*;`));
  if (!m) fail(`Could not find ${name} in ${CONSTANTS_FILE}.`);
  return m[1];
}

function githubTarget() {
  const base = new URL(constant('_githubReleaseBase'));
  const m = base.pathname.match(/^\/([^/]+)\/([^/]+)\/releases\/download\/([^/]+)\/?$/);
  if (base.host !== 'github.com' || !m) fail(`_githubReleaseBase is not a GitHub release download URL: ${base}`);
  return { owner: m[1], repo: m[2], tag: m[3], base: base.href.replace(/\/$/, '') };
}

function loadTokens() {
  const envFile = join(HERE, '.env');
  if (existsSync(envFile)) process.loadEnvFile(envFile);
  const vercel = process.env.BLOB_READ_WRITE_TOKEN?.trim();
  const github = process.env.GITHUB_TOKEN?.trim();
  if (!vercel) fail('BLOB_READ_WRITE_TOKEN is missing in tool/upload_db/.env');
  if (!github) fail('GITHUB_TOKEN is missing in tool/upload_db/.env');
  return { vercel, github };
}

function sqlite(file, sql) {
  return execFileSync('sqlite3', ['-readonly', '-batch', '-noheader', '-list', file, sql], { encoding: 'utf8' }).trim();
}

async function sha256OfStream(stream) {
  const hash = createHash('sha256');
  for await (const chunk of stream) hash.update(chunk);
  return hash.digest('hex');
}

/** GitHub can answer 404 for a minute or two after an asset is renamed: retry then. */
async function sha256OfUrl(url, headers = {}) {
  for (let attempt = 1; ; attempt++) {
    const res = await fetch(url, { cache: 'no-store', redirect: 'follow', headers });
    if (res.ok) return sha256OfStream(res.body);
    if (res.status !== 404 || attempt >= 18) throw new Error(`HTTP ${res.status} downloading ${url}`);
    await res.body?.cancel();
    process.stdout.write(`\r  ${'(waiting)'.padEnd(16)}not visible yet, retry ${attempt}/17…`);
    await new Promise((r) => setTimeout(r, 10000));
  }
}

const bust = (url) => `${url}?check=${Date.now()}`;

/** Counts bytes flowing through and prints a percentage. */
function progress(label, total) {
  let sent = 0;
  let last = -1;
  return new Transform({
    transform(chunk, _enc, done) {
      sent += chunk.length;
      const pct = Math.floor((sent / total) * 20) * 5;
      if (pct !== last) {
        last = pct;
        process.stdout.write(`\r  ${label.padEnd(16)}${pct}%   `);
      }
      done(null, chunk);
    },
    flush(done) {
      process.stdout.write('\n');
      done();
    },
  });
}

async function chooseFromMenu() {
  const rl = createInterface({ input: process.stdin, output: process.stdout });
  log('\nUpload to GitHub Releases + Vercel');
  MENU.forEach(([label], i) => log(`  ${i + 1}  ${label}`));
  try {
    for (;;) {
      const answer = Number((await rl.question(`\nPress 1-${MENU.length} and Enter: `)).trim());
      if (MENU[answer - 1]) return MENU[answer - 1][1];
      log(`  Please type a number from 1 to ${MENU.length}.`);
    }
  } finally {
    rl.close();
  }
}

// ---------------------------------------------------------------- GitHub

async function gh(token, method, path, body) {
  const res = await fetch(path.startsWith('http') ? path : `${GH_API}${path}`, {
    method,
    headers: { ...GH_HEADERS, Authorization: `Bearer ${token}`, ...(body ? { 'Content-Type': 'application/json' } : {}) },
    body: body ? JSON.stringify(body) : undefined,
  });
  if (res.status === 204) return null;
  const json = await res.json().catch(() => ({}));
  if (!res.ok) {
    const err = new Error(`GitHub ${method} ${path}: ${res.status} ${json.message ?? ''}`.trim());
    err.status = res.status;
    throw err;
  }
  return json;
}

/** Checks the token can write to the repo; returns the release (created if missing). */
async function githubRelease(token, target) {
  const { owner, repo, tag } = target;
  let info;
  try {
    info = await gh(token, 'GET', `/repos/${owner}/${repo}`);
  } catch (e) {
    fail(`GitHub token can't open ${owner}/${repo} (${e.message}). Check GITHUB_TOKEN and its repository access.`);
  }
  if (info.permissions && !info.permissions.push) {
    fail(`GitHub token can read ${owner}/${repo} but not write. Give it "Contents: Read and write".`);
  }
  if (info.private) log(`  ⚠ ${owner}/${repo} is private: app users can't download from it.`);
  try {
    return await gh(token, 'GET', `/repos/${owner}/${repo}/releases/tags/${tag}`);
  } catch (e) {
    if (e.status !== 404) throw e;
    log(`  creating GitHub release "${tag}"…`);
    return gh(token, 'POST', `/repos/${owner}/${repo}/releases`, {
      tag_name: tag,
      name: 'Offline data (databases + voice model)',
      body:
        'Files the Gurbani Sagar app downloads (databases and the offline voice model).\n' +
        'Managed by tool/upload_db.sh — uploads replace the files here and on Vercel.',
      make_latest: 'false',
    });
  }
}

/** Uploads under a temporary name, then swaps it in: the old file stays downloadable until the new one is complete. */
async function githubUpload(token, target, release, name, filePath, size) {
  const { owner, repo } = target;
  const assets = await gh(token, 'GET', `/repos/${owner}/${repo}/releases/${release.id}/assets?per_page=100`);
  const tmpName = `${name}.uploading`;
  for (const a of assets.filter((a) => a.name === tmpName)) {
    await gh(token, 'DELETE', `/repos/${owner}/${repo}/releases/assets/${a.id}`);
  }
  const uploadUrl = `${release.upload_url.replace(/\{.*\}$/, '')}?name=${encodeURIComponent(tmpName)}`;
  const body = Readable.toWeb(createReadStream(filePath).pipe(progress('GitHub upload', size)));
  const res = await fetch(uploadUrl, {
    method: 'POST',
    headers: { ...GH_HEADERS, Authorization: `Bearer ${token}`, 'Content-Type': 'application/octet-stream', 'Content-Length': String(size) },
    body,
    duplex: 'half',
  });
  const uploaded = await res.json().catch(() => ({}));
  if (!res.ok) throw new Error(`GitHub upload failed: ${res.status} ${uploaded.message ?? ''}`);
  for (const a of assets.filter((a) => a.name === name)) {
    await gh(token, 'DELETE', `/repos/${owner}/${repo}/releases/assets/${a.id}`);
  }
  await gh(token, 'PATCH', `/repos/${owner}/${repo}/releases/assets/${uploaded.id}`, { name });
  return `${target.base}/${name}`;
}

/** Small JSON file (manifest): replace directly. */
async function githubPutSmall(token, target, release, name, text) {
  const { owner, repo } = target;
  const assets = await gh(token, 'GET', `/repos/${owner}/${repo}/releases/${release.id}/assets?per_page=100`);
  for (const a of assets.filter((a) => a.name === name)) {
    await gh(token, 'DELETE', `/repos/${owner}/${repo}/releases/assets/${a.id}`);
  }
  const res = await fetch(`${release.upload_url.replace(/\{.*\}$/, '')}?name=${encodeURIComponent(name)}`, {
    method: 'POST',
    headers: { ...GH_HEADERS, Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' },
    body: text,
  });
  if (!res.ok) throw new Error(`GitHub upload of ${name} failed: ${res.status}`);
}

// ---------------------------------------------------------------- Vercel

async function vercelCheck(token, expectedUrl) {
  const pathname = expectedUrl.pathname.replace(/^\//, '');
  const { blobs } = await list({ prefix: pathname, token, limit: 10 });
  const current = blobs.find((b) => b.pathname === pathname);
  if (current && new URL(current.url).host !== expectedUrl.host) {
    fail(`Vercel token belongs to another Blob store (${new URL(current.url).host}) than the app uses (${expectedUrl.host}).`);
  }
  return { pathname, current };
}

async function vercelUpload(token, pathname, filePath, size, expectedUrl, contentType = 'application/octet-stream') {
  let last = -1;
  const res = await put(pathname, createReadStream(filePath), {
    access: 'public',
    token,
    addRandomSuffix: false,
    allowOverwrite: true,
    multipart: size > 50e6,
    cacheControlMaxAge: CACHE_SECONDS,
    contentType,
    onUploadProgress: ({ percentage }) => {
      const pct = Math.floor(percentage / 5) * 5;
      if (pct !== last) {
        last = pct;
        process.stdout.write(`\r  ${'Vercel upload'.padEnd(16)}${pct}%   `);
      }
    },
  });
  process.stdout.write('\n');
  if (new URL(res.url).href !== expectedUrl.href) {
    fail(`Uploaded to ${res.url}, but the app downloads ${expectedUrl.href}. Check the Vercel token/store.`);
  }
  return res.url;
}

// ---------------------------------------------------------------- local checks

function checkLocal(key) {
  const f = FILES[key];
  const file = join(REPO, f.path);
  log(`\n━━ ${f.label}: ${f.path}`);
  if (!existsSync(file)) fail(`File not found: ${file}`);
  const size = statSync(file).size;
  row('size', mb(size));
  const meta = {};

  if (f.kind === 'sqlite') {
    for (const side of ['-wal', '-journal']) {
      if (existsSync(file + side)) fail(`${f.path}${side} exists: the DB has unsaved changes. Close whatever has it open first.`);
    }
    const qc = sqlite(file, 'PRAGMA quick_check;');
    if (qc !== 'ok') fail(`SQLite quick_check failed for ${f.path}:\n${qc}`);
    row('quick_check', 'ok');
    for (const c of f.extraChecks) {
      let value;
      try {
        value = sqlite(file, c.sql);
      } catch (e) {
        fail(`${f.path} is missing ${c.label} (${e.stderr?.toString().trim() || e.message}).`);
      }
      if (!value || (c.positive && !(Number(value) > 0))) fail(`${f.path}: ${c.label} is empty.`);
      row(c.label, value);
      meta[c.label] = value;
    }
  } else if (f.kind === 'json') {
    let json;
    try {
      json = JSON.parse(readFileSync(file, 'utf8'));
    } catch (e) {
      fail(`${f.path} is not valid JSON (${e.message}).`);
    }
    if (!Number.isInteger(json.version) || json.version < 1) fail(`${f.path} has no version number.`);
    if (key === 'calendar') {
      if (!Array.isArray(json.years) || json.years.length === 0) fail(`${f.path} has no years.`);
      for (const y of json.years) {
        if (y.months?.length !== 12 || !(y.events?.length > 0)) fail(`${f.path}: Sammat ${y.sammat} is incomplete.`);
      }
      row('version', json.version);
      row('sammats', json.years.map((y) => y.sammat).join(', '));
      meta.version = json.version;
      return { key, ...f, file, size, meta };
    }
    if (!Array.isArray(json.folders) || json.folders.length === 0) fail(`${f.path} has no folders.`);
    row('version', json.version);
    row('collections', json.folders.length);
    meta.version = json.version;
  } else {
    // ggml file magic "lmgg", and exactly the file the app expects.
    const fd = openSync(file, 'r');
    const magic = Buffer.alloc(4);
    readSync(fd, magic, 0, 4, 0);
    closeSync(fd);
    if (magic.toString('latin1') !== 'lmgg') fail(`${f.path} is not a ggml model file.`);
    const wantBytes = Number(constant('voiceModelBytes'));
    if (size !== wantBytes) {
      fail(`${f.path} is ${size} bytes but the app expects ${wantBytes} (voiceModelBytes). Update app_constants.dart for a new model.`);
    }
    row('format', 'ggml ✓');
  }
  return { key, ...f, file, size, meta };
}

// ---------------------------------------------------------------- gzip copy

/** Writes `<name>.gz` (level 9) to a temp folder and checks it unpacks to the same SHA-256. */
async function makeGzip(file, name, sha) {
  const dir = mkdtempSync(join(tmpdir(), 'gurbani-gz-'));
  const gzFile = join(dir, `${name}.gz`);
  process.stdout.write(`  ${'gzip'.padEnd(16)}compressing…`);
  await pipeline(createReadStream(file), createGzip({ level: zlibConstants.Z_BEST_COMPRESSION }), createWriteStream(gzFile));
  const back = await sha256OfStream(createReadStream(gzFile).pipe(createGunzip()));
  if (back !== sha) fail(`${name}.gz does not unpack to the same file.`);
  const size = statSync(gzFile).size;
  process.stdout.write('\r');
  row('gzip', `${mb(size)} (unpacks to the same file ✓)`);
  return { dir, file: gzFile, size, sha: await sha256OfStream(createReadStream(gzFile)) };
}

/** Uploads one file to GitHub and Vercel and checks both copies by SHA-256. */
async function uploadAndVerify(tokens, gt, release, name, filePath, size, sha, vercelPathname, vercelUrl, contentType) {
  const ghUrl = await githubUpload(tokens.github, gt, release, name, filePath, size);
  const vUrl = await vercelUpload(tokens.vercel, vercelPathname, filePath, size, vercelUrl, contentType);
  log(`\nStep 3/3  Verifying ${name} (downloading it back from both)`);
  for (const [host, url] of [['GitHub', ghUrl], ['Vercel', bust(vUrl)]]) {
    // GitHub's download link can serve the old file for a few seconds after an upload
    // (replaced assets): try again before calling it a mismatch.
    let got = '';
    for (let attempt = 1; attempt <= 6; attempt++) {
      process.stdout.write(`  ${host.padEnd(16)}downloading…${attempt > 1 ? ` (try ${attempt})` : ''}`);
      got = await sha256OfUrl(url);
      process.stdout.write('\r');
      if (got === sha) break;
      await new Promise((r) => setTimeout(r, 10000));
    }
    if (got !== sha) fail(`${host} copy of ${name} does not match the local file (${got.slice(0, 16)}…).`);
    row(host, `✓ identical  ${url.split('?')[0]}`);
  }
}

// ---------------------------------------------------------------- main

async function main() {
  // A menu number as argument skips the menu (used by ../upload_db.sh after a build).
  const preset = MENU[Number(process.argv[2]) - 1];
  const targets = preset ? preset[1] : await chooseFromMenu();
  if (!targets) {
    log('Cancelled. Nothing was uploaded.');
    return;
  }
  const tokens = loadTokens();
  const gt = githubTarget();

  log('\nStep 1/3  Checking (nothing is uploaded yet)');
  const plan = [];
  for (const key of targets) {
    const local = checkLocal(key);
    local.sha = await sha256OfStream(createReadStream(local.file));
    row('sha256', `${local.sha.slice(0, 16)}…`);
    if (key === 'voice' && local.sha !== constant('voiceModelSha256')) {
      fail(`Voice model SHA-256 differs from voiceModelSha256 in app_constants.dart: the app would reject it.`);
    }
    local.vercelUrl = new URL(constant(local.vercelConstant));
    local.vercel = await vercelCheck(tokens.vercel, local.vercelUrl);
    if (local.kind === 'sqlite') local.gz = await makeGzip(local.file, local.file.split('/').pop(), local.sha);
    row('on Vercel now', local.vercel.current ? `${mb(local.vercel.current.size)}, ${local.vercel.current.uploadedAt.toISOString()}` : '(none yet)');
    plan.push(local);
  }
  log(`\n━━ GitHub: ${gt.owner}/${gt.repo}, release "${gt.tag}"`);
  const release = await githubRelease(tokens.github, gt);
  const onGithub = new Map(release.assets.map((a) => [a.name, a]));
  for (const p of plan) {
    const name = p.file.split('/').pop();
    const a = onGithub.get(name);
    row(name.slice(0, 15), a ? `on GitHub now: ${mb(a.size)}, ${a.updated_at}` : 'not on GitHub yet');
  }
  log('\n✓ All checks passed.');

  const manifestEntries = {};
  for (const p of plan) {
    const name = p.file.split('/').pop();
    log(`\nStep 2/3  Uploading ${p.label} (${mb(p.size)})`);
    await uploadAndVerify(tokens, gt, release, name, p.file, p.size, p.sha, p.vercel.pathname, p.vercelUrl,
      p.kind === 'json' ? 'application/json' : undefined);
    if (p.gz) {
      log(`\nStep 2/3  Uploading ${p.label}, compressed (${mb(p.gz.size)})`);
      await uploadAndVerify(tokens, gt, release, `${name}.gz`, p.gz.file, p.gz.size, p.gz.sha,
        `${p.vercel.pathname}.gz`, new URL(`${p.vercelUrl.href}.gz`), 'application/gzip');
      rmSync(p.gz.dir, { recursive: true, force: true });
    }

    manifestEntries[name] = {
      sha256: p.sha,
      size: p.size,
      uploaded_at: new Date().toISOString(),
      ...(p.gz ? { gz: { sha256: p.gz.sha, size: p.gz.size } } : {}),
      ...(p.meta['voice index'] ? { voice_index_version: Number(p.meta['voice index']) } : {}),
      ...(p.meta.version ? { version: p.meta.version } : {}),
    };
  }

  // Manifest: merge with the current one (if any) and write it to both hosts.
  let manifest = { files: {} };
  try {
    const res = await fetch(bust(`${gt.base}/${MANIFEST_NAME}`), { redirect: 'follow' });
    if (res.ok) manifest = await res.json();
  } catch {
    // First run: no manifest yet.
  }
  manifest.files ??= {};
  Object.assign(manifest.files, manifestEntries);
  manifest.updated_at = new Date().toISOString();
  const text = JSON.stringify(manifest, null, 2);
  await githubPutSmall(tokens.github, gt, release, MANIFEST_NAME, text);
  await put(MANIFEST_NAME, text, {
    access: 'public',
    token: tokens.vercel,
    addRandomSuffix: false,
    allowOverwrite: true,
    cacheControlMaxAge: CACHE_SECONDS,
    contentType: 'application/json',
  });
  log(`\n  ${MANIFEST_NAME} updated on GitHub and Vercel.`);
  log('\n✓ Done.');
}

main().catch((e) => fail(e?.message ?? String(e)));
