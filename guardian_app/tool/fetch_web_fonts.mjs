// Lädt die Schriften, die Flutter Web sonst zur Laufzeit von
// fonts.gstatic.com holt, einmalig nach web/fonts/ (gleiche Pfade wie
// https://fonts.gstatic.com/s/). Zusammen mit `fontFallbackBaseUrl: 'fonts/'`
// in web/flutter_bootstrap.js und `--no-web-resources-cdn` lädt die Web-App
// dann nichts mehr von Google (keine Nutzer-IPs an Dritte).
//
// Quelle der Dateiliste ist die installierte Flutter-SDK-Version
// (bin/cache/flutter_web_sdk/.../font_fallback_data.dart + Roboto aus
// canvaskit/fonts.dart) — nach jedem Flutter-Upgrade neu ausführen; schon
// vorhandene Dateien werden übersprungen.
//
// Bewusst NICHT gehostet: die großen CJK-Sätze (Chinesisch/Japanisch/
// Koreanisch, je >100 Teildateien). Solche Zeichen zeigt die Web-App als
// Ersatzkästchen.
//
// Nutzung (aus guardian_app/):  node tool/fetch_web_fonts.mjs [--dry-run]
// web/fonts/ ist gitignored.

import { execFileSync } from 'node:child_process';
import { existsSync, mkdirSync, readFileSync, writeFileSync, statSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const APP = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const OUT = join(APP, 'web', 'fonts');
const DRY = process.argv.includes('--dry-run');
const BASE = 'https://fonts.gstatic.com/s/';
const SKIP = /^notosans(sc|tc|hk|jp|kr)\//;

function flutterRoot() {
  const cmd = process.platform === 'win32' ? 'where' : 'which';
  const bin = execFileSync(cmd, ['flutter'], { encoding: 'utf8' }).split(/\r?\n/)[0].trim();
  return resolve(dirname(bin), '..');
}

const engine = join(flutterRoot(), 'bin', 'cache', 'flutter_web_sdk', 'lib', '_engine', 'engine');
const fallbackSrc = readFileSync(join(engine, 'font_fallback_data.dart'), 'utf8');
const canvaskitFonts = readFileSync(join(engine, 'canvaskit', 'fonts.dart'), 'utf8');

const files = new Set();
for (const m of fallbackSrc.matchAll(/'([a-z0-9]+\/v\d+\/[^']+\.(?:woff2|ttf))'/g)) files.add(m[1]);
const roboto = /fontFallbackBaseUrl\}([^']+)'/.exec(canvaskitFonts);
if (!roboto) throw new Error('Roboto-URL in canvaskit/fonts.dart nicht gefunden');
files.add(roboto[1]);

const wanted = [...files].filter((f) => !SKIP.test(f)).sort();
const missing = wanted.filter((f) => !existsSync(join(OUT, f)));
console.log(`Flutter-Schriften: ${files.size} bekannt, ${wanted.length} ohne CJK, ${missing.length} fehlen in web/fonts/`);
if (DRY || missing.length === 0) process.exit(0);

let bytes = 0;
let failed = 0;
for (const [i, f] of missing.entries()) {
  const res = await fetch(BASE + f);
  if (!res.ok) {
    console.error(`✗ ${f}: HTTP ${res.status}`);
    failed++;
    continue;
  }
  const buf = Buffer.from(await res.arrayBuffer());
  mkdirSync(dirname(join(OUT, f)), { recursive: true });
  writeFileSync(join(OUT, f), buf);
  bytes += buf.length;
  if ((i + 1) % 25 === 0) console.log(`  ${i + 1}/${missing.length}`);
}
console.log(`✓ ${missing.length - failed} Dateien geladen (${(bytes / 1024 / 1024).toFixed(1)} MB)${failed ? `, ${failed} fehlgeschlagen` : ''}`);
if (failed) process.exit(1);
// Kontrolle: Roboto muss da sein, sonst lädt Flutter die Standardschrift doch von Google.
statSync(join(OUT, roboto[1]));
