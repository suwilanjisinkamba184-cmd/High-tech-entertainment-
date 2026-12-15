import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// Official YouTube IFrame Player embedded in an HTE-owned Flutter route.
/// It never turns a provider page into an external app/browser handoff.
class HteYouTubePlayerPage extends StatefulWidget {
  const HteYouTubePlayerPage({
    required this.videoId,
    required this.title,
    required this.artist,
    required this.onUnavailable,
    super.key,
  });

  final String videoId;
  final String title;
  final String artist;
  final VoidCallback onUnavailable;

  @override
  State<HteYouTubePlayerPage> createState() => _HteYouTubePlayerPageState();
}

class _HteYouTubePlayerPageState extends State<HteYouTubePlayerPage>
    with WidgetsBindingObserver {
  WebViewController? _controller;
  bool _ready = false;
  bool _unavailableReported = false;
  String _status = 'Loading the official embedded player…';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (!RegExp(r'^[A-Za-z0-9_-]{11}$').hasMatch(widget.videoId)) {
      _reportUnavailable();
      return;
    }

    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFF050607))
      ..addJavaScriptChannel(
        'HteYouTubeBridge',
        onMessageReceived: (message) => _handlePlayerMessage(message.message),
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (request) {
            // The Flutter route itself must never navigate away. The IFrame is
            // allowed to load only from YouTube-controlled player hosts.
            if (request.isMainFrame) return NavigationDecision.prevent;
            final uri = Uri.tryParse(request.url);
            if (uri == null ||
                uri.scheme != 'https' ||
                !_isApprovedPlayerHost(uri.host)) {
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
        ),
      )
      ..loadHtmlString(
        _playerDocument(widget.videoId),
        baseUrl:
            'https://suwilanjisinkamba184-cmd.github.io/High-tech-entertainment-/',
      );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      unawaited(_pauseEmbeddedVideo());
    }
  }

  Future<void> _pauseEmbeddedVideo() async {
    try {
      await _controller?.runJavaScript(
        'window.hteYouTubePlayer?.pauseVideo();',
      );
    } catch (_) {
      // The WebView may already be disposing during an app lifecycle change.
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  static bool _isApprovedPlayerHost(String host) {
    final normalized = host.toLowerCase();
    const allowed = <String>[
      'youtube.com',
      'youtube-nocookie.com',
      'ytimg.com',
      'googlevideo.com',
      'google.com',
      'googleapis.com',
      'gstatic.com',
      'ggpht.com',
      'googleusercontent.com',
    ];
    return allowed.any(
      (domain) => normalized == domain || normalized.endsWith('.$domain'),
    );
  }

  void _handlePlayerMessage(String raw) {
    if (!mounted || _unavailableReported) return;
    try {
      final message = jsonDecode(raw);
      if (message is! Map) return;
      switch (message['type']) {
        case 'ready':
          setState(() {
            _ready = true;
            _status = 'Ready';
          });
          break;
        case 'state':
          final state = (message['value'] as num?)?.toInt();
          final label = switch (state) {
            1 => 'Playing',
            2 => 'Paused',
            3 => 'Buffering',
            0 => 'Finished',
            _ => 'Ready',
          };
          setState(() => _status = label);
          break;
        case 'error':
          // IFrame Player API errors: invalid ID, HTML5 failure, unavailable,
          // private/deleted, and embedding disabled. Never redirect as fallback.
          final code = (message['code'] as num?)?.toInt();
          if ({2, 5, 100, 101, 150}.contains(code)) {
            _reportUnavailable();
          } else if (code == 153) {
            // Error 153 is an embed-client identity/referrer problem, not proof
            // that the video itself is unavailable. Keep it in the catalogue.
            setState(
              () => _status =
                  'YouTube could not verify the embedded player identity. Check the connection and retry.',
            );
          } else {
            setState(() => _status = 'The embedded player reported an error.');
          }
          break;
      }
    } catch (_) {
      // Ignore malformed messages from the embedded document.
    }
  }

  void _reportUnavailable() {
    if (_unavailableReported) return;
    _unavailableReported = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onUnavailable();
    });
  }

  static String _playerDocument(String videoId) {
    final encodedId = jsonEncode(videoId);
    return '''
<!doctype html>
<html>
<head>
<meta name="viewport" content="width=device-width, initial-scale=1, maximum-scale=1">
<meta name="referrer" content="strict-origin-when-cross-origin">
<style>
html, body, #player { margin:0; padding:0; width:100%; height:100%; overflow:hidden; background:#050607; }
</style>
</head>
<body>
<div id="player"></div>
<script>
function hteSend(payload) {
  HteYouTubeBridge.postMessage(JSON.stringify(payload));
}
function onYouTubeIframeAPIReady() {
  window.hteYouTubePlayer = new YT.Player('player', {
    width: '100%',
    height: '100%',
    videoId: $encodedId,
    playerVars: { playsinline: 1, rel: 0, controls: 1, fs: 1, enablejsapi: 1, origin: 'https://suwilanjisinkamba184-cmd.github.io' },
    events: {
      onReady: function() { hteSend({type:'ready'}); },
      onStateChange: function(event) { hteSend({type:'state', value:event.data}); },
      onError: function(event) { hteSend({type:'error', code:event.data}); }
    }
  });
}
var tag = document.createElement('script');
tag.src = 'https://www.youtube.com/iframe_api';
var first = document.getElementsByTagName('script')[0];
first.parentNode.insertBefore(tag, first);
</script>
</body>
</html>
''';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF050607),
      appBar: AppBar(
        backgroundColor: const Color(0xFF090B0E),
        foregroundColor: Colors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis),
            Text(
              widget.artist,
              style: const TextStyle(fontSize: 11, color: Color(0xFFBFC3C7)),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          AspectRatio(
            aspectRatio: 16 / 9,
            child: _controller == null
                ? const Center(
                    child: Text(
                      'This video is unavailable.',
                      style: TextStyle(color: Colors.white),
                    ),
                  )
                : WebViewWidget(controller: _controller!),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.verified_outlined,
                      color: Color(0xFFC5A45A),
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _ready
                            ? _status
                            : '$_status  HTE keeps playback inside the app.',
                        style: const TextStyle(
                          color: Color(0xFFBFC3C7),
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
                if (_status.contains('verify the embedded player identity') ||
                    _status.contains('reported an error'))
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: _controller == null
                          ? null
                          : () async {
                              setState(
                                () => _status = 'Retrying the embedded player…',
                              );
                              await _controller!.reload();
                            },
                      icon: const Icon(Icons.refresh),
                      label: const Text('Retry playback'),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
).hasMatch(widget.videoId)) {
      _reportUnavailable();
      return;
    }

    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFF050607))
      ..addJavaScriptChannel(
        'HteYouTubeBridge',
        onMessageReceived: (message) => _handlePlayerMessage(message.message),
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (request) {
            // The Flutter route itself must never navigate away. The IFrame is
            // allowed to load only from YouTube-controlled player hosts.
            if (request.isMainFrame) return NavigationDecision.prevent;
            final uri = Uri.tryParse(request.url);
            if (uri == null ||
                uri.scheme != 'https' ||
                !_isApprovedPlayerHost(uri.host)) {
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
        ),
      )
      ..loadHtmlString(
        _playerDocument(widget.videoId),
        baseUrl:
            'https://suwilanjisinkamba184-cmd.github.io/High-tech-entertainment-/',
      );
  }

  static bool _isApprovedPlayerHost(String host) {
    final normalized = host.toLowerCase();
    const allowed = <String>[
      'youtube.com',
      'youtube-nocookie.com',
      'ytimg.com',
      'googlevideo.com',
      'google.com',
      'googleapis.com',
      'gstatic.com',
      'ggpht.com',
      'googleusercontent.com',
    ];
    return allowed.any(
      (domain) => normalized == domain || normalized.endsWith('.$domain'),
    );
  }

  void _handlePlayerMessage(String raw) {
    if (!mounted || _unavailableReported) return;
    try {
      final message = jsonDecode(raw);
      if (message is! Map) return;
      switch (message['type']) {
        case 'ready':
          setState(() {
            _ready = true;
            _status = 'Ready';
          });
          break;
        case 'state':
          final state = (message['value'] as num?)?.toInt();
          final label = switch (state) {
            1 => 'Playing',
            2 => 'Paused',
            3 => 'Buffering',
            0 => 'Finished',
            _ => 'Ready',
          };
          setState(() => _status = label);
          break;
        case 'error':
          // IFrame Player API errors: invalid ID, HTML5 failure, unavailable,
          // private/deleted, and embedding disabled. Never redirect as fallback.
          final code = (message['code'] as num?)?.toInt();
          if ({2, 5, 100, 101, 150}.contains(code)) {
            _reportUnavailable();
          } else if (code == 153) {
            // Error 153 is an embed-client identity/referrer problem, not proof
            // that the video itself is unavailable. Keep it in the catalogue.
            setState(
              () => _status =
                  'YouTube could not verify the embedded player identity. Check the connection and retry.',
            );
          } else {
            setState(() => _status = 'The embedded player reported an error.');
          }
          break;
      }
    } catch (_) {
      // Ignore malformed messages from the embedded document.
    }
  }

  void _reportUnavailable() {
    if (_unavailableReported) return;
    _unavailableReported = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onUnavailable();
    });
  }

  static String _playerDocument(String videoId) {
    final encodedId = jsonEncode(videoId);
    return '''
<!doctype html>
<html>
<head>
<meta name="viewport" content="width=device-width, initial-scale=1, maximum-scale=1">
<meta name="referrer" content="strict-origin-when-cross-origin">
<style>
html, body, #player { margin:0; padding:0; width:100%; height:100%; overflow:hidden; background:#050607; }
</style>
</head>
<body>
<div id="player"></div>
<script>
function hteSend(payload) {
  HteYouTubeBridge.postMessage(JSON.stringify(payload));
}
function onYouTubeIframeAPIReady() {
  new YT.Player('player', {
    width: '100%',
    height: '100%',
    videoId: $encodedId,
    playerVars: { playsinline: 1, rel: 0, controls: 1, fs: 1, enablejsapi: 1, origin: 'https://suwilanjisinkamba184-cmd.github.io' },
    events: {
      onReady: function() { hteSend({type:'ready'}); },
      onStateChange: function(event) { hteSend({type:'state', value:event.data}); },
      onError: function(event) { hteSend({type:'error', code:event.data}); }
    }
  });
}
var tag = document.createElement('script');
tag.src = 'https://www.youtube.com/iframe_api';
var first = document.getElementsByTagName('script')[0];
first.parentNode.insertBefore(tag, first);
</script>
</body>
</html>
''';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF050607),
      appBar: AppBar(
        backgroundColor: const Color(0xFF090B0E),
        foregroundColor: Colors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis),
            Text(
              widget.artist,
              style: const TextStyle(fontSize: 11, color: Color(0xFFBFC3C7)),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          AspectRatio(
            aspectRatio: 16 / 9,
            child: _controller == null
                ? const Center(
                    child: Text(
                      'This video is unavailable.',
                      style: TextStyle(color: Colors.white),
                    ),
                  )
                : WebViewWidget(controller: _controller!),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.verified_outlined,
                      color: Color(0xFFC5A45A),
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _ready
                            ? _status
                            : '$_status  HTE keeps playback inside the app.',
                        style: const TextStyle(
                          color: Color(0xFFBFC3C7),
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
                if (_status.contains('verify the embedded player identity') ||
                    _status.contains('reported an error'))
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: _controller == null
                          ? null
                          : () async {
                              setState(
                                () => _status = 'Retrying the embedded player…',
                              );
                              await _controller!.reload();
                            },
                      icon: const Icon(Icons.refresh),
                      label: const Text('Retry playback'),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
).hasMatch(widget.videoId)) {
      _reportUnavailable();
      return;
    }

    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFF050607))
      ..addJavaScriptChannel(
        'HteYouTubeBridge',
        onMessageReceived: (message) => _handlePlayerMessage(message.message),
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (request) {
            // The Flutter route itself must never navigate away. The IFrame is
            // allowed to load only from YouTube-controlled player hosts.
            if (request.isMainFrame) return NavigationDecision.prevent;
            final uri = Uri.tryParse(request.url);
            if (uri == null ||
                uri.scheme != 'https' ||
                !_isApprovedPlayerHost(uri.host)) {
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
        ),
      )
      ..loadHtmlString(
        _playerDocument(widget.videoId),
        baseUrl:
            'https://suwilanjisinkamba184-cmd.github.io/High-tech-entertainment-/',
      );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      unawaited(_pauseEmbeddedVideo());
    }
  }

  Future<void> _pauseEmbeddedVideo() async {
    try {
      await _controller?.runJavaScript(
        'window.hteYouTubePlayer?.pauseVideo();',
      );
    } catch (_) {
      // The WebView may already be disposing during an app lifecycle change.
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  static bool _isApprovedPlayerHost(String host) {
    final normalized = host.toLowerCase();
    const allowed = <String>[
      'youtube.com',
      'youtube-nocookie.com',
      'ytimg.com',
      'googlevideo.com',
      'google.com',
      'googleapis.com',
      'gstatic.com',
      'ggpht.com',
      'googleusercontent.com',
    ];
    return allowed.any(
      (domain) => normalized == domain || normalized.endsWith('.$domain'),
    );
  }

  void _handlePlayerMessage(String raw) {
    if (!mounted || _unavailableReported) return;
    try {
      final message = jsonDecode(raw);
      if (message is! Map) return;
      switch (message['type']) {
        case 'ready':
          setState(() {
            _ready = true;
            _status = 'Ready';
          });
          break;
        case 'state':
          final state = (message['value'] as num?)?.toInt();
          final label = switch (state) {
            1 => 'Playing',
            2 => 'Paused',
            3 => 'Buffering',
            0 => 'Finished',
            _ => 'Ready',
          };
          setState(() => _status = label);
          break;
        case 'error':
          // IFrame Player API errors: invalid ID, HTML5 failure, unavailable,
          // private/deleted, and embedding disabled. Never redirect as fallback.
          final code = (message['code'] as num?)?.toInt();
          if ({2, 5, 100, 101, 150}.contains(code)) {
            _reportUnavailable();
          } else if (code == 153) {
            // Error 153 is an embed-client identity/referrer problem, not proof
            // that the video itself is unavailable. Keep it in the catalogue.
            setState(
              () => _status =
                  'YouTube could not verify the embedded player identity. Check the connection and retry.',
            );
          } else {
            setState(() => _status = 'The embedded player reported an error.');
          }
          break;
      }
    } catch (_) {
      // Ignore malformed messages from the embedded document.
    }
  }

  void _reportUnavailable() {
    if (_unavailableReported) return;
    _unavailableReported = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onUnavailable();
    });
  }

  static String _playerDocument(String videoId) {
    final encodedId = jsonEncode(videoId);
    return '''
<!doctype html>
<html>
<head>
<meta name="viewport" content="width=device-width, initial-scale=1, maximum-scale=1">
<meta name="referrer" content="strict-origin-when-cross-origin">
<style>
html, body, #player { margin:0; padding:0; width:100%; height:100%; overflow:hidden; background:#050607; }
</style>
</head>
<body>
<div id="player"></div>
<script>
function hteSend(payload) {
  HteYouTubeBridge.postMessage(JSON.stringify(payload));
}
function onYouTubeIframeAPIReady() {
  window.hteYouTubePlayer = new YT.Player('player', {
    width: '100%',
    height: '100%',
    videoId: $encodedId,
    playerVars: { playsinline: 1, rel: 0, controls: 1, fs: 1, enablejsapi: 1, origin: 'https://suwilanjisinkamba184-cmd.github.io' },
    events: {
      onReady: function() { hteSend({type:'ready'}); },
      onStateChange: function(event) { hteSend({type:'state', value:event.data}); },
      onError: function(event) { hteSend({type:'error', code:event.data}); }
    }
  });
}
var tag = document.createElement('script');
tag.src = 'https://www.youtube.com/iframe_api';
var first = document.getElementsByTagName('script')[0];
first.parentNode.insertBefore(tag, first);
</script>
</body>
</html>
''';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF050607),
      appBar: AppBar(
        backgroundColor: const Color(0xFF090B0E),
        foregroundColor: Colors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis),
            Text(
              widget.artist,
              style: const TextStyle(fontSize: 11, color: Color(0xFFBFC3C7)),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          AspectRatio(
            aspectRatio: 16 / 9,
            child: _controller == null
                ? const Center(
                    child: Text(
                      'This video is unavailable.',
                      style: TextStyle(color: Colors.white),
                    ),
                  )
                : WebViewWidget(controller: _controller!),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.verified_outlined,
                      color: Color(0xFFC5A45A),
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _ready
                            ? _status
                            : '$_status  HTE keeps playback inside the app.',
                        style: const TextStyle(
                          color: Color(0xFFBFC3C7),
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
                if (_status.contains('verify the embedded player identity') ||
                    _status.contains('reported an error'))
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: _controller == null
                          ? null
                          : () async {
                              setState(
                                () => _status = 'Retrying the embedded player…',
                              );
                              await _controller!.reload();
                            },
                      icon: const Icon(Icons.refresh),
                      label: const Text('Retry playback'),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
).hasMatch(widget.videoId)) {
      _reportUnavailable();
      return;
    }

    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFF050607))
      ..addJavaScriptChannel(
        'HteYouTubeBridge',
        onMessageReceived: (message) => _handlePlayerMessage(message.message),
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (request) {
            // The Flutter route itself must never navigate away. The IFrame is
            // allowed to load only from YouTube-controlled player hosts.
            if (request.isMainFrame) return NavigationDecision.prevent;
            final uri = Uri.tryParse(request.url);
            if (uri == null ||
                uri.scheme != 'https' ||
                !_isApprovedPlayerHost(uri.host)) {
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
        ),
      )
      ..loadHtmlString(
        _playerDocument(widget.videoId),
        baseUrl:
            'https://suwilanjisinkamba184-cmd.github.io/High-tech-entertainment-/',
      );
  }

  static bool _isApprovedPlayerHost(String host) {
    final normalized = host.toLowerCase();
    const allowed = <String>[
      'youtube.com',
      'youtube-nocookie.com',
      'ytimg.com',
      'googlevideo.com',
      'google.com',
      'googleapis.com',
      'gstatic.com',
      'ggpht.com',
      'googleusercontent.com',
    ];
    return allowed.any(
      (domain) => normalized == domain || normalized.endsWith('.$domain'),
    );
  }

  void _handlePlayerMessage(String raw) {
    if (!mounted || _unavailableReported) return;
    try {
      final message = jsonDecode(raw);
      if (message is! Map) return;
      switch (message['type']) {
        case 'ready':
          setState(() {
            _ready = true;
            _status = 'Ready';
          });
          break;
        case 'state':
          final state = (message['value'] as num?)?.toInt();
          final label = switch (state) {
            1 => 'Playing',
            2 => 'Paused',
            3 => 'Buffering',
            0 => 'Finished',
            _ => 'Ready',
          };
          setState(() => _status = label);
          break;
        case 'error':
          // IFrame Player API errors: invalid ID, HTML5 failure, unavailable,
          // private/deleted, and embedding disabled. Never redirect as fallback.
          final code = (message['code'] as num?)?.toInt();
          if ({2, 5, 100, 101, 150}.contains(code)) {
            _reportUnavailable();
          } else if (code == 153) {
            // Error 153 is an embed-client identity/referrer problem, not proof
            // that the video itself is unavailable. Keep it in the catalogue.
            setState(
              () => _status =
                  'YouTube could not verify the embedded player identity. Check the connection and retry.',
            );
          } else {
            setState(() => _status = 'The embedded player reported an error.');
          }
          break;
      }
    } catch (_) {
      // Ignore malformed messages from the embedded document.
    }
  }

  void _reportUnavailable() {
    if (_unavailableReported) return;
    _unavailableReported = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onUnavailable();
    });
  }

  static String _playerDocument(String videoId) {
    final encodedId = jsonEncode(videoId);
    return '''
<!doctype html>
<html>
<head>
<meta name="viewport" content="width=device-width, initial-scale=1, maximum-scale=1">
<meta name="referrer" content="strict-origin-when-cross-origin">
<style>
html, body, #player { margin:0; padding:0; width:100%; height:100%; overflow:hidden; background:#050607; }
</style>
</head>
<body>
<div id="player"></div>
<script>
function hteSend(payload) {
  HteYouTubeBridge.postMessage(JSON.stringify(payload));
}
function onYouTubeIframeAPIReady() {
  new YT.Player('player', {
    width: '100%',
    height: '100%',
    videoId: $encodedId,
    playerVars: { playsinline: 1, rel: 0, controls: 1, fs: 1, enablejsapi: 1, origin: 'https://suwilanjisinkamba184-cmd.github.io' },
    events: {
      onReady: function() { hteSend({type:'ready'}); },
      onStateChange: function(event) { hteSend({type:'state', value:event.data}); },
      onError: function(event) { hteSend({type:'error', code:event.data}); }
    }
  });
}
var tag = document.createElement('script');
tag.src = 'https://www.youtube.com/iframe_api';
var first = document.getElementsByTagName('script')[0];
first.parentNode.insertBefore(tag, first);
</script>
</body>
</html>
''';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF050607),
      appBar: AppBar(
        backgroundColor: const Color(0xFF090B0E),
        foregroundColor: Colors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis),
            Text(
              widget.artist,
              style: const TextStyle(fontSize: 11, color: Color(0xFFBFC3C7)),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          AspectRatio(
            aspectRatio: 16 / 9,
            child: _controller == null
                ? const Center(
                    child: Text(
                      'This video is unavailable.',
                      style: TextStyle(color: Colors.white),
                    ),
                  )
                : WebViewWidget(controller: _controller!),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.verified_outlined,
                      color: Color(0xFFC5A45A),
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _ready
                            ? _status
                            : '$_status  HTE keeps playback inside the app.',
                        style: const TextStyle(
                          color: Color(0xFFBFC3C7),
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
                if (_status.contains('verify the embedded player identity') ||
                    _status.contains('reported an error'))
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: _controller == null
                          ? null
                          : () async {
                              setState(
                                () => _status = 'Retrying the embedded player…',
                              );
                              await _controller!.reload();
                            },
                      icon: const Icon(Icons.refresh),
                      label: const Text('Retry playback'),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
).hasMatch(widget.videoId)) {
      _reportUnavailable();
      return;
    }

    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFF050607))
      ..addJavaScriptChannel(
        'HteYouTubeBridge',
        onMessageReceived: (message) => _handlePlayerMessage(message.message),
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (request) {
            // The Flutter route itself must never navigate away. The IFrame is
            // allowed to load only from YouTube-controlled player hosts.
            if (request.isMainFrame) return NavigationDecision.prevent;
            final uri = Uri.tryParse(request.url);
            if (uri == null ||
                uri.scheme != 'https' ||
                !_isApprovedPlayerHost(uri.host)) {
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
        ),
      )
      ..loadHtmlString(
        _playerDocument(widget.videoId),
        baseUrl:
            'https://suwilanjisinkamba184-cmd.github.io/High-tech-entertainment-/',
      );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      unawaited(_pauseEmbeddedVideo());
    }
  }

  Future<void> _pauseEmbeddedVideo() async {
    try {
      await _controller?.runJavaScript(
        'window.hteYouTubePlayer?.pauseVideo();',
      );
    } catch (_) {
      // The WebView may already be disposing during an app lifecycle change.
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  static bool _isApprovedPlayerHost(String host) {
    final normalized = host.toLowerCase();
    const allowed = <String>[
      'youtube.com',
      'youtube-nocookie.com',
      'ytimg.com',
      'googlevideo.com',
      'google.com',
      'googleapis.com',
      'gstatic.com',
      'ggpht.com',
      'googleusercontent.com',
    ];
    return allowed.any(
      (domain) => normalized == domain || normalized.endsWith('.$domain'),
    );
  }

  void _handlePlayerMessage(String raw) {
    if (!mounted || _unavailableReported) return;
    try {
      final message = jsonDecode(raw);
      if (message is! Map) return;
      switch (message['type']) {
        case 'ready':
          setState(() {
            _ready = true;
            _status = 'Ready';
          });
          break;
        case 'state':
          final state = (message['value'] as num?)?.toInt();
          final label = switch (state) {
            1 => 'Playing',
            2 => 'Paused',
            3 => 'Buffering',
            0 => 'Finished',
            _ => 'Ready',
          };
          setState(() => _status = label);
          break;
        case 'error':
          // IFrame Player API errors: invalid ID, HTML5 failure, unavailable,
          // private/deleted, and embedding disabled. Never redirect as fallback.
          final code = (message['code'] as num?)?.toInt();
          if ({2, 5, 100, 101, 150}.contains(code)) {
            _reportUnavailable();
          } else if (code == 153) {
            // Error 153 is an embed-client identity/referrer problem, not proof
            // that the video itself is unavailable. Keep it in the catalogue.
            setState(
              () => _status =
                  'YouTube could not verify the embedded player identity. Check the connection and retry.',
            );
          } else {
            setState(() => _status = 'The embedded player reported an error.');
          }
          break;
      }
    } catch (_) {
      // Ignore malformed messages from the embedded document.
    }
  }

  void _reportUnavailable() {
    if (_unavailableReported) return;
    _unavailableReported = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onUnavailable();
    });
  }

  static String _playerDocument(String videoId) {
    final encodedId = jsonEncode(videoId);
    return '''
<!doctype html>
<html>
<head>
<meta name="viewport" content="width=device-width, initial-scale=1, maximum-scale=1">
<meta name="referrer" content="strict-origin-when-cross-origin">
<style>
html, body, #player { margin:0; padding:0; width:100%; height:100%; overflow:hidden; background:#050607; }
</style>
</head>
<body>
<div id="player"></div>
<script>
function hteSend(payload) {
  HteYouTubeBridge.postMessage(JSON.stringify(payload));
}
function onYouTubeIframeAPIReady() {
  window.hteYouTubePlayer = new YT.Player('player', {
    width: '100%',
    height: '100%',
    videoId: $encodedId,
    playerVars: { playsinline: 1, rel: 0, controls: 1, fs: 1, enablejsapi: 1, origin: 'https://suwilanjisinkamba184-cmd.github.io' },
    events: {
      onReady: function() { hteSend({type:'ready'}); },
      onStateChange: function(event) { hteSend({type:'state', value:event.data}); },
      onError: function(event) { hteSend({type:'error', code:event.data}); }
    }
  });
}
var tag = document.createElement('script');
tag.src = 'https://www.youtube.com/iframe_api';
var first = document.getElementsByTagName('script')[0];
first.parentNode.insertBefore(tag, first);
</script>
</body>
</html>
''';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF050607),
      appBar: AppBar(
        backgroundColor: const Color(0xFF090B0E),
        foregroundColor: Colors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis),
            Text(
              widget.artist,
              style: const TextStyle(fontSize: 11, color: Color(0xFFBFC3C7)),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          AspectRatio(
            aspectRatio: 16 / 9,
            child: _controller == null
                ? const Center(
                    child: Text(
                      'This video is unavailable.',
                      style: TextStyle(color: Colors.white),
                    ),
                  )
                : WebViewWidget(controller: _controller!),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.verified_outlined,
                      color: Color(0xFFC5A45A),
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _ready
                            ? _status
                            : '$_status  HTE keeps playback inside the app.',
                        style: const TextStyle(
                          color: Color(0xFFBFC3C7),
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
                if (_status.contains('verify the embedded player identity') ||
                    _status.contains('reported an error'))
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: _controller == null
                          ? null
                          : () async {
                              setState(
                                () => _status = 'Retrying the embedded player…',
                              );
                              await _controller!.reload();
                            },
                      icon: const Icon(Icons.refresh),
                      label: const Text('Retry playback'),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
).hasMatch(widget.videoId)) {
      _reportUnavailable();
      return;
    }

    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFF050607))
      ..addJavaScriptChannel(
        'HteYouTubeBridge',
        onMessageReceived: (message) => _handlePlayerMessage(message.message),
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (request) {
            // The Flutter route itself must never navigate away. The IFrame is
            // allowed to load only from YouTube-controlled player hosts.
            if (request.isMainFrame) return NavigationDecision.prevent;
            final uri = Uri.tryParse(request.url);
            if (uri == null ||
                uri.scheme != 'https' ||
                !_isApprovedPlayerHost(uri.host)) {
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
        ),
      )
      ..loadHtmlString(
        _playerDocument(widget.videoId),
        baseUrl:
            'https://suwilanjisinkamba184-cmd.github.io/High-tech-entertainment-/',
      );
  }

  static bool _isApprovedPlayerHost(String host) {
    final normalized = host.toLowerCase();
    const allowed = <String>[
      'youtube.com',
      'youtube-nocookie.com',
      'ytimg.com',
      'googlevideo.com',
      'google.com',
      'googleapis.com',
      'gstatic.com',
      'ggpht.com',
      'googleusercontent.com',
    ];
    return allowed.any(
      (domain) => normalized == domain || normalized.endsWith('.$domain'),
    );
  }

  void _handlePlayerMessage(String raw) {
    if (!mounted || _unavailableReported) return;
    try {
      final message = jsonDecode(raw);
      if (message is! Map) return;
      switch (message['type']) {
        case 'ready':
          setState(() {
            _ready = true;
            _status = 'Ready';
          });
          break;
        case 'state':
          final state = (message['value'] as num?)?.toInt();
          final label = switch (state) {
            1 => 'Playing',
            2 => 'Paused',
            3 => 'Buffering',
            0 => 'Finished',
            _ => 'Ready',
          };
          setState(() => _status = label);
          break;
        case 'error':
          // IFrame Player API errors: invalid ID, HTML5 failure, unavailable,
          // private/deleted, and embedding disabled. Never redirect as fallback.
          final code = (message['code'] as num?)?.toInt();
          if ({2, 5, 100, 101, 150}.contains(code)) {
            _reportUnavailable();
          } else if (code == 153) {
            // Error 153 is an embed-client identity/referrer problem, not proof
            // that the video itself is unavailable. Keep it in the catalogue.
            setState(
              () => _status =
                  'YouTube could not verify the embedded player identity. Check the connection and retry.',
            );
          } else {
            setState(() => _status = 'The embedded player reported an error.');
          }
          break;
      }
    } catch (_) {
      // Ignore malformed messages from the embedded document.
    }
  }

  void _reportUnavailable() {
    if (_unavailableReported) return;
    _unavailableReported = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onUnavailable();
    });
  }

  static String _playerDocument(String videoId) {
    final encodedId = jsonEncode(videoId);
    return '''
<!doctype html>
<html>
<head>
<meta name="viewport" content="width=device-width, initial-scale=1, maximum-scale=1">
<meta name="referrer" content="strict-origin-when-cross-origin">
<style>
html, body, #player { margin:0; padding:0; width:100%; height:100%; overflow:hidden; background:#050607; }
</style>
</head>
<body>
<div id="player"></div>
<script>
function hteSend(payload) {
  HteYouTubeBridge.postMessage(JSON.stringify(payload));
}
function onYouTubeIframeAPIReady() {
  new YT.Player('player', {
    width: '100%',
    height: '100%',
    videoId: $encodedId,
    playerVars: { playsinline: 1, rel: 0, controls: 1, fs: 1, enablejsapi: 1, origin: 'https://suwilanjisinkamba184-cmd.github.io' },
    events: {
      onReady: function() { hteSend({type:'ready'}); },
      onStateChange: function(event) { hteSend({type:'state', value:event.data}); },
      onError: function(event) { hteSend({type:'error', code:event.data}); }
    }
  });
}
var tag = document.createElement('script');
tag.src = 'https://www.youtube.com/iframe_api';
var first = document.getElementsByTagName('script')[0];
first.parentNode.insertBefore(tag, first);
</script>
</body>
</html>
''';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF050607),
      appBar: AppBar(
        backgroundColor: const Color(0xFF090B0E),
        foregroundColor: Colors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis),
            Text(
              widget.artist,
              style: const TextStyle(fontSize: 11, color: Color(0xFFBFC3C7)),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          AspectRatio(
            aspectRatio: 16 / 9,
            child: _controller == null
                ? const Center(
                    child: Text(
                      'This video is unavailable.',
                      style: TextStyle(color: Colors.white),
                    ),
                  )
                : WebViewWidget(controller: _controller!),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.verified_outlined,
                      color: Color(0xFFC5A45A),
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _ready
                            ? _status
                            : '$_status  HTE keeps playback inside the app.',
                        style: const TextStyle(
                          color: Color(0xFFBFC3C7),
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
                if (_status.contains('verify the embedded player identity') ||
                    _status.contains('reported an error'))
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: _controller == null
                          ? null
                          : () async {
                              setState(
                                () => _status = 'Retrying the embedded player…',
                              );
                              await _controller!.reload();
                            },
                      icon: const Icon(Icons.refresh),
                      label: const Text('Retry playback'),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
).hasMatch(widget.videoId)) {
      _reportUnavailable();
      return;
    }

    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFF050607))
      ..addJavaScriptChannel(
        'HteYouTubeBridge',
        onMessageReceived: (message) => _handlePlayerMessage(message.message),
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (request) {
            // The Flutter route itself must never navigate away. The IFrame is
            // allowed to load only from YouTube-controlled player hosts.
            if (request.isMainFrame) return NavigationDecision.prevent;
            final uri = Uri.tryParse(request.url);
            if (uri == null ||
                uri.scheme != 'https' ||
                !_isApprovedPlayerHost(uri.host)) {
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
        ),
      )
      ..loadHtmlString(
        _playerDocument(widget.videoId),
        baseUrl:
            'https://suwilanjisinkamba184-cmd.github.io/High-tech-entertainment-/',
      );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      unawaited(_pauseEmbeddedVideo());
    }
  }

  Future<void> _pauseEmbeddedVideo() async {
    try {
      await _controller?.runJavaScript(
        'window.hteYouTubePlayer?.pauseVideo();',
      );
    } catch (_) {
      // The WebView may already be disposing during an app lifecycle change.
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  static bool _isApprovedPlayerHost(String host) {
    final normalized = host.toLowerCase();
    const allowed = <String>[
      'youtube.com',
      'youtube-nocookie.com',
      'ytimg.com',
      'googlevideo.com',
      'google.com',
      'googleapis.com',
      'gstatic.com',
      'ggpht.com',
      'googleusercontent.com',
    ];
    return allowed.any(
      (domain) => normalized == domain || normalized.endsWith('.$domain'),
    );
  }

  void _handlePlayerMessage(String raw) {
    if (!mounted || _unavailableReported) return;
    try {
      final message = jsonDecode(raw);
      if (message is! Map) return;
      switch (message['type']) {
        case 'ready':
          setState(() {
            _ready = true;
            _status = 'Ready';
          });
          break;
        case 'state':
          final state = (message['value'] as num?)?.toInt();
          final label = switch (state) {
            1 => 'Playing',
            2 => 'Paused',
            3 => 'Buffering',
            0 => 'Finished',
            _ => 'Ready',
          };
          setState(() => _status = label);
          break;
        case 'error':
          // IFrame Player API errors: invalid ID, HTML5 failure, unavailable,
          // private/deleted, and embedding disabled. Never redirect as fallback.
          final code = (message['code'] as num?)?.toInt();
          if ({2, 5, 100, 101, 150}.contains(code)) {
            _reportUnavailable();
          } else if (code == 153) {
            // Error 153 is an embed-client identity/referrer problem, not proof
            // that the video itself is unavailable. Keep it in the catalogue.
            setState(
              () => _status =
                  'YouTube could not verify the embedded player identity. Check the connection and retry.',
            );
          } else {
            setState(() => _status = 'The embedded player reported an error.');
          }
          break;
      }
    } catch (_) {
      // Ignore malformed messages from the embedded document.
    }
  }

  void _reportUnavailable() {
    if (_unavailableReported) return;
    _unavailableReported = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onUnavailable();
    });
  }

  static String _playerDocument(String videoId) {
    final encodedId = jsonEncode(videoId);
    return '''
<!doctype html>
<html>
<head>
<meta name="viewport" content="width=device-width, initial-scale=1, maximum-scale=1">
<meta name="referrer" content="strict-origin-when-cross-origin">
<style>
html, body, #player { margin:0; padding:0; width:100%; height:100%; overflow:hidden; background:#050607; }
</style>
</head>
<body>
<div id="player"></div>
<script>
function hteSend(payload) {
  HteYouTubeBridge.postMessage(JSON.stringify(payload));
}
function onYouTubeIframeAPIReady() {
  window.hteYouTubePlayer = new YT.Player('player', {
    width: '100%',
    height: '100%',
    videoId: $encodedId,
    playerVars: { playsinline: 1, rel: 0, controls: 1, fs: 1, enablejsapi: 1, origin: 'https://suwilanjisinkamba184-cmd.github.io' },
    events: {
      onReady: function() { hteSend({type:'ready'}); },
      onStateChange: function(event) { hteSend({type:'state', value:event.data}); },
      onError: function(event) { hteSend({type:'error', code:event.data}); }
    }
  });
}
var tag = document.createElement('script');
tag.src = 'https://www.youtube.com/iframe_api';
var first = document.getElementsByTagName('script')[0];
first.parentNode.insertBefore(tag, first);
</script>
</body>
</html>
''';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF050607),
      appBar: AppBar(
        backgroundColor: const Color(0xFF090B0E),
        foregroundColor: Colors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis),
            Text(
              widget.artist,
              style: const TextStyle(fontSize: 11, color: Color(0xFFBFC3C7)),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          AspectRatio(
            aspectRatio: 16 / 9,
            child: _controller == null
                ? const Center(
                    child: Text(
                      'This video is unavailable.',
                      style: TextStyle(color: Colors.white),
                    ),
                  )
                : WebViewWidget(controller: _controller!),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.verified_outlined,
                      color: Color(0xFFC5A45A),
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _ready
                            ? _status
                            : '$_status  HTE keeps playback inside the app.',
                        style: const TextStyle(
                          color: Color(0xFFBFC3C7),
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
                if (_status.contains('verify the embedded player identity') ||
                    _status.contains('reported an error'))
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: _controller == null
                          ? null
                          : () async {
                              setState(
                                () => _status = 'Retrying the embedded player…',
                              );
                              await _controller!.reload();
                            },
                      icon: const Icon(Icons.refresh),
                      label: const Text('Retry playback'),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
).hasMatch(widget.videoId)) {
      _reportUnavailable();
      return;
    }

    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFF050607))
      ..addJavaScriptChannel(
        'HteYouTubeBridge',
        onMessageReceived: (message) => _handlePlayerMessage(message.message),
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (request) {
            // The Flutter route itself must never navigate away. The IFrame is
            // allowed to load only from YouTube-controlled player hosts.
            if (request.isMainFrame) return NavigationDecision.prevent;
            final uri = Uri.tryParse(request.url);
            if (uri == null ||
                uri.scheme != 'https' ||
                !_isApprovedPlayerHost(uri.host)) {
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
        ),
      )
      ..loadHtmlString(
        _playerDocument(widget.videoId),
        baseUrl:
            'https://suwilanjisinkamba184-cmd.github.io/High-tech-entertainment-/',
      );
  }

  static bool _isApprovedPlayerHost(String host) {
    final normalized = host.toLowerCase();
    const allowed = <String>[
      'youtube.com',
      'youtube-nocookie.com',
      'ytimg.com',
      'googlevideo.com',
      'google.com',
      'googleapis.com',
      'gstatic.com',
      'ggpht.com',
      'googleusercontent.com',
    ];
    return allowed.any(
      (domain) => normalized == domain || normalized.endsWith('.$domain'),
    );
  }

  void _handlePlayerMessage(String raw) {
    if (!mounted || _unavailableReported) return;
    try {
      final message = jsonDecode(raw);
      if (message is! Map) return;
      switch (message['type']) {
        case 'ready':
          setState(() {
            _ready = true;
            _status = 'Ready';
          });
          break;
        case 'state':
          final state = (message['value'] as num?)?.toInt();
          final label = switch (state) {
            1 => 'Playing',
            2 => 'Paused',
            3 => 'Buffering',
            0 => 'Finished',
            _ => 'Ready',
          };
          setState(() => _status = label);
          break;
        case 'error':
          // IFrame Player API errors: invalid ID, HTML5 failure, unavailable,
          // private/deleted, and embedding disabled. Never redirect as fallback.
          final code = (message['code'] as num?)?.toInt();
          if ({2, 5, 100, 101, 150}.contains(code)) {
            _reportUnavailable();
          } else if (code == 153) {
            // Error 153 is an embed-client identity/referrer problem, not proof
            // that the video itself is unavailable. Keep it in the catalogue.
            setState(
              () => _status =
                  'YouTube could not verify the embedded player identity. Check the connection and retry.',
            );
          } else {
            setState(() => _status = 'The embedded player reported an error.');
          }
          break;
      }
    } catch (_) {
      // Ignore malformed messages from the embedded document.
    }
  }

  void _reportUnavailable() {
    if (_unavailableReported) return;
    _unavailableReported = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onUnavailable();
    });
  }

  static String _playerDocument(String videoId) {
    final encodedId = jsonEncode(videoId);
    return '''
<!doctype html>
<html>
<head>
<meta name="viewport" content="width=device-width, initial-scale=1, maximum-scale=1">
<meta name="referrer" content="strict-origin-when-cross-origin">
<style>
html, body, #player { margin:0; padding:0; width:100%; height:100%; overflow:hidden; background:#050607; }
</style>
</head>
<body>
<div id="player"></div>
<script>
function hteSend(payload) {
  HteYouTubeBridge.postMessage(JSON.stringify(payload));
}
function onYouTubeIframeAPIReady() {
  new YT.Player('player', {
    width: '100%',
    height: '100%',
    videoId: $encodedId,
    playerVars: { playsinline: 1, rel: 0, controls: 1, fs: 1, enablejsapi: 1, origin: 'https://suwilanjisinkamba184-cmd.github.io' },
    events: {
      onReady: function() { hteSend({type:'ready'}); },
      onStateChange: function(event) { hteSend({type:'state', value:event.data}); },
      onError: function(event) { hteSend({type:'error', code:event.data}); }
    }
  });
}
var tag = document.createElement('script');
tag.src = 'https://www.youtube.com/iframe_api';
var first = document.getElementsByTagName('script')[0];
first.parentNode.insertBefore(tag, first);
</script>
</body>
</html>
''';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF050607),
      appBar: AppBar(
        backgroundColor: const Color(0xFF090B0E),
        foregroundColor: Colors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis),
            Text(
              widget.artist,
              style: const TextStyle(fontSize: 11, color: Color(0xFFBFC3C7)),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          AspectRatio(
            aspectRatio: 16 / 9,
            child: _controller == null
                ? const Center(
                    child: Text(
                      'This video is unavailable.',
                      style: TextStyle(color: Colors.white),
                    ),
                  )
                : WebViewWidget(controller: _controller!),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.verified_outlined,
                      color: Color(0xFFC5A45A),
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _ready
                            ? _status
                            : '$_status  HTE keeps playback inside the app.',
                        style: const TextStyle(
                          color: Color(0xFFBFC3C7),
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
                if (_status.contains('verify the embedded player identity') ||
                    _status.contains('reported an error'))
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: _controller == null
                          ? null
                          : () async {
                              setState(
                                () => _status = 'Retrying the embedded player…',
                              );
                              await _controller!.reload();
                            },
                      icon: const Icon(Icons.refresh),
                      label: const Text('Retry playback'),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
