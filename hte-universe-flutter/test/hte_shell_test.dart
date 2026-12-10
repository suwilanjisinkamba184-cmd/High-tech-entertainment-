import 'package:flutter_test/flutter_test.dart';
import 'package:hte_universe/src/hte_app.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('HTE responsive shell', () {
    testWidgets('phone layout exposes bottom navigation', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const HteApp(backendConfigured: false));

      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.text('HTE UNIVERSE'), findsOneWidget);
      expect(find.text('THE SOUND OF AFRICA'), findsOneWidget);
      expect(find.textContaining('Feel the Music.'), findsOneWidget);
      expect(find.text('Search music, artists and videos'), findsOneWidget);

      await tester.tap(find.text('Videos').last);
      await tester.pumpAndSettle();

      final videoSearch = tester.widget<TextField>(find.byType(TextField));
      expect(videoSearch.decoration?.hintText, 'Search official videos');
      expect(find.text('Music. Beats.\\nProduction. Beyond.'), findsNothing);
    });

    testWidgets('library reports a safe unavailable state without backend config', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const HteApp(backendConfigured: false));
      await tester.tap(find.text('Library').last);
      await tester.pumpAndSettle();

      expect(find.text('Online library unavailable'), findsOneWidget);
      expect(find.text('Your local offline downloads remain available below.'), findsOneWidget);
      expect(find.text('Offline downloads'), findsOneWidget);
      expect(find.textContaining('will be added in the media migration stage'), findsNothing);
    });

    testWidgets('compact 320px phone layout remains scrollable without overflow', (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const HteApp(backendConfigured: false));
      await tester.pumpAndSettle();

      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.byType(Scrollable), findsWidgets);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -360));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('compact layout tolerates enlarged text and vertical scrolling', (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2)),
          child: const HteApp(backendConfigured: false, textScaler: TextScaler.linear(2)),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(NavigationBar), findsOneWidget);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -420));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('wide layout uses navigation rail', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const HteApp(backendConfigured: false));

      expect(find.byType(NavigationRail), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
    });
  });
}
