import 'package:flutter_test/flutter_test.dart';
import 'package:hte_universe/src/backend/catalogue_repository.dart';

void main() {
  group('HTE catalogue models', () {
    test('track parses nullable media metadata and duration', () {
      final track = HteTrack.fromJson({
        'id': 'track-1',
        'title': 'Golden Hour',
        'artist': 'L Junior ZM',
        'genre': 'Afrobeat',
        'audio_url': 'https://cdn.example.com/golden-hour.mp3',
        'source_url': 'https://cdn.example.com/golden-hour.mp3',
        'source_platform': 'direct',
        'cover_url': 'https://cdn.example.com/cover.jpg',
        'duration_seconds': 184,
      });

      expect(track.id, 'track-1');
      expect(track.title, 'Golden Hour');
      expect(track.artist, 'L Junior ZM');
      expect(track.durationSeconds, 184);
      expect(track.audioUrl, 'https://cdn.example.com/golden-hour.mp3');
    });

    test('track parses download rights and branded export metadata', () {
      final track = HteTrack.fromJson({
        'id': 'track-approved',
        'title': 'Approved track',
        'artist': 'HTE',
        'download_allowed': true,
        'download_branding_status': 'ready',
        'branded_audio_url':
            'https://wqrxacjbsldbnoekbkbf.supabase.co/storage/v1/object/public/hte-audio/downloads/approved.mp3',
        'audio_url':
            'https://wqrxacjbsldbnoekbkbf.supabase.co/storage/v1/object/public/hte-audio/masters/raw-master.mp3',
      });

      expect(track.downloadAllowed, isTrue);
      expect(track.downloadBrandingStatus, 'ready');
      expect(canRequestHteTrackDownload(track), isTrue);
    });

    test('track download requires rights approval and completed branding', () {
      final notAllowed = HteTrack.fromJson({
        'id': 'track-blocked',
        'title': 'Blocked track',
        'artist': 'HTE',
        'download_allowed': false,
        'download_branding_status': 'ready',
        'branded_audio_url':
            'https://wqrxacjbsldbnoekbkbf.supabase.co/storage/v1/object/public/hte-audio/downloads/blocked.mp3',
      });
      final brandingPending = HteTrack.fromJson({
        'id': 'track-pending',
        'title': 'Pending track',
        'artist': 'HTE',
        'download_allowed': true,
        'download_branding_status': 'pending',
        'branded_audio_url':
            'https://wqrxacjbsldbnoekbkbf.supabase.co/storage/v1/object/public/hte-audio/downloads/pending.mp3',
      });
      final rawOnly = HteTrack.fromJson({
        'id': 'track-raw',
        'title': 'Raw only',
        'artist': 'HTE',
        'download_allowed': true,
        'download_branding_status': 'ready',
        'audio_url':
            'https://wqrxacjbsldbnoekbkbf.supabase.co/storage/v1/object/public/hte-audio/masters/raw.mp3',
      });

      expect(canRequestHteTrackDownload(notAllowed), isFalse);
      expect(canRequestHteTrackDownload(brandingPending), isFalse);
      expect(canRequestHteTrackDownload(rawOnly), isFalse);
    });

    test('video parses YouTube metadata and download URL', () {
      final video = HteVideo.fromJson({
        'id': 'video-1',
        'title': 'Studio Session',
        'video_url': 'https://youtu.be/abcdefghijk',
        'source_platform': 'upload',
        'youtube_id': 'abcdefghijk',
        'thumbnail_url': 'https://img.youtube.com/vi/abcdefghijk/hqdefault.jpg',
        'download_url':
            'https://wqrxacjbsldbnoekbkbf.supabase.co/storage/v1/object/public/hte-video/videos/studio-session.mp4',
      });

      expect(video.youtubeId, 'abcdefghijk');
      expect(video.videoUrl, 'https://youtu.be/abcdefghijk');
      expect(
        resolveHteVideoDownloadUri(video).toString(),
        'https://wqrxacjbsldbnoekbkbf.supabase.co/storage/v1/object/public/hte-video/videos/studio-session.mp4',
      );
    });

    test('video playback URL is never used as a download fallback', () {
      final video = HteVideo.fromJson({
        'id': 'video-2',
        'title': 'Direct playback only',
        'source_platform': 'upload',
        'video_url':
            'https://wqrxacjbsldbnoekbkbf.supabase.co/storage/v1/object/public/hte-video/videos/clip.mp4',
        'download_url': null,
      });

      expect(resolveHteVideoDownloadUri(video), isNull);
    });

    test('rejects provider pages and insecure approved download URLs', () {
      final providerVideo = HteVideo.fromJson({
        'id': 'video-3',
        'title': 'Provider video',
        'video_url': 'https://youtu.be/abcdefghijk',
        'download_url': 'https://www.youtube.com/watch?v=abcdefghijk',
      });
      final insecureVideo = HteVideo.fromJson({
        'id': 'video-4',
        'title': 'Insecure download',
        'video_url':
            'https://wqrxacjbsldbnoekbkbf.supabase.co/storage/v1/object/public/hte-video/videos/clip.mp4',
        'download_url':
            'http://wqrxacjbsldbnoekbkbf.supabase.co/storage/v1/object/public/hte-video/videos/clip.mp4',
      });

      expect(resolveHteVideoDownloadUri(providerVideo), isNull);
      expect(resolveHteVideoDownloadUri(insecureVideo), isNull);
    });

    test(
      'artist rows include verified YouTube and Spotify directory links',
      () {
        final artist = HteArtist.fromJson({
          'id': 'artist-links',
          'name': 'L Junior ZM',
          'slug': 'l-junior-zm',
          'youtube_url': 'https://www.youtube.com/@LJuniorZM',
          'spotify_url':
              'https://open.spotify.com/artist/4uLU6hMCjMI75M1A2tKUQC',
        });

        expect(artist.youtubeUrl, 'https://www.youtube.com/@LJuniorZM');
        expect(
          artist.spotifyUrl,
          'https://open.spotify.com/artist/4uLU6hMCjMI75M1A2tKUQC',
        );
      },
    );

    test('release and artist rows tolerate optional fields', () {
      final release = HteRelease.fromJson({
        'id': 'release-1',
        'title': 'The Golden Vocals',
        'slug': 'golden-vocals',
        'cover_url': null,
      });
      final artist = HteArtist.fromJson({
        'id': 'artist-1',
        'name': 'L Junior ZM',
        'slug': 'l-junior-zm',
        'bio': null,
        'image_url': null,
      });

      expect(release.title, 'The Golden Vocals');
      expect(release.slug, 'golden-vocals');
      expect(artist.name, 'L Junior ZM');
      expect(artist.bio, isNull);
    });
  });
}
