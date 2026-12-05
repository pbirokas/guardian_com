import 'package:flutter/material.dart';

/// Gemeinsame Bausteine für Bewegung in der App: einheitliche Dauern, und bei
/// „Animationen reduzieren“ (System-Einstellung) sofortige Wechsel.
abstract final class Motion {
  /// Kleine Elemente: Zähler, Punkte, Symbole.
  static const short = Duration(milliseconds: 200);

  /// Flächen: Banner ein-/ausklappen, Inhalte überblenden.
  static const medium = Duration(milliseconds: 280);

  /// [d], oder [Duration.zero], wenn der Nutzer Animationen reduziert hat.
  static Duration of(BuildContext context, Duration d) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : d;
}

/// Blendet den Inhalt einer Liste beim ersten Laden weich ein (Platzhalter →
/// Liste, leer ↔ Einträge). Für `async.when(...)`: Wechsel zwischen
/// verschiedenen Widget-Typen animieren, Daten-Updates desselben Typs nicht.
///
/// Der alte Inhalt verschwindet sofort, nur der neue blendet ein — so hängen
/// nie zwei Scroll-Listen gleichzeitig am selben `ScrollController`.
class FadeSwitcher extends StatelessWidget {
  final Widget child;

  const FadeSwitcher({super.key, required this.child});

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: Motion.of(context, Motion.medium),
    switchInCurve: Curves.easeOut,
    layoutBuilder: (current, previous) => current ?? const SizedBox(),
    child: child,
  );
}

/// Zähler, Punkte und Badges: wachsen beim Erscheinen aus der Mitte und
/// schrumpfen beim Verschwinden. `child: null` = ausgeblendet. Wechselt nur
/// der Inhalt (z. B. die Zahl), wird nicht animiert.
class PopIn extends StatelessWidget {
  final Widget? child;

  const PopIn({super.key, this.child});

  @override
  Widget build(BuildContext context) {
    final d = Motion.of(context, Motion.short);
    return AnimatedSize(
      duration: d,
      curve: Curves.easeOutCubic,
      child: AnimatedSwitcher(
        duration: d,
        switchInCurve: Curves.easeOutBack,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
        child: child == null
            ? const SizedBox.shrink(key: ValueKey(false))
            : KeyedSubtree(key: const ValueKey(true), child: child!),
      ),
    );
  }
}

/// Banner und Leisten, die je nach Zustand da sind oder nicht (z. B. „Chat
/// archiviert“, angeheftete Nachricht): klappen vertikal auf und zu.
/// `child: null` = ausgeblendet.
class Reveal extends StatelessWidget {
  final Widget? child;

  const Reveal({super.key, this.child});

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: Motion.of(context, Motion.medium),
    switchInCurve: Curves.easeOutCubic,
    switchOutCurve: Curves.easeInCubic,
    transitionBuilder: (c, a) => SizeTransition(
      sizeFactor: a,
      axisAlignment: -1,
      child: FadeTransition(opacity: a, child: c),
    ),
    layoutBuilder: (current, previous) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [...previous, ?current],
    ),
    child: child == null
        ? const SizedBox(width: double.infinity, key: ValueKey(false))
        : KeyedSubtree(key: const ValueKey(true), child: child!),
  );
}
