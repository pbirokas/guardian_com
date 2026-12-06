import 'package:flutter/material.dart';

/// Tab-Leiste als eigenes, farblich abgesetztes Band unter der AppBar.
///
/// Aussehen der Tabs (Pillen-Indikator, Farben, Schrift) kommt aus dem
/// `tabBarTheme` in `core/theme/app_theme.dart`; hier nur Band und Höhe.
/// Tabs mit Icon + Text über [TabIconLabel] bauen, damit alle gleich aussehen.
class AppTabBar extends StatelessWidget implements PreferredSizeWidget {
  final List<Widget> tabs;

  /// Bei vielen Tabs (z. B. fünf auf dem Handy) scrollbar statt gestaucht.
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
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surfaceContainerHigh,
      child: Padding(
        padding: _bandPadding,
        child: SizedBox(
          height: _barHeight,
          child: TabBar(
            labelPadding: EdgeInsets.symmetric(horizontal: scrollable ? 12 : 4),
            isScrollable: scrollable,
            tabAlignment: scrollable ? TabAlignment.center : null,
            tabs: tabs,
          ),
        ),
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
