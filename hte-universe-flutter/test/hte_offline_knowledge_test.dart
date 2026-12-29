import 'package:flutter_test/flutter_test.dart';
import 'package:hte_universe/src/assistant/hte_offline_knowledge.dart';

void main() {
  group('HteOfflineKnowledge', () {
    test('answers help without requiring a network', () {
      expect(
        HteOfflineKnowledge.answerFor('what can you do'),
        contains('pause, resume, stop'),
      );
    });

    test('answers HTE overview from bundled knowledge', () {
      expect(
        HteOfflineKnowledge.answerFor('Tell me about HTE Universe'),
        contains('High-Tech Entertainment'),
      );
    });

    test('answers local voice privacy behaviour', () {
      expect(
        HteOfflineKnowledge.answerFor('Does the microphone work offline?'),
        contains('does not send prompts to a paid AI API'),
      );
    });

    test('returns null for questions not in the offline pack', () {
      expect(
        HteOfflineKnowledge.answerFor('Who won an event yesterday?'),
        isNull,
      );
    });
  });
}
