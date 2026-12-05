import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';

/// Platzhalter beim ersten Laden einer Liste statt Drehkreis: graue Zeilen
/// in der Form der echten Einträge, sanft pulsierend (bei „Animationen
/// reduzieren“ statisch).
class ListSkeleton extends StatelessWidget {
  final int count;

  /// `true`: Chat-Blasen abwechselnd links/rechts statt Listenzeilen.
  final bool bubbles;

  const ListSkeleton({super.key, this.count = 6}) : bubbles = false;

  const ListSkeleton.bubbles({super.key, this.count = 8}) : bubbles = true;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.surfaceContainerHighest;
    return Semantics(
      label: AppLocalizations.of(context).loadingLabel,
      child: ExcludeSemantics(
        child: _Pulse(
          child: ListView.builder(
            physics: const NeverScrollableScrollPhysics(),
            reverse: bubbles,
            padding: const EdgeInsets.all(16),
            itemCount: count,
            itemBuilder: (_, i) =>
                bubbles ? _bubble(color, i) : _row(color, i),
          ),
        ),
      ),
    );
  }

  // Unterschiedliche Breiten, damit es nicht wie ein Raster aussieht.
  static const _widths = [0.55, 0.4, 0.7, 0.35, 0.6, 0.45, 0.5, 0.65];

  Widget _row(Color color, int i) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            _box(color, 40, 40, circle: true),
            const SizedBox(width: 16),
            Expanded(
              child: LayoutBuilder(
                builder: (_, c) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _box(color, c.maxWidth * _widths[i % _widths.length], 12),
                    const SizedBox(height: 8),
                    _box(color,
                        c.maxWidth * _widths[(i + 3) % _widths.length] * 0.8,
                        10),
                  ],
                ),
              ),
            ),
          ],
        ),
      );

  Widget _bubble(Color color, int i) {
    final mine = i % 3 == 0;
    return LayoutBuilder(
      builder: (_, c) => Align(
        alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: _box(
            color,
            c.maxWidth * _widths[i % _widths.length],
            i.isEven ? 40 : 56,
            radius: 18,
          ),
        ),
      ),
    );
  }

  static Widget _box(Color color, double w, double h,
          {bool circle = false, double radius = 6}) =>
      Container(
        width: w,
        height: h,
        decoration: BoxDecoration(
          color: color,
          shape: circle ? BoxShape.circle : BoxShape.rectangle,
          borderRadius: circle ? null : BorderRadius.circular(radius),
        ),
      );
}

class _Pulse extends StatefulWidget {
  final Widget child;

  const _Pulse({required this.child});

  @override
  State<_Pulse> createState() => _PulseState();
}

class _PulseState extends State<_Pulse> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1;
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
        opacity: Tween<double>(begin: 0.45, end: 1).animate(
          CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
        ),
        child: widget.child,
      );
}
