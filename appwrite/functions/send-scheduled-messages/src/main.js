/**
 * send-scheduled-messages — versendet fällige geplante Nachrichten serverseitig.
 *
 * Schedule: jede Minute. Liest Entwürfe aus `scheduled_messages` mit
 * `scheduledFor <= jetzt − GRACE` und legt je Entwurf eine reguläre Nachricht in
 * `chat_messages` an — mit derselben ACL und denselben Feldern wie
 * `ChatService.sendMessage` in der App. `on-new-message` läuft danach wie bei
 * jeder Nachricht (Vorschau, Push, Keyword-/Guardian-Alarm).
 *
 * Berechtigung (nie aus Client-Feldern, CLAUDE.md „Nie Felder aus
 * client-beschreibbaren Docs als Berechtigung werten“):
 *  - Autor = der einzige `user:`-Eintrag der Entwurfs-ACL (ein Client kann nur
 *    sich selbst granten). `senderUid`/`senderName` des Entwurfs werden ignoriert.
 *  - Conversation existiert und ist `approved`, und der Autor ist JETZT Mitglied
 *    im Conv-Team `team(convId)` — genau das Recht, das die App zum Anlegen
 *    einer Nachricht braucht. Das Team pflegen nur die Server-Functions
 *    (`sync-conversation-permissions`, `sync-supervisor-team`): aktive
 *    Teilnehmer, Guardians und Aufsicht (Admin/Mods dürfen laut App auch ohne
 *    Teilnahme schreiben und planen). Wer entfernt wurde/ausgetreten ist oder
 *    sein Konto gelöscht hat, ist nicht mehr im Team.
 *  - `orgId` aus der Conversation, Anzeigename aus dem Member-Doc bzw. users-Doc.
 *
 * Was nicht gesendet werden darf, wird ohne Versand GELÖSCHT (und geloggt):
 * kein/mehrdeutiger Autor, leerer Text, Chat fehlt/nicht genehmigt, Autor nicht
 * (mehr) im Conv-Team, Entwurf > MAX_OVERDUE überfällig (z. B. nach längerem
 * Ausfall — eine Wochen alte „geplante“ Nachricht wäre irreführend). Ein
 * Entwurf, der beim Fälligwerden nicht zustellbar ist, wird es auch später
 * nicht zuverlässig; Liegenlassen würde ihn bei jedem Lauf erneut prüfen.
 * Vorübergehende Fehler (5xx, Netzwerk) lassen den Entwurf für den nächsten
 * Lauf liegen.
 *
 * Doppelversand:
 *  - Function gegen Function (überlappende Läufe, Abbruch zwischen Anlegen und
 *    Löschen): deterministische Nachrichten-ID aus der Entwurfs-ID → der zweite
 *    Versuch bekommt 409, der Entwurf wird nur noch gelöscht.
 *  - Function gegen alte App-Versionen (die senden selbst, solange der Chat
 *    offen ist: Timer jede Minute, `sendMessage` mit zufälliger ID, danach
 *    Entwurf löschen): GRACE (Default 120 s) — die Function nimmt einen Entwurf
 *    erst, wenn eine offene alte App ihn schon gesendet und gelöscht hätte
 *    (Timer ≤ 60 s nach Fälligkeit, Entwürfe haben Sekunde 0, Cron läuft zur
 *    vollen Minute). Rest-Risiko nur, wenn eine alte App genau in dem Moment
 *    aus dem Hintergrund zurückkommt, in dem die Function denselben Entwurf
 *    verarbeitet. Sobald `minVersionCode` die Version ohne Client-Versand
 *    erzwingt, kann `SCHEDULED_SEND_GRACE_SECONDS=0` gesetzt werden.
 */
const crypto = require('crypto');
const { Client, Databases, Teams, Query, Permission, Role } = require('node-appwrite');

const DB_ID = 'guardian';
const COL_SCHEDULED = 'scheduled_messages';
const COL_MESSAGES = 'chat_messages';
const COL_CONVERSATIONS = 'conversations';
const COL_MEMBERS = 'members';
const COL_USERS = 'users';

const PAGE = 100;
const MAX_PER_RUN = 1000;
const TIME_BUDGET_MS = 45 * 1000;
const MAX_OVERDUE_MS = 7 * 24 * 60 * 60 * 1000;
const DEFAULT_GRACE_S = 120;

/** Einziger `user:`-Eintrag der ACL, sonst null (keiner oder mehrere). */
function draftAuthor(draft) {
  const uids = new Set();
  for (const p of draft.$permissions ?? []) {
    const m = /^\w+\("user:([^")/]+)"\)$/.exec(p);
    if (m) uids.add(m[1]);
  }
  return uids.size === 1 ? [...uids][0] : null;
}

/** Deterministische Nachrichten-ID (max. 36 Zeichen, gültiger Appwrite-ID-Zeichensatz). */
function messageIdFor(draftId) {
  if (/^[a-zA-Z0-9]{1,30}$/.test(draftId)) return `sched_${draftId}`;
  return `sched_${crypto.createHash('sha256').update(draftId).digest('hex').slice(0, 30)}`;
}

/** ACL wie `_msgPerms(convId)` in chat_service.dart. */
function msgPerms(convId, uid) {
  return [
    Permission.read(Role.team(convId)),
    Permission.read(Role.user(uid)),
    Permission.update(Role.user(uid)),
    Permission.delete(Role.user(uid)),
  ];
}

const isTransient = (e) => !e.code || e.code >= 500 || e.code === 429;

/** Bestätigtes Mitglied des Teams? (Muster wie set-reaction, mit Fallback ohne userId-Query.) */
async function isTeamMember(teams, teamId, uid) {
  const hit = (list) => (list ?? []).some((m) => m.userId === uid && m.confirm !== false);
  try {
    const r = await teams.listMemberships(teamId, [Query.equal('userId', uid), Query.limit(10)]);
    return hit(r.memberships);
  } catch (e) {
    if (e.code === 404) return false; // Team existiert nicht
    if (isTransient(e)) throw e;
    // Server lehnt die userId-Query ab: seitenweise prüfen.
    for (let offset = 0; ; offset += 100) {
      const page = await teams.listMemberships(teamId, [Query.limit(100), Query.offset(offset)]);
      if (hit(page.memberships)) return true;
      if ((page.memberships ?? []).length < 100) return false;
    }
  }
}

/** Anzeigename wie in der App: Member-Doc der Org, sonst users-Doc, sonst „Mitglied“. */
async function displayNameOf(db, orgId, uid) {
  for (const [colId, id] of [[COL_MEMBERS, `${orgId}_${uid}`], [COL_USERS, uid]]) {
    try {
      const d = await db.getDocument(DB_ID, colId, id);
      if (d.displayName) return String(d.displayName).slice(0, 100);
    } catch (e) {
      if (e.code !== 404) throw e;
    }
  }
  return 'Mitglied';
}

/**
 * Prüft einen Entwurf. Liefert `{ send: {...} }`, `{ drop: grund }` oder wirft
 * bei vorübergehenden Fehlern.
 */
async function evaluate(db, teams, draft, now) {
  const author = draftAuthor(draft);
  if (!author) return { drop: 'no unique author in ACL' };
  const text = typeof draft.text === 'string' ? draft.text : '';
  if (!text.trim()) return { drop: 'empty text' };
  const due = new Date(draft.scheduledFor).getTime();
  if (!Number.isFinite(due)) return { drop: 'invalid scheduledFor' };
  if (now - due > MAX_OVERDUE_MS) return { drop: `overdue since ${draft.scheduledFor}` };

  const convId = draft.convId;
  if (typeof convId !== 'string' || !convId) return { drop: 'no convId' };
  let conv;
  try {
    conv = await db.getDocument(DB_ID, COL_CONVERSATIONS, convId);
  } catch (e) {
    if (e.code === 404) return { drop: `conversation ${convId} not found` };
    throw e;
  }
  if (conv.status !== 'approved') return { drop: `conversation ${convId} is ${conv.status}` };
  if (!(await isTeamMember(teams, convId, author))) {
    return { drop: `author ${author} is not in team ${convId}` };
  }
  return {
    send: {
      author,
      convId,
      orgId: conv.orgId,
      senderName: await displayNameOf(db, conv.orgId, author),
      text: text.slice(0, 4096),
    },
  };
}

/** Legt die Nachricht an; true = angelegt oder schon vorhanden (vorheriger Lauf). */
async function createMessage(db, draft, s, nowIso, log) {
  const msgId = messageIdFor(draft.$id);
  try {
    await db.createDocument(DB_ID, COL_MESSAGES, msgId, {
      convId: s.convId,
      orgId: s.orgId,
      senderUid: s.author,
      senderName: s.senderName,
      text: s.text,
      sentAt: nowIso,
      type: 'user',
      isArchived: false,
      reactionsJson: '{}',
    }, msgPerms(s.convId, s.author));
    return true;
  } catch (e) {
    if (e.code !== 409) throw e;
    // Schon da: nur als gesendet werten, wenn es wirklich diese Nachricht ist.
    const existing = await db.getDocument(DB_ID, COL_MESSAGES, msgId);
    const same = existing.convId === s.convId
      && (existing.$permissions ?? []).includes(`delete("user:${s.author}")`);
    if (same) log(`Draft ${draft.$id}: message ${msgId} already exists — deleting draft only`);
    return same;
  }
}

module.exports = async ({ res, log, error }) => {
  const client = new Client()
    .setEndpoint((process.env.APPWRITE_ENDPOINT || '').replace(/^http:\/\//, 'https://'))
    .setProject(process.env.APPWRITE_FUNCTION_PROJECT_ID)
    .setKey(process.env.APPWRITE_API_KEY);
  const db = new Databases(client);
  const teams = new Teams(client);

  const started = Date.now();
  const graceS = Number.parseInt(process.env.SCHEDULED_SEND_GRACE_SECONDS ?? '', 10);
  const grace = (Number.isFinite(graceS) && graceS >= 0 ? graceS : DEFAULT_GRACE_S) * 1000;
  const cutoff = new Date(started - grace).toISOString();

  // Erst alle fälligen Entwürfe sammeln, dann verarbeiten: verarbeitete werden
  // gelöscht, und ein Cursor auf ein gelöschtes Dokument bricht die Paginierung.
  const drafts = [];
  let cursor = null;
  do {
    const queries = [
      Query.lessThanEqual('scheduledFor', cutoff),
      Query.orderAsc('scheduledFor'),
      Query.limit(PAGE),
    ];
    if (cursor) queries.push(Query.cursorAfter(cursor));
    const page = await db.listDocuments(DB_ID, COL_SCHEDULED, queries);
    drafts.push(...page.documents);
    cursor = page.documents.length === PAGE ? page.documents[PAGE - 1].$id : null;
  } while (cursor && drafts.length < MAX_PER_RUN);

  let sent = 0;
  let dropped = 0;
  let deferred = 0;
  for (const listed of drafts) {
    if (Date.now() - started > TIME_BUDGET_MS) {
      log(`Time budget reached — ${drafts.length - sent - dropped - deferred} draft(s) left for the next run`);
      break;
    }
    let draft = listed;
    try {
      // Frisch lesen: der Autor kann den Entwurf seit der Liste abgebrochen
      // (gelöscht) haben.
      try {
        draft = await db.getDocument(DB_ID, COL_SCHEDULED, listed.$id);
      } catch (e) {
        if (e.code === 404) continue;
        throw e;
      }
      // … oder auf später verschoben (ungültige Daten verwirft `evaluate`).
      if (new Date(draft.scheduledFor).getTime() > started - grace) continue;
      const now = Date.now();
      const r = await evaluate(db, teams, draft, now);
      if (r.send) {
        const ok = await createMessage(db, draft, r.send, new Date(now).toISOString(), log);
        if (ok) {
          sent++;
        } else {
          error(`Draft ${draft.$id}: message id ${messageIdFor(draft.$id)} taken by another message — dropped`);
          dropped++;
        }
      } else {
        log(`Draft ${draft.$id} dropped without sending: ${r.drop}`);
        dropped++;
      }
      await db.deleteDocument(DB_ID, COL_SCHEDULED, draft.$id).catch((e) => {
        if (e.code !== 404) throw e;
      });
    } catch (e) {
      if (isTransient(e)) {
        error(`Draft ${draft.$id}: ${e.code ?? ''} ${e.message} — retry next run`);
        deferred++;
      } else {
        // Dauerhafter Fehler (z. B. 400 Attribut ungültig): nicht jede Minute
        // neu versuchen.
        error(`Draft ${draft.$id}: ${e.code} ${e.message} — dropped`);
        await db.deleteDocument(DB_ID, COL_SCHEDULED, draft.$id).catch(() => {});
        dropped++;
      }
    }
  }

  if (drafts.length) {
    log(`send-scheduled-messages: ${sent} sent, ${dropped} dropped, ${deferred} deferred (of ${drafts.length})`);
  }
  return res.empty();
};

module.exports._test = { draftAuthor, messageIdFor };
