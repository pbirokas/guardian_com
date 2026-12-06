import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

/// Tab-Leiste als eigenes, farblich abgesetztes Band unter der AppBar.
///
/// Aussehen der Tabs (Pillen-Indikator, Farben, Schrift) kommt aus dem
/// `tabBarTheme` in `core/theme/app_theme.dart`; hier nur Band und Höhe.
/// Tabs mit Icon + Text über [TabIconLabel] bauen, damit alle gleich aussehen.
class AppTabBar extends StatefulWidget implements PreferredSizeWidget {
  final List<Widget> tabs;

  /// Bei vielen Tabs (z. B. fünf auf dem Handy) scrollbar statt gestaucht.
  /// Passen die Tabs nicht ins Band, zeigt eine schmale Scrollleiste unten
  /// im Band, dass es weitergeht (ziehbar, Mausrad scrollt seitwärts).
  final bool scrollable;

  const AppTabBar({super.key, required this.tabs, this.scrollable = false});

  /// Höhe eines Tabs — als `Tab(height: AppTabBar.tabHeight, …)` setzen.
  static const tabHeight = 50.0;

  /// Die TabBar hängt unter die Tabs immer die Indikator-Stärke an (Standard
  /// 2 px, auch bei Pillen-Indikator) — unten 2 px weniger Abstand, damit die
  /// Pille mittig im Band sitzt.
  static const _indicatorWeight = 2.0;
  static const _bandPadding = EdgeInsets.fromLTRB(8, 6, 8, 6 - _indicatorWeight);
  static const _barHeight = tabHeight + _indicatorWeight;

  @override
  Size get preferredSize =>
      Size.fromHeight(_barHeight + _bandPadding.vertical);

  @override
  State<AppTabBar> createState() => _AppTabBarState();
}

class _AppTabBarState extends State<AppTabBar> {
  /// Scroll-Position der TabBar (sie gibt ihren Controller nicht heraus) —
  /// aus den Scroll-Benachrichtigungen ihrer Scroll-View.
  ScrollPosition? _position;
  double _pixels = 0;
  double _max = 0;
  double _viewport = 0;

  bool _onMetrics(ScrollMetrics m, BuildContext? scrollContext) {
    if (m.axis != Axis.horizontal) return false;
    final position =
        scrollContext == null ? null : Scrollable.maybeOf(scrollContext)?.position;
    if (m.pixels != _pixels ||
        m.maxScrollExtent != _max ||
        m.viewportDimension != _viewport ||
        position != _position) {
      // Benachrichtigungen kommen auch während Layout/Build → nachziehen.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        setState(() {
          _position = position ?? _position;
          _pixels = m.pixels;
          _max = m.maxScrollExtent;
          _viewport = m.viewportDimension;
        });
      });
    }
    return false;
  }

  void _scrollBy(double delta) {
    final p = _position;
    if (p == null || !p.hasPixels) return;
    p.jumpTo((p.pixels + delta).clamp(p.minScrollExtent, p.maxScrollExtent));
  }

  void _onPointerSignal(PointerSignalEvent event) {
    // Mausrad (vertikal) scrollt die Tabs seitwärts — sonst kommt man am
    // PC ohne Touch kaum an den letzten Tab.
    if (event is! PointerScrollEvent || _max <= 0) return;
    final dy = event.scrollDelta.dy;
    if (dy == 0 || event.scrollDelta.dx != 0) return;
    GestureBinding.instance.pointerSignalResolver
        .register(event, (_) => _scrollBy(dy));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final scrollable = widget.scrollable;
    Widget bar = TabBar(
      labelPadding: EdgeInsets.symmetric(horizontal: scrollable ? 12 : 4),
      isScrollable: scrollable,
      tabAlignment: scrollable ? TabAlignment.center : null,
      tabs: widget.tabs,
    );
    if (scrollable) {
      bar = Listener(
        onPointerSignal: _onPointerSignal,
        child: ScrollConfiguration(
          // Auch mit der Maus ziehen (Web/Windows), nicht nur per Touch.
          behavior: ScrollConfiguration.of(context).copyWith(
            dragDevices: PointerDeviceKind.values.toSet(),
          ),
          child: NotificationListener<ScrollMetricsNotification>(
            onNotification: (n) => _onMetrics(n.metrics, n.context),
            child: NotificationListener<ScrollNotification>(
              onNotification: (n) => _onMetrics(n.metrics, n.context),
              child: bar,
            ),
          ),
        ),
      );
    }

    final overflow = scrollable && _max > 0.5 && _viewport > 0;
    return Material(
      color: scheme.surfaceContainerHigh,
      child: Stack(
        children: [
          Padding(
            padding: AppTabBar._bandPadding,
            child: SizedBox(height: AppTabBar._barHeight, child: bar),
          ),
          if (overflow)
            Positioned(
              left: AppTabBar._bandPadding.left,
              right: AppTabBar._bandPadding.right,
              bottom: 0,
              height: 8,
              child: LayoutBuilder(builder: (context, c) {
                final track = c.maxWidth;
                final thumb = (track * _viewport / (_viewport + _max))
                    .clamp(32.0, track);
                final room = track - thumb;
                final left = room * (_pixels / _max).clamp(0.0, 1.0);
                return Stack(children: [
                  Positioned(
                    left: left,
                    width: thumb,
                    top: 0,
                    bottom: 0,
                    child: MouseRegion(
                      cursor: SystemMouseCursors.grab,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onHorizontalDragUpdate: room <= 0
                            ? null
                            : (d) => _scrollBy(d.delta.dx * _max / room),
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: Container(
                            height: 3,
                            margin: const EdgeInsets.only(bottom: 1),
                            decoration: BoxDecoration(
                              color: scheme.onSurfaceVariant.withAlpha(110),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ]);
              }),
            ),
        ],
      ),
    );
  }
}

/// Inhalt eines Tabs: Icon (gern mit Badge) über einem einzeiligen Text.
/// Schriftgröße und -farbe erbt der Text von der [TabBar].
class TabIconLabel extends StatelessWidget {
  final Widget icon;
  final String text;

  const TabIconLabel({super.key, required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        icon,
        const SizedBox(height: 2),
        Text(text, maxLines: 1, overflow: TextOverflow.ellipsis),
      ],
    );
  }
}
