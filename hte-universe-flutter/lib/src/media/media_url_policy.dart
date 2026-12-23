/// Shared URL validation rules. Provider web pages are never treated as raw
/// audio/video streams; they must use their official embed/player integration.
abstract final class HteMediaUrlPolicy {
  static const _hteStorageHost = 'wqrxacjbsldbnoekbkbf.supabase.co';

  static const _audioExtensions = {
    '.mp3',
    '.m4a',
    '.aac',
    '.wav',
    '.flac',
    '.ogg',
    '.opus',
    '.webm',
    '.m3u8',
  };

  static const _videoExtensions = {
    '.mp4',
    '.m4v',
    '.mov',
    '.webm',
    '.m3u8',
    '.mpd',
  };

  static const _externalHosts = {
    'spotify.com',
    'spotify.link',
    'youtube.com',
    'youtu.be',
    'youtube-nocookie.com',
    'soundcloud.com',
    'audiomack.com',
    'boomplay.com',
  };

  static Uri? parseSecureUri(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    try {
      final uri = Uri.parse(value.trim());
      if (uri.scheme.toLowerCase() != 'https' ||
          uri.host.isEmpty ||
          uri.userInfo.isNotEmpty) {
        return null;
      }
      return uri;
    } on FormatException {
      return null;
    }
  }

  static bool isExternalProvider(Uri uri) {
    final host = uri.host.toLowerCase();
    return _externalHosts.any(
      (provider) => host == provider || host.endsWith('.$provider'),
    );
  }

  /// Canonicalises official Spotify resources for app handoff. This is a
  /// provider page only; it is never treated as a raw audio stream.
  static Uri? spotifyResourceUri(String? value) {
    final raw = value?.trim() ?? '';
    final spotifyUri = RegExp(
      r'^spotify:(track|album|playlist|artist|show|episode):([A-Za-z0-9]{22})

  static Uri? directAudioUri(String? value) {
    final uri = parseSecureUri(value);
    if (uri == null || isExternalProvider(uri) || !_isHteStorageUri(uri)) {
      return null;
    }
    final path = uri.path.toLowerCase();
    if (!_isStorageObject(uri, const {'hte-audio'}) ||
        !_audioExtensions.any(path.endsWith)) {
      return null;
    }
    return uri;
  }

  /// Temporary audio downloads must be server-staged in the private bucket.
  /// Public source/master objects are playback-only and never download targets.
  static Uri? temporaryDownloadUri(String? value) {
    final uri = parseSecureUri(value);
    if (uri == null || !_isHteStorageUri(uri)) return null;
    if (!_isStorageObject(uri, const {'hte-download-temp'}, signedOnly: true)) {
      return null;
    }
    if (!uri.path.toLowerCase().contains('/requests/')) return null;
    if (uri.queryParameters['token']?.isNotEmpty != true) return null;
    const downloadExtensions = {
      '.mp3',
      '.m4a',
      '.aac',
      '.wav',
      '.ogg',
      '.webm',
      '.flac',
    };
    return downloadExtensions.any(uri.path.toLowerCase().endsWith) ? uri : null;
  }

  static Uri? directVideoUri(String? value) {
    final uri = parseSecureUri(value);
    if (uri == null || isExternalProvider(uri) || !_isHteStorageUri(uri)) {
      return null;
    }
    final path = uri.path.toLowerCase();
    if (!_isStorageObject(uri, const {'hte-video', 'hte-videos'})) return null;
    return _videoExtensions.any(path.endsWith) ? uri : null;
  }

  /// Download only explicit HTE-hosted video files. HLS/DASH manifests are
  /// playback sources, not downloadable file assets.
  static Uri? approvedVideoDownloadUri(String? value) {
    final uri = directVideoUri(value);
    if (uri == null) return null;
    const extensions = {'.mp4', '.m4v', '.mov', '.webm'};
    return extensions.any(uri.path.toLowerCase().endsWith) ? uri : null;
  }

  static bool _isHteStorageUri(Uri uri) =>
      uri.host.toLowerCase() == _hteStorageHost && uri.port == 443;

  static bool _isStorageObject(
    Uri uri,
    Set<String> allowedBuckets, {
    bool signedOnly = false,
  }) {
    final segments = uri.pathSegments;
    if (segments.length < 6 ||
        segments[0] != 'storage' ||
        segments[1] != 'v1' ||
        segments[2] != 'object') {
      return false;
    }
    final access = segments[3];
    final bucket = segments[4];
    if (signedOnly
        ? access != 'sign'
        : !{'public', 'sign', 'authenticated'}.contains(access)) {
      return false;
    }
    return allowedBuckets.contains(bucket);
  }

  static String? youtubeVideoId(String? value) {
    try {
      final uri = parseSecureUri(value);
      if (uri == null) return null;
      final rawHost = uri.host.toLowerCase();
      final host = rawHost.startsWith('www.') ? rawHost.substring(4) : rawHost;
      // Uri path/query decoding is lazy and may throw on invalid UTF-8 or
      // malformed percent escapes even after Uri.tryParse has succeeded.
      final parts = uri.pathSegments
          .where((segment) => segment.isNotEmpty)
          .toList(growable: false);

      String? id;
      if (host == 'youtu.be') {
        id = parts.isEmpty ? null : parts.first;
      } else if (host == 'youtube.com' ||
          host == 'm.youtube.com' ||
          host == 'music.youtube.com' ||
          host == 'youtube-nocookie.com') {
        id = uri.queryParameters['v'];
        if (id == null &&
            parts.isNotEmpty &&
            {'embed', 'shorts', 'live'}.contains(parts.first)) {
          id = parts.length > 1 ? parts[1] : null;
        }
      }

      if (id == null || !RegExp(r'^[A-Za-z0-9_-]{11}$').hasMatch(id)) {
        return null;
      }
      return id;
    } on FormatException {
      return null;
    }
  }

  /// Resolves a YouTube-backed catalogue track to its official IFrame ID.
  /// Direct HTE audio is handled first by the playback caller; this method
  /// only recognizes provider URLs and never creates an audio stream URL.
  static String? youtubeTrackId({String? audioUrl, String? sourceUrl}) {
    for (final candidate in [audioUrl, sourceUrl]) {
      final id = youtubeVideoId(candidate);
      if (id != null) return id;
    }
    return null;
  }

  static List<Uri> youtubeThumbnailCandidates(String? value) {
    final id = youtubeVideoId(value);
    if (id == null) return const [];
    return [
      Uri.https('img.youtube.com', '/vi/$id/hqdefault.jpg'),
      Uri.https('img.youtube.com', '/vi/$id/sddefault.jpg'),
      Uri.https('img.youtube.com', '/vi/$id/mqdefault.jpg'),
      Uri.https('img.youtube.com', '/vi/$id/default.jpg'),
      Uri.https('img.youtube.com', '/vi/$id/maxresdefault.jpg'),
    ];
  }
}
,
      caseSensitive: false,
    ).firstMatch(raw);
    if (spotifyUri != null) {
      final type = spotifyUri.group(1)!.toLowerCase();
      final id = spotifyUri.group(2)!;
      return Uri.https('open.spotify.com', '/$type/$id');
    }
    final uri = parseSecureUri(raw);
    if (uri == null || uri.host.toLowerCase() != 'open.spotify.com') {
      return null;
    }
    final segments = uri.pathSegments
        .where((segment) => segment.isNotEmpty)
        .toList(growable: false);
    final resourceIndex = segments.indexWhere(
      (segment) => const {
        'track', 'album', 'playlist', 'artist', 'show', 'episode',
      }.contains(segment),
    );
    if (resourceIndex < 0 || resourceIndex + 1 >= segments.length) {
      return null;
    }
    final type = segments[resourceIndex];
    final id = segments[resourceIndex + 1];
    if (!RegExp(r'^[A-Za-z0-9]{22}

  static Uri? directAudioUri(String? value) {
    final uri = parseSecureUri(value);
    if (uri == null || isExternalProvider(uri) || !_isHteStorageUri(uri)) {
      return null;
    }
    final path = uri.path.toLowerCase();
    if (!_isStorageObject(uri, const {'hte-audio'}) ||
        !_audioExtensions.any(path.endsWith)) {
      return null;
    }
    return uri;
  }

  /// Temporary audio downloads must be server-staged in the private bucket.
  /// Public source/master objects are playback-only and never download targets.
  static Uri? temporaryDownloadUri(String? value) {
    final uri = parseSecureUri(value);
    if (uri == null || !_isHteStorageUri(uri)) return null;
    if (!_isStorageObject(uri, const {'hte-download-temp'}, signedOnly: true)) {
      return null;
    }
    if (!uri.path.toLowerCase().contains('/requests/')) return null;
    if (uri.queryParameters['token']?.isNotEmpty != true) return null;
    const downloadExtensions = {
      '.mp3',
      '.m4a',
      '.aac',
      '.wav',
      '.ogg',
      '.webm',
      '.flac',
    };
    return downloadExtensions.any(uri.path.toLowerCase().endsWith) ? uri : null;
  }

  static Uri? directVideoUri(String? value) {
    final uri = parseSecureUri(value);
    if (uri == null || isExternalProvider(uri) || !_isHteStorageUri(uri)) {
      return null;
    }
    final path = uri.path.toLowerCase();
    if (!_isStorageObject(uri, const {'hte-video', 'hte-videos'})) return null;
    return _videoExtensions.any(path.endsWith) ? uri : null;
  }

  static bool _isHteStorageUri(Uri uri) =>
      uri.host.toLowerCase() == _hteStorageHost && uri.port == 443;

  static bool _isStorageObject(
    Uri uri,
    Set<String> allowedBuckets, {
    bool signedOnly = false,
  }) {
    final segments = uri.pathSegments;
    if (segments.length < 6 ||
        segments[0] != 'storage' ||
        segments[1] != 'v1' ||
        segments[2] != 'object') {
      return false;
    }
    final access = segments[3];
    final bucket = segments[4];
    if (signedOnly
        ? access != 'sign'
        : !{'public', 'sign', 'authenticated'}.contains(access)) {
      return false;
    }
    return allowedBuckets.contains(bucket);
  }

  static String? youtubeVideoId(String? value) {
    try {
      final uri = parseSecureUri(value);
      if (uri == null) return null;
      final rawHost = uri.host.toLowerCase();
      final host = rawHost.startsWith('www.') ? rawHost.substring(4) : rawHost;
      // Uri path/query decoding is lazy and may throw on invalid UTF-8 or
      // malformed percent escapes even after Uri.tryParse has succeeded.
      final parts = uri.pathSegments
          .where((segment) => segment.isNotEmpty)
          .toList(growable: false);

      String? id;
      if (host == 'youtu.be') {
        id = parts.isEmpty ? null : parts.first;
      } else if (host == 'youtube.com' ||
          host == 'm.youtube.com' ||
          host == 'music.youtube.com' ||
          host == 'youtube-nocookie.com') {
        id = uri.queryParameters['v'];
        if (id == null &&
            parts.isNotEmpty &&
            {'embed', 'shorts', 'live'}.contains(parts.first)) {
          id = parts.length > 1 ? parts[1] : null;
        }
      }

      if (id == null || !RegExp(r'^[A-Za-z0-9_-]{11}$').hasMatch(id)) {
        return null;
      }
      return id;
    } on FormatException {
      return null;
    }
  }

  /// Resolves a YouTube-backed catalogue track to its official IFrame ID.
  /// Direct HTE audio is handled first by the playback caller; this method
  /// only recognizes provider URLs and never creates an audio stream URL.
  static String? youtubeTrackId({String? audioUrl, String? sourceUrl}) {
    for (final candidate in [audioUrl, sourceUrl]) {
      final id = youtubeVideoId(candidate);
      if (id != null) return id;
    }
    return null;
  }

  static List<Uri> youtubeThumbnailCandidates(String? value) {
    final id = youtubeVideoId(value);
    if (id == null) return const [];
    return [
      Uri.https('img.youtube.com', '/vi/$id/hqdefault.jpg'),
      Uri.https('img.youtube.com', '/vi/$id/sddefault.jpg'),
      Uri.https('img.youtube.com', '/vi/$id/mqdefault.jpg'),
      Uri.https('img.youtube.com', '/vi/$id/default.jpg'),
      Uri.https('img.youtube.com', '/vi/$id/maxresdefault.jpg'),
    ];
  }
}
).hasMatch(id)) return null;
    return Uri.https('open.spotify.com', '/$type/$id');
  }

  /// Backwards-compatible track-only parser for call sites that need a track.
  static Uri? spotifyTrackUri(String? value) {
    final resource = spotifyResourceUri(value);
    return resource?.pathSegments.first == 'track' ? resource : null;
  }

  /// Accepts only official YouTube channel/profile URLs for directory actions.
  static Uri? youtubeChannelUri(String? value) {
    final uri = parseSecureUri(value);
    if (uri == null) return null;
    final host = uri.host.toLowerCase().replaceFirst(RegExp(r'^www\.'), '');
    if (!{'youtube.com', 'm.youtube.com', 'music.youtube.com'}.contains(host)) {
      return null;
    }
    final parts = uri.pathSegments.where((part) => part.isNotEmpty).toList();
    if (parts.isEmpty) return null;
    final first = parts.first.toLowerCase();
    if (!(parts.first.startsWith('@') ||
        {'channel', 'c', 'user'}.contains(first))) return null;
    return uri;
  }

  static Uri? directAudioUri(String? value) {
    final uri = parseSecureUri(value);
    if (uri == null || isExternalProvider(uri) || !_isHteStorageUri(uri)) {
      return null;
    }
    final path = uri.path.toLowerCase();
    if (!_isStorageObject(uri, const {'hte-audio'}) ||
        !_audioExtensions.any(path.endsWith)) {
      return null;
    }
    return uri;
  }

  /// Temporary audio downloads must be server-staged in the private bucket.
  /// Public source/master objects are playback-only and never download targets.
  static Uri? temporaryDownloadUri(String? value) {
    final uri = parseSecureUri(value);
    if (uri == null || !_isHteStorageUri(uri)) return null;
    if (!_isStorageObject(uri, const {'hte-download-temp'}, signedOnly: true)) {
      return null;
    }
    if (!uri.path.toLowerCase().contains('/requests/')) return null;
    if (uri.queryParameters['token']?.isNotEmpty != true) return null;
    const downloadExtensions = {
      '.mp3',
      '.m4a',
      '.aac',
      '.wav',
      '.ogg',
      '.webm',
      '.flac',
    };
    return downloadExtensions.any(uri.path.toLowerCase().endsWith) ? uri : null;
  }

  static Uri? directVideoUri(String? value) {
    final uri = parseSecureUri(value);
    if (uri == null || isExternalProvider(uri) || !_isHteStorageUri(uri)) {
      return null;
    }
    final path = uri.path.toLowerCase();
    if (!_isStorageObject(uri, const {'hte-video', 'hte-videos'})) return null;
    return _videoExtensions.any(path.endsWith) ? uri : null;
  }

  static bool _isHteStorageUri(Uri uri) =>
      uri.host.toLowerCase() == _hteStorageHost && uri.port == 443;

  static bool _isStorageObject(
    Uri uri,
    Set<String> allowedBuckets, {
    bool signedOnly = false,
  }) {
    final segments = uri.pathSegments;
    if (segments.length < 6 ||
        segments[0] != 'storage' ||
        segments[1] != 'v1' ||
        segments[2] != 'object') {
      return false;
    }
    final access = segments[3];
    final bucket = segments[4];
    if (signedOnly
        ? access != 'sign'
        : !{'public', 'sign', 'authenticated'}.contains(access)) {
      return false;
    }
    return allowedBuckets.contains(bucket);
  }

  static String? youtubeVideoId(String? value) {
    try {
      final uri = parseSecureUri(value);
      if (uri == null) return null;
      final rawHost = uri.host.toLowerCase();
      final host = rawHost.startsWith('www.') ? rawHost.substring(4) : rawHost;
      // Uri path/query decoding is lazy and may throw on invalid UTF-8 or
      // malformed percent escapes even after Uri.tryParse has succeeded.
      final parts = uri.pathSegments
          .where((segment) => segment.isNotEmpty)
          .toList(growable: false);

      String? id;
      if (host == 'youtu.be') {
        id = parts.isEmpty ? null : parts.first;
      } else if (host == 'youtube.com' ||
          host == 'm.youtube.com' ||
          host == 'music.youtube.com' ||
          host == 'youtube-nocookie.com') {
        id = uri.queryParameters['v'];
        if (id == null &&
            parts.isNotEmpty &&
            {'embed', 'shorts', 'live'}.contains(parts.first)) {
          id = parts.length > 1 ? parts[1] : null;
        }
      }

      if (id == null || !RegExp(r'^[A-Za-z0-9_-]{11}$').hasMatch(id)) {
        return null;
      }
      return id;
    } on FormatException {
      return null;
    }
  }

  /// Resolves a YouTube-backed catalogue track to its official IFrame ID.
  /// Direct HTE audio is handled first by the playback caller; this method
  /// only recognizes provider URLs and never creates an audio stream URL.
  static String? youtubeTrackId({String? audioUrl, String? sourceUrl}) {
    for (final candidate in [audioUrl, sourceUrl]) {
      final id = youtubeVideoId(candidate);
      if (id != null) return id;
    }
    return null;
  }

  static List<Uri> youtubeThumbnailCandidates(String? value) {
    final id = youtubeVideoId(value);
    if (id == null) return const [];
    return [
      Uri.https('img.youtube.com', '/vi/$id/hqdefault.jpg'),
      Uri.https('img.youtube.com', '/vi/$id/sddefault.jpg'),
      Uri.https('img.youtube.com', '/vi/$id/mqdefault.jpg'),
      Uri.https('img.youtube.com', '/vi/$id/default.jpg'),
      Uri.https('img.youtube.com', '/vi/$id/maxresdefault.jpg'),
    ];
  }
}
