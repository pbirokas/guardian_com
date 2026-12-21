import 'dart:async';
import 'dart:convert';

import 'package:appwrite/appwrite.dart' hide Organization;
import '../appwrite_client.dart' show RealtimeBroadcaster, FunctionsRawExecution;
import '../models/announcement.dart';
import '../models/app_user.dart';
import '../models/member_suggestion.dart';
import '../models/notification_settings.dart';
import '../models/organization.dart';
import '../models/org_member.dart';
import '../models/org_audit_entry.dart';

class OrganizationService {
  OrganizationService({
    required Client client,
    required RealtimeBroadcaster broadcaster,
    required String uid,
    // Ungenutzt seit Pinnwand/Audit serverseitig laufen (Name aus dem
    // Member-Doc); bleibt für die Provider-Signatur.
    String? displayName,
    // Ungenutzt seit createOrganization serverseitig läuft (Server liest die
    // E-Mail aus dem users-Doc); bleibt für die Provider-Signatur.
    String? email,
  })  : _db = TablesDB(client),
        _functions = Functions(client),
        _broadcaster = broadcaster,
        _uid = uid;

  final TablesDB _db;
  final Functions _functions;
  final RealtimeBroadcaster _broadcaster;
  final String _uid;

  static const _adminMemberActionId = 'admin-member-action';
  static const _selfServiceId = 'self-service';
  // Org-Einstellungen, Keywords, Archiv und Pinnwand schreibt nur noch der
  // Server (Phase 2 der Collection-Härtung) — mit Rollenprüfung und Audit.
  static const _orgActionId = 'org-action';

  static const _dbId = 'guardian';
  static const _colOrgs = 'organizations';
  static const _colMembers = 'members';
  static const _colInvitations = 'invitations';
  static const _colAnnouncements = 'announcements';
  static const _colAuditLog = 'audit_log';

  // ── Realtime helper ────────────────────────────────────────────────────────

  Stream<List<T>> _watchCollection<T>(
    String collectionId,
    T Function(Map<String, dynamic>) fromDoc,
    List<String> queries,
  ) {
    late StreamController<List<T>> ctrl;
    StreamSubscription? realtimeSub;

    Future<void> reload() async {
      if (ctrl.isClosed) return;
      try {
        final result = await _db.listRows(
          databaseId: _dbId,
          tableId: collectionId,
          queries: [...queries, Query.limit(500)],
        );
        final items = result.rows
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

  // ── Organisations-CRUD ─────────────────────────────────────────────────────

  /// Serverseitig (`self-service/createOrganization`): Org, eigenes
  /// Admin-Member-Doc und membershipsJson. Member-Docs legt kein Client mehr
  /// an — sonst könnte jeder `{fremdeOrg}_{self}` mit `role: admin` erzeugen.
  Future<Organization> createOrganization(String name, OrgTag tag) async {
    final result = await _functions.callJson(_selfServiceId, {
      'action': 'createOrganization',
      'name': name,
      'tag': tag.name,
    });
    return Organization.fromAppwrite(
        Map<String, dynamic>.from(result['organization'] as Map));
  }

  Future<void> updateOrganization(String orgId,
      {String? name,
      OrgTag? tag,
      int? messageRetentionDays,
      bool? chessEnabled}) async {
    final clampedRetention = messageRetentionDays?.clamp(
        Organization.retentionMin, Organization.retentionMax);
    final updates = <String, dynamic>{
      if (name != null) 'name': name,
      if (tag != null) 'tag': tag.name,
      if (clampedRetention != null)
        'messageRetentionDays': clampedRetention,
      'chessEnabled': ?chessEnabled,
    };
    if (updates.isNotEmpty) {
      // Audit-Eintrag (settingsChanged) schreibt org-action selbst.
      await _functions.callJson(_orgActionId,
          {'action': 'updateSettings', 'orgId': orgId, ...updates});
    }
  }

  Future<void> archiveOrganization(String orgId) =>
      _functions.callJson(_orgActionId, {'action': 'archive', 'orgId': orgId});

  Future<void> unarchiveOrganization(String orgId) =>
      _functions.callJson(_orgActionId, {'action': 'unarchive', 'orgId': orgId});

  Future<void> deleteOrganization(String orgId) async {
    // xasync: true — Funktion läuft im Hintergrund, kein 30s-Client-Timeout.
    // Die Org verschwindet aus der UI über den Realtime-Listener sobald
    // das Dokument tatsächlich gelöscht wurde.
    await _functions.executeRaw(
      functionId: _adminMemberActionId,
      body: jsonEncode({'action': 'deleteOrg', 'orgId': orgId}),
      xasync: true,
    );
  }

  Stream<List<Organization>> watchMyOrganizations() {
    late StreamController<List<Organization>> ctrl;
    final subs = <StreamSubscription>[];

    Future<void> reload() async {
      if (ctrl.isClosed) return;
      try {
        final result = await _db.listRows(
          databaseId: _dbId,
          tableId: _colOrgs,
          queries: [Query.contains('memberUids', [_uid]), Query.limit(500)],
        );
        if (!ctrl.isClosed) {
          ctrl.add(result.rows
              .map((d) => Organization.fromAppwrite({r'$id': d.$id, ...d.data}))
              .toList());
        }
      } catch (e) {
        if (!ctrl.isClosed) ctrl.addError(e);
      }
    }

    void dispose() {
      for (final s in subs) s.cancel();
      ctrl.close();
    }

    ctrl = StreamController(onCancel: dispose);

    // Auf beide Collections lauschen: wenn ein Org-Doc ODER ein Member-Doc
    // geändert/gelöscht wird (z.B. beim Org-Delete), wird die Liste neu geladen.
    // Zwei unabhängige Trigger erhöhen die Zuverlässigkeit gegenüber Realtime-
    // Eventausfall bei API-Key-Operationen.
    for (final col in [_colOrgs, _colMembers]) {
      subs.add(
        _broadcaster
            .stream('databases.$_dbId.collections.$col.documents')
            .listen((_) => reload(), onDone: dispose, onError: (_) {}),
      );
    }

    reload();
    return ctrl.stream;
  }

  Stream<Organization> watchOrganization(String orgId) {
    final ctrl = StreamController<Organization>();
    StreamSubscription? realtimeSub;

    Future<void> reload() async {
      if (ctrl.isClosed) return;
      try {
        final doc = await _db.getRow(
            databaseId: _dbId, tableId: _colOrgs, rowId: orgId);
        if (!ctrl.isClosed) {
          ctrl.add(Organization.fromAppwrite({r'$id': doc.$id, ...doc.data}));
        }
      } catch (e) {
        if (!ctrl.isClosed) ctrl.addError(e);
      }
    }

    void dispose() {
      realtimeSub?.cancel();
      ctrl.close();
    }

    ctrl.onCancel = dispose;
    realtimeSub = _broadcaster
        .stream('databases.$_dbId.collections.$_colOrgs.documents.$orgId')
        .listen((_) => reload(), onDone: dispose, onError: (_) {});
    reload();
    return ctrl.stream;
  }

  // ── Mitglieder ─────────────────────────────────────────────────────────────

  Stream<List<OrgMember>> watchMembers(String orgId) {
    return _watchCollection(
      _colMembers,
      OrgMember.fromAppwrite,
      [Query.equal('orgId', orgId)],
    );
  }

  // Audit-Einträge zu Mitglieder-Aktionen schreibt admin-member-action
  // (`audit: true` in _callAdminMemberAction), nicht mehr der Client.
  Future<void> removeMember(String orgId, String targetUid) async {
    final result = await _callAdminMemberAction('removeMember', orgId,
        targetUid: targetUid);
    if (result['error'] != null) throw Exception(result['error'] as String);
  }

  Future<void> leaveOrganization(String orgId) async {
    final result = await _callAdminMemberAction('leaveOrg', orgId);
    if (result['error'] != null) throw Exception(result['error'] as String);
  }

  Future<void> updateMemberRole(
      String orgId, String targetUid, OrgRole newRole) async {
    // Die Kind-Konto-Sperre prüft `admin-member-action` (updateRole)
    // serverseitig und liefert dann `child_account_role_locked` — der Client
    // liest dafür keine fremden users-Dokumente mehr.

    final result = await _callAdminMemberAction('updateRole', orgId,
        targetUid: targetUid, payload: {'newRole': newRole.name});
    if (result['error'] != null) throw Exception(result['error'] as String);
  }

  Future<void> transferAdmin(String orgId, String newAdminUid) async {
    final result = await _callAdminMemberAction('transferAdmin', orgId,
        targetUid: newAdminUid);
    if (result['error'] != null) throw Exception(result['error'] as String);
  }

  Future<void> updateGuardians(
      String orgId, String childUid, List<String> guardianUids) async {
    final result = await _callAdminMemberAction('updateGuardians', orgId,
        targetUid: childUid, payload: {'guardianUids': guardianUids});
    if (result['error'] != null) throw Exception(result['error'] as String);
  }

  Future<void> approveChildInvite(String orgId, String childUid) async {
    final result = await _callAdminMemberAction('approveChild', orgId,
        targetUid: childUid);
    if (result['error'] != null) throw Exception(result['error'] as String);
  }

  /// Guardian lehnt eine ausstehende Kind-Einladung ab. Serverseitig, weil der
  /// pending Member-Doc per ACL dem Kind gehört (kein Collection-Level-delete).
  Future<void> rejectChildInvite(String orgId, String childUid) async {
    final result = await _callAdminMemberAction('rejectChild', orgId,
        targetUid: childUid);
    if (result['error'] != null) throw Exception(result['error'] as String);
  }

  Stream<List<OrgMember>> watchPendingChildInvites(
      String orgId, String guardianUid) {
    return _watchCollection(
      _colMembers,
      OrgMember.fromAppwrite,
      [
        Query.equal('orgId', orgId),
        Query.contains('guardianUids', [guardianUid]),
        Query.equal('status', 'pending'),
      ],
    );
  }

  // ── Einladungen ────────────────────────────────────────────────────────────

  /// Einladen per E-Mail. Lookup des Kontos, Einladung (nicht registriert),
  /// Eltern-Zustimmung (verifizierte Eltern) bzw. direktes Hinzufügen laufen
  /// komplett in `admin-member-action/inviteByEmail` — der Client darf fremde
  /// users-Docs nicht lesen (Phase 3 der Collection-Härtung).
  Future<void> inviteMember(String orgId, String email, OrgRole role,
      {List<String> guardianUids = const []}) async {
    if (role == OrgRole.child && guardianUids.isEmpty) {
      throw Exception(
          'Für ein Kind muss mindestens ein Guardian ausgewählt werden.');
    }

    final result = await _callAdminMemberAction('inviteByEmail', orgId,
        payload: {
          'email': email.toLowerCase().trim(),
          'role': role.name,
          'guardianUids': guardianUids,
        });
    _throwInviteError(result);
  }

  /// Einladen aus dem Adressbuch per uid: Ist die E-Mail des Kontakts
  /// verborgen (hideEmail, Kind-Konto, Rolle child), kennt die App sie nicht —
  /// `admin-member-action/inviteByUid` ermittelt das Konto serverseitig und
  /// lässt nur Kontakte zu, die der Einladende sehen darf (gemeinsame aktive
  /// Org oder verifizierte Verwandtschaft; sonst `not_a_contact`).
  Future<void> inviteMemberByUid(String orgId, String uid, OrgRole role,
      {List<String> guardianUids = const []}) async {
    if (role == OrgRole.child && guardianUids.isEmpty) {
      throw Exception(
          'Für ein Kind muss mindestens ein Guardian ausgewählt werden.');
    }

    final result = await _callAdminMemberAction('inviteByUid', orgId,
        targetUid: uid,
        payload: {
          'role': role.name,
          'guardianUids': guardianUids,
        });
    _throwInviteError(result);
  }

  void _throwInviteError(Map<String, dynamic> result) {
    switch (result['error']) {
      case null:
        break;
      case 'already_member':
        throw Exception('Dieser Benutzer ist bereits Mitglied.');
      case 'invitation_exists':
        throw Exception(
            'Für diese E-Mail gibt es bereits eine ausstehende Einladung.');
      case 'consent_pending':
        throw Exception(
            'Die Eltern dieses Kindes wurden bereits um Zustimmung gebeten.');
      case 'child_account_role_locked':
        throw Exception('child_account_role_locked');
      case 'not_a_contact':
        throw Exception('not_a_contact');
      case 'child_role_blocked':
      case 'Only admin can set child role for adult accounts':
        throw Exception('child_role_blocked');
      default:
        throw Exception(result['error'] as String);
    }
  }

  Future<void> cancelInvitation(String inviteId) async {
    await _db.updateRow(
        databaseId: _dbId,
        tableId: _colInvitations,
        rowId: inviteId,
        data: {'status': 'cancelled'});
  }

  Stream<List<Map<String, dynamic>>> watchPendingInvitationsForGuardian(
      String orgId, String guardianUid) {
    return _watchCollection<Map<String, dynamic>>(
      _colInvitations,
      (data) => {r'$id': data[r'$id'], ...data},
      [
        Query.equal('orgId', orgId),
        Query.contains('guardianUids', [guardianUid]),
        Query.equal('status', 'pending'),
      ],
    );
  }

  // ── Member-Profil ──────────────────────────────────────────────────────────

  // Anzeigename/Foto der eigenen Member-Docs schreibt `self-service`
  // (updateProfile) gleich mit — siehe AuthService.updateProfile.

  Future<void> setHideEmail(bool hideEmail) async {
    await _functions.callJson(
        _selfServiceId, {'action': 'setHideEmail', 'hideEmail': hideEmail});
  }

  Future<void> updateChildAlertInterval(
      String orgId, ChildAlertInterval interval) async {
    await _functions.callJson(_selfServiceId, {
      'action': 'setChildAlertInterval',
      'orgId': orgId,
      'interval': interval.name,
    });
  }

  Future<void> setOrgMessageInterval(
      String orgId, MessageAlertInterval interval) async {
    await _functions.callJson(_selfServiceId, {
      'action': 'setMessageInterval',
      'orgId': orgId,
      'interval': interval.name,
    });
  }

  Future<void> updateKeywords(String orgId, List<String> keywords) async {
    await _functions.callJson(_orgActionId,
        {'action': 'setKeywords', 'orgId': orgId, 'keywords': keywords});
  }

  // ── Adressbuch ─────────────────────────────────────────────────────────────

  Future<List<OrgMember>> getAddressBook(String excludeOrgId) async {
    final userDoc = await _db.getRow(
        databaseId: _dbId, tableId: 'users', rowId: _uid);
    final membershipsJson = userDoc.data['membershipsJson'] as String?;
    if (membershipsJson == null || membershipsJson.isEmpty) return [];
    final memberships =
        List<Map<String, dynamic>>.from(_decodeMemberships(membershipsJson));

    // Aktuelle Org-Mitglieder ermitteln (zum Ausschluss)
    final currentOrgResult = await _db.listRows(
      databaseId: _dbId,
      tableId: _colMembers,
      queries: [Query.equal('orgId', excludeOrgId), Query.limit(500)],
    );
    final currentOrgUids =
        currentOrgResult.rows.map((d) => d.data['uid'] as String).toSet();

    final Map<String, OrgMember> result = {};
    for (final m in memberships) {
      final orgId = m['orgId'] as String?;
      if (orgId == null || orgId == excludeOrgId) continue;
      try {
        final snap = await _db.listRows(
          databaseId: _dbId,
          tableId: _colMembers,
          queries: [
            Query.equal('orgId', orgId),
            Query.equal('status', 'active'),
            Query.limit(200),
          ],
        );
        for (final doc in snap.rows) {
          final uid = doc.data['uid'] as String;
          if (uid == _uid || currentOrgUids.contains(uid)) continue;
          result.putIfAbsent(uid,
              () => OrgMember.fromAppwrite({r'$id': doc.$id, ...doc.data}));
        }
      } catch (_) {}
    }
    return result.values.toList()
      ..sort((a, b) => a.displayName.compareTo(b.displayName));
  }

  // ── Mitglied-Vorschläge (stub) ─────────────────────────────────────────────

  Future<void> suggestMember(String orgId, String email, OrgRole role,
      {List<String> guardianUids = const []}) async {
    // TODO: add member_suggestions collection to Appwrite schema
  }

  Stream<List<MemberSuggestion>> watchPendingSuggestions(String orgId) =>
      Stream.value([]);

  Future<void> approveSuggestion(String orgId, String suggestionId,
      String email, OrgRole role, List<String> guardianUids) async {
    await inviteMember(orgId, email, role, guardianUids: guardianUids);
  }

  Future<void> rejectSuggestion(String orgId, String suggestionId) async {}

  // ── Ankündigungen ──────────────────────────────────────────────────────────

  Stream<List<Announcement>> watchAnnouncements(String orgId) {
    return _watchCollection<Announcement>(
      _colAnnouncements,
      Announcement.fromAppwrite,
      [
        Query.equal('orgId', orgId),
        Query.orderDesc('createdAt'),
      ],
    );
  }

  Future<void> createAnnouncement(String orgId, String title, String content,
      {DateTime? expiresAt}) async {
    // Autor, Name und Leserechte (Team org_<orgId>) setzt org-action.
    await _functions.callJson(_orgActionId, {
      'action': 'createAnnouncement',
      'orgId': orgId,
      'title': title,
      'content': content,
      if (expiresAt != null) 'expiresAt': expiresAt.toUtc().toIso8601String(),
    });
  }

  Future<void> editAnnouncement(
      String orgId, String annId, String title, String content,
      {DateTime? expiresAt, bool clearExpiry = false}) async {
    await _functions.callJson(_orgActionId, {
      'action': 'editAnnouncement',
      'annId': annId,
      'title': title,
      'content': content,
      if (expiresAt != null) 'expiresAt': expiresAt.toUtc().toIso8601String(),
      if (clearExpiry) 'clearExpiry': true,
    });
  }

  Future<void> deleteAnnouncement(String orgId, String annId) async {
    await _functions.callJson(
        _orgActionId, {'action': 'deleteAnnouncement', 'annId': annId});
  }

  /// Eigene Reaktion auf eine Ankündigung. Serverseitig über `set-reaction`
  /// (schreibt nur den Eintrag des Aufrufers; [uid] ist immer der eigene).
  /// Asynchron — die Änderung kommt per Realtime.
  Future<void> reactToAnnouncement(
      String orgId, String annId, String uid, String? emoji) async {
    await _functions.executeRaw(
      functionId: 'set-reaction',
      body: jsonEncode({'kind': 'announcement', 'docId': annId, 'value': emoji}),
      xasync: true,
    );
  }

  // ── Termine (Events) ───────────────────────────────────────────────────────

  Future<void> createEvent(
    String orgId,
    String title,
    DateTime eventDate, {
    String content = '',
    DateTime? eventEndDate,
    String? location,
    bool rsvpPublic = false,
  }) async {
    await _functions.callJson(_orgActionId, {
      'action': 'createEvent',
      'orgId': orgId,
      ..._eventPayload(title, eventDate,
          content: content,
          eventEndDate: eventEndDate,
          location: location,
          rsvpPublic: rsvpPublic),
    });
  }

  Map<String, dynamic> _eventPayload(
    String title,
    DateTime eventDate, {
    required String content,
    DateTime? eventEndDate,
    String? location,
    required bool rsvpPublic,
  }) =>
      {
        'title': title,
        'content': content,
        'eventDate': eventDate.toUtc().toIso8601String(),
        if (eventEndDate != null)
          'eventEndDate': eventEndDate.toUtc().toIso8601String(),
        if (location != null && location.isNotEmpty) 'location': location,
        'rsvpPublic': rsvpPublic,
      };

  Future<void> editEvent(
    String orgId,
    String annId,
    String title,
    DateTime eventDate, {
    String content = '',
    DateTime? eventEndDate,
    String? location,
    bool rsvpPublic = false,
  }) async {
    await _functions.callJson(_orgActionId, {
      'action': 'editEvent',
      'annId': annId,
      ..._eventPayload(title, eventDate,
          content: content,
          eventEndDate: eventEndDate,
          location: location,
          rsvpPublic: rsvpPublic),
    });
  }

  /// Eigene Termin-Zusage. Serverseitig über `set-reaction` (wie
  /// [reactToAnnouncement]).
  Future<void> respondToEvent(
      String orgId, String annId, String uid, RsvpStatus? status) async {
    await _functions.executeRaw(
      functionId: 'set-reaction',
      body: jsonEncode(
          {'kind': 'rsvp', 'docId': annId, 'value': status?.toJson()}),
      xasync: true,
    );
  }

  // ── Benachrichtigungsintervall (Realtime) ──────────────────────────────────

  Stream<MessageAlertInterval> watchOrgMessageInterval(String orgId) {
    final memberId = '${orgId}_$_uid';
    StreamController<MessageAlertInterval>? ctrl;
    StreamSubscription? realtimeSub;

    Future<void> reload() async {
      // Lokale Kopie: ctrl wird im Closure geschrieben, nach await gilt die
      // Null-Prüfung darauf nicht mehr (Dart 3.13).
      final c = ctrl;
      if (c == null || c.isClosed) return;
      try {
        final doc = await _db.getRow(
            databaseId: _dbId,
            tableId: _colMembers,
            rowId: memberId);
        final name = doc.data['messageAlertInterval'] as String?;
        final interval = MessageAlertInterval.values
                .where((e) => e.name == name)
                .firstOrNull ??
            MessageAlertInterval.always;
        if (!c.isClosed) c.add(interval);
      } catch (_) {
        if (!c.isClosed) {
          c.add(MessageAlertInterval.always);
        }
      }
    }

    void dispose() {
      realtimeSub?.cancel();
      ctrl?.close();
    }

    ctrl = StreamController(onCancel: dispose);
    realtimeSub = _broadcaster
        .stream('databases.$_dbId.collections.$_colMembers.documents.$memberId')
        .listen((_) => reload(), onDone: dispose, onError: (_) {});
    reload();
    return ctrl.stream;
  }

  // ── Anzeigename eines Org-Mitglieds ────────────────────────────────────────

  /// Anzeigename aus dem Member-Doc `{orgId}_{uid}` — fremde users-Docs sind
  /// für Clients nicht lesbar (Phase 3 der Collection-Härtung).
  Future<String> getMemberDisplayName(String orgId, String uid) async {
    try {
      final doc = await _db.getRow(
          databaseId: _dbId,
          tableId: _colMembers,
          rowId: '${orgId}_$uid');
      final name = doc.data['displayName'] as String?;
      return (name == null || name.isEmpty) ? uid : name;
    } catch (_) {
      return uid;
    }
  }

  // ── Hilfsmethoden ──────────────────────────────────────────────────────────

  /// Ruft die admin-member-action Cloud Function auf und gibt den geparsten Body zurück.
  /// Bei HTTP-Fehler oder CF-Fehler enthält das Ergebnis `{'error': '...'}`.
  Future<Map<String, dynamic>> _callAdminMemberAction(
    String action,
    String orgId, {
    String? targetUid,
    Map<String, dynamic> payload = const {},
  }) async {
    try {
      final execution = await _functions.executeRaw(
        functionId: _adminMemberActionId,
        body: jsonEncode({
          'action': action,
          'orgId': orgId,
          // Server schreibt den Audit-Eintrag (ältere Apps taten es selbst).
          'audit': true,
          if (targetUid != null) 'targetUid': targetUid,
          if (payload.isNotEmpty) 'payload': payload,
        }),
      );
      final body = execution.body;
      if (body.isEmpty) return {'error': 'Empty response from function'};
      return Map<String, dynamic>.from(jsonDecode(body) as Map);
    } catch (e) {
      return {'error': e.toString()};
    }
  }

  static List<dynamic> _decodeMemberships(String raw) {
    try {
      final decoded = jsonDecode(raw);
      return decoded is List ? decoded : [];
    } catch (_) {
      return [];
    }
  }

  Stream<List<OrgAuditEntry>> watchAuditLog(String orgId) {
    return _watchCollection<OrgAuditEntry>(
      _colAuditLog,
      (data) => OrgAuditEntry.fromAppwrite(data),
      [Query.equal('orgId', orgId), Query.orderDesc('timestamp'), Query.limit(100)],
    );
  }

}
