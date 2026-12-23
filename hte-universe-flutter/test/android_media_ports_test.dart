import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hte_universe/src/media/android_media_ports.dart';
import 'package:hte_universe/src/media/media_models.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('hte.universe/media');
  final calls = <MethodCall>[];
  Object? enqueueResult = 17;

  setUp(() {
    calls.clear();
    enqueueResult = 17;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          return call.method == 'enqueueDownload' ? enqueueResult : true;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test(
    'YouTube selection fails closed without launching an external app',
    () async {
      final port = HteAndroidVideoPlaybackPort();

      await expectLater(
        port.open(
          const HteMediaItem(
            id: 'youtube-1',
            title: 'Official video',
            artist: 'HTE Artist',
            sourceUrl: 'https://youtu.be/abcdefghijk',
            sourcePlatform: 'youtube',
          ),
        ),
        throwsA(
          isA<PlatformException>().having(
            (error) => error.code,
            'error code',
            'youtube_embedded_player_required',
          ),
        ),
      );

      expect(calls, isEmpty);
    },
  );

  test(
    'temporary HTE audio downloads use the rights-checked private delivery URL',
    () async {
      final port = HteAndroidOfflineMediaPort();
      const trackId = '123e4567-e89b-12d3-a456-426614174000';
      const temporaryUrl =
          'https://wqrxacjbsldbnoekbkbf.supabase.co/storage/v1/object/sign/hte-download-temp/requests/abc.mp3?token=secret';

      final downloadId = await port.enqueueTemporaryDownload(
        downloadUrl: temporaryUrl,
        title: 'Approved HTE track',
        mediaId: trackId,
      );

      expect(downloadId, 17);
      expect(calls, hasLength(1));
      expect(calls.single.method, 'enqueueDownload');
      expect(calls.single.arguments, {
        'sourceUrl': temporaryUrl,
        'title': 'Approved HTE track',
        'mediaType': 'audio',
        'mediaId': trackId,
      });
    },
  );

  test(
    'temporary HTE audio download fails if Android returns no queue ID',
    () async {
      enqueueResult = null;
      final port = HteAndroidOfflineMediaPort();

      await expectLater(
        port.enqueueTemporaryDownload(
          downloadUrl:
              'https://wqrxacjbsldbnoekbkbf.supabase.co/storage/v1/object/sign/hte-download-temp/requests/abc.mp3?token=secret',
          title: 'Approved HTE track',
          mediaId: '123e4567-e89b-12d3-a456-426614174000',
        ),
        throwsA(
          isA<PlatformException>().having(
            (error) => error.code,
            'error code',
            'download_enqueue_failed',
          ),
        ),
      );
      expect(calls, hasLength(1));
      expect(calls.single.method, 'enqueueDownload');
    },
  );

  test(
    'temporary HTE audio download rejects a non-positive queue ID',
    () async {
      enqueueResult = 0;
      final port = HteAndroidOfflineMediaPort();

      await expectLater(
        port.enqueueTemporaryDownload(
          downloadUrl:
              'https://wqrxacjbsldbnoekbkbf.supabase.co/storage/v1/object/sign/hte-download-temp/requests/abc.mp3?token=secret',
          title: 'Approved HTE track',
          mediaId: '123e4567-e89b-12d3-a456-426614174000',
        ),
        throwsA(
          isA<PlatformException>().having(
            (error) => error.code,
            'error code',
            'download_enqueue_failed',
          ),
        ),
      );
    },
  );

  test(
    'temporary downloads reject public, untrusted or unsigned URLs before native handoff',
    () async {
      final port = HteAndroidOfflineMediaPort();

      await expectLater(
        port.enqueueTemporaryDownload(
          downloadUrl:
              'https://wqrxacjbsldbnoekbkbf.supabase.co/storage/v1/object/public/hte-audio/music/track.mp3',
          title: 'Not staged',
          mediaId: 'track-1',
        ),
        throwsArgumentError,
      );

      expect(calls, isEmpty);
    },
  );

  test('HTE-hosted video requires the Flutter embedded player route', () async {
    const sourceUrl =
        'https://wqrxacjbsldbnoekbkbf.supabase.co/storage/v1/object/public/hte-video/videos/clip.mp4';
    final port = HteAndroidVideoPlaybackPort();

    await expectLater(
      port.open(
        const HteMediaItem(
          id: 'hte-video-1',
          title: 'HTE hosted video',
          artist: 'HTE Artist',
          sourceUrl: sourceUrl,
          sourcePlatform: 'video',
        ),
      ),
      throwsA(
        isA<PlatformException>().having(
          (error) => error.code,
          'error code',
          'flutter_embedded_video_required',
        ),
      ),
    );

    // The legacy native Activity channel is intentionally not called. The
    // Flutter route owns the embedded Media3 PlatformView lifecycle.
    expect(calls, isEmpty);
  });
}
