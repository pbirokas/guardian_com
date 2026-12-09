import 'package:flutter_test/flutter_test.dart';
import 'package:guardian_app/core/models/conversation.dart';
import 'package:guardian_app/features/chess/screens/chess_challenge_sheet.dart';

Conversation _conv(String id, List<String> uids, ConversationStatus status,
        {bool group = false}) =>
    Conversation(
      id: id,
      orgId: 'o1',
      orgAdminUid: 'admin',
      participantUids: uids,
      requestedBy: uids.first,
      status: status,
      createdAt: DateTime(2026),
      isGroup: group,
    );

void main() {
  group('Schach: Chat zum Gegenüber finden', () {
    test('freigegebener 1:1-Chat wird gefunden, Gruppen nicht', () {
      final convs = [
        _conv('g', ['me', 'you', 'x'], ConversationStatus.approved, group: true),
        _conv('d', ['me', 'you'], ConversationStatus.approved),
      ];
      expect(approvedDirectChat(convs, 'me', 'you')?.id, 'd');
      expect(pendingDirectChat(convs, 'me', 'you'), isNull);
    });

    test('wartender Chat wird als „wartet auf Freigabe“ erkannt', () {
      final convs = [_conv('p', ['you', 'me'], ConversationStatus.pending)];
      expect(approvedDirectChat(convs, 'me', 'you'), isNull);
      expect(pendingDirectChat(convs, 'me', 'you')?.id, 'p');
    });

    test('abgelehnt/archiviert oder kein Chat → weder noch (Chat anlegen)', () {
      final convs = [
        _conv('r', ['me', 'you'], ConversationStatus.rejected),
        _conv('a', ['me', 'you'], ConversationStatus.archived),
        _conv('o', ['me', 'other'], ConversationStatus.approved),
      ];
      expect(approvedDirectChat(convs, 'me', 'you'), isNull);
      expect(pendingDirectChat(convs, 'me', 'you'), isNull);
    });
  });
}
