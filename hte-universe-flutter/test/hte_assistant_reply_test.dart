import 'package:flutter_test/flutter_test.dart';

import 'package:hte_universe/src/assistant/hte_assistant_page.dart';

void main() {
  group('HteAssistantReply', () {
    test(
      'preserves approved HTE source filenames separately from the answer',
      () {
        final reply = HteAssistantReply.fromPayload({
          'answer': 'The HTE policy answer.',
          'sources': [
            'Founder Studio Guide.pdf',
            'Artist Submission Policy.pdf',
            '',
            42,
          ],
        });

        expect(reply.text, 'The HTE policy answer.');
        expect(reply.sources, [
          'Founder Studio Guide.pdf',
          'Artist Submission Policy.pdf',
        ]);
      },
    );

    test('does not show citations for an error payload', () {
      final reply = HteAssistantReply.fromPayload({
        'error': 'The HTE knowledge service is unavailable.',
        'sources': ['unapproved-source.pdf'],
      });

      expect(reply.text, 'The HTE knowledge service is unavailable.');
      expect(reply.sources, isEmpty);
    });

    test('uses a safe fallback for empty responses', () {
      final reply = HteAssistantReply.fromPayload(null);

      expect(reply.sources, isEmpty);
      expect(reply.text, contains('approved HTE knowledge sources'));
    });
  });
}
