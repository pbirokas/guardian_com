/**
 * chess-action — alle schreibenden Schach-Operationen der App (Fernschach
 * ohne Uhr zwischen zwei Teilnehmern eines genehmigten 1:1-Chats).
 *
 * Warum eine Function: Appwrite kennt keine Feld-Rechte. Dürfte ein Spieler
 * die Partie selbst schreiben, könnte er die Stellung beliebig „umschreiben“.
 * Partien tragen deshalb nur `read user(white)` + `read user(black)` (nur die
 * Spieler sehen die Partie — Eltern/Aufsicht verfolgen den Chat) und werden
 * ausschließlich hier geschrieben; jeder Zug wird mit chess.js geprüft.
 *
 * Aktionen (body.action):
 *  - challenge   { convId, color: 'white'|'black'|'random' } → neue Herausforderung
 *  - accept      { gameId }                → Herausgeforderter nimmt an
 *  - decline     { gameId }                → Herausgeforderter lehnt ab
 *  - cancel      { gameId }                → Herausforderer zieht zurück
 *  - move        { gameId, from, to, promotion?, expectedMoveCount }
 *  - resign      { gameId }
 *  - offerDraw   { gameId }
 *  - respondDraw { gameId, accept: bool }
 *
 * Spielbar ist eine Partie nur, solange der Chat genehmigt (approved, 1:1) ist,
 * beide Spieler aktive Mitglieder sind und die Org Schach eingeschaltet hat
 * (`organizations.chessEnabled`). Sonst ist sie eingefroren (Züge → 409
 * `not_playable`); Aufgeben, Ablehnen und Zurückziehen gehen immer.
 *
 * Herausforderungen verfallen nach CHALLENGE_TTL_DAYS (Annehmen → 410
 * `challenge_expired`; die App blendet sie aus).
 *
 * Herausforderung und Ergebnis erscheinen als Systemnachricht im Chat
 * (`systemEvent` chessChallenge/chessResult, `chessGameId`, `systemDetail`).
 * `systemTargetName` enthält einen deutschen Fallback-Text für alte Apps.
 * Systemnachrichten lösen in on-new-message keinen Push aus — den Push
 * schickt diese Function selbst (Intervall `chessMovesInterval` in
 * users.notificationSettingsJson: always|hourly|daily|never, Abkühlzeit je
 * Partie und Empfänger in `alertStateJson`).
 */

const { Client, TablesDB, Query, ID, Permission, Role } = require('node-appwrite');
const { Chess } = require('chess.js');
const { sendToUsers } = require('./fcm');
const { systemMessageSignature } = require('./system-sig');

const DB_ID = 'guardian';
const COL_GAMES = 'chess_games';
const COL_CONVS = 'conversations';
const COL_MEMBERS = 'members';
const COL_ORGS = 'organizations';
const COL_USERS = 'users';
const COL_MESSAGES = 'chat_messages';

const CHALLENGE_TTL_DAYS = 7;
const MAX_OPEN_GAMES_PER_PAIR = 20;
// Herausforderungen je Spieler und Chat in 24 h (auch zurückgezogene) —
// sonst Push-/Chat-Spam über Herausfordern + Zurückziehen (Release-Review 254).
const MAX_CHALLENGES_PER_DAY = 5;
const MAX_MOVES = 1000; // Halbzüge; schützt movesJson (65535 Zeichen)
const SQUARE_RE = /^[a-h][1-8]$/;
const PROMOTIONS = new Set(['q', 'r', 'b', 'n']);

class HttpError extends Error {
  constructor(status, message) {
    super(message);
    this.status = status;
  }
}

module.exports = async ({ req, res, log, error }) => {
  const callerId = req.headers['x-appwrite-user-id'];
  if (!callerId) return res.json({ error: 'Unauthenticated' }, 401);

  let body = req.body ?? {};
  if (typeof body === 'string') {
    try { body = JSON.parse(body); } catch (_) { body = {}; }
  }

  const client = new Client()
    .setEndpoint(process.env.APPWRITE_ENDPOINT)
    .setProject(process.env.APPWRITE_FUNCTION_PROJECT_ID)
    .setKey(process.env.APPWRITE_API_KEY);
  const db = new TablesDB(client);

  const handler = ACTIONS[body.action];
  if (!handler) return res.json({ error: `Unknown action: ${body.action}` }, 400);

  try {
    const result = await handler({ db, callerId, body, log, error });
    return res.json({ ok: true, ...result });
  } catch (e) {
    if (e instanceof HttpError) return res.json({ error: e.message }, e.status);
    error(`chess-action ${body.action} failed: ${e?.message}`);
    return res.json({ error: 'Internal server error' }, 500);
  }
};

// ── Aktionen ────────────────────────────────────────────────────────────────

const ACTIONS = {
  async challenge({ db, callerId, body, log, error }) {
    const conv = await loadConv(db, body.convId);
    if (conv.isGroup || conv.status !== 'approved') throw new HttpError(409, 'conversation_not_approved');
    const participants = conv.participantUids ?? [];
    if (!participants.includes(callerId) || participants.length !== 2) throw new HttpError(403, 'Forbidden');
    const opponentId = participants.find((u) => u !== callerId);
    if (!opponentId) throw new HttpError(400, 'No opponent');

    await requireChessEnabled(db, conv.orgId);
    const caller = await activeMember(db, conv.orgId, callerId);
    const opponent = await activeMember(db, conv.orgId, opponentId, 'opponent_not_active');

    const open = await db.listRows(DB_ID, COL_GAMES, [
      Query.equal('convId', conv.$id),
      Query.equal('status', ['challenged', 'active']),
      Query.limit(100),
    ]);
    // Abgelaufene Herausforderungen zählen nicht (die App blendet sie aus,
    // zurückziehen kann man sie dort nicht mehr).
    const openCount = open.rows.filter((g) => g.status === 'active' || !isExpired(g)).length;
    if (openCount >= MAX_OPEN_GAMES_PER_PAIR) throw new HttpError(429, 'too_many_games');
    // Limit je Spieler über alle Chats (nicht je Chat — sonst N Chats ×
    // MAX Herausforderungen samt Pushes, Release-Review 338). Der Herausfordernde
    // ist immer Weiß oder Schwarz; beide Felder sind indexiert.
    const dayAgo = Date.now() - 24 * 60 * 60 * 1000;
    const recentAs = (field) => db.listRows(DB_ID, COL_GAMES, [
      Query.equal(field, callerId),
      Query.orderDesc('$createdAt'),
      Query.limit(MAX_CHALLENGES_PER_DAY * 4),
    ]);
    const [asWhite, asBlack] = await Promise.all([recentAs('whiteUid'), recentAs('blackUid')]);
    const mine = [...asWhite.rows, ...asBlack.rows].filter((g) =>
      g.challengerUid === callerId && new Date(g.$createdAt).getTime() > dayAgo);
    if (mine.length >= MAX_CHALLENGES_PER_DAY) throw new HttpError(429, 'too_many_challenges');

    const color = ['white', 'black', 'random'].includes(body.color) ? body.color : 'random';
    const callerIsWhite = color === 'white' || (color === 'random' && Math.random() < 0.5);
    const white = callerIsWhite ? caller : opponent;
    const black = callerIsWhite ? opponent : caller;
    const now = new Date().toISOString();

    const gameId = ID.unique();
    const game = await db.createRow(DB_ID, COL_GAMES, gameId, {
      orgId: conv.orgId,
      convId: conv.$id,
      whiteUid: white.uid,
      blackUid: black.uid,
      whiteName: nameOf(white),
      blackName: nameOf(black),
      challengerUid: callerId,
      status: 'challenged',
      fen: new Chess().fen(),
      movesJson: '[]',
      moveCount: 0,
      turnUid: white.uid,
      createdAt: now,
      lastMoveAt: now,
      alertStateJson: '{}',
    }, [
      Permission.read(Role.user(white.uid)),
      Permission.read(Role.user(black.uid)),
    ]);

    await postSystemMessage(db, conv, game.$id, 'chessChallenge', {
      actorName: nameOf(caller),
      detail: '',
      fallback: `♟ ${nameOf(caller)} fordert ${nameOf(opponent)} zu einer Partie Schach heraus`,
    }, error);
    await notify(db, game, [opponentId], nameOf(caller), 'Fordert dich zu einer Partie Schach heraus ♟',
      { force: true, log, error });
    log(`challenge ${game.$id} in ${conv.$id} by ${callerId}`);
    return { game };
  },

  async accept({ db, callerId, body, log, error }) {
    const game = await loadGame(db, body.gameId, callerId);
    if (game.status !== 'challenged') throw new HttpError(409, 'not_challenged');
    if (game.challengerUid === callerId) throw new HttpError(403, 'Forbidden');
    if (isExpired(game)) throw new HttpError(410, 'challenge_expired');
    await requirePlayable(db, game);
    const now = new Date().toISOString();
    const updated = await db.updateRow(DB_ID, COL_GAMES, game.$id, {
      status: 'active',
      lastMoveAt: now,
    });
    await notify(db, updated, [game.challengerUid], playerName(game, callerId),
      'Hat deine Herausforderung angenommen ♟', { force: true, log, error });
    return { game: updated };
  },

  async decline({ db, callerId, body }) {
    const game = await loadGame(db, body.gameId, callerId);
    await activeMember(db, game.orgId, callerId);
    if (game.status !== 'challenged') throw new HttpError(409, 'not_challenged');
    if (game.challengerUid === callerId) throw new HttpError(403, 'Forbidden');
    const updated = await db.updateRow(DB_ID, COL_GAMES, game.$id, {
      status: 'declined',
      endedAt: new Date().toISOString(),
    });
    return { game: updated };
  },

  async cancel({ db, callerId, body }) {
    const game = await loadGame(db, body.gameId, callerId);
    await activeMember(db, game.orgId, callerId);
    if (game.status !== 'challenged') throw new HttpError(409, 'not_challenged');
    if (game.challengerUid !== callerId) throw new HttpError(403, 'Forbidden');
    const updated = await db.updateRow(DB_ID, COL_GAMES, game.$id, {
      status: 'cancelled',
      endedAt: new Date().toISOString(),
    });
    return { game: updated };
  },

  async move({ db, callerId, body, log, error }) {
    const game = await loadGame(db, body.gameId, callerId);
    if (game.status !== 'active') throw new HttpError(409, 'not_active');
    if (game.turnUid !== callerId) throw new HttpError(409, 'not_your_turn');
    if (body.expectedMoveCount !== game.moveCount) throw new HttpError(409, 'stale');
    if (!SQUARE_RE.test(body.from ?? '') || !SQUARE_RE.test(body.to ?? '')) {
      throw new HttpError(400, 'Invalid square');
    }
    const promotion = body.promotion == null ? undefined : String(body.promotion);
    if (promotion !== undefined && !PROMOTIONS.has(promotion)) throw new HttpError(400, 'Invalid promotion');
    if (game.moveCount >= MAX_MOVES) throw new HttpError(409, 'too_many_moves');
    await requirePlayable(db, game);

    const chess = replay(game);
    let move;
    try {
      move = chess.move({ from: body.from, to: body.to, promotion });
    } catch (_) {
      throw new HttpError(400, 'illegal_move');
    }
    const moves = parseMoves(game.movesJson);
    moves.push(move.san);

    const opponentId = otherPlayer(game, callerId);
    const now = new Date().toISOString();
    const updates = {
      fen: chess.fen(),
      movesJson: JSON.stringify(moves),
      moveCount: moves.length,
      turnUid: opponentId,
      lastMove: `${move.from}${move.to}${move.promotion ?? ''}`,
      lastMoveAt: now,
      // Ein Zug lehnt ein offenes Remis-Angebot des Gegners ab bzw. zieht das
      // eigene zurück.
      drawOfferedBy: null,
    };
    const end = gameOverInfo(chess, callerId);
    if (end) Object.assign(updates, finishFields(end, now));

    const updated = await db.updateRow(DB_ID, COL_GAMES, game.$id, updates);
    if (end) {
      await postResult(db, updated, error);
      await notify(db, updated, [opponentId], playerName(game, callerId), resultPushText(end, callerId, opponentId),
        { force: true, log, error });
    } else {
      await notify(db, updated, [opponentId], playerName(game, callerId), `Hat ${move.san} gezogen – du bist am Zug ♟`,
        { log, error });
    }
    return { game: updated };
  },

  async resign({ db, callerId, body, log, error }) {
    const game = await loadGame(db, body.gameId, callerId);
    if (game.status !== 'active') throw new HttpError(409, 'not_active');
    // Aufgeben geht auch bei eingefrorener Partie (einziger Weg, sie zu
    // beenden) — aber nur als aktives Mitglied: Entfernte schreiben sonst
    // weiter Hinweise in einen Chat, aus dem sie entfernt wurden.
    await activeMember(db, game.orgId, callerId);
    const opponentId = otherPlayer(game, callerId);
    const now = new Date().toISOString();
    const updated = await db.updateRow(DB_ID, COL_GAMES, game.$id, {
      ...finishFields({ reason: 'resign', winnerUid: opponentId }, now),
      drawOfferedBy: null,
    });
    await postResult(db, updated, error);
    await notify(db, updated, [opponentId], playerName(game, callerId), 'Hat aufgegeben – du gewinnst! 🏆',
      { force: true, log, error });
    return { game: updated };
  },

  async offerDraw({ db, callerId, body, log, error }) {
    const game = await loadGame(db, body.gameId, callerId);
    if (game.status !== 'active') throw new HttpError(409, 'not_active');
    if (game.drawOfferedBy) throw new HttpError(409, 'draw_already_offered');
    await requirePlayable(db, game);
    const updated = await db.updateRow(DB_ID, COL_GAMES, game.$id, { drawOfferedBy: callerId });
    await notify(db, updated, [otherPlayer(game, callerId)], playerName(game, callerId), 'Bietet dir Remis an ♟',
      { force: true, log, error });
    return { game: updated };
  },

  async respondDraw({ db, callerId, body, log, error }) {
    const game = await loadGame(db, body.gameId, callerId);
    if (game.status !== 'active') throw new HttpError(409, 'not_active');
    if (!game.drawOfferedBy || game.drawOfferedBy === callerId) throw new HttpError(409, 'no_draw_offer');
    await activeMember(db, game.orgId, callerId);
    if (body.accept !== true) {
      const updated = await db.updateRow(DB_ID, COL_GAMES, game.$id, { drawOfferedBy: null });
      return { game: updated };
    }
    const now = new Date().toISOString();
    const updated = await db.updateRow(DB_ID, COL_GAMES, game.$id, {
      ...finishFields({ reason: 'agreement', winnerUid: null }, now),
      drawOfferedBy: null,
    });
    await postResult(db, updated, error);
    await notify(db, updated, [game.drawOfferedBy], playerName(game, callerId), 'Hat das Remis angenommen ½–½',
      { force: true, log, error });
    return { game: updated };
  },
};

// ── Spiel-Logik ─────────────────────────────────────────────────────────────

function parseMoves(raw) {
  try {
    const v = JSON.parse(raw ?? '[]');
    return Array.isArray(v) ? v.filter((m) => typeof m === 'string') : [];
  } catch (_) {
    return [];
  }
}

/** Partie aus der Zugliste nachspielen (nötig für Dreifachwiederholung). */
function replay(game) {
  const chess = new Chess();
  for (const san of parseMoves(game.movesJson)) chess.move(san);
  return chess;
}

/** null, solange die Partie läuft; sonst { reason, winnerUid }. */
function gameOverInfo(chess, moverUid) {
  if (chess.isCheckmate()) return { reason: 'checkmate', winnerUid: moverUid };
  if (chess.isStalemate()) return { reason: 'stalemate', winnerUid: null };
  if (chess.isInsufficientMaterial()) return { reason: 'insufficient', winnerUid: null };
  if (chess.isThreefoldRepetition()) return { reason: 'threefold', winnerUid: null };
  if (chess.isDrawByFiftyMoves()) return { reason: 'fiftyMoves', winnerUid: null };
  return null;
}

function finishFields(end, now) {
  return {
    status: 'finished',
    endReason: end.reason,
    winnerUid: end.winnerUid ?? null,
    endedAt: now,
  };
}

function resultFor(game) {
  if (!game.winnerUid) return '½–½';
  return game.winnerUid === game.whiteUid ? '1–0' : '0–1';
}

function resultPushText(end, moverUid, recipientUid) {
  if (end.reason === 'checkmate') {
    return end.winnerUid === recipientUid ? 'Schachmatt – du gewinnst! 🏆' : 'Schachmatt – du hast verloren';
  }
  return 'Die Partie endet remis ½–½';
}

function isExpired(game) {
  const created = new Date(game.createdAt).getTime();
  return Number.isFinite(created) && Date.now() - created > CHALLENGE_TTL_DAYS * 24 * 60 * 60 * 1000;
}

function otherPlayer(game, uid) {
  return game.whiteUid === uid ? game.blackUid : game.whiteUid;
}

function playerName(game, uid) {
  return (game.whiteUid === uid ? game.whiteName : game.blackName) || '';
}

function nameOf(member) {
  return String(member?.displayName ?? '').slice(0, 100);
}

// ── Laden & Prüfen ──────────────────────────────────────────────────────────

function requireStr(v, name) {
  if (typeof v !== 'string' || v.length === 0 || v.length > 64) {
    throw new HttpError(400, `${name} required`);
  }
}

async function loadConv(db, convId) {
  requireStr(convId, 'convId');
  try {
    return await db.getRow(DB_ID, COL_CONVS, convId);
  } catch (_) {
    throw new HttpError(404, 'Conversation not found');
  }
}

/** Partie laden; nur Spieler dürfen sie anfassen (404 statt 403: kein Existenz-Leak). */
async function loadGame(db, gameId, callerId) {
  requireStr(gameId, 'gameId');
  let game;
  try {
    game = await db.getRow(DB_ID, COL_GAMES, gameId);
  } catch (_) {
    throw new HttpError(404, 'Game not found');
  }
  if (game.whiteUid !== callerId && game.blackUid !== callerId) throw new HttpError(404, 'Game not found');
  return game;
}

async function activeMember(db, orgId, uid, msg = 'Not an active member of this organization') {
  let m;
  try {
    m = await db.getRow(DB_ID, COL_MEMBERS, `${orgId}_${uid}`);
  } catch (_) {
    throw new HttpError(403, msg);
  }
  if (m.orgId !== orgId || m.uid !== uid || (m.status ?? 'active') !== 'active') {
    throw new HttpError(403, msg);
  }
  return m;
}

async function requireChessEnabled(db, orgId) {
  let org;
  try {
    org = await db.getRow(DB_ID, COL_ORGS, orgId);
  } catch (_) {
    throw new HttpError(404, 'Organization not found');
  }
  if (org.chessEnabled !== true || org.isArchived === true) throw new HttpError(409, 'chess_disabled');
}

/** Chat genehmigt, beide Spieler aktiv, Schach in der Org an — sonst eingefroren. */
async function requirePlayable(db, game) {
  let conv;
  try {
    conv = await db.getRow(DB_ID, COL_CONVS, game.convId);
  } catch (_) {
    throw new HttpError(409, 'not_playable');
  }
  const participants = conv.participantUids ?? [];
  if (conv.isGroup || conv.status !== 'approved'
    || !participants.includes(game.whiteUid) || !participants.includes(game.blackUid)) {
    throw new HttpError(409, 'not_playable');
  }
  await requireChessEnabled(db, game.orgId);
  for (const uid of [game.whiteUid, game.blackUid]) {
    try {
      await activeMember(db, game.orgId, uid);
    } catch (_) {
      throw new HttpError(409, 'not_playable');
    }
  }
}

// ── Chat & Push ─────────────────────────────────────────────────────────────

async function postSystemMessage(db, conv, gameId, event, { actorName, detail, fallback }, error) {
  try {
    const rowId = ID.unique();
    const message = {
      convId: conv.$id,
      orgId: conv.orgId,
      senderUid: 'system',
      senderName: 'system',
      text: '',
      sentAt: new Date().toISOString(),
      type: 'system',
      systemEvent: event,
      systemActorName: actorName,
      systemTargetName: fallback.slice(0, 100),
      systemDetail: detail,
      chessGameId: gameId,
    };
    // Signiert, sonst löscht on-new-message den Hinweis als Fälschung
    // (Release-Review 338).
    message.systemSig = systemMessageSignature(rowId, message);
    await db.createRow(DB_ID, COL_MESSAGES, rowId, message, [Permission.read(Role.team(conv.$id))]);
  } catch (e) {
    // Der Hinweis im Chat darf die Partie nicht scheitern lassen.
    error(`system message ${event} for ${gameId} failed: ${e?.message}`);
  }
}

async function postResult(db, game, error) {
  let conv;
  try {
    conv = await db.getRow(DB_ID, COL_CONVS, game.convId);
  } catch (_) {
    return;
  }
  const winnerName = game.winnerUid ? playerName(game, game.winnerUid) : '';
  const fallback = game.winnerUid
    ? `♟ Partie beendet: ${winnerName} gewinnt (${resultFor(game)})`
    : `♟ Partie beendet: Remis (½–½)`;
  await postSystemMessage(db, conv, game.$id, 'chessResult', {
    actorName: winnerName,
    detail: game.endReason ?? '',
    fallback,
  }, error);
}

function cooldownMs(interval) {
  if (interval === 'hourly') return 60 * 60 * 1000;
  if (interval === 'daily') return 24 * 60 * 60 * 1000;
  return 0;
}

function parseObject(raw) {
  try {
    const v = JSON.parse(raw ?? '{}');
    return v && typeof v === 'object' && !Array.isArray(v) ? v : {};
  } catch (_) {
    return {};
  }
}

/**
 * Push an die Empfänger. `force` (Herausforderung, Annahme, Ergebnis, Remis)
 * ignoriert nur die Abkühlzeit, nie „nie“. Züge respektieren das Intervall.
 */
async function notify(db, game, uids, title, text, { force = false, log, error } = {}) {
  const alertState = parseObject(game.alertStateJson);
  const now = Date.now();
  const recipients = [];
  for (const uid of uids) {
    let user;
    try {
      user = await db.getRow(DB_ID, COL_USERS, uid);
    } catch (_) {
      continue;
    }
    const settings = parseObject(user.notificationSettingsJson);
    const interval = ['always', 'hourly', 'daily', 'never'].includes(settings.chessMovesInterval)
      ? settings.chessMovesInterval : 'always';
    if (interval === 'never') continue;
    if (!force) {
      const last = new Date(alertState[uid] ?? 0).getTime();
      if (cooldownMs(interval) > 0 && now - last < cooldownMs(interval)) continue;
    }
    recipients.push(uid);
    alertState[uid] = new Date(now).toISOString();
  }
  if (recipients.length === 0) return;
  try {
    await sendToUsers(db, recipients, title || 'Schach', text,
      { type: 'chess', gameId: game.$id, orgId: game.orgId, convId: game.convId }, log, error);
    await db.updateRow(DB_ID, COL_GAMES, game.$id, { alertStateJson: JSON.stringify(alertState) });
  } catch (e) {
    error?.(`chess push for ${game.$id} failed: ${e?.message}`);
  }
}
