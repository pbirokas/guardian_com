import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:guardian_app/l10n/app_localizations.dart';

import '../../../core/models/chess_prefs.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/report_errors.dart';
import '../chess_themes.dart';
import '../providers/chess_provider.dart';
import '../widgets/chess_board.dart';

/// Schach-Design: Brettfarbe, Figurensatz, Koordinaten, mögliche Züge.
/// Gespeichert am Konto (gilt auf allen Geräten).
class ChessSettingsScreen extends ConsumerStatefulWidget {
  const ChessSettingsScreen({super.key});

  @override
  ConsumerState<ChessSettingsScreen> createState() =>
      _ChessSettingsScreenState();
}

class _ChessSettingsScreenState extends ConsumerState<ChessSettingsScreen> {
  /// Lokale Auswahl, damit die Vorschau sofort reagiert (Server-Antwort kommt
  /// danach per Realtime).
  ChessPrefs? _local;

  Future<void> _save(ChessPrefs prefs) async {
    setState(() => _local = prefs);
    final ok = await runReportingErrors(
        context, () => ref.read(chessServiceProvider).savePrefs(prefs));
    if (!ok && mounted) setState(() => _local = null);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final remote = ref.watch(chessPrefsProvider).value;
    final prefs = _local ?? remote ?? const ChessPrefs();

    return Scaffold(
      appBar: AppBar(title: Text(l.chessDesignTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 320),
              child: ChessBoard(
                // Kurze Beispielstellung (Italienische Partie)
                fen: 'r1bqkbnr/pppp1ppp/2n5/4p3/2B1P3/5N2/PPPP1PPP/RNBQK2R b KQkq - 3 3',
                whiteAtBottom: true,
                interactive: false,
                prefs: prefs,
                lastMove: 'f1c4',
                onMove: (_, _, _) {},
              ),
            ),
          ),
          const SizedBox(height: 24),
          Text(l.chessBoardColors,
              style: TextStyle(fontSize: 12, color: context.colors.onSurfaceVariant)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final t in chessBoardThemes)
                _ThemeSwatch(
                  theme: t,
                  label: t.label(l),
                  selected: prefs.boardTheme == t.id,
                  onTap: () => _save(prefs.copyWith(boardTheme: t.id)),
                ),
            ],
          ),
          const SizedBox(height: 24),
          Text(l.chessPieceSetTitle,
              style: TextStyle(fontSize: 12, color: context.colors.onSurfaceVariant)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final s in chessPieceSets)
                ChoiceChip(
                  avatar: SizedBox(
                    width: 22,
                    height: 22,
                    child: ChessPieceGlyph(
                        type: 'n', white: true, size: 20, pieceSet: s),
                  ),
                  label: Text(s.label(l)),
                  selected: prefs.pieceSet == s.id,
                  onSelected: (_) => _save(prefs.copyWith(pieceSet: s.id)),
                ),
            ],
          ),
          const SizedBox(height: 16),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l.chessShowCoordinates),
            value: prefs.showCoordinates,
            onChanged: (v) => _save(prefs.copyWith(showCoordinates: v)),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l.chessShowLegalMoves),
            subtitle: Text(l.chessShowLegalMovesSubtitle),
            value: prefs.showLegalMoves,
            onChanged: (v) => _save(prefs.copyWith(showLegalMoves: v)),
          ),
        ],
      ),
    );
  }
}

class _ThemeSwatch extends StatelessWidget {
  const _ThemeSwatch({
    required this.theme,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final ChessBoardTheme theme;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Column(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: selected ? context.colors.primary : context.colors.outlineVariant,
                  width: selected ? 3 : 1,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: GridView.count(
                crossAxisCount: 2,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  ColoredBox(color: theme.light),
                  ColoredBox(color: theme.dark),
                  ColoredBox(color: theme.dark),
                  ColoredBox(color: theme.light),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Text(label, style: const TextStyle(fontSize: 12)),
          ],
        ),
      ),
    );
  }
}
