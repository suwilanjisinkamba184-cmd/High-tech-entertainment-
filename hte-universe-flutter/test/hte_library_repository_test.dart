import 'package:flutter_test/flutter_test.dart';
import 'package:hte_universe/src/backend/library_repository.dart';

void main() {
  group('HtePlaylist', () {
    test('maps playlist metadata and the current track count', () {
      final playlist = HtePlaylist.fromJson(
        {
          'id': 'playlist-1',
          'name': 'Road Mix',
          'description': 'Songs for the road',
          'is_public': false,
          'updated_at': '2026-12-02T10:00:00Z',
        },
        trackCount: 4,
      );

      expect(playlist.id, 'playlist-1');
      expect(playlist.name, 'Road Mix');
      expect(playlist.description, 'Songs for the road');
      expect(playlist.isPublic, isFalse);
      expect(playlist.trackCount, 4);
      expect(playlist.updatedAt, DateTime.utc(2026, 12, 2, 10));
    });
  });
}
