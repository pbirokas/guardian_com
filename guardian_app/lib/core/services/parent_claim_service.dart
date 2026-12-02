import 'dart:async';
import 'dart:convert';

import 'package:appwrite/appwrite.dart';
import '../appwrite_client.dart'
    show RealtimeBroadcaster, FunctionsRawExecution, FunctionCallException;
import '../models/child_summary.dart';
import '../models/claim_request.dart';
import '../models/org_invite_consent.dart';

/// Manages the verified parent-child relationship lifecycle:
///   - Parent initiates a ClaimRequest by the child's email.
///   - Child confirms or rejects.
///   - Cloud Function handles both user-doc updates on confirmation.
///
/// Also exposes org-invite consent management:
///   - Parents watch pending OrgInviteConsents for their children.
///   - Parents can approve or veto an org invitation.
class ParentClaimService {
  ParentClaimService({
    required Client client,
    required RealtimeBroadcaster broadcaster,
    required String uid,
  })  : _db = Databases(client),
        _broadcaster = broadcaster,
        _functions = Functions(client),
        _uid = uid;

  final Databases _db;
  final RealtimeBroadcaster _broadcaster;
  final Functions _functions;
  final String _uid;

  static const _dbId = 'guardian';
  static const _colUsers = 'users';
  static const _colClaims = 'claim_requests';
  static const _colConsents = 'org_invite_consents';

  // ── Realtime helper ────────────────────────────────────────────────────────

  Stream<List<T>> _watchQuery<T>(
    String collectionId,
    T Function(Map<String, dynamic>) fromDoc,
    List<String> queries,
  ) {
    late StreamController<List<T>> ctrl;
    StreamSubscription? realtimeSub;

    Future<void> reload() async {
      if (ctrl.isClosed) return;
      try {
        final result = await _db.listDocuments(
          databaseId: _dbId,
          collectionId: collectionId,
          queries: [...queries, Query.limit(200)],
        );
        final items = result.documents
            .map((d) => fromDoc({r'$id': d.$id, ...d.data}))
            .toList();
        if (!ctrl.isClosed) ctrl.add(items);
      } catch (e) {
        if (!ctrl.isClosed) ctrl.addError(e);
      }
    }

    void dispose() {
      realtimeSub?.cancel();
      ctrl.close();
    }

    ctrl = StreamController(onCancel: dispose);
    realtimeSub = _broadcaster
        .stream('databases.$_dbId.collections.$collectionId.documents')
        .listen((_) => reload(), onDone: dispose, onError: (_) {});
    reload();
    return ctrl.stream;
  }

  // ──────────────────────────────────────────────────────────────────────────
  // Outgoing claim requests (parent perspective)
  // ──────────────────────────────────────────────────────────────────────────

  /// Anfrage per E-Mail des Kindes — Lookup und Anlegen serverseitig
  /// (`self-service/sendClaim`); fremde users-Docs sind nicht lesbar.
  Future<void> sendClaimRequest(String childEmail) async {
    try {
      await _functions.callJson('self-service', {
        'action': 'sendClaim',
        'email': childEmail.toLowerCase().trim(),
      });
    } on FunctionCallException catch (e) {
      if (_knownClaimCodes.contains(e.message)) {
        throw _ClaimException(e.message);
      }
      rethrow;
    }
  }

  Future<void> cancelClaimRequest(String requestId) =>
      _respondClaim(requestId, 'cancelled');

  /// Status einer Verknüpfungsanfrage ändern — nur über `self-service`:
  /// bestätigen/ablehnen darf nur das Kind, zurückziehen nur der Anfragende
  /// (die Claim-ACL gibt dem Anfragenden kein `update`, sonst könnte er sich
  /// selbst bestätigen).
  Future<void> _respondClaim(String requestId, String response) async {
    try {
      await _functions.callJson('self-service', {
        'action': 'respondClaim',
        'requestId': requestId,
        'response': response,
      });
    } on FunctionCallException catch (e) {
      if (_knownClaimCodes.contains(e.message)) throw _ClaimException(e.message);
      rethrow;
    }
  }

  /// Fehlercodes von self-service/sendClaim + respondClaim, die die App
  /// verständlich anzeigt (siehe `claimErrorText`).
  static const _knownClaimCodes = {
    'user_not_found', 'cannot_claim_self', 'already_exists',
    'child_cannot_claim', 'has_supervisor_role', 'is_parent',
    'requester_is_child', 'expired',
  };

  Stream<List<ClaimRequest>> watchOutgoingClaims() {
    return _watchQuery<ClaimRequest>(
      _colClaims,
      ClaimRequest.fromAppwrite,
      [Query.equal('fromUid', _uid), Query.orderDesc('createdAt')],
    );
  }

  // ──────────────────────────────────────────────────────────────────────────
  // Incoming claim requests (child perspective)
  // ──────────────────────────────────────────────────────────────────────────

  Stream<List<ClaimRequest>> watchIncomingClaims() {
    return _watchQuery<ClaimRequest>(
      _colClaims,
      ClaimRequest.fromAppwrite,
      [
        Query.equal('toUid', _uid),
        Query.equal('status', 'pending'),
        Query.orderDesc('createdAt'),
      ],
    );
  }

  Future<void> confirmClaimRequest(String requestId) =>
      _respondClaim(requestId, 'confirmed');

  Future<void> rejectClaimRequest(String requestId) =>
      _respondClaim(requestId, 'rejected');

  // ──────────────────────────────────────────────────────────────────────────
  // Verified relationships
  // ──────────────────────────────────────────────────────────────────────────

  Stream<List<Map<String, dynamic>>> watchMyChildren() =>
      _watchRelatives('children', 'verifiedChildUids');

  Stream<List<Map<String, dynamic>>> watchMyParents() =>
      _watchRelatives('parents', 'verifiedParentUids');

  Future<Map<String, dynamic>>? _relativesInFlight;

  /// Ein gemeinsamer `listRelatives`-Aufruf für Kinder- UND Eltern-Liste.
  /// Gleichzeitige synchrone Executions blockieren serverseitig API-Worker
  /// (siehe CLAUDE.md, 2026-11-26: Timeouts bei parallelen Aufrufen) — daher
  /// nie zwei parallel, auch wenn beide Streams gleichzeitig neu laden.
  Future<Map<String, dynamic>> _fetchRelatives() =>
      _relativesInFlight ??= _functions
          .callJson('self-service', {'action': 'listRelatives'})
          .whenComplete(() => _relativesInFlight = null);

  /// Verifizierte Verwandte über `self-service/listRelatives` (Profil-Auszug
  /// uid/displayName/email/photoUrl, bei Kindern zusätzlich `coParents`) —
  /// fremde users-Docs sind nicht lesbar. Neu geladen wird, wenn sich
  /// [field] im eigenen users-Doc ändert (Realtime) oder beim Resync.
  Stream<List<Map<String, dynamic>>> _watchRelatives(String key, String field) {
    late StreamController<List<Map<String, dynamic>>> ctrl;
    StreamSubscription? realtimeSub;
    String? lastUids;

    Future<void> reload() async {
      if (ctrl.isClosed) return;
      try {
        final result = await _fetchRelatives();
        final list = (result[key] as List? ?? [])
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
        if (!ctrl.isClosed) ctrl.add(list);
      } catch (e) {
        if (!ctrl.isClosed) ctrl.addError(e);
      }
    }

    void dispose() {
      realtimeSub?.cancel();
      ctrl.close();
    }

    ctrl = StreamController(onCancel: dispose);
    realtimeSub = _broadcaster
        .stream('databases.$_dbId.collections.$_colUsers.documents.$_uid')
        .listen((msg) {
      // Das eigene users-Doc ändert sich oft (fcmToken, Einstellungen) —
      // nur neu laden, wenn sich die Verknüpfungen geändert haben.
      // Leeres Resync-Event (events leer) lädt immer.
      final uids = msg.events.isEmpty ? null : msg.payload[field];
      if (uids is List) {
        final joined = uids.join(',');
        if (joined == lastUids) return;
        lastUids = joined;
      }
      reload();
    }, onDone: dispose, onError: (_) {});
    reload();
    return ctrl.stream;
  }

  /// Revokes a verified parent-child connection on both sides atomically.
  /// Uses a Cloud Function because the client cannot write to another user's doc.
  Future<void> revokeConnection(String otherUid) async {
    final result = await _functions.executeRaw(
      functionId: 'revoke-connection',
      body: jsonEncode({'otherUid': otherUid}),
    );
    if (result.statusCode != 200) {
      throw Exception('revokeConnection failed: ${result.body}');
    }
  }

  /// Startet die Löschung des Kontos eines verifizierten Kindes
  /// (`delete-account/startForChild`). Die Function prüft die gegenseitige
  /// Verknüpfung, benachrichtigt weitere Eltern und löscht asynchron weiter —
  /// fertig, sobald das Kind aus `listRelatives` verschwindet (Realtime auf
  /// das eigene users-Doc: `verifiedChildUids` ändert sich am Ende des Laufs).
  /// Wirft [FunctionCallException] (`not_parent` | `blocked` | …).
  Future<void> deleteChildAccount(String childUid) => _functions.callJson(
        'delete-account',
        {'action': 'startForChild', 'childUid': childUid},
      );

  // ──────────────────────────────────────────────────────────────────────────
  // Org-invite consent (parent perspective)
  // ──────────────────────────────────────────────────────────────────────────

  Stream<List<OrgInviteConsent>> watchPendingConsentsForMe() {
    return _watchQuery<OrgInviteConsent>(
      _colConsents,
      OrgInviteConsent.fromAppwrite,
      [
        Query.contains('parentUids', [_uid]),
        Query.equal('status', 'pending'),
        Query.orderDesc('createdAt'),
      ],
    );
  }

  Future<void> approveOrgConsent(String consentId) async {
    await _db.updateDocument(
      databaseId: _dbId,
      collectionId: _colConsents,
      documentId: consentId,
      data: {
        'status': OrgInviteConsentStatus.approved.name,
        'approvedBy': _uid,
      },
    );
  }

  Future<void> vetoOrgConsent(String consentId) async {
    await _db.updateDocument(
      databaseId: _dbId,
      collectionId: _colConsents,
      documentId: consentId,
      data: {
        'status': OrgInviteConsentStatus.vetoed.name,
        'vetoedBy': _uid,
      },
    );
  }

  // ──────────────────────────────────────────────────────────────────────────
  // Child activity summary
  // ──────────────────────────────────────────────────────────────────────────

  static const _summaryCacheTtl = Duration(minutes: 5);
  final Map<String, ({ChildSummary summary, DateTime fetchedAt})> _summaryCache = {};

  Future<ChildSummary> getChildSummary(String childUid, String period, {bool forceRefresh = false}) async {
    final key = '$childUid/$period';
    if (!forceRefresh) {
      final cached = _summaryCache[key];
      if (cached != null && DateTime.now().difference(cached.fetchedAt) < _summaryCacheTtl) {
        return cached.summary;
      }
    }

    final exec = await _functions.executeRaw(
      functionId: 'get-child-summary',
      body: jsonEncode({'childUid': childUid, 'period': period}),
    );

    if (exec.statusCode != 200) {
      throw Exception('get-child-summary failed (${exec.statusCode}): ${exec.body}');
    }
    final data = jsonDecode(exec.body) as Map<String, dynamic>;
    final summary = ChildSummary.fromMap(data);
    _summaryCache[key] = (summary: summary, fetchedAt: DateTime.now());
    return summary;
  }
}

/// Internal exception type for claim operations.
/// [code]: siehe `ParentClaimService._knownClaimCodes`.
class _ClaimException implements Exception {
  final String code;
  const _ClaimException(this.code);
  @override
  String toString() => 'ClaimException($code)';
}

/// Public helper so callers can inspect the error code.
extension ClaimExceptionCode on Exception {
  String? get claimCode {
    if (this is _ClaimException) return (this as _ClaimException).code;
    return null;
  }
}
