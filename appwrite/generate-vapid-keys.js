/**
 * VAPID-Schlüsselpaar für Web Push erzeugen und in appwrite/.env ablegen
 * (docs/features/web-push.md). Danach verteilt set-function-vars.js die
 * Schlüssel an die Functions.
 *
 * Nur EINMAL nötig. Ein vorhandenes Paar wird nie überschrieben: Mit einem
 * neuen Schlüssel sind alle angemeldeten Browser ungültig, jeder Nutzer müsste
 * Benachrichtigungen neu einschalten. Den privaten Schlüssel deshalb sichern.
 *
 * Nutzung (aus appwrite/): node generate-vapid-keys.js
 */

import { createECDH } from 'node:crypto';
import { appendFileSync, existsSync, readFileSync } from 'node:fs';

const ENV_FILE = '.env';

if (!existsSync(ENV_FILE)) {
  console.error('✗ Keine .env gefunden — aus dem Ordner appwrite/ starten.');
  process.exit(1);
}
const env = readFileSync(ENV_FILE, 'utf8');
if (/^\s*VAPID_(PUBLIC|PRIVATE)_KEY\s*=/m.test(env)) {
  const existing = env.match(/^\s*VAPID_PUBLIC_KEY\s*=\s*"?([^"\r\n]*)/m)?.[1];
  console.log(`~ VAPID-Schlüssel stehen schon in .env — nichts geändert.\nÖffentlicher Schlüssel: ${existing ?? '(fehlt)'}`);
  process.exit(0);
}

const ecdh = createECDH('prime256v1');
ecdh.generateKeys();
const publicKey = ecdh.getPublicKey().toString('base64url');
// Führende Nullen: getPrivateKey() kann kürzer als 32 Byte sein.
const raw = ecdh.getPrivateKey();
const privateKey = Buffer.concat([Buffer.alloc(32 - raw.length), raw]).toString('base64url');

appendFileSync(ENV_FILE,
  `${env.endsWith('\n') || env === '' ? '' : '\n'}\n# Web Push (generate-vapid-keys.js) — nie ändern, privaten Schlüssel sichern\nVAPID_PUBLIC_KEY=${publicKey}\nVAPID_PRIVATE_KEY=${privateKey}\n`);
console.log(`✓ VAPID-Schlüssel in .env ergänzt (der private wird hier nicht angezeigt — bitte sichern).
Öffentlicher Schlüssel für die Web-App: ${publicKey}

Weiter mit: node set-function-vars.js --vapid --dry-run`);
