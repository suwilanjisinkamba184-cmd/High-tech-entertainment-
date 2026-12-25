import 'package:flutter_test/flutter_test.dart';
import 'package:hte_universe/src/media/poster_candidates.dart';

void main() {
  group('HTE poster fallback candidates', () {
    test(
      'a CDN filename cannot suppress the YouTube thumbnail of the same quality',
      () {
        const videoUrl = 'https://www.youtube.com/watch?v=abcdefghijk';
        final candidates = htePosterCandidates(
          suppliedThumbnailUrl: 'https://cdn.example.com/posters/hqdefault.jpg',
          videoUrl: videoUrl,
        );

        expect(
          candidates.first,
          'https://cdn.example.com/posters/hqdefault.jpg',
        );
        expect(
          candidates,
          contains('https://img.youtube.com/vi/abcdefghijk/hqdefault.jpg'),
        );
        expect(candidates.length, 6);
      },
    );

    test(
      'keeps the supplied poster when the YouTube URL has malformed escapes',
      () {
        final candidates = htePosterCandidates(
          suppliedThumbnailUrl: 'https://cdn.example.com/posters/fallback.jpg',
          videoUrl: 'https://www.youtube.com/watch?v=%E0%A4%A',
        );

        expect(candidates, ['https://cdn.example.com/posters/fallback.jpg']);
      },
    );

    test('removes exact duplicate URLs only', () {
      final candidates = htePosterCandidates(
        suppliedThumbnailUrl:
            'https://img.youtube.com/vi/abcdefghijk/hqdefault.jpg',
        videoUrl: 'https://www.youtube.com/watch?v=abcdefghijk',
      );

      expect(candidates.length, 5);
      expect(
        candidates
            .where(
              (url) =>
                  url == 'https://img.youtube.com/vi/abcdefghijk/hqdefault.jpg',
            )
            .length,
        1,
      );
    });
  });
}
