import 'package:flutter/services.dart';

import 'media_models.dart';
import 'media_ports.dart';
import 'media_url_policy.dart';

/// Android Media3 video surface and DownloadManager adapters.
class HteAndroidVideoPlaybackPort implements HteVideoPlaybackPort {
  HteAndroidVideoPlaybackPort();

  @override
  Future<void> open(HteMediaItem item) async {
    final youtubeId = HteMediaUrlPolicy.youtubeVideoId(item.sourceUrl);
    throw PlatformException(
      code: youtubeId != null || item.sourcePlatform.toLowerCase() == 'youtube'
          ? 'youtube_embedded_player_required'
          : 'flutter_embedded_video_required',
      message: 'Open videos through the Flutter-owned provider player route.',
    );
  }

  @override
  Future<void> close() async {
    // Flutter owns the embedded player widget lifecycle. There is no native
    // video Activity to launch or close.
  }

  @override
  Future<void> retry() async {
    throw PlatformException(
      code: 'flutter_embedded_video_required',
      message:
          'Retry video playback from the Flutter-owned provider player route.',
    );
  }
}

class HteAndroidOfflineMediaPort implements HteOfflineMediaPort {
  HteAndroidOfflineMediaPort()
    : _methods = const MethodChannel('hte.universe/media'),
      _events = const EventChannel('hte.universe/downloads');

  final MethodChannel _methods;
  final EventChannel _events;

  @override
  Stream<HteDownloadProgress> get progress => _events
      .receiveBroadcastStream()
      .where((event) => event is List)
      .expand((event) => (event as List).whereType<Map>())
      .map((record) => _decodeProgress(Map<Object?, Object?>.from(record)));

  static HteDownloadProgress decodeProgress(Map<Object?, Object?> record) =>
      _decodeProgress(record);

  static HteDownloadProgress _decodeProgress(Map<Object?, Object?> record) {
    final rawStatus = (record['status'] as String? ?? '').toLowerCase();
    final status = switch (rawStatus) {
      'queued' || 'pending' => HteDownloadStatus.queued,
      'downloading' || 'running' => HteDownloadStatus.downloading,
      'paused' => HteDownloadStatus.paused,
      'downloaded' || 'completed' => HteDownloadStatus.completed,
      'cancelled' => HteDownloadStatus.cancelled,
      _ => HteDownloadStatus.failed,
    };
    return HteDownloadProgress(
      mediaId:
          (record['mediaId'] as String?) ?? (record['id'] ?? '').toString(),
      bytesReceived: (record['downloadedBytes'] as num?)?.toInt() ?? 0,
      totalBytes: ((record['totalBytes'] as num?)?.toInt() ?? -1)
          .clamp(0, 1 << 62)
          .toInt(),
      status: status,
    );
  }

  /// DownloadManager must return a positive ID before the UI can report success.
  /// A null/zero result is treated as a failed enqueue, not a queued download.
  Future<int?> _enqueueDownload(Map<String, Object?> arguments) async {
    final downloadId = await _methods.invokeMethod<int>(
      'enqueueDownload',
      arguments,
    );
    if (downloadId == null || downloadId <= 0) {
      throw PlatformException(
        code: 'download_enqueue_failed',
        message: 'Android did not return a valid download ID.',
      );
    }
    return downloadId;
  }

  @override
  Future<void> download(HteMediaItem item) async {
    await _enqueueDownload({
      'sourceUrl': item.sourceUrl,
      'title': item.title,
      'mediaType': item.sourcePlatform == 'video' ? 'video' : 'audio',
      'mediaId': item.id,
    });
  }

  Future<void> playDownloadById(int downloadId) => _methods.invokeMethod<void>(
    'playOfflineDownload',
    {'downloadId': downloadId},
  );

  Future<void> openDownloadedVideoById(int downloadId) => _methods
      .invokeMethod<void>('openDownloadedVideo', {'downloadId': downloadId});

  Future<List<Map<Object?, Object?>>> listDownloads() => _list();

  Future<void> removeDownloadById(int id) =>
      _methods.invokeMethod<void>('removeDownload', {'id': id});

  /// Enqueue a freshly staged HTE temporary URL immediately; it is never stored in app metadata.
  Future<int?> enqueueTemporaryDownload({
    required String downloadUrl,
    required String title,
    required String mediaId,
  }) async {
    final uri = HteMediaUrlPolicy.temporaryDownloadUri(downloadUrl);
    if (uri == null) {
      throw ArgumentError.value(
        downloadUrl,
        'downloadUrl',
        'Not an approved temporary HTE URL',
      );
    }
    return _enqueueDownload({
      'sourceUrl': uri.toString(),
      'title': title,
      'mediaType': 'audio',
      'mediaId': mediaId,
    });
  }

  /// Save an explicitly approved HTE-hosted upload video to the phone.
  /// Provider video pages and streaming manifests are rejected by URL policy.
  Future<int?> enqueueApprovedVideoDownload({
    required String downloadUrl,
    required String title,
    required String mediaId,
  }) async {
    final uri = HteMediaUrlPolicy.approvedVideoDownloadUri(downloadUrl);
    if (uri == null) {
      throw ArgumentError.value(
        downloadUrl,
        'downloadUrl',
        'Not an approved HTE video file URL',
      );
    }
    return _enqueueDownload({
      'sourceUrl': uri.toString(),
      'title': title,
      'mediaType': 'video',
      'mediaId': mediaId,
    });
  }

  Future<List<Map<Object?, Object?>>> _list() async {
    final result = await _methods.invokeListMethod<Object?>('listDownloads');
    return (result ?? const <Object?>[])
        .whereType<Map>()
        .map((record) => Map<Object?, Object?>.from(record))
        .toList(growable: false);
  }

  Future<void> _removeByMediaId(String mediaId) async {
    final records = await _list();
    final matches = records.where(
      (item) => (item['mediaId'] as String?) == mediaId,
    );
    if (matches.isEmpty) return;
    final id = matches.first['id'];
    if (id is num) {
      await _methods.invokeMethod<void>('removeDownload', {'id': id});
    }
  }

  @override
  Future<void> cancel(String mediaId) => _removeByMediaId(mediaId);

  @override
  Future<void> remove(String mediaId) => _removeByMediaId(mediaId);

  @override
  Future<bool> isAvailable() async {
    try {
      await _methods.invokeMethod<Object?>('getSnapshot');
      return true;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}
