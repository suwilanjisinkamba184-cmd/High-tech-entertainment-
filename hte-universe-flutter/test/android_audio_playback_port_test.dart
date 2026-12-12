import 'package:flutter_test/flutter_test.dart';
import 'package:hte_universe/src/media/android_audio_playback_port.dart';

void main() {
  group('HteAndroidAudioPlaybackPort snapshot decoding', () {
    test('decodes the active Media3 item and playback state', () {
      final snapshot = HteAndroidAudioPlaybackPort.decodeSnapshot({
        'currentItem': {
          'id': 'track-1',
          'title': 'Test track',
          'artist': 'HTE Artist',
          'sourceUrl': 'https://cdn.example.com/test.mp3',
          'artworkUrl': 'https://cdn.example.com/cover.jpg',
        },
        'isPlaying': true,
        'isBuffering': false,
        'positionMs': 12000,
        'durationMs': 180000,
        'errorCode': null,
        'shuffleEnabled': true,
        'repeatMode': 'one',
        'currentQueueIndex': 0,
        'queue': [
          {
            'id': 'track-1',
            'title': 'Test track',
            'artist': 'HTE Artist',
            'sourceUrl': 'https://cdn.example.com/test.mp3',
            'artworkUrl': 'https://cdn.example.com/cover.jpg',
          },
          {
            'id': 'track-2',
            'title': 'Next track',
            'artist': 'Another Artist',
            'sourceUrl': 'https://cdn.example.com/next.mp3',
          },
        ],
      });

      expect(snapshot.currentItem?.id, 'track-1');
      expect(snapshot.currentItem?.title, 'Test track');
      expect(snapshot.isPlaying, isTrue);
      expect(snapshot.position, const Duration(seconds: 12));
      expect(snapshot.duration, const Duration(minutes: 3));
      expect(snapshot.errorCode, isNull);
      expect(snapshot.shuffleEnabled, isTrue);
      expect(snapshot.repeatMode, 'one');
      expect(snapshot.queue.map((track) => track.id), ['track-1', 'track-2']);
      expect(snapshot.currentQueueIndex, 0);
    });

    test('handles an idle player without a current item', () {
      final snapshot = HteAndroidAudioPlaybackPort.decodeSnapshot({
        'currentItem': null,
        'isPlaying': false,
        'isBuffering': false,
        'positionMs': 0,
        'durationMs': 0,
      });

      expect(snapshot.currentItem, isNull);
      expect(snapshot.isPlaying, isFalse);
      expect(snapshot.position, Duration.zero);
    });

    test('ignores malformed current item metadata', () {
      final snapshot = HteAndroidAudioPlaybackPort.decodeSnapshot({
        'currentItem': {'id': '', 'sourceUrl': ''},
        'isPlaying': false,
      });

      expect(snapshot.currentItem, isNull);
    });
  });
}
