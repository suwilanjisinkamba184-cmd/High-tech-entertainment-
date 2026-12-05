import 'package:flutter_test/flutter_test.dart';
import 'package:hte_universe/src/media/android_media_ports.dart';
import 'package:hte_universe/src/media/media_models.dart';

void main() {
  group('HteAndroidOfflineMediaPort progress decoding', () {
    test('maps active download progress', () {
      final progress = HteAndroidOfflineMediaPort.decodeProgress({
        'id': 42,
        'status': 'Downloading',
        'downloadedBytes': 512,
        'totalBytes': 1024,
      });

      expect(progress.mediaId, '42');
      expect(progress.bytesReceived, 512);
      expect(progress.totalBytes, 1024);
      expect(progress.status, HteDownloadStatus.downloading);
      expect(progress.fraction, 0.5);
    });

    test('maps completed and failed states', () {
      final completed = HteAndroidOfflineMediaPort.decodeProgress({
        'id': 7,
        'status': 'Downloaded',
        'downloadedBytes': 100,
        'totalBytes': 100,
      });
      final failed = HteAndroidOfflineMediaPort.decodeProgress({
        'id': 8,
        'status': 'Failed',
        'downloadedBytes': 0,
        'totalBytes': -1,
      });

      expect(completed.status, HteDownloadStatus.completed);
      expect(failed.status, HteDownloadStatus.failed);
      expect(failed.totalBytes, 0);
      expect(failed.fraction, isNull);
    });
  });
}
