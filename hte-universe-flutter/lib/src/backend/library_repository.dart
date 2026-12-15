import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'catalogue_repository.dart';

class HtePlaylist {
  const HtePlaylist({
    required this.id,
    required this.name,
    this.description,
    this.isPublic = false,
    this.updatedAt,
    this.trackCount = 0,
  });

  final String id;
  final String name;
  final String? description;
  final bool isPublic;
  final DateTime? updatedAt;
  final int trackCount;

  factory HtePlaylist.fromJson(
    Map<String, dynamic> json, {
    int trackCount = 0,
  }) => HtePlaylist(
    id: json['id']?.toString() ?? '',
    name: json['name']?.toString() ?? 'Untitled playlist',
    description: json['description']?.toString(),
    isPublic: json['is_public'] == true,
    updatedAt: DateTime.tryParse(json['updated_at']?.toString() ?? ''),
    trackCount: trackCount,
  );
}

class HteLibrarySnapshot {
  const HteLibrarySnapshot({
    this.favourites = const [],
    this.playlists = const [],
  });

  final List<HteTrack> favourites;
  final List<HtePlaylist> playlists;
}

/// User-scoped library queries. Supabase RLS remains the authority for every
/// read and write; the client never uses a service-role credential.
class HteLibraryRepository {
  HteLibraryRepository({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  static final ValueNotifier<int> revision = ValueNotifier<int>(0);

  final SupabaseClient _client;

  String _requireUserId() {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      throw StateError('Sign in is required for your library.');
    }
    return userId;
  }

  Future<HteLibrarySnapshot> load() async {
    final userId = _requireUserId();
    final favouriteRows = await _client
        .from('user_favorites')
        .select('track_id,created_at')
        .eq('user_id', userId)
        .order('created_at', ascending: false);
    final favouriteIds = favouriteRows
        .map((row) => row['track_id'].toString())
        .toList(growable: false);

    final favourites = await _loadTracks(favouriteIds);
    final playlists = await _loadPlaylists(userId);
    return HteLibrarySnapshot(favourites: favourites, playlists: playlists);
  }

  Future<List<HtePlaylist>> loadPlaylists() async {
    return _loadPlaylists(_requireUserId());
  }

  Future<List<HtePlaylist>> _loadPlaylists(String userId) async {
    final rows = await _client
        .from('playlists')
        .select('id,name,description,is_public,updated_at')
        .eq('user_id', userId)
        .order('updated_at', ascending: false);
    final ids = rows.map((row) => row['id'].toString()).toList(growable: false);
    final counts = <String, int>{};

    if (ids.isNotEmpty) {
      final countRows = await _client
          .from('playlist_tracks')
          .select('playlist_id')
          .inFilter('playlist_id', ids);
      for (final row in countRows) {
        final id = row['playlist_id']?.toString();
        if (id != null) counts[id] = (counts[id] ?? 0) + 1;
      }
    }

    return rows
        .map((row) {
          final data = Map<String, dynamic>.from(row as Map);
          final id = data['id']?.toString() ?? '';
          return HtePlaylist.fromJson(data, trackCount: counts[id] ?? 0);
        })
        .toList(growable: false);
  }

  Future<List<HteTrack>> loadPlaylistTracks(String playlistId) async {
    _requireUserId();
    final rows = await _client
        .from('playlist_tracks')
        .select('track_id,position')
        .eq('playlist_id', playlistId)
        .order('position');
    final ids = rows
        .map((row) => row['track_id'].toString())
        .toList(growable: false);
    return _loadTracks(ids);
  }

  Future<List<HteTrack>> _loadTracks(List<String> ids) async {
    if (ids.isEmpty) return const [];
    final rows = await _client
        .from('tracks')
        .select(
          'id,title,artist,genre,audio_url,source_url,source_platform,cover_url,duration_seconds',
        )
        .eq('is_published', true)
        .inFilter('id', ids);
    final byId = <String, HteTrack>{};
    for (final row in rows) {
      final data = Map<String, dynamic>.from(row as Map);
      final track = HteTrack.fromJson(data);
      byId[track.id] = track;
    }
    return ids
        .map((id) => byId[id])
        .whereType<HteTrack>()
        .toList(growable: false);
  }

  Future<void> addFavorite(String trackId) async {
    final userId = _requireUserId();
    await _client.from('user_favorites').upsert({
      'user_id': userId,
      'track_id': trackId,
    }, onConflict: 'user_id,track_id');
    _notifyChanged();
  }

  Future<void> removeFavorite(String trackId) async {
    final userId = _requireUserId();
    await _client
        .from('user_favorites')
        .delete()
        .eq('user_id', userId)
        .eq('track_id', trackId);
    _notifyChanged();
  }

  Future<HtePlaylist> createPlaylist({
    required String name,
    String? description,
  }) async {
    final userId = _requireUserId();
    final cleanName = name.trim();
    if (cleanName.isEmpty) {
      throw ArgumentError.value(name, 'name', 'Playlist name is required.');
    }
    final cleanDescription = description?.trim();
    final row = await _client
        .from('playlists')
        .insert({
          'user_id': userId,
          'name': cleanName,
          'description': cleanDescription == null || cleanDescription.isEmpty
              ? null
              : cleanDescription,
          'is_public': false,
        })
        .select('id,name,description,is_public,updated_at')
        .single();
    _notifyChanged();
    return HtePlaylist.fromJson(Map<String, dynamic>.from(row as Map));
  }

  Future<void> renamePlaylist({
    required String playlistId,
    required String name,
    String? description,
  }) async {
    final userId = _requireUserId();
    final cleanName = name.trim();
    if (cleanName.isEmpty) {
      throw ArgumentError.value(name, 'name', 'Playlist name is required.');
    }
    final cleanDescription = description?.trim();
    await _client
        .from('playlists')
        .update({
          'name': cleanName,
          'description': cleanDescription == null || cleanDescription.isEmpty
              ? null
              : cleanDescription,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('id', playlistId)
        .eq('user_id', userId);
    _notifyChanged();
  }

  Future<void> deletePlaylist(String playlistId) async {
    final userId = _requireUserId();
    await _client
        .from('playlists')
        .delete()
        .eq('id', playlistId)
        .eq('user_id', userId);
    _notifyChanged();
  }

  Future<void> addTrackToPlaylist(String playlistId, String trackId) async {
    final userId = _requireUserId();
    final existing = await _client
        .from('playlist_tracks')
        .select('track_id')
        .eq('playlist_id', playlistId)
        .eq('track_id', trackId)
        .maybeSingle();
    if (existing == null) {
      final positions = await _client
          .from('playlist_tracks')
          .select('position')
          .eq('playlist_id', playlistId)
          .order('position', ascending: false)
          .limit(1);
      final nextPosition = positions.isEmpty
          ? 0
          : ((positions.first['position'] as num?)?.toInt() ?? -1) + 1;

      await _client.from('playlist_tracks').insert({
        'playlist_id': playlistId,
        'track_id': trackId,
        'position': nextPosition,
      });
    }

    // The membership insert is already committed. Always notify observers even
    // if the secondary playlist timestamp update fails; a retry sees the
    // existing membership and repairs the timestamp without inserting twice.
    try {
      await _touchPlaylist(playlistId, userId);
    } finally {
      _notifyChanged();
    }
  }

  Future<void> removeTrackFromPlaylist(
    String playlistId,
    String trackId,
  ) async {
    final userId = _requireUserId();
    await _client
        .from('playlist_tracks')
        .delete()
        .eq('playlist_id', playlistId)
        .eq('track_id', trackId);
    try {
      await _touchPlaylist(playlistId, userId);
    } finally {
      // Deletion has already committed; refresh observers even if timestamp
      // maintenance fails so the removed item does not remain visible.
      _notifyChanged();
    }
  }

  Future<void> _touchPlaylist(String playlistId, String userId) async {
    await _client
        .from('playlists')
        .update({'updated_at': DateTime.now().toUtc().toIso8601String()})
        .eq('id', playlistId)
        .eq('user_id', userId);
  }

  void _notifyChanged() {
    revision.value++;
  }
}
