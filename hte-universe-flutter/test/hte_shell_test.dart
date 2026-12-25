import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hte_universe/src/hte_app.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUp(() {
    // HteShell subscribes to the native Media3 playback EventChannel even in
    // backend-disabled preview mode. A widget test has no Android host, so
    // acknowledge the EventChannel lifecycle without fabricating playback.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMessageHandler('hte.universe/playback', (message) async {
          const codec = StandardMethodCodec();
          final call = codec.decodeMethodCall(message);
          if (call.method == 'listen' || call.method == 'cancel') {
            return codec.encodeSuccessEnvelope(null);
          }
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMessageHandler('hte.universe/playback', null);
  });

  group('HTE responsive shell', () {
    testWidgets('phone layout exposes bottom navigation', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const HteApp(backendConfigured: false));

      expect(find.byType(NavigationBar), findsOneWidget);
      // The responsive home page renders the brand in both the compact app bar and hero.
      expect(find.text('HTE UNIVERSE'), findsWidgets);
      expect(find.text('THE SOUND OF AFRICA'), findsOneWidget);
      expect(find.textContaining('Feel the Music.'), findsOneWidget);
      expect(find.text('Search music, artists and videos'), findsOneWidget);

      await tester.tap(find.text('Videos').last);
      await tester.pumpAndSettle();

      final videoSearch = tester.widget<TextField>(find.byType(TextField));
      expect(videoSearch.decoration?.hintText, 'Search official videos');
      expect(find.text('Music. Beats.\\nProduction. Beyond.'), findsNothing);
    });

    testWidgets('home account avatar opens the Account destination', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const HteApp(backendConfigured: false));
      await tester.tap(find.byTooltip('Open account'));
      await tester.pumpAndSettle();

      expect(find.text('Account service unavailable'), findsOneWidget);
    });

    testWidgets(
      'library reports a safe unavailable state without backend config',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(const HteApp(backendConfigured: false));
        await tester.tap(find.text('Library').last);
        await tester.pumpAndSettle();

        expect(find.text('Online library unavailable'), findsOneWidget);
        expect(
          find.text('Your local offline downloads remain available below.'),
          findsOneWidget,
        );
        expect(find.text('Offline downloads'), findsOneWidget);
        expect(
          find.textContaining('will be added in the media migration stage'),
          findsNothing,
        );
      },
    );

    testWidgets(
      'compact 320px phone layout remains scrollable without overflow',
      (tester) async {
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
      },
    );

    testWidgets(
      'compact layout tolerates enlarged text and vertical scrolling',
      (tester) async {
        tester.view.physicalSize = const Size(320, 568);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(2)),
            child: const HteApp(
              backendConfigured: false,
              textScaler: TextScaler.linear(2),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(NavigationBar), findsOneWidget);
        await tester.drag(find.byType(Scrollable).first, const Offset(0, -420));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );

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
