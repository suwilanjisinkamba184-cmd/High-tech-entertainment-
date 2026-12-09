import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hte_universe/src/media/android_media_ports.dart';
import 'package:hte_universe/src/media/media_models.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('hte.universe/media');
  final calls = <MethodCall>[];

  setUp(() {
    calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return true;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('YouTube links use the official app/browser handoff', () async {
    final port = HteAndroidVideoPlaybackPort();
    await port.open(
      const HteMediaItem(
        id: 'youtube-1',
        title: 'Official video',
        artist: 'HTE Artist',
        sourceUrl: 'https://youtu.be/abcdefghijk',
        sourcePlatform: 'youtube',
      ),
    );

    expect(calls, hasLength(1));
    expect(calls.single.method, 'openExternalUrl');
    expect(
      calls.single.arguments,
      {'url': 'https://www.youtube.com/watch?v=abcdefghijk'},
    );
  });

  test('eligible track downloads use the first-party secure HTE delivery route', () async {
    final port = HteAndroidOfflineMediaPort();
    const trackId = '123e4567-e89b-12d3-a456-426614174000';

    await port.openTrackDownloadPage(trackId);

    expect(calls, hasLength(1));
    expect(calls.single.method, 'openTrackDownloadPage');
    expect(calls.single.arguments, {'trackId': trackId});
  });

  test('HTE-hosted video stays on the native Media3 video player', () async {
    const sourceUrl =
        'https://wqrxacjbsldbnoekbkbf.supabase.co/storage/v1/object/public/hte-video/videos/clip.mp4';
    final port = HteAndroidVideoPlaybackPort();
    await port.open(
      const HteMediaItem(
        id: 'hte-video-1',
        title: 'HTE hosted video',
        artist: 'HTE Artist',
        sourceUrl: sourceUrl,
        sourcePlatform: 'video',
      ),
    );

    expect(calls, hasLength(1));
    expect(calls.single.method, 'openVideo');
    expect(
      calls.single.arguments,
      {'mediaId': 'hte-video-1', 'sourceUrl': sourceUrl},
    );
  });
}
