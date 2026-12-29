import 'package:flutter/services.dart';

import 'media_models.dart';
import 'media_ports.dart';

/// Android implementation backed by the app's existing Media3 MediaSessionService.
/// The Dart layer sends commands; the native service owns the player and queue.
class HteAndroidAudioPlaybackPort implements HteAudioPlaybackPort {
  HteAndroidAudioPlaybackPort()
    : _methods = const MethodChannel('hte.universe/media'),
      _events = const EventChannel('hte.universe/playback');

  final MethodChannel _methods;
  final EventChannel _events;

  @override
  Stream<HtePlaybackSnapshot> get snapshots => _events
      .receiveBroadcastStream()
      .where((event) => event is Map)
      .map(
        (event) => _decodeSnapshot(Map<Object?, Object?>.from(event as Map)),
      );

  static HtePlaybackSnapshot decodeSnapshot(Map<Object?, Object?> value) =>
      _decodeSnapshot(value);

  static HtePlaybackSnapshot _decodeSnapshot(Map<Object?, Object?> value) {
    final rawItem = value['currentItem'];
    HteMediaItem? item;
    if (rawItem is Map) {
      final map = Map<Object?, Object?>.from(rawItem);
      final id = map['id'] as String? ?? '';
      final sourceUrl = map['sourceUrl'] as String? ?? '';
      if (id.isNotEmpty && sourceUrl.isNotEmpty) {
        item = HteMediaItem(
          id: id,
          title: map['title'] as String? ?? '',
          artist: map['artist'] as String? ?? '',
          sourceUrl: sourceUrl,
          artworkUrl: map['artworkUrl'] as String?,
        );
      }
    }
    final queue = <HteMediaItem>[];
    final rawQueue = value['queue'];
    if (rawQueue is List) {
      for (final raw in rawQueue) {
        if (raw is! Map) continue;
        final map = Map<Object?, Object?>.from(raw);
        final queueId = map['id'] as String? ?? '';
        final queueUrl = map['sourceUrl'] as String? ?? '';
        if (queueId.isEmpty || queueUrl.isEmpty) continue;
        queue.add(
          HteMediaItem(
            id: queueId,
            title: map['title'] as String? ?? '',
            artist: map['artist'] as String? ?? '',
            sourceUrl: queueUrl,
            artworkUrl: map['artworkUrl'] as String?,
          ),
        );
      }
    }
    final repeatMode = switch (value['repeatMode']) {
      'all' => 'all',
      'one' => 'one',
      _ => 'off',
    };
    return HtePlaybackSnapshot(
      currentItem: item,
      isPlaying: value['isPlaying'] as bool? ?? false,
      isBuffering: value['isBuffering'] as bool? ?? false,
      position: Duration(
        milliseconds: (value['positionMs'] as num?)?.toInt() ?? 0,
      ),
      duration: Duration(
        milliseconds: (value['durationMs'] as num?)?.toInt() ?? 0,
      ),
      errorCode: value['errorCode'] as String?,
      shuffleEnabled: value['shuffleEnabled'] as bool? ?? false,
      repeatMode: repeatMode,
      queue: queue,
      currentQueueIndex: (value['currentQueueIndex'] as num?)?.toInt() ?? -1,
    );
  }

  @override
  Future<void> setQueue(List<HteMediaItem> items, {int startIndex = 0}) async {
    if (items.isEmpty) {
      throw ArgumentError.value(items, 'items', 'Queue cannot be empty');
    }
    await _methods.invokeMethod<void>('setQueue', {
      'items': items
          .map(
            (item) => {
              'id': item.id,
              'title': item.title,
              'artist': item.artist,
              'sourceUrl': item.sourceUrl,
              'artworkUrl': item.artworkUrl,
            },
          )
          .toList(growable: false),
      'startIndex': startIndex,
    });
  }

  @override
  Future<void> play() => _methods.invokeMethod<void>('play');

  @override
  Future<void> pause() => _methods.invokeMethod<void>('pause');

  @override
  Future<void> seek(Duration position) => _methods.invokeMethod<void>('seek', {
    'positionMs': position.inMilliseconds.clamp(0, 1 << 62).toInt(),
  });

  @override
  Future<void> skipNext() => _methods.invokeMethod<void>('skipNext');

  @override
  Future<void> skipPrevious() => _methods.invokeMethod<void>('skipPrevious');

  @override
  Future<void> setShuffle(bool enabled) =>
      _methods.invokeMethod<void>('setShuffle', {'enabled': enabled});

  @override
  Future<void> setRepeatMode(HteRepeatMode mode) =>
      _methods.invokeMethod<void>('setRepeatMode', {
        'mode': switch (mode) {
          HteRepeatMode.off => 'off',
          HteRepeatMode.all => 'all',
          HteRepeatMode.one => 'one',
        },
      });

  @override
  Future<void> dispose() async {
    // The cached Flutter engine and Android MediaSession are application-scoped.
    // Disposing a page must not disconnect background playback.
  }
}
