import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'founder_access_policy.dart';
import 'hte_theme.dart';
import 'media/android_audio_playback_port.dart';
import 'media/hosted_video_player.dart';
import 'media/media_models.dart';
import 'media/media_url_policy.dart';
import 'media/youtube_iframe_player.dart';

/// Owner console. The role RPC controls presentation and database RLS protects
/// every query and mutation performed by this page.
class HteFounderStudioPage extends StatefulWidget {
  const HteFounderStudioPage({super.key});

  @override
  State<HteFounderStudioPage> createState() => _HteFounderStudioPageState();
}

class _HteFounderStudioPageState extends State<HteFounderStudioPage>
    with WidgetsBindingObserver {
  final SupabaseClient _client = Supabase.instance.client;
  static const MethodChannel _platformTools = MethodChannel(
    'hte.universe/platform_tools',
  );
  static const _sections = [
    'Overview',
    'Music',
    'Videos',
    'Artists',
    'Releases',
    'Bookings',
    'Inbox',
    'Analytics',
    'AI Ad Studio',
    'Marketing',
    'Download branding',
  ];
  int _selected = 0;
  bool _loading = true;
  bool _busy = false;
  String? _error;
  List<Map<String, dynamic>> _rows = [];
  Map<String, dynamic> _summary = {};
  List<Map<String, dynamic>> _socialConnections = [];
  List<Map<String, dynamic>> _voices = [];
  Map<String, dynamic>? _downloadBranding;
  int _loadGeneration = 0;
  StreamSubscription<AuthState>? _authSubscription;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _authSubscription = _client.auth.onAuthStateChange.listen((_) {
      unawaited(_refreshOwnerAccess());
    });
    unawaited(_refreshOwnerAccess());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_refreshOwnerAccess());
    }
  }

  Future<void> _refreshOwnerAccess() async {
    final generation = ++_loadGeneration;
    final requestedUserId = _client.auth.currentUser?.id;
    _clearOwnerData();

    if (requestedUserId == null) {
      _denyOwnerAccess();
      return;
    }

    try {
      final role = await _client.rpc('hte_my_role');
      if (!mounted || generation != _loadGeneration) return;
      if (!hasFounderStudioAccess(
        requestedUserId: requestedUserId,
        currentUserId: _client.auth.currentUser?.id,
        role: role?.toString(),
      )) {
        _denyOwnerAccess();
        return;
      }
      await _load(verifiedUserId: requestedUserId);
    } catch (_) {
      if (!mounted || generation != _loadGeneration) return;
      _denyOwnerAccess();
    }
  }

  void _clearOwnerData() {
    if (!mounted) return;
    setState(() {
      _rows = [];
      _summary = {};
      _socialConnections = [];
      _voices = [];
      _downloadBranding = null;
      _busy = false;
      _loading = true;
      _error = null;
    });
  }

  void _denyOwnerAccess() {
    if (!mounted) return;
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
      return;
    }
    setState(() {
      _rows = [];
      _summary = {};
      _socialConnections = [];
      _voices = [];
      _downloadBranding = null;
      _loading = false;
      _error = 'Founder Studio is available only to the verified HTE owner.';
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    final subscription = _authSubscription;
    if (subscription != null) unawaited(subscription.cancel());
    _loadGeneration++;
    super.dispose();
  }

  Future<void> _load({String? verifiedUserId}) async {
    final generation = ++_loadGeneration;
    final selectedSection = _sections[_selected];
    var summary = <String, dynamic>{};
    var socialConnections = <Map<String, dynamic>>[];
    var voices = <Map<String, dynamic>>[];
    Map<String, dynamic>? downloadBranding;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final user = _client.auth.currentUser;
      if (user == null) {
        throw StateError('Sign in with the owner account to continue.');
      }
      final requestedUserId = user.id;
      if (verifiedUserId != null && verifiedUserId != requestedUserId) {
        throw StateError('The signed-in account changed during verification.');
      }
      if (verifiedUserId == null) {
        final role = await _client.rpc('hte_my_role');
        if (!hasFounderStudioAccess(
          requestedUserId: requestedUserId,
          currentUserId: _client.auth.currentUser?.id,
          role: role?.toString(),
        )) {
          throw StateError(
            'Founder Studio is available only to the HTE owner account.',
          );
        }
      }
      dynamic result;
      switch (selectedSection) {
        case 'Overview':
          final values = await Future.wait<dynamic>([
            _client.from('tracks').select('id,is_published'),
            _client.from('videos').select('id,is_published'),
            _client.from('bookings').select('id,status'),
            _client.from('contact_messages').select('id'),
          ]);
          summary = {
            'Music drafts': (values[0] as List)
                .where((x) => x['is_published'] != true)
                .length,
            'Videos awaiting approval': (values[1] as List)
                .where((x) => x['is_published'] != true)
                .length,
            'Booking requests': (values[2] as List)
                .where((x) => x['status'] == 'pending')
                .length,
            'Inbox messages': (values[3] as List).length,
          };
          result = <dynamic>[];
          break;
        case 'Music':
          result = await _client
              .from('tracks')
              .select()
              .order('created_at', ascending: false);
          break;
        case 'Videos':
          result = await _client
              .from('videos')
              .select()
              .order('created_at', ascending: false);
          break;
        case 'Artists':
          result = await _client
              .from('artists')
              .select()
              .order('created_at', ascending: false);
          break;
        case 'Releases':
          result = await _client
              .from('releases')
              .select()
              .order('created_at', ascending: false);
          break;
        case 'Bookings':
          result = await _client
              .from('bookings')
              .select()
              .order('created_at', ascending: false);
          break;
        case 'Inbox':
          result = await _client
              .from('contact_messages')
              .select()
              .order('created_at', ascending: false);
          break;
        case 'AI Ad Studio':
          result = await _client
              .from('audio_ads')
              .select()
              .order('created_at', ascending: false);
          try {
            final fetchedVoices = await _platformTools
                .invokeListMethod<dynamic>('getAdVoices');
            voices =
                fetchedVoices
                    ?.whereType<Map>()
                    .map((row) => Map<String, dynamic>.from(row))
                    .toList() ??
                [];
          } catch (_) {
            voices = [];
          }
          break;
        case 'Download branding':
          downloadBranding = await _platformTools
              .invokeMapMethod<String, dynamic>('getDownloadBrandingSettings');
          summary = {
            'Download ident': downloadBranding?['is_active'] == true
                ? 'Active'
                : 'Not set',
          };
          result = <dynamic>[];
          break;
        case 'Marketing':
          final values = await Future.wait<dynamic>([
            _client.from('hte_social_connections').select(),
            _client
                .from('hte_marketing_campaigns')
                .select()
                .order('created_at', ascending: false),
          ]);
          socialConnections = (values[0] as List)
              .whereType<Map>()
              .map((row) => Map<String, dynamic>.from(row))
              .toList();
          summary = {
            'Social connections': socialConnections.length,
            'Marketing drafts': (values[1] as List).length,
          };
          result = values[1];
          break;
        case 'Analytics':
          result = await _client.rpc('hte_admin_get_analytics');
          if (result is List && result.isNotEmpty && result.first is Map) {
            summary = Map<String, dynamic>.from(result.first as Map);
          }
          if (result is Map) summary = Map<String, dynamic>.from(result);
          result = <dynamic>[];
          break;
      }
      if (!mounted ||
          generation != _loadGeneration ||
          _client.auth.currentUser?.id != requestedUserId) {
        return;
      }
      setState(() {
        _summary = summary;
        _socialConnections = socialConnections;
        _voices = voices;
        _downloadBranding = downloadBranding;
        _rows = result is List
            ? result
                  .whereType<Map>()
                  .map((row) => Map<String, dynamic>.from(row))
                  .toList()
            : [];
        _loading = false;
      });
    } catch (error) {
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        _error = error is StateError
            ? error.message
            : 'Founder Studio could not load. Check the connection and owner permissions.';
        _loading = false;
      });
    }
  }

  Future<void> _submitYouTubeVideo() async {
    final url = TextEditingController();
    var rightsConfirmed = false;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Submit a YouTube video'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: url,
                onChanged: (_) => setDialogState(() {}),
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(
                  labelText: 'Public YouTube URL',
                  hintText: 'https://youtu.be/...',
                ),
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: rightsConfirmed,
                onChanged: (value) =>
                    setDialogState(() => rightsConfirmed = value == true),
                title: const Text(
                  'I own this video or have permission to submit and share it.',
                ),
                controlAffinity: ListTileControlAffinity.leading,
              ),
              const Text(
                'The video remains unpublished until it is reviewed and approved.',
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: url.text.trim().isNotEmpty && rightsConfirmed
                  ? () => Navigator.pop(dialogContext, true)
                  : null,
              child: const Text('Submit for review'),
            ),
          ],
        ),
      ),
    );
    if (accepted == true) {
      setState(() => _busy = true);
      try {
        await _client.functions.invoke(
          'submit-public-video',
          body: {'url': url.text.trim(), 'rights_confirmed': true},
        );
        await _load();
        _notice(
          'Video submitted. It will appear publicly after founder approval.',
        );
      } catch (_) {
        _notice(
          'The video could not be submitted. Check the URL, rights confirmation and owner access.',
          error: true,
        );
      } finally {
        if (mounted) setState(() => _busy = false);
      }
    }
    url.dispose();
  }

  Future<void> _previewVideo(Map<String, dynamic> row) async {
    final title = (row['title'] ?? 'HTE video').toString();
    final artist = (row['artist'] ?? 'HTE Universe').toString();
    final source = (row['video_url'] ?? row['source_url'] ?? row['url'] ?? '')
        .toString();
    final rawId = row['youtube_id']?.toString();
    final youtubeId =
        rawId != null && RegExp(r'^[A-Za-z0-9_-]{11}$').hasMatch(rawId)
        ? rawId
        : HteMediaUrlPolicy.youtubeVideoId(source);
    if (youtubeId != null) {
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => HteYouTubePlayerPage(
            videoId: youtubeId,
            title: title,
            artist: artist,
            onUnavailable: () {
              if (!mounted) return;
              Navigator.of(context).maybePop();
              _notice(
                'YouTube reports that this video cannot be embedded. Review availability and permissions before publishing.',
                error: true,
              );
            },
          ),
        ),
      );
      return;
    }
    final hosted = HteMediaUrlPolicy.directVideoUri(source);
    if (hosted == null) {
      _notice(
        'This video has no approved in-app playback source.',
        error: true,
      );
      return;
    }
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => HteHostedVideoPlayerPage(
          mediaId: row['id']?.toString() ?? 'founder-preview',
          sourceUrl: hosted.toString(),
          title: title,
          artist: artist,
          onUnavailable: () {
            if (!mounted) return;
            Navigator.of(context).maybePop();
            _notice(
              'The HTE-hosted video could not be played. Check its media file and publication rights.',
              error: true,
            );
          },
        ),
      ),
    );
  }

  Future<void> _previewAudioAd(Map<String, dynamic> row) async {
    final source = HteMediaUrlPolicy.directAudioUri(
      (row['audio_url'] ?? '').toString(),
    );
    if (source == null) {
      _notice(
        'This advertisement has no approved in-app audio preview.',
        error: true,
      );
      return;
    }
    final player = HteAndroidAudioPlaybackPort();
    final adId = row['id']?.toString() ?? 'preview';
    try {
      await player.setQueue([
        HteMediaItem(
          id: 'founder-ad-$adId',
          title: (row['title'] ?? 'HTE advertisement').toString(),
          artist: 'HTE AI Ad Studio',
          sourceUrl: source.toString(),
        ),
      ]);
      await player.play();
      _notice('Previewing in the HTE Media3 player.');
    } on PlatformException {
      _notice(
        'The HTE player could not open this advertisement preview.',
        error: true,
      );
    } finally {
      await player.dispose();
    }
  }

  Future<void> _setPublished(Map<String, dynamic> row, String table) async {
    final id = row['id']?.toString();
    if (id == null) return;
    final type = switch (table) {
      'tracks' => 'track',
      'videos' => 'video',
      'artists' => 'artist',
      'releases' => 'release',
      'audio_ads' => 'audio_ad',
      _ => '',
    };
    if (type.isEmpty) return;
    setState(() => _busy = true);
    try {
      await _platformTools.invokeMethod<void>('publishContent', {
        'type': type,
        'id': id,
        'published': row['is_published'] != true,
      });
      await _load();
    } catch (_) {
      _notice(
        'The item could not be updated. Check owner permissions and try again.',
        error: true,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _setBookingStatus(
    Map<String, dynamic> row,
    String status,
  ) async {
    setState(() => _busy = true);
    try {
      await _platformTools.invokeMethod<void>('setBookingStatus', {
        'id': row['id']?.toString(),
        'status': status,
      });
      await _load();
    } catch (_) {
      _notice('Booking status could not be saved.', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<Map<String, dynamic>?> _pickFounderFile(String kind) async {
    try {
      return await _platformTools.invokeMapMethod<String, dynamic>(
        'pickFounderFile',
        {'kind': kind},
      );
    } on PlatformException {
      _notice('The file picker could not open. Try again.', error: true);
      return null;
    }
  }

  Future<String?> _uploadArtworkFile(Map<String, dynamic>? file) async {
    if (file == null) return null;
    return _platformTools.invokeMethod<String>('uploadArtwork', file);
  }

  Future<void> _uploadTrack() async {
    final title = TextEditingController(),
        artist = TextEditingController(),
        genre = TextEditingController();
    Map<String, dynamic>? audio, cover;
    var rightsConfirmed = false;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Upload music draft'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: title,
                  maxLength: 180,
                  onChanged: (_) => setDialogState(() {}),
                  decoration: const InputDecoration(labelText: 'Track title'),
                ),
                TextField(
                  controller: artist,
                  maxLength: 180,
                  decoration: const InputDecoration(labelText: 'Artist'),
                ),
                TextField(
                  controller: genre,
                  maxLength: 100,
                  decoration: const InputDecoration(labelText: 'Genre'),
                ),
                OutlinedButton.icon(
                  onPressed: () async {
                    final f = await _pickFounderFile('audio');
                    if (f != null) setDialogState(() => audio = f);
                  },
                  icon: const Icon(Icons.audio_file_outlined),
                  label: Text(
                    audio?['name']?.toString() ?? 'Choose audio file',
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () async {
                    final f = await _pickFounderFile('image');
                    if (f != null) setDialogState(() => cover = f);
                  },
                  icon: const Icon(Icons.image_outlined),
                  label: Text(
                    cover?['name']?.toString() ?? 'Choose artwork (optional)',
                  ),
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: rightsConfirmed,
                  onChanged: (value) =>
                      setDialogState(() => rightsConfirmed = value == true),
                  title: const Text(
                    'I own or have permission to distribute this recording.',
                  ),
                  controlAffinity: ListTileControlAffinity.leading,
                ),
                const Text('Uploads stay unpublished until you approve them.'),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: title.text.trim().isNotEmpty && audio != null
                  ? () => Navigator.pop(dialogContext, true)
                  : null,
              child: const Text('Upload draft'),
            ),
          ],
        ),
      ),
    );
    final selectedAudio = audio;
    if (accepted == true && selectedAudio != null) {
      setState(() => _busy = true);
      try {
        final coverUrl = await _uploadArtworkFile(cover);
        await _platformTools.invokeMethod<void>('uploadTrack', {
          'title': title.text.trim(),
          'artist': artist.text.trim(),
          'genre': genre.text.trim(),
          'uri': selectedAudio['uri'],
          'name': selectedAudio['name'],
          'mimeType': selectedAudio['mimeType'],
          'size': selectedAudio['size'],
          'coverUrl': coverUrl,
          'rightsConfirmed': rightsConfirmed,
        });
        await _load();
        _notice(
          rightsConfirmed
              ? 'Track uploaded as an unpublished draft.'
              : 'Track uploaded for rights review; it remains unpublished.',
        );
      } catch (_) {
        _notice(
          'Track upload failed. Check the file and owner access, then retry.',
          error: true,
        );
      } finally {
        if (mounted) setState(() => _busy = false);
      }
    }
    title.dispose();
    artist.dispose();
    genre.dispose();
  }

  bool _isSupportedFounderVideoFile(Map<String, dynamic> file) {
    final mimeType = (file['mimeType'] ?? '')
        .toString()
        .split(';')
        .first
        .trim()
        .toLowerCase();
    final rawSize = file['size'];
    final size = rawSize is num ? rawSize.toInt() : 0;
    return const {
          'video/mp4',
          'video/x-m4v',
          'video/quicktime',
          'video/webm',
        }.contains(mimeType) &&
        size > 0 &&
        size <= 500 * 1024 * 1024;
  }

  Future<void> _uploadVideo() async {
    final title = TextEditingController(),
        artist = TextEditingController(),
        description = TextEditingController();
    Map<String, dynamic>? video, thumbnail;
    var rightsConfirmed = false;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Upload HTE video draft'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: title,
                  maxLength: 180,
                  onChanged: (_) => setDialogState(() {}),
                  decoration: const InputDecoration(labelText: 'Video title'),
                ),
                TextField(
                  controller: artist,
                  maxLength: 180,
                  decoration: const InputDecoration(labelText: 'Artist'),
                ),
                TextField(
                  controller: description,
                  maxLength: 2000,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Description'),
                ),
                OutlinedButton.icon(
                  onPressed: () async {
                    final f = await _pickFounderFile('video');
                    if (f != null) setDialogState(() => video = f);
                  },
                  icon: const Icon(Icons.video_file_outlined),
                  label: Text(
                    video?['name']?.toString() ?? 'Choose video file',
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () async {
                    final f = await _pickFounderFile('image');
                    if (f != null) setDialogState(() => thumbnail = f);
                  },
                  icon: const Icon(Icons.image_outlined),
                  label: Text(
                    thumbnail?['name']?.toString() ??
                        'Choose thumbnail (optional)',
                  ),
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: rightsConfirmed,
                  onChanged: (value) =>
                      setDialogState(() => rightsConfirmed = value == true),
                  title: const Text(
                    'I own this video or have permission to upload and distribute it.',
                  ),
                  controlAffinity: ListTileControlAffinity.leading,
                ),
                const Text(
                  'Uploaded videos stay unpublished until you approve them.',
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed:
                  title.text.trim().isNotEmpty &&
                      video != null &&
                      rightsConfirmed
                  ? () => Navigator.pop(dialogContext, true)
                  : null,
              child: const Text('Upload draft'),
            ),
          ],
        ),
      ),
    );
    final selectedVideo = video;
    if (accepted == true && selectedVideo != null) {
      if (!_isSupportedFounderVideoFile(selectedVideo)) {
        _notice(
          'Choose an MP4, M4V, MOV or WebM video up to 500 MB.',
          error: true,
        );
      } else {
        setState(() => _busy = true);
        try {
          final thumbnailUrl = await _uploadArtworkFile(thumbnail);
          await _platformTools.invokeMethod<void>('uploadVideo', {
            'title': title.text.trim(),
            'artist': artist.text.trim(),
            'description': description.text.trim(),
            'uri': selectedVideo['uri'],
            'name': selectedVideo['name'],
            'mimeType': selectedVideo['mimeType'],
            'size': selectedVideo['size'],
            'thumbnailUrl': thumbnailUrl,
            'rightsConfirmed': rightsConfirmed,
          });
          await _load();
          _notice('Video uploaded as an unpublished draft.');
        } catch (_) {
          _notice(
            'Video upload failed. Check the file and owner access, then retry.',
            error: true,
          );
        } finally {
          if (mounted) setState(() => _busy = false);
        }
      }
    }
    title.dispose();
    artist.dispose();
    description.dispose();
  }

  Future<void> _createSimple(String type) async {
    final title = TextEditingController(),
        first = TextEditingController(),
        second = TextEditingController();
    Map<String, dynamic>? artwork;
    final isArtist = type == 'artist';
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(
            isArtist ? 'Create artist draft' : 'Create release draft',
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: title,
                  maxLength: 180,
                  onChanged: (_) => setDialogState(() {}),
                  decoration: InputDecoration(
                    labelText: isArtist ? 'Artist name' : 'Release title',
                  ),
                ),
                TextField(
                  controller: first,
                  maxLength: 2000,
                  maxLines: isArtist ? 3 : 1,
                  decoration: InputDecoration(
                    labelText: isArtist
                        ? 'Biography'
                        : 'Release date (YYYY-MM-DD)',
                  ),
                ),
                if (!isArtist)
                  TextField(
                    controller: second,
                    maxLength: 500,
                    keyboardType: TextInputType.url,
                    decoration: const InputDecoration(
                      labelText: 'Spotify URL (optional)',
                    ),
                  ),
                OutlinedButton.icon(
                  onPressed: () async {
                    final f = await _pickFounderFile('image');
                    if (f != null) setDialogState(() => artwork = f);
                  },
                  icon: const Icon(Icons.image_outlined),
                  label: Text(
                    artwork?['name']?.toString() ??
                        (isArtist
                            ? 'Choose artist image (optional)'
                            : 'Choose cover art (optional)'),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: title.text.trim().isNotEmpty
                  ? () => Navigator.pop(dialogContext, true)
                  : null,
              child: const Text('Save draft'),
            ),
          ],
        ),
      ),
    );
    if (accepted == true && title.text.trim().isNotEmpty) {
      setState(() => _busy = true);
      try {
        final imageUrl = await _uploadArtworkFile(artwork);
        if (isArtist) {
          await _platformTools.invokeMethod<void>('createArtist', {
            'name': title.text.trim(),
            'bio': first.text.trim(),
            'imageUrl': imageUrl,
          });
        } else {
          final date = first.text.trim();
          if (date.isNotEmpty &&
              !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(date)) {
            throw const FormatException('Use YYYY-MM-DD for the release date.');
          }
          await _platformTools.invokeMethod<void>('createRelease', {
            'title': title.text.trim(),
            'releaseDate': date,
            'spotifyUrl': second.text.trim(),
            'coverUrl': imageUrl,
          });
        }
        await _load();
        _notice(
          'Draft saved. It is not publicly visible until you publish it.',
        );
      } catch (_) {
        _notice(
          'Draft could not be saved. Check the fields, file and owner access.',
          error: true,
        );
      } finally {
        if (mounted) setState(() => _busy = false);
      }
    }
    title.dispose();
    first.dispose();
    second.dispose();
  }

  Future<void> _editRecord(Map<String, dynamic> row, String type) async {
    final title = TextEditingController(
      text: (row['title'] ?? row['name'] ?? '').toString(),
    );
    final first = TextEditingController(
      text: switch (type) {
        'track' || 'video' => (row['artist'] ?? '').toString(),
        'artist' => (row['bio'] ?? '').toString(),
        _ => (row['release_date'] ?? '').toString(),
      },
    );
    final second = TextEditingController(
      text: switch (type) {
        'track' => (row['genre'] ?? '').toString(),
        'video' => (row['description'] ?? '').toString(),
        'release' => (row['spotify_url'] ?? '').toString(),
        _ => '',
      },
    );
    final label = switch (type) {
      'track' || 'video' => 'Artist',
      'artist' => 'Biography',
      _ => 'Release date (YYYY-MM-DD)',
    };
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Edit content'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: title,
                maxLength: 180,
                decoration: const InputDecoration(labelText: 'Title'),
              ),
              TextField(
                controller: first,
                maxLength: 2000,
                maxLines: type == 'artist' || type == 'video' ? 3 : 1,
                decoration: InputDecoration(labelText: label),
              ),
              if (type == 'track')
                TextField(
                  controller: second,
                  maxLength: 100,
                  decoration: const InputDecoration(labelText: 'Genre'),
                ),
              if (type == 'video')
                TextField(
                  controller: second,
                  maxLength: 2000,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Description'),
                ),
              if (type == 'release')
                TextField(
                  controller: second,
                  maxLength: 500,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(labelText: 'Spotify URL'),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: title.text.trim().isNotEmpty
                ? () => Navigator.pop(dialogContext, true)
                : null,
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (accepted == true) {
      setState(() => _busy = true);
      try {
        await _platformTools.invokeMethod<void>('editContent', {
          'type': type,
          'id': row['id']?.toString(),
          'title': title.text.trim(),
          'fieldOne': first.text.trim(),
          'fieldTwo': second.text.trim(),
        });
        await _load();
        _notice('Content updated.');
      } catch (_) {
        _notice(
          'Content could not be updated. Check the fields and owner access.',
          error: true,
        );
      } finally {
        if (mounted) setState(() => _busy = false);
      }
    }
    title.dispose();
    first.dispose();
    second.dispose();
  }

  Future<void> _deleteRecord(Map<String, dynamic> row, String type) async {
    final title = (row['title'] ?? row['name'] ?? 'this item').toString();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete content?'),
        content: Text(
          'Delete $title? This removes its managed media from HTE storage when cleanup succeeds. This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: FilledButton.styleFrom(backgroundColor: HteColors.danger),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _busy = true);
    try {
      if (type == 'audio_ad') {
        await _platformTools.invokeMethod<void>('deleteAudioAd', {
          'id': row['id']?.toString(),
        });
      } else {
        await _platformTools.invokeMethod<void>('deleteContent', {
          'type': type,
          'record': row,
        });
      }
      await _load();
      _notice('Content deleted.');
    } catch (_) {
      _notice(
        'Content could not be deleted. Its storage file was retained if cleanup failed.',
        error: true,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _createAudioAd() async {
    final title = TextEditingController(), script = TextEditingController();
    String? voiceId = _voices.isEmpty
        ? null
        : _voices.first['voice_id']?.toString();
    var modelId = 'eleven_multilingual_v2';
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Create voice advertisement'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: title,
                  maxLength: 180,
                  onChanged: (_) => setDialogState(() {}),
                  decoration: const InputDecoration(labelText: 'Ad title'),
                ),
                TextField(
                  controller: script,
                  maxLength: 2500,
                  maxLines: 5,
                  onChanged: (_) => setDialogState(() {}),
                  decoration: const InputDecoration(labelText: 'Script'),
                ),
                if (_voices.isEmpty)
                  const Text(
                    'No approved presenter voices are available. Refresh and try again.',
                  )
                else
                  DropdownButtonFormField<String>(
                    initialValue: voiceId,
                    decoration: const InputDecoration(
                      labelText: 'Presenter voice',
                    ),
                    items: _voices
                        .map(
                          (voice) => DropdownMenuItem(
                            value: voice['voice_id']?.toString(),
                            child: Text(
                              (voice['name'] ?? 'HTE voice').toString(),
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (value) => setDialogState(() => voiceId = value),
                  ),
                DropdownButtonFormField<String>(
                  initialValue: modelId,
                  decoration: const InputDecoration(labelText: 'Voice model'),
                  items: const [
                    DropdownMenuItem(
                      value: 'eleven_multilingual_v2',
                      child: Text('Multilingual'),
                    ),
                    DropdownMenuItem(
                      value: 'eleven_turbo_v2_5',
                      child: Text('Turbo'),
                    ),
                  ],
                  onChanged: (value) {
                    if (value != null) setDialogState(() => modelId = value);
                  },
                ),
                const Text(
                  'Generated ads are drafts. Publishing stays a separate owner action.',
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed:
                  title.text.trim().isNotEmpty &&
                      script.text.trim().isNotEmpty &&
                      voiceId != null
                  ? () => Navigator.pop(dialogContext, true)
                  : null,
              child: const Text('Generate draft'),
            ),
          ],
        ),
      ),
    );
    if (accepted == true && voiceId != null) {
      setState(() => _busy = true);
      try {
        final message = await _platformTools
            .invokeMethod<String>('generateAudioAd', {
              'title': title.text.trim(),
              'script': script.text.trim(),
              'voiceId': voiceId,
              'modelId': modelId,
            });
        await _load();
        _notice(message ?? 'Voice advertisement saved as a draft.');
      } catch (_) {
        _notice(
          'Ad generation failed. Check the script, voice access and network.',
          error: true,
        );
      } finally {
        if (mounted) setState(() => _busy = false);
      }
    }
    title.dispose();
    script.dispose();
  }

  Future<void> _createMarketingCampaign() async {
    final title = TextEditingController(), message = TextEditingController();
    final channels = <String>{};
    const choices = <String, String>{
      'instagram': 'Instagram',
      'facebook': 'Facebook',
      'youtube': 'YouTube',
      'whatsapp_status': 'WhatsApp Status (manual sharing)',
    };
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Save campaign draft'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: title,
                  maxLength: 180,
                  onChanged: (_) => setDialogState(() {}),
                  decoration: const InputDecoration(
                    labelText: 'Campaign title',
                  ),
                ),
                TextField(
                  controller: message,
                  maxLength: 5000,
                  maxLines: 5,
                  onChanged: (_) => setDialogState(() {}),
                  decoration: const InputDecoration(labelText: 'Message'),
                ),
                for (final entry in choices.entries)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: channels.contains(entry.key),
                    title: Text(entry.value),
                    controlAffinity: ListTileControlAffinity.leading,
                    onChanged: (value) => setDialogState(() {
                      if (value == true) {
                        channels.add(entry.key);
                      } else {
                        channels.remove(entry.key);
                      }
                    }),
                  ),
                const Text(
                  'Saving a draft does not schedule or publish anything.',
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed:
                  title.text.trim().isNotEmpty &&
                      message.text.trim().isNotEmpty &&
                      channels.isNotEmpty
                  ? () => Navigator.pop(dialogContext, true)
                  : null,
              child: const Text('Save draft'),
            ),
          ],
        ),
      ),
    );
    if (accepted == true) {
      setState(() => _busy = true);
      try {
        await _platformTools.invokeMethod<void>('saveMarketingCampaignDraft', {
          'title': title.text.trim(),
          'message': message.text.trim(),
          'campaignType': 'social',
          'channels': channels.toList(),
        });
        await _load();
        _notice(
          'Marketing campaign saved as a draft. Nothing was scheduled or published.',
        );
      } catch (_) {
        _notice(
          'Campaign draft could not be saved. Check the fields and owner access.',
          error: true,
        );
      } finally {
        if (mounted) setState(() => _busy = false);
      }
    }
    title.dispose();
    message.dispose();
  }

  Future<void> _uploadDownloadIdent() async {
    final file = await _pickFounderFile('audio');
    if (file == null) return;
    setState(() => _busy = true);
    try {
      await _platformTools.invokeMethod<void>(
        'uploadDownloadBrandingJingle',
        file,
      );
      await _load();
      _notice('Download ident uploaded and activated.');
    } catch (_) {
      _notice('Choose an audio ident up to 20 MB and try again.', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showInboxMessage(Map<String, dynamic> row) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          (row['subject'] ?? row['name'] ?? 'HTE message').toString(),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                (row['name'] ?? '').toString(),
                style: const TextStyle(color: HteColors.gold),
              ),
              Text(
                (row['email'] ?? '').toString(),
                style: const TextStyle(color: HteColors.secondaryText),
              ),
              const SizedBox(height: 12),
              Text((row['message'] ?? '').toString()),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _showBookingDetails(Map<String, dynamic> row) {
    final details = row.entries
        .map(
          (entry) =>
              "${entry.key.replaceAll('_', ' ')}: ${entry.value?.toString() ?? '—'}",
        )
        .join('\n');
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text((row['booking_type'] ?? 'Booking request').toString()),
        content: SingleChildScrollView(child: SelectableText(details)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _notice(String message, {bool error = false}) =>
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: error ? HteColors.danger : HteColors.surfaceRaised,
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('HTE FOUNDER STUDIO'),
      actions: [
        if (_sections[_selected] == 'Videos')
          IconButton(
            onPressed: _busy ? null : _submitYouTubeVideo,
            tooltip: 'Submit YouTube video for review',
            icon: const Icon(Icons.video_call_outlined),
          ),
        if (_sections[_selected] == 'Music')
          IconButton(
            onPressed: _busy ? null : _uploadTrack,
            tooltip: 'Upload music draft',
            icon: const Icon(Icons.audio_file_outlined),
          ),
        if (_sections[_selected] == 'Videos')
          IconButton(
            onPressed: _busy ? null : _uploadVideo,
            tooltip: 'Upload video draft',
            icon: const Icon(Icons.upload_file_outlined),
          ),
        if (_sections[_selected] == 'Artists' ||
            _sections[_selected] == 'Releases')
          IconButton(
            onPressed: _busy
                ? null
                : () => _createSimple(
                    _sections[_selected] == 'Artists' ? 'artist' : 'release',
                  ),
            tooltip: 'Add draft',
            icon: const Icon(Icons.add),
          ),
        if (_sections[_selected] == 'AI Ad Studio')
          IconButton(
            onPressed: _busy || _voices.isEmpty ? null : _createAudioAd,
            tooltip: 'Generate ad draft',
            icon: const Icon(Icons.graphic_eq_rounded),
          ),
        if (_sections[_selected] == 'Marketing')
          IconButton(
            onPressed: _busy ? null : _createMarketingCampaign,
            tooltip: 'Create campaign draft',
            icon: const Icon(Icons.campaign_outlined),
          ),
        IconButton(
          onPressed: _busy || _loading ? null : _load,
          tooltip: 'Refresh',
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: Column(
      children: [
        SizedBox(
          height: 58,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              for (var i = 0; i < _sections.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 9,
                  ),
                  child: ChoiceChip(
                    label: Text(_sections[i]),
                    selected: _selected == i,
                    onSelected: _busy || _loading
                        ? null
                        : (_) {
                            setState(() => _selected = i);
                            _load();
                          },
                    selectedColor: HteColors.gold.withValues(alpha: .2),
                  ),
                ),
            ],
          ),
        ),
        if (_busy) const LinearProgressIndicator(color: HteColors.gold),
        Expanded(
          child: _loading
              ? const Center(
                  child: CircularProgressIndicator(color: HteColors.gold),
                )
              : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_error!, textAlign: TextAlign.center),
                        const SizedBox(height: 12),
                        OutlinedButton(
                          onPressed: _load,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                )
              : _sections[_selected] == 'Overview' ||
                    _sections[_selected] == 'Analytics' ||
                    _sections[_selected] == 'Marketing' ||
                    _sections[_selected] == 'AI Ad Studio' ||
                    _sections[_selected] == 'Download branding'
              ? _summaryView()
              : _rows.isEmpty
              ? Center(
                  child: Text(
                    _sections[_selected] == 'Videos' ||
                            _sections[_selected] == 'Music'
                        ? 'No submissions yet. Use + to create a draft.'
                        : 'Nothing to show yet.',
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
                  itemCount: _rows.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 6),
                  itemBuilder: (context, i) => _row(_rows[i]),
                ),
        ),
      ],
    ),
  );

  Widget _summaryView() => ListView(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
    children: [
      Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: HteColors.gold.withValues(alpha: .35)),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF272014), HteColors.surface, HteColors.obsidian],
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'HTE ORIGINALS',
              style: TextStyle(
                color: HteColors.goldHighlight,
                fontSize: 10,
                letterSpacing: 2,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              _sections[_selected] == 'Overview'
                  ? 'Founder Studio'
                  : _sections[_selected],
              style: Theme.of(
                context,
              ).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            const Text(
              'Manage HTE releases, performances and member requests.',
              style: TextStyle(color: HteColors.secondaryText),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      if (_summary.isNotEmpty)
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final entry in _summary.entries)
              SizedBox(
                width: 156,
                child: Card(
                  color: HteColors.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: const BorderSide(color: HteColors.divider),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.insights_outlined,
                          color: HteColors.gold,
                          size: 19,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          entry.value?.toString() ?? '—',
                          style: const TextStyle(
                            color: HteColors.goldHighlight,
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          entry.key.replaceAll('_', ' '),
                          style: const TextStyle(
                            color: HteColors.secondaryText,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      if (_sections[_selected] == 'AI Ad Studio') ...[
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: _busy || _voices.isEmpty ? null : _createAudioAd,
          icon: const Icon(Icons.graphic_eq_rounded),
          label: const Text('Generate an ad draft'),
        ),
        if (_voices.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text(
              'Presenter voices are unavailable. Refresh to retry.',
              style: TextStyle(color: HteColors.secondaryText),
            ),
          ),
      ],
      if (_sections[_selected] == 'Marketing') ...[
        const SizedBox(height: 14),
        FilledButton.icon(
          onPressed: _busy ? null : _createMarketingCampaign,
          icon: const Icon(Icons.campaign_outlined),
          label: const Text('Create campaign draft'),
        ),
        const SizedBox(height: 14),
        const Text(
          'CONNECTED ACCOUNTS',
          style: TextStyle(
            color: HteColors.gold,
            fontSize: 10,
            letterSpacing: 1.6,
            fontWeight: FontWeight.w800,
          ),
        ),
        for (final connection in _socialConnections)
          Card(
            color: HteColors.surface,
            child: ListTile(
              leading: const Icon(Icons.link_rounded, color: HteColors.gold),
              title: Text(
                (connection['platform'] ?? 'Social account').toString(),
              ),
              subtitle: Text(
                (connection['account_label'] ??
                        connection['connection_status'] ??
                        'Connection status unavailable')
                    .toString(),
              ),
            ),
          ),
        if (_socialConnections.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 10),
            child: Text(
              'No social platform connections are configured.',
              style: TextStyle(color: HteColors.secondaryText),
            ),
          ),
        const Padding(
          padding: EdgeInsets.only(top: 8),
          child: Text(
            'Campaigns stay as drafts. Nothing is queued or published from this screen.',
            style: TextStyle(color: HteColors.secondaryText, fontSize: 11),
          ),
        ),
      ],
      if (_sections[_selected] == 'Download branding') ...[
        const SizedBox(height: 14),
        Card(
          color: HteColors.surface,
          child: ListTile(
            leading: const Icon(
              Icons.graphic_eq_rounded,
              color: HteColors.gold,
            ),
            title: const Text('Download audio ident'),
            subtitle: Text(
              _downloadBranding?['is_active'] == true
                  ? 'Active on eligible HTE downloads'
                  : 'No active download ident',
            ),
          ),
        ),
        FilledButton.icon(
          onPressed: _busy ? null : _uploadDownloadIdent,
          icon: const Icon(Icons.upload_rounded),
          label: const Text('Choose and upload audio ident'),
        ),
        const Padding(
          padding: EdgeInsets.only(top: 8),
          child: Text(
            'Used only for eligible downloads; separate from the app startup sound. Maximum 20 MB.',
            style: TextStyle(color: HteColors.secondaryText, fontSize: 11),
          ),
        ),
      ],
      if (_sections[_selected] == 'Analytics' && _summary.isEmpty)
        const Padding(
          padding: EdgeInsets.all(20),
          child: Text('No analytics data is available.'),
        ),
    ],
  );

  Widget _row(Map<String, dynamic> row) {
    final section = _sections[_selected];
    final title =
        (row['title'] ??
                row['name'] ??
                row['subject'] ??
                row['booking_type'] ??
                'HTE item')
            .toString();
    final subtitle =
        (row['artist'] ??
                row['email'] ??
                row['status'] ??
                row['campaign_type'] ??
                '')
            .toString();
    final table = switch (section) {
      'Music' => 'tracks',
      'Videos' => 'videos',
      'Artists' => 'artists',
      'Releases' => 'releases',
      'AI Ad Studio' => 'audio_ads',
      _ => '',
    };
    final type = switch (table) {
      'tracks' => 'track',
      'videos' => 'video',
      'artists' => 'artist',
      'releases' => 'release',
      'audio_ads' => 'audio_ad',
      _ => '',
    };
    final canPublish = table.isNotEmpty && row.containsKey('is_published');
    final canEdit = const {
      'track',
      'video',
      'artist',
      'release',
    }.contains(type);
    final isInbox = section == 'Inbox', isBooking = section == 'Bookings';
    return Card(
      color: HteColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: HteColors.divider),
      ),
      child: ListTile(
        onTap: isInbox
            ? () => _showInboxMessage(row)
            : isBooking
            ? () => _showBookingDetails(row)
            : null,
        leading: Icon(
          canPublish
              ? (row['is_published'] == true
                    ? Icons.check_circle
                    : Icons.pending_outlined)
              : Icons.article_outlined,
          color: HteColors.gold,
        ),
        title: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis),
        subtitle: Text(
          subtitle.isEmpty ? (row['created_at']?.toString() ?? '') : subtitle,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: isBooking
            ? DropdownButton<String>(
                value:
                    const [
                      'pending',
                      'confirmed',
                      'declined',
                      'completed',
                      'cancelled',
                    ].contains(row['status'])
                    ? row['status'] as String
                    : 'pending',
                items:
                    const [
                          'pending',
                          'confirmed',
                          'declined',
                          'completed',
                          'cancelled',
                        ]
                        .map(
                          (status) => DropdownMenuItem(
                            value: status,
                            child: Text(status),
                          ),
                        )
                        .toList(),
                onChanged: _busy
                    ? null
                    : (status) {
                        if (status != null) _setBookingStatus(row, status);
                      },
              )
            : (canPublish || canEdit)
            ? PopupMenuButton<String>(
                tooltip: 'Content actions',
                onSelected: (action) {
                  if (action == 'publish') _setPublished(row, table);
                  if (action == 'preview') _previewVideo(row);
                  if (action == 'audioPreview') _previewAudioAd(row);
                  if (action == 'edit') _editRecord(row, type);
                  if (action == 'delete') _deleteRecord(row, type);
                },
                itemBuilder: (_) => [
                  if (section == 'Videos')
                    const PopupMenuItem(
                      value: 'preview',
                      child: Text('Preview inside HTE Universe'),
                    ),
                  if (section == 'AI Ad Studio' && row['audio_url'] != null)
                    const PopupMenuItem(
                      value: 'audioPreview',
                      child: Text('Preview with HTE player'),
                    ),
                  if (canEdit)
                    const PopupMenuItem(
                      value: 'edit',
                      child: Text('Edit details'),
                    ),
                  if (canPublish)
                    PopupMenuItem(
                      value: 'publish',
                      child: Text(
                        row['is_published'] == true
                            ? 'Unpublish'
                            : 'Approve and publish',
                      ),
                    ),
                  if (canPublish)
                    const PopupMenuItem(
                      value: 'delete',
                      child: Text('Delete content'),
                    ),
                ],
              )
            : null,
        isThreeLine: subtitle.isNotEmpty && row['created_at'] != null,
      ),
    );
  }
}
