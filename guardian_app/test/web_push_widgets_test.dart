import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guardian_app/core/providers/web_push_provider.dart';
import 'package:guardian_app/core/utils/web_push.dart';
import 'package:guardian_app/core/widgets/web_push_widgets.dart';
import 'package:guardian_app/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeWebPush extends WebPushNotifier {
  _FakeWebPush(this.initial, {this.afterEnable = WebPushState.on, this.fail = false});
  final WebPushState initial;
  final WebPushState afterEnable;
  final bool fail;
  int disabled = 0;

  @override
  Future<WebPushState> build() async => initial;

  @override
  Future<WebPushState> enable() async {
    if (fail) throw Exception('kein Netz');
    state = AsyncData(afterEnable);
    return afterEnable;
  }

  @override
  Future<void> disable() async {
    disabled++;
    state = const AsyncData(WebPushState.off);
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> show(WidgetTester tester, _FakeWebPush fake, Widget child) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [webPushProvider.overrideWith(() => fake)],
      child: MaterialApp(
        locale: const Locale('de'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: SingleChildScrollView(child: child)),
      ),
    ));
    await tester.pumpAndSettle();
  }

  const hint = WebPushHint(otherwise: Text('Installieren'));

  testWidgets('Karte nur, wenn möglich und aus', (tester) async {
    for (final s in WebPushState.values) {
      await tester.pumpWidget(const SizedBox());
      await show(tester, _FakeWebPush(s), hint);
      final off = s == WebPushState.off;
      expect(find.text('Einschalten'), off ? findsOneWidget : findsNothing, reason: '$s');
      expect(find.text('Installieren'), off ? findsNothing : findsOneWidget, reason: '$s');
    }
  });

  testWidgets('„Später“ blendet die Karte dauerhaft aus', (tester) async {
    await show(tester, _FakeWebPush(WebPushState.off), hint);
    await tester.tap(find.text('Später'));
    await tester.pumpAndSettle();
    expect(find.text('Installieren'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await show(tester, _FakeWebPush(WebPushState.off), hint);
    expect(find.text('Einschalten'), findsNothing);
  });

  testWidgets('Einschalten: Karte weg; abgelehnt oder Fehler → Hinweis', (tester) async {
    await show(tester, _FakeWebPush(WebPushState.off), hint);
    await tester.tap(find.text('Einschalten'));
    await tester.pumpAndSettle();
    expect(find.text('Installieren'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await show(tester, _FakeWebPush(WebPushState.off, afterEnable: WebPushState.blocked), hint);
    await tester.tap(find.text('Einschalten'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining('blockiert'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await show(tester, _FakeWebPush(WebPushState.off, fail: true), hint);
    await tester.tap(find.text('Einschalten'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining('ließen sich nicht einschalten'), findsOneWidget);
    expect(find.text('Einschalten'), findsOneWidget);
  });

  testWidgets('Schalter: nur bei ein/aus bedienbar', (tester) async {
    for (final s in WebPushState.values) {
      await tester.pumpWidget(const SizedBox());
      await show(tester, _FakeWebPush(s), const WebPushTile());
      final tiles = tester.widgetList<SwitchListTile>(find.byType(SwitchListTile));
      if (s == WebPushState.on || s == WebPushState.off) {
        expect(tiles.single.value, s == WebPushState.on, reason: '$s');
        expect(tiles.single.onChanged, isNotNull, reason: '$s');
      } else {
        // Statt des Schalters eine Anleitung.
        expect(tiles, isEmpty, reason: '$s');
        expect(tester.widget<ListTile>(find.byType(ListTile)).subtitle, isNotNull, reason: '$s');
      }
    }

    await tester.pumpWidget(const SizedBox());
    final fake = _FakeWebPush(WebPushState.on);
    await show(tester, fake, const WebPushTile());
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(fake.disabled, 1);
    expect(tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value, isFalse);
  });
}
