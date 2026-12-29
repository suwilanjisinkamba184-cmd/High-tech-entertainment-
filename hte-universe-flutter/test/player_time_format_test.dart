import 'package:flutter_test/flutter_test.dart';
import 'package:hte_universe/src/media/player_time_format.dart';

void main() {
  group('formatHtePlayerTime', () {
    test('formats short tracks as minutes and seconds', () {
      expect(formatHtePlayerTime(const Duration(seconds: 8)), '0:08');
      expect(
        formatHtePlayerTime(const Duration(minutes: 4, seconds: 9)),
        '4:09',
      );
    });

    test('retains hours for long-form audio', () {
      expect(
        formatHtePlayerTime(const Duration(hours: 1, minutes: 2, seconds: 3)),
        '1:02:03',
      );
      expect(
        formatHtePlayerTime(const Duration(hours: 12, minutes: 0, seconds: 5)),
        '12:00:05',
      );
    });

    test('clamps negative durations to zero', () {
      expect(formatHtePlayerTime(const Duration(seconds: -5)), '0:00');
    });
  });
}
