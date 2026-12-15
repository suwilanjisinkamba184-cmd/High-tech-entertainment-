import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hte_universe/src/media/android_media_ports.dart';
import 'package:hte_universe/src/media/media_models.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('hte.universe/media');

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('YouTube playback never launches an external URL', () async {
    final calls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          return null;
        });

    final port = HteAndroidVideoPlaybackPort();
    await expectLater(
      port.open(
        const HteMediaItem(
          id: 'youtube-1',
          title: 'Test video',
          artist: 'HTE Universe',
          sourceUrl: 'https://www.youtube.com/watch?v=dQw4w9WgXcQ',
          sourcePlatform: 'youtube',
        ),
      ),
      throwsA(
        isA<PlatformException>().having(
          (error) => error.code,
          'code',
          'youtube_embedded_player_required',
        ),
      ),
    );
    expect(calls, isEmpty);
  });

  test(
    'HTE-hosted video is not launched through a standalone native Activity',
    () async {
      final calls = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            calls.add(call);
            return null;
          });

      final port = HteAndroidVideoPlaybackPort();
      await expectLater(
        port.open(
          const HteMediaItem(
            id: 'hte-hosted-1',
            title: 'HTE original',
            artist: 'HTE Universe',
            sourceUrl:
                'https://cdn.hightechentertainment.com/media/original.mp4',
            sourcePlatform: 'hte',
          ),
        ),
        throwsA(
          isA<PlatformException>().having(
            (error) => error.code,
            'code',
            'flutter_embedded_video_required',
          ),
        ),
      );
      expect(calls, isEmpty);
    },
  );
}
