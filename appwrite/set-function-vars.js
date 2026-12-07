/**
 * Setzt APPWRITE_API_KEY und APPWRITE_ENDPOINT als Environment-Variablen für alle Cloud Functions.
 *
 * Hintergrund: Appwrite injiziert APPWRITE_FUNCTION_API_ENDPOINT im Schedule-Trigger auf
 * localhost, was zu Connection-Fehlern führt. Stattdessen wird APPWRITE_ENDPOINT explizit
 * als Function-Variable gesetzt.
 *
 * Usage:
 *   node set-function-vars.js            (setzt/überschreibt bei allen Functions)
 *   node set-function-vars.js --dry-run  (zeigt nur was getan werden würde)
 *   node set-function-vars.js --only=send-scheduled-messages  (nur diese Function(s), kommagetrennt)
 *
 * Idempotent: existierende Variablen werden überschrieben (delete + create).
 */

import { config } from 'dotenv';
import { Client, Functions, ID } from 'node-appwrite';

config();

const DRY_RUN = process.argv.includes('--dry-run');
const ONLY = process.argv.find((a) => a.startsWith('--only='))
  ?.slice('--only='.length).split(',').map((s) => s.trim()).filter(Boolean);

const API_KEY_VALUE = process.env.APPWRITE_API_KEY;
const ENDPOINT_VALUE = process.env.APPWRITE_ENDPOINT;

if (!API_KEY_VALUE || !ENDPOINT_VALUE) {
  console.error('Fatal: APPWRITE_API_KEY or APPWRITE_ENDPOINT not set in environment');
  process.exit(1);
}

const client = new Client()
  .setEndpoint(ENDPOINT_VALUE)
  .setProject(process.env.APPWRITE_PROJECT_ID)
  .setKey(API_KEY_VALUE);

const functions = new Functions(client);

const FUNCTION_IDS = [
  'cleanup-expired-announcements',
  'cleanup-expired-polls',
  'cleanup-old-messages',
  'send-scheduled-messages',
  'daily-error-report',
  'get-child-summary',
  'on-child-org-invite',
  'on-claim-confirmed',
  'on-claim-request',
  'on-member-guardians-changed',
  'on-new-announcement',
  'on-new-conversation-request',
  'on-new-invitation',
  'on-new-message',
  'on-new-report',
  'on-org-admin-transferred',
  'sync-conversation-permissions',
  'sync-supervisor-team',
  'sync-media-acl',
  'moderate-message',
  'set-reaction',
  'self-service',
  'conversation-action',
  'org-action',
  'chess-action',
  'on-parent-consent',
  'on-poll-vote',
  'process-my-invitations',
  'revoke-connection',
  'mark-as-read',
  'admin-member-action',
  'delete-account',
];

const VARS_TO_SET = [
  { key: 'APPWRITE_API_KEY', value: API_KEY_VALUE },
  { key: 'APPWRITE_ENDPOINT', value: ENDPOINT_VALUE },
];

async function setVarForFunction(fnId) {
  let existingVars = [];
  try {
    const vars = await functions.listVariables(fnId);
    existingVars = vars.variables;
  } catch (e) {
    const code = e.code ?? e.status ?? '?';
    console.error(`  ✗ ${fnId}: listVariables failed — ${e.message} (code=${code})`);
    return false;
  }

  if (DRY_RUN) {
    for (const { key } of VARS_TO_SET) {
      const exists = existingVars.find((v) => v.key === key);
      console.log(`  [DRY] ${fnId}: would ${exists ? 'update' : 'create'} ${key}`);
    }
    return true;
  }

  try {
    for (const { key, value } of VARS_TO_SET) {
      const existing = existingVars.find((v) => v.key === key);
      // Atomar ersetzen: delete + create ließ bei einem Fehler dazwischen die
      // Variable weg (Function ohne API-Key, Release-Review 182).
      if (existing) await functions.updateVariable(fnId, existing.$id, key, value);
      // node-appwrite ≥ 23: createVariable verlangt eine variableId (14.x: (fnId, key, value)).
      else await functions.createVariable({ functionId: fnId, variableId: ID.unique(), key, value });
    }
    console.log(`  ✓ ${fnId}: APPWRITE_API_KEY + APPWRITE_ENDPOINT set`);
    return true;
  } catch (e) {
    const code = e.code ?? e.status ?? '?';
    console.error(`  ✗ ${fnId}: ${e.message} (code=${code})`);
    return false;
  }
}

async function main() {
  console.log('=== set-function-vars ===');
  console.log(`Mode: ${DRY_RUN ? 'DRY RUN' : 'LIVE'}`);
  const ids = ONLY ?? FUNCTION_IDS;
  const unknown = ids.filter((id) => !FUNCTION_IDS.includes(id));
  if (unknown.length) {
    console.error(`✗ Nicht in FUNCTION_IDS: ${unknown.join(', ')}`);
    process.exit(1);
  }
  console.log(`Setting APPWRITE_API_KEY + APPWRITE_ENDPOINT for ${ids.length} functions...\n`);

  const results = [];
  for (const fnId of ids) {
    results.push(await setVarForFunction(fnId));
  }
  const ok = results.filter(Boolean).length;
  const fail = results.length - ok;

  console.log(`\nDone: ${ok} OK, ${fail} failed`);
  if (!DRY_RUN && ok > 0) {
    console.log('\nIMPORTANT: Functions müssen neu deployed werden damit die Variable greift:');
    console.log('  node deploy-functions.js --only=<ids> --confirm=<projectId>   (nie appwrite push functions)');
  }
}

main().catch((e) => {
  console.error('Fatal:', e.message);
  process.exit(1);
});
