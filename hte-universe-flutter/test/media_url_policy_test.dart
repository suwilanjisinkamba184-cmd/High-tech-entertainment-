import 'package:flutter_test/flutter_test.dart';
import 'package:hte_universe/src/media/media_url_policy.dart';

void main() {
  group('HTE media URL policy', () {
    test('accepts secure direct audio files', () {
      expect(
        HteMediaUrlPolicy.directAudioUri(
          'https://wqrxacjbsldbnoekbkbf.supabase.co/storage/v1/object/sign/hte-audio/music/track.mp3?token=temporary',
        ),
        isNotNull,
      );
    });

    test(
      'rejects cleartext and non-default ports on an otherwise valid HTE URL',
      () {
        const secureUrl =
            'https://wqrxacjbsldbnoekbkbf.supabase.co/storage/v1/object/sign/hte-audio/music/track.mp3?token=temporary';
        expect(HteMediaUrlPolicy.directAudioUri(secureUrl), isNotNull);
        expect(
          HteMediaUrlPolicy.directAudioUri(
            secureUrl.replaceFirst('https://', 'http://'),
          ),
          isNull,
        );
        expect(
          HteMediaUrlPolicy.directAudioUri(
            secureUrl.replaceFirst('.supabase.co/', '.supabase.co:8443/'),
          ),
          isNull,
        );
        expect(HteMediaUrlPolicy.directAudioUri('not a url'), isNull);
      },
    );

    test(
      'rejects direct media files hosted outside HTE storage or in the wrong bucket',
      () {
        expect(
          HteMediaUrlPolicy.directAudioUri(
            'https://attacker.example/track.mp3',
          ),
          isNull,
        );
        expect(
          HteMediaUrlPolicy.directVideoUri('https://cdn.example.com/clip.mp4'),
          isNull,
        );
        expect(
          HteMediaUrlPolicy.directAudioUri(
            'https://wqrxacjbsldbnoekbkbf.supabase.co/storage/v1/object/public/hte-video/audio/track.mp3',
          ),
          isNull,
        );
      },
    );

    test('temporary downloads require a signed private staging URL', () {
      expect(
        HteMediaUrlPolicy.temporaryDownloadUri(
          'https://wqrxacjbsldbnoekbkbf.supabase.co/storage/v1/object/sign/hte-download-temp/requests/abc.mp3?token=secret',
        ),
        isNotNull,
      );
      expect(
        HteMediaUrlPolicy.temporaryDownloadUri(
          'https://wqrxacjbsldbnoekbkbf.supabase.co/storage/v1/object/public/hte-audio/downloads/track.mp3',
        ),
        isNull,
      );
      expect(
        HteMediaUrlPolicy.temporaryDownloadUri(
          'https://wqrxacjbsldbnoekbkbf.supabase.co/storage/v1/object/sign/hte-download-temp/requests/abc.mp3',
        ),
        isNull,
      );
      expect(
        HteMediaUrlPolicy.temporaryDownloadUri(
          'https://attacker.example/storage/v1/object/sign/hte-download-temp/requests/abc.mp3?token=secret',
        ),
        isNull,
      );
    });

    test('does not treat Spotify or YouTube pages as direct audio', () {
      expect(
        HteMediaUrlPolicy.directAudioUri(
          'https://open.spotify.com/track/1234567890123456789012',
        ),
        isNull,
      );
      expect(
        HteMediaUrlPolicy.directAudioUri(
          'https://www.youtube.com/watch?v=abcdefghijk',
        ),
        isNull,
      );
    });

    test('accepts direct hosted video files but rejects provider pages', () {
      expect(
        HteMediaUrlPolicy.directVideoUri(
          'https://wqrxacjbsldbnoekbkbf.supabase.co/storage/v1/object/public/hte-video/videos/clip.mp4',
        ),
        isNotNull,
      );
      expect(
        HteMediaUrlPolicy.directVideoUri(
          'https://wqrxacjbsldbnoekbkbf.supabase.co/storage/v1/object/public/hte-video/videos/live.m3u8',
        ),
        isNotNull,
      );
      expect(
        HteMediaUrlPolicy.directVideoUri(
          'https://wqrxacjbsldbnoekbkbf.supabase.co/storage/v1/object/public/hte-video/videos/stream.mpd',
        ),
        isNotNull,
      );
      expect(
        HteMediaUrlPolicy.directVideoUri(
          'https://www.youtube.com/watch?v=abcdefghijk',
        ),
        isNull,
      );
      expect(
        HteMediaUrlPolicy.directVideoUri(
          'https://wqrxacjbsldbnoekbkbf.supabase.co/storage/v1/object/public/hte-video/videos/page.html',
        ),
        isNull,
      );
    });

    test('video downloads require an explicit HTE file, not a stream manifest', () {
      expect(
        HteMediaUrlPolicy.approvedVideoDownloadUri(
          'https://wqrxacjbsldbnoekbkbf.supabase.co/storage/v1/object/public/hte-video/videos/approved.mp4',
        ),
        isNotNull,
      );
      expect(
        HteMediaUrlPolicy.approvedVideoDownloadUri(
          'https://wqrxacjbsldbnoekbkbf.supabase.co/storage/v1/object/public/hte-video/videos/live.m3u8',
        ),
        isNull,
      );
      expect(
        HteMediaUrlPolicy.approvedVideoDownloadUri(
          'https://www.youtube.com/watch?v=abcdefghijk',
        ),
        isNull,
      );
    });

    test('extracts YouTube IDs and returns resilient poster candidates', () {
      const videoUrl = 'https://youtu.be/abcdefghijk';
      expect(HteMediaUrlPolicy.youtubeVideoId(videoUrl), 'abcdefghijk');
      expect(
        HteMediaUrlPolicy.youtubeThumbnailCandidates(
          videoUrl,
        ).map((uri) => uri.path),
        [
          '/vi/abcdefghijk/hqdefault.jpg',
          '/vi/abcdefghijk/sddefault.jpg',
          '/vi/abcdefghijk/mqdefault.jpg',
          '/vi/abcdefghijk/default.jpg',
          '/vi/abcdefghijk/maxresdefault.jpg',
        ],
      );
    });

    test('resolves YouTube-backed music tracks to official player IDs', () {
      expect(
        HteMediaUrlPolicy.youtubeTrackId(
          sourceUrl: 'https://youtu.be/abcdefghijk',
        ),
        'abcdefghijk',
      );
      expect(
        HteMediaUrlPolicy.youtubeTrackId(
          audioUrl: 'https://example.com/track.mp3',
          sourceUrl: 'https://www.youtube.com/watch?v=abcdefghijk',
        ),
        'abcdefghijk',
      );
      expect(
        HteMediaUrlPolicy.youtubeTrackId(
          sourceUrl: 'https://youtube.evil/watch?v=abcdefghijk',
        ),
        isNull,
      );
    });

    test('rejects malformed YouTube identifiers', () {
      expect(
        HteMediaUrlPolicy.youtubeVideoId(
          'https://www.youtube.com/watch?v=short',
        ),
        isNull,
      );
      expect(
        HteMediaUrlPolicy.youtubeThumbnailCandidates(
          'https://example.com/video',
        ),
        isEmpty,
      );
    });
    test('does not accept a misleading www host inside the hostname', () {
      expect(
        HteMediaUrlPolicy.youtubeVideoId(
          'https://youtube.www.com/watch?v=abcdefghijk',
        ),
        isNull,
      );
    });

    test('malformed URL decoding returns null without throwing', () {
      const malformedQuery = 'https://www.youtube.com/watch?v=%E0%A4%A';
      const malformedPath = 'https://youtu.be/%E0%A4%A';
      expect(HteMediaUrlPolicy.youtubeVideoId(malformedQuery), isNull);
      expect(HteMediaUrlPolicy.youtubeVideoId(malformedPath), isNull);
      expect(
        HteMediaUrlPolicy.youtubeThumbnailCandidates(malformedQuery),
        isEmpty,
      );
    });
  });

  group('Spotify provider URL policy', () {
    test('canonicalises a valid Spotify track URL', () {
      expect(
        HteMediaUrlPolicy.spotifyTrackUri(
          'https://open.spotify.com/intl-en/track/4uLU6hMCjMI75M1A2tKUQC?si=example',
        ).toString(),
        'https://open.spotify.com/track/4uLU6hMCjMI75M1A2tKUQC',
      );
    });

    test('rejects non-track Spotify pages and non-canonical hosts', () {
      expect(
        HteMediaUrlPolicy.spotifyTrackUri(
          'https://open.spotify.com/album/4uLU6hMCjMI75M1A2tKUQC',
        ),
        isNull,
      );
      expect(
        HteMediaUrlPolicy.spotifyTrackUri(
          'https://spotify.com/track/4uLU6hMCjMI75M1A2tKUQC',
        ),
        isNull,
      );
      expect(
        HteMediaUrlPolicy.spotifyTrackUri(
          'http://open.spotify.com/track/4uLU6hMCjMI75M1A2tKUQC',
        ),
        isNull,
      );
    });

    test(
      'canonicalises Spotify albums and artist profiles for provider handoff',
      () {
        expect(
          HteMediaUrlPolicy.spotifyResourceUri(
            'https://open.spotify.com/intl-en/album/4uLU6hMCjMI75M1A2tKUQC?si=example',
          ).toString(),
          'https://open.spotify.com/album/4uLU6hMCjMI75M1A2tKUQC',
        );
        expect(
          HteMediaUrlPolicy.spotifyResourceUri(
            'spotify:artist:4uLU6hMCjMI75M1A2tKUQC',
          ).toString(),
          'https://open.spotify.com/artist/4uLU6hMCjMI75M1A2tKUQC',
        );
        expect(
          HteMediaUrlPolicy.spotifyTrackUri(
            'https://open.spotify.com/album/4uLU6hMCjMI75M1A2tKUQC',
          ),
          isNull,
        );
      },
    );

    test(
      'rejects lookalike Spotify hosts and malformed provider resources',
      () {
        expect(
          HteMediaUrlPolicy.spotifyResourceUri(
            'https://open.spotify.com.evil/album/4uLU6hMCjMI75M1A2tKUQC',
          ),
          isNull,
        );
        expect(
          HteMediaUrlPolicy.spotifyResourceUri(
            'https://open.spotify.com/album/not-a-valid-id',
          ),
          isNull,
        );
        expect(
          HteMediaUrlPolicy.youtubeChannelUri(
            'https://youtube.com.evil/@LJuniorZM',
          ),
          isNull,
        );
      },
    );

    test('accepts official YouTube artist channel directory links only', () {
      expect(
        HteMediaUrlPolicy.youtubeChannelUri(
          'https://www.youtube.com/@LJuniorZM',
        ),
        isNotNull,
      );
      expect(
        HteMediaUrlPolicy.youtubeChannelUri('https://youtube.evil/@LJuniorZM'),
        isNull,
      );
      expect(
        HteMediaUrlPolicy.youtubeChannelUri('https://youtu.be/abcdefghijk'),
        isNull,
      );
    });

    test('rejects malformed track identifiers and credential-bearing URLs', () {
      expect(
        HteMediaUrlPolicy.spotifyTrackUri(
          'https://open.spotify.com/track/not-a-track-id',
        ),
        isNull,
      );
      expect(
        HteMediaUrlPolicy.spotifyTrackUri(
          'https://user:password@open.spotify.com/track/4uLU6hMCjMI75M1A2tKUQC',
        ),
        isNull,
      );
    });
  });
}
