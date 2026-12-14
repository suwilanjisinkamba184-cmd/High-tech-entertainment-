import 'package:flutter/services.dart';

import 'media_models.dart';
import 'media_ports.dart';
import 'media_url_policy.dart';

/// Android Media3 video surface and DownloadManager adapters.
class HteAndroidVideoPlaybackPort implements HteVideoPlaybackPort {
  HteAndroidVideoPlaybackPort();

  HteMediaItem? _lastItem;
  static const _methods = MethodChannel('hte.universe/media');

  @override
  Future<void> open(HteMediaItem item) async {
    _lastItem = item;
    final youtubeId = HteMediaUrlPolicy.youtubeVideoId(item.sourceUrl);
    if (youtubeId != null || item.sourcePlatform.toLowerCase() == 'youtube') {
      // YouTube playback must use the official embedded IFrame Player inside
      // the Flutter video screen. Never launch the YouTube app or browser.
      throw PlatformException(
        code: 'youtube_embedded_player_required',
        message: 'This YouTube video cannot be played until the embedded player is available.',
      );
    }
    await _methods.invokeMethod<void>('openVideo', {
      'mediaId': item.id,
      'sourceUrl': item.sourceUrl,
    });
  }

  @override
  Future<void> close() async {
    await _methods.invokeMethod<void>('closeVideo');
  }

  @override
  Future<void> retry() async {
    final item = _lastItem;
    if (item != null) await open(item);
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
      mediaId: (record['mediaId'] as String?) ?? (record['id'] ?? '').toString(),
      bytesReceived: (record['downloadedBytes'] as num?)?.toInt() ?? 0,
      totalBytes: ((record['totalBytes'] as num?)?.toInt() ?? -1).clamp(0, 1 << 62).toInt(),
      status: status,
    );
  }

  @override
  Future<void> download(HteMediaItem item) async {
    await _methods.invokeMethod<int>('enqueueDownload', {
      'sourceUrl': item.sourceUrl,
      'title': item.title,
      'mediaType': item.sourcePlatform == 'video' ? 'video' : 'audio',
      'mediaId': item.id,
    });
  }

  Future<void> playDownloadById(int downloadId) =>
      _methods.invokeMethod<void>('playOfflineDownload', {'downloadId': downloadId});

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
    if (uri == null) throw ArgumentError.value(downloadUrl, 'downloadUrl', 'Not an approved temporary HTE URL');
    return _methods.invokeMethod<int>('enqueueDownload', {
      'sourceUrl': uri.toString(),
      'title': title,
      'mediaType': 'audio',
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
    final matches = records.where((item) => (item['mediaId'] as String?) == mediaId);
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
