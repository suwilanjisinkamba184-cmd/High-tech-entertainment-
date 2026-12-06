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

  /// Returns only canonical Spotify track URLs for an official app handoff.
  /// Spotify pages are never accepted as direct audio streams.
  static Uri? spotifyTrackUri(String? value) {
    final uri = parseSecureUri(value);
    if (uri == null || uri.host.toLowerCase() != 'open.spotify.com') return null;
    final segments = uri.pathSegments.where((segment) => segment.isNotEmpty).toList(growable: false);
    final trackIndex = segments.indexOf('track');
    if (trackIndex < 0 || trackIndex + 1 >= segments.length) return null;
    final trackId = segments[trackIndex + 1];
    if (!RegExp(r'^[A-Za-z0-9]{22}
    final uri = parseSecureUri(value);
    if (uri == null || isExternalProvider(uri) || !_isHteStorageUri(uri)) return null;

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
    if (!_isStorageObject(uri, const {'hte-download-temp'}, signedOnly: true)) return null;
    if (!uri.path.toLowerCase().contains('/requests/')) return null;
    if (uri.queryParameters['token']?.isNotEmpty != true) return null;
    const downloadExtensions = {'.mp3', '.m4a', '.aac', '.wav', '.ogg', '.webm', '.flac'};
    return downloadExtensions.any(uri.path.toLowerCase().endsWith) ? uri : null;
  }

  static Uri? directVideoUri(String? value) {
    final uri = parseSecureUri(value);
    if (uri == null || isExternalProvider(uri) || !_isHteStorageUri(uri)) return null;
    final path = uri.path.toLowerCase();
    if (!_isStorageObject(uri, const {'hte-video', 'hte-videos'})) return null;
    return _videoExtensions.any(path.endsWith) ? uri : null;
  }

  static bool _isHteStorageUri(Uri uri) =>
      uri.host.toLowerCase() == _hteStorageHost && (uri.port == 443);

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
    if (signedOnly ? access != 'sign' : !{'public', 'sign', 'authenticated'}.contains(access)) {
      return false;
    }
    return allowedBuckets.contains(bucket);
  }

  static String? youtubeVideoId(String? value) {
    final uri = parseSecureUri(value);
    if (uri == null) return null;

    final rawHost = uri.host.toLowerCase();
    final host = rawHost.startsWith('www.') ? rawHost.substring(4) : rawHost;
    final segments = uri.pathSegments.where((segment) => segment.isNotEmpty);
    final parts = segments.toList(growable: false);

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
).hasMatch(trackId)) return null;
    return Uri.https('open.spotify.com', '/track/$trackId');
  }

  static Uri? directAudioUri(String? value) {
    final uri = parseSecureUri(value);
    if (uri == null || isExternalProvider(uri) || !_isHteStorageUri(uri)) return null;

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
    if (!_isStorageObject(uri, const {'hte-download-temp'}, signedOnly: true)) return null;
    if (!uri.path.toLowerCase().contains('/requests/')) return null;
    if (uri.queryParameters['token']?.isNotEmpty != true) return null;
    const downloadExtensions = {'.mp3', '.m4a', '.aac', '.wav', '.ogg', '.webm', '.flac'};
    return downloadExtensions.any(uri.path.toLowerCase().endsWith) ? uri : null;
  }

  static Uri? directVideoUri(String? value) {
    final uri = parseSecureUri(value);
    if (uri == null || isExternalProvider(uri) || !_isHteStorageUri(uri)) return null;
    final path = uri.path.toLowerCase();
    if (!_isStorageObject(uri, const {'hte-video', 'hte-videos'})) return null;
    return _videoExtensions.any(path.endsWith) ? uri : null;
  }

  static bool _isHteStorageUri(Uri uri) =>
      uri.host.toLowerCase() == _hteStorageHost && (uri.port == 443);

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
    if (signedOnly ? access != 'sign' : !{'public', 'sign', 'authenticated'}.contains(access)) {
      return false;
    }
    return allowedBuckets.contains(bucket);
  }

  static String? youtubeVideoId(String? value) {
    final uri = parseSecureUri(value);
    if (uri == null) return null;

    final rawHost = uri.host.toLowerCase();
    final host = rawHost.startsWith('www.') ? rawHost.substring(4) : rawHost;
    final segments = uri.pathSegments.where((segment) => segment.isNotEmpty);
    final parts = segments.toList(growable: false);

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
