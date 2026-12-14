import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Flutter-owned route hosting the native Media3 surface for HTE originals.
class HteHostedVideoPlayerPage extends StatelessWidget {
  const HteHostedVideoPlayerPage({
    required this.mediaId,
    required this.sourceUrl,
    required this.title,
    required this.artist,
    super.key,
  });

  final String mediaId;
  final String sourceUrl;
  final String title;
  final String artist;

  @override
  Widget build(BuildContext context) {
    final supportedPlatform = defaultTargetPlatform == TargetPlatform.android;
    return Scaffold(
      backgroundColor: const Color(0xFF050607),
      appBar: AppBar(
        backgroundColor: const Color(0xFF090B0E),
        foregroundColor: Colors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
            Text(artist, style: const TextStyle(fontSize: 11, color: Color(0xFFBFC3C7))),
          ],
        ),
      ),
      body: Column(
        children: [
          AspectRatio(
            aspectRatio: 16 / 9,
            child: supportedPlatform
                ? AndroidView(
                    viewType: 'hte.universe/video_player',
                    creationParams: {
                      'mediaId': mediaId,
                      'sourceUrl': sourceUrl,
                    },
                    creationParamsCodec: const StandardMessageCodec(),
                  )
                : const Center(
                    child: Text(
                      'HTE video playback is available on Android.',
                      style: TextStyle(color: Color(0xFFBFC3C7)),
                    ),
                  ),
          ),
          const Padding(
            padding: EdgeInsets.all(14),
            child: Row(
              children: [
                Icon(Icons.verified_outlined, color: Color(0xFFC5A45A), size: 18),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Original HTE video · played inside HTE Universe with Media3.',
                    style: TextStyle(color: Color(0xFFBFC3C7), fontSize: 12),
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
