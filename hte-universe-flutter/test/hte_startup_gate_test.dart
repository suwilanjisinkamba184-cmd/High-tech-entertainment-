import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hte_universe/src/hte_app.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const startupChannel = MethodChannel('hte.universe/startup');
  final calls = <String>[];

  setUp(() {
    calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(startupChannel, (call) async {
          calls.add(call.method);
          return true;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(startupChannel, null);
  });

  testWidgets('mounts the application underneath the single branded splash', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: HteStartupGate(
          child: Scaffold(body: Center(child: Text('HTE player ready'))),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('HTE player ready'), findsOneWidget);
    expect(find.text('HTE UNIVERSE'), findsOneWidget);
    expect(calls, contains('startIntro'));

    await tester.pump(const Duration(seconds: 15));
    await tester.pump();

    expect(find.text('HTE UNIVERSE'), findsNothing);
    expect(find.text('HTE player ready'), findsOneWidget);
    expect(calls, contains('stopIntro'));
  });
}
