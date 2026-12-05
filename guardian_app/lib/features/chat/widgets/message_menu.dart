import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Schnell-Reaktionen in der Emoji-Leiste über einer Nachricht.
const kQuickReactions = ['👍', '❤️', '😂', '😮', '😢', '😡', '👎'];

/// Ein Eintrag im Kontextmenü einer Nachricht. [onTap] läuft, nachdem das
/// Menü geschlossen ist — nicht selbst `Navigator.pop` aufrufen.
class MessageMenuAction {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool destructive;

  const MessageMenuAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.destructive = false,
  });
}

/// Kontextmenü einer Nachricht: Emoji-Leiste direkt über der Nachricht,
/// Aktionen darunter (fehlt der Platz, weichen beide auf die andere Seite
/// aus). [context] muss der Kontext der Nachrichtenzeile sein — ihre Lage
/// bestimmt die Position.
Future<void> showMessageMenu({
  required BuildContext context,
  required bool alignRight,
  required List<MessageMenuAction> actions,
  String? myReaction,
  ValueChanged<String?>? onReact,
}) {
  final box = context.findRenderObject() as RenderBox?;
  final navigator = Navigator.of(context);
  final overlay = navigator.overlay?.context.findRenderObject() as RenderBox?;
  if (box == null || !box.hasSize || overlay == null) return Future.value();
  // Relativ zum Overlay statt global — sonst verrutscht das Menü bei
  // skalierter Oberfläche (Desktop-UI-Skalierung).
  final anchor = MatrixUtils.transformRect(
    box.getTransformTo(overlay),
    Offset.zero & box.size,
  );

  return showGeneralDialog<void>(
    context: context,
    // Gleicher Navigator wie `overlay` oben, sonst stimmt [anchor] nicht.
    useRootNavigator: false,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: Colors.black38,
    transitionDuration: const Duration(milliseconds: 160),
    pageBuilder: (ctx, _, _) => _MessageMenu(
      anchor: anchor,
      alignRight: alignRight,
      actions: actions,
      myReaction: myReaction,
      onReact: onReact,
    ),
    transitionBuilder: (ctx, animation, _, child) {
      final curved =
          CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.96, end: 1).animate(curved),
          alignment: alignRight ? Alignment.centerRight : Alignment.centerLeft,
          child: child,
        ),
      );
    },
  );
}

enum _Slot { reactions, actions }

class _MessageMenu extends StatelessWidget {
  final Rect anchor;
  final bool alignRight;
  final List<MessageMenuAction> actions;
  final String? myReaction;
  final ValueChanged<String?>? onReact;

  const _MessageMenu({
    required this.anchor,
    required this.alignRight,
    required this.actions,
    required this.myReaction,
    required this.onReact,
  });

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    return CustomMultiChildLayout(
      delegate: _MenuLayout(
        anchor: anchor,
        alignRight: alignRight,
        safeTop: padding.top + 8,
        safeBottom: padding.bottom + 8,
      ),
      children: [
        if (onReact != null)
          LayoutId(
            id: _Slot.reactions,
            child: _ReactionBar(myReaction: myReaction, onReact: onReact!),
          ),
        if (actions.isNotEmpty)
          LayoutId(
            id: _Slot.actions,
            child: _ActionsCard(actions: actions),
          ),
      ],
    );
  }
}

class _ReactionBar extends StatelessWidget {
  final String? myReaction;
  final ValueChanged<String?> onReact;

  const _ReactionBar({required this.myReaction, required this.onReact});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surfaceContainerHigh,
      elevation: 3,
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final e in kQuickReactions)
                InkResponse(
                  radius: 22,
                  onTap: () {
                    Navigator.of(context).pop();
                    onReact(myReaction == e ? null : e);
                  },
                  child: Container(
                    width: 44,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: myReaction == e ? scheme.primaryContainer : null,
                      shape: BoxShape.circle,
                    ),
                    child: Text(e, style: const TextStyle(fontSize: 24)),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActionsCard extends StatelessWidget {
  final List<MessageMenuAction> actions;

  const _ActionsCard({required this.actions});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Material(
      color: scheme.surfaceContainerHigh,
      elevation: 3,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 200, maxWidth: 280),
        child: IntrinsicWidth(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final a in actions)
                InkWell(
                  onTap: () {
                    Navigator.of(context).pop();
                    a.onTap();
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 12),
                    child: Row(
                      children: [
                        Icon(a.icon,
                            size: 20,
                            color: a.destructive
                                ? scheme.error
                                : scheme.onSurfaceVariant),
                        const SizedBox(width: 12),
                        Flexible(
                          child: Text(
                            a.label,
                            style: text.bodyMedium?.copyWith(
                              color: a.destructive
                                  ? scheme.error
                                  : scheme.onSurface,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Emoji-Leiste über der Nachricht, Aktionen darunter; reicht der Platz
/// nicht, weicht die jeweilige Hälfte auf die andere Seite aus.
class _MenuLayout extends MultiChildLayoutDelegate {
  final Rect anchor;
  final bool alignRight;
  final double safeTop;
  final double safeBottom;

  static const _gap = 8.0;
  static const _side = 8.0;

  _MenuLayout({
    required this.anchor,
    required this.alignRight,
    required this.safeTop,
    required this.safeBottom,
  });

  @override
  void performLayout(Size size) {
    final top = safeTop;
    final bottom = size.height - safeBottom;
    final loose = BoxConstraints.loose(
        Size(size.width - 2 * _side, bottom - top));

    double xFor(Size s) {
      final x = alignRight ? anchor.right - s.width : anchor.left;
      return x.clamp(_side, math.max(_side, size.width - _side - s.width));
    }

    Rect? reactions;
    if (hasChild(_Slot.reactions)) {
      final s = layoutChild(_Slot.reactions, loose);
      var y = anchor.top - _gap - s.height;
      if (y < top) {
        y = anchor.bottom + _gap;
        if (y + s.height > bottom) y = top;
      }
      reactions = Offset(xFor(s), y) & s;
      positionChild(_Slot.reactions, reactions.topLeft);
    }

    if (hasChild(_Slot.actions)) {
      final s = layoutChild(_Slot.actions, loose);
      final reactionsBelow = reactions != null && reactions.top > anchor.top;
      var y = reactionsBelow ? reactions.bottom + _gap : anchor.bottom + _gap;
      if (y + s.height > bottom) {
        final ceiling = reactions != null && !reactionsBelow
            ? reactions.top
            : anchor.top;
        y = ceiling - _gap - s.height;
        if (y < top) y = math.max(top, bottom - s.height);
      }
      positionChild(_Slot.actions, Offset(xFor(s), y));
    }
  }

  @override
  bool shouldRelayout(_MenuLayout old) =>
      old.anchor != anchor ||
      old.alignRight != alignRight ||
      old.safeTop != safeTop ||
      old.safeBottom != safeBottom;
}
