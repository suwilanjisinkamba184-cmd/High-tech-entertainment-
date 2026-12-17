import 'package:flutter_test/flutter_test.dart';
import 'package:hte_universe/src/founder_studio_entry.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('Founder Studio account entry', () {
    testWidgets(
      'shows the entry only when the owner role is confirmed',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: HteFounderStudioEntry(
                loadRole: () async => 'owner',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Founder Studio'), findsOneWidget);
      },
    );

    testWidgets(
      'hides the entry for non-owner accounts',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: HteFounderStudioEntry(
                loadRole: () async => 'member',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Founder Studio'), findsNothing);
      },
    );

    testWidgets(
      'fails closed when role lookup fails',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: HteFounderStudioEntry(
                loadRole: () async => throw StateError('role unavailable'),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Founder Studio'), findsNothing);
      },
    );
  });
}
