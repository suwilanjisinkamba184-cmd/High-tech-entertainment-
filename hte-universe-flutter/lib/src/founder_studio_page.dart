import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'hte_theme.dart';
import 'media/hosted_video_player.dart';
import 'media/media_url_policy.dart';
import 'media/youtube_iframe_player.dart';

/// Owner console. The role RPC controls presentation and database RLS protects
/// every query and mutation performed by this page.
class HteFounderStudioPage extends StatefulWidget {
  const HteFounderStudioPage({super.key});

  @override
  State<HteFounderStudioPage> createState() => _HteFounderStudioPageState();
}

class _HteFounderStudioPageState extends State<HteFounderStudioPage> {
  final SupabaseClient _client = Supabase.instance.client;
  static const _sections = ['Overview', 'Music', 'Videos', 'Artists', 'Releases', 'Bookings', 'Inbox', 'Analytics', 'AI Ad Studio', 'Marketing'];
  int _selected = 0;
  bool _loading = true;
  bool _busy = false;
  String? _error;
  List<Map<String, dynamic>> _rows = [];
  Map<String, dynamic> _summary = {};

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final user = _client.auth.currentUser;
      if (user == null) throw StateError('Sign in with the owner account to continue.');
      final role = (await _client.rpc('hte_my_role'))?.toString().toLowerCase();
      if (role != 'owner') throw StateError('Founder Studio is available only to the HTE owner account.');
      dynamic result;
      switch (_sections[_selected]) {
        case 'Overview':
          final values = await Future.wait<dynamic>([
            _client.from('tracks').select('id,is_published'),
            _client.from('videos').select('id,is_published'),
            _client.from('bookings').select('id,status'),
            _client.from('contact_messages').select('id'),
          ]);
          _summary = {
            'Music drafts': (values[0] as List).where((x) => x['is_published'] != true).length,
            'Videos awaiting approval': (values[1] as List).where((x) => x['is_published'] != true).length,
            'Booking requests': (values[2] as List).where((x) => x['status'] == 'pending').length,
            'Inbox messages': (values[3] as List).length,
          };
          result = <dynamic>[];
          break;
        case 'Music': result = await _client.from('tracks').select().order('created_at', ascending: false); break;
        case 'Videos': result = await _client.from('videos').select().order('created_at', ascending: false); break;
        case 'Artists': result = await _client.from('artists').select().order('created_at', ascending: false); break;
        case 'Releases': result = await _client.from('releases').select().order('created_at', ascending: false); break;
        case 'Bookings': result = await _client.from('bookings').select().order('created_at', ascending: false); break;
        case 'Inbox': result = await _client.from('contact_messages').select().order('created_at', ascending: false); break;
        case 'AI Ad Studio': result = await _client.from('audio_ads').select().order('created_at', ascending: false); break;
        case 'Marketing':
          final values = await Future.wait<dynamic>([
            _client.from('hte_social_connections').select(),
            _client.from('hte_marketing_campaigns').select().order('created_at', ascending: false),
          ]);
          _summary = {'Social connections': (values[0] as List).length, 'Marketing drafts': (values[1] as List).length};
          result = values[1];
          break;
        case 'Analytics':
          result = await _client.rpc('hte_admin_get_analytics');
          if (result is List && result.isNotEmpty && result.first is Map) _summary = Map<String, dynamic>.from(result.first as Map);
          if (result is Map) _summary = Map<String, dynamic>.from(result);
          result = <dynamic>[];
          break;
      }
      if (!mounted) return;
      setState(() {
        _rows = result is List ? result.whereType<Map>().map((row) => Map<String, dynamic>.from(row)).toList() : [];
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() { _error = error is StateError ? error.message : 'Founder Studio could not load. Check the connection and owner permissions.'; _loading = false; });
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
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: url, keyboardType: TextInputType.url, onChanged: (_) => setDialogState(() {}), decoration: const InputDecoration(labelText: 'Public YouTube URL', hintText: 'https://youtu.be/...')),
            const SizedBox(height: 8),
            CheckboxListTile(contentPadding: EdgeInsets.zero, value: rightsConfirmed, onChanged: (value) => setDialogState(() => rightsConfirmed = value == true), title: const Text('I own this video or have permission to submit and share it.'), controlAffinity: ListTileControlAffinity.leading),
            const Text('The video remains unpublished until it is reviewed and approved.'),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
            FilledButton(onPressed: url.text.trim().isNotEmpty && rightsConfirmed ? () => Navigator.pop(dialogContext, true) : null, child: const Text('Submit for review')),
          ],
        ),
      ),
    );
    if (accepted == true) {
      setState(() => _busy = true);
      try {
        await _client.functions.invoke('submit-public-video', body: {'url': url.text.trim(), 'rights_confirmed': true});
        await _load();
        _notice('Video submitted. It will appear publicly after founder approval.');
      } catch (_) {
        _notice('The video could not be submitted. Check the URL, rights confirmation and owner access.', error: true);
      } finally { if (mounted) setState(() => _busy = false); }
    }
    url.dispose();
  }

  Future<void> _previewVideo(Map<String, dynamic> row) async {
    final title = (row['title'] ?? 'HTE video').toString();
    final artist = (row['artist'] ?? 'HTE Universe').toString();
    final source = (row['video_url'] ?? row['source_url'] ?? row['url'] ?? '').toString();
    final rawId = row['youtube_id']?.toString();
    final youtubeId = rawId != null && RegExp(r'^[A-Za-z0-9_-]{11}
    final id = row['id']?.toString();
    if (id == null) return;
    setState(() => _busy = true);
    try {
      await _client.from(table).update({'is_published': row['is_published'] != true}).eq('id', id);
      await _load();
    } catch (_) {
      _notice('The item could not be updated. Check its permissions and try again.', error: true);
    } finally { if (mounted) setState(() => _busy = false); }
  }

  Future<void> _setBookingStatus(Map<String, dynamic> row, String status) async {
    setState(() => _busy = true);
    try {
      await _client.from('bookings').update({'status': status}).eq('id', row['id']);
      await _load();
    } catch (_) { _notice('Booking status could not be saved.', error: true); }
    finally { if (mounted) setState(() => _busy = false); }
  }

  Future<void> _createSimple(String type) async {
    final title = TextEditingController();
    final details = TextEditingController();
    final accepted = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
      title: Text(type == 'artist' ? 'Add artist draft' : 'Add release draft'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: title, maxLength: 180, decoration: InputDecoration(labelText: type == 'artist' ? 'Artist name' : 'Release title')),
        TextField(controller: details, maxLength: 2000, maxLines: 3, decoration: InputDecoration(labelText: type == 'artist' ? 'Bio' : 'Release date or Spotify URL')),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Save draft')),
      ],
    ));
    if (accepted == true && title.text.trim().isNotEmpty) {
      setState(() => _busy = true);
      try {
        final name = title.text.trim();
        final slug = name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-').split('-').where((part) => part.isNotEmpty).join('-');
        if (type == 'artist') {
          await _client.from('artists').insert({'name': name, 'slug': slug, 'bio': details.text.trim(), 'is_published': false});
        } else {
          final value = details.text.trim();
          await _client.from('releases').insert({
            'title': name, 'slug': slug,
            'release_date': RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value) ? value : null,
            'spotify_url': value.startsWith('https://') ? value : null,
            'is_published': false,
          });
        }
        await _load();
        _notice('Draft saved.');
      } catch (_) { _notice('Draft could not be saved. Check required fields and owner permissions.', error: true); }
      finally { if (mounted) setState(() => _busy = false); }
    }
    title.dispose(); details.dispose();
  }

  void _notice(String message, {bool error = false}) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Text(message), backgroundColor: error ? HteColors.danger : HteColors.surfaceRaised,
  ));

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Founder Studio'), actions: [
      if (_sections[_selected] == 'Videos')
        IconButton(onPressed: _busy ? null : _submitYouTubeVideo, tooltip: 'Submit YouTube video for review', icon: const Icon(Icons.video_call_outlined)),
      if (_sections[_selected] == 'Artists' || _sections[_selected] == 'Releases')
        IconButton(onPressed: _busy ? null : () => _createSimple(_sections[_selected] == 'Artists' ? 'artist' : 'release'), tooltip: 'Add draft', icon: const Icon(Icons.add)),
      IconButton(onPressed: _busy || _loading ? null : _load, tooltip: 'Refresh', icon: const Icon(Icons.refresh)),
    ]),
    body: Column(children: [
      SizedBox(height: 58, child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12), children: [
        for (var i = 0; i < _sections.length; i++)
          Padding(padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 9), child: ChoiceChip(
            label: Text(_sections[i]), selected: _selected == i,
            onSelected: _busy ? null : (_) => setState(() { _selected = i; _load(); }),
            selectedColor: HteColors.gold.withValues(alpha: .2),
          )),
      ])),
      if (_busy) const LinearProgressIndicator(color: HteColors.gold),
      Expanded(child: _loading
        ? const Center(child: CircularProgressIndicator(color: HteColors.gold))
        : _error != null
          ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [Text(_error!, textAlign: TextAlign.center), const SizedBox(height: 12), OutlinedButton(onPressed: _load, child: const Text('Retry'))])))
          : _sections[_selected] == 'Overview' || _sections[_selected] == 'Analytics' || _sections[_selected] == 'Marketing'
            ? _summaryView()
            : _rows.isEmpty
              ? Center(child: Text(_sections[_selected] == 'Videos' || _sections[_selected] == 'Music' ? 'No submissions yet.' : 'Nothing to show yet.'))
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
                  itemCount: _rows.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 6),
                  itemBuilder: (context, i) => _row(_rows[i]),
                )),
    ]),
  );

  Widget _summaryView() => ListView(padding: const EdgeInsets.all(16), children: [
    for (final entry in _summary.entries)
      Card(color: HteColors.surface, child: ListTile(
        leading: const Icon(Icons.insights_outlined, color: HteColors.gold),
        title: Text(entry.key.replaceAll('_', ' ')),
        trailing: Text(entry.value?.toString() ?? '—', style: const TextStyle(color: HteColors.gold, fontWeight: FontWeight.bold)),
      )),
    if (_sections[_selected] == 'Analytics' && _summary.isEmpty)
      const Padding(padding: EdgeInsets.all(20), child: Text('No analytics data is available.')),
  ]);

  Widget _row(Map<String, dynamic> row) {
    final section = _sections[_selected];
    final title = (row['title'] ?? row['name'] ?? row['subject'] ?? row['booking_type'] ?? 'HTE item').toString();
    final subtitle = (row['artist'] ?? row['email'] ?? row['status'] ?? row['campaign_type'] ?? '').toString();
    final table = switch (section) {
      'Music' => 'tracks', 'Videos' => 'videos', 'Artists' => 'artists',
      'Releases' => 'releases', 'AI Ad Studio' => 'audio_ads', _ => '',
    };
    final canPublish = table.isNotEmpty && row.containsKey('is_published');
    return Card(color: HteColors.surface, child: ListTile(
      leading: Icon(canPublish ? (row['is_published'] == true ? Icons.check_circle : Icons.pending_outlined) : Icons.article_outlined, color: HteColors.gold),
      title: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Text(subtitle.isEmpty ? (row['created_at']?.toString() ?? '') : subtitle, maxLines: 2, overflow: TextOverflow.ellipsis),
      trailing: section == 'Videos'
        ? PopupMenuButton<String>(
            tooltip: 'Video actions',
            onSelected: (action) {
              if (action == 'preview') _previewVideo(row);
              if (action == 'publish') _setPublished(row, table);
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'preview', child: Text('Preview inside HTE Universe')),
              PopupMenuItem(value: 'publish', child: Text(row['is_published'] == true ? 'Unpublish' : 'Approve and publish')),
            ],
          )
        : canPublish
          ? TextButton(onPressed: _busy ? null : () => _setPublished(row, table), child: Text(row['is_published'] == true ? 'Unpublish' : 'Publish'))
        : section == 'Bookings'
          ? DropdownButton<String>(
              value: const ['pending','confirmed','declined','completed','cancelled'].contains(row['status']) ? row['status'] as String : 'pending',
              items: const ['pending','confirmed','declined','completed','cancelled'].map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
              onChanged: _busy ? null : (s) { if (s != null) _setBookingStatus(row, s); },
            )
          : null,
      isThreeLine: subtitle.isNotEmpty && row['created_at'] != null,
    ));
  }
}
).hasMatch(rawId) ? rawId : HteMediaUrlPolicy.youtubeVideoId(source);
    if (youtubeId != null) {
      await Navigator.of(context).push<void>(MaterialPageRoute<void>(builder: (_) => HteYouTubePlayerPage(videoId: youtubeId, title: title, artist: artist, onUnavailable: () {
        if (!mounted) return;
        Navigator.of(context).maybePop();
        _notice('YouTube reports that this video cannot be embedded. It remains unpublished or hidden until reviewed.', error: true);
      })));
      return;
    }
    final hosted = HteMediaUrlPolicy.directVideoUri(source);
    if (hosted == null) { _notice('This video has no approved in-app playback source.', error: true); return; }
    await Navigator.of(context).push<void>(MaterialPageRoute<void>(builder: (_) => HteHostedVideoPlayerPage(mediaId: row['id']?.toString() ?? 'founder-preview', sourceUrl: hosted.toString(), title: title, artist: artist, onUnavailable: () {
      if (!mounted) return;
      Navigator.of(context).maybePop();
      _notice('The HTE-hosted video could not be played. Check its media file and publication rights.', error: true);
    })));
  }
  Future<void> _setPublished(Map<String, dynamic> row, String table) async {
    final id = row['id']?.toString();
    if (id == null) return;
    setState(() => _busy = true);
    try {
      await _client.from(table).update({'is_published': row['is_published'] != true}).eq('id', id);
      await _load();
    } catch (_) {
      _notice('The item could not be updated. Check its permissions and try again.', error: true);
    } finally { if (mounted) setState(() => _busy = false); }
  }

  Future<void> _setBookingStatus(Map<String, dynamic> row, String status) async {
    setState(() => _busy = true);
    try {
      await _client.from('bookings').update({'status': status}).eq('id', row['id']);
      await _load();
    } catch (_) { _notice('Booking status could not be saved.', error: true); }
    finally { if (mounted) setState(() => _busy = false); }
  }

  Future<void> _createSimple(String type) async {
    final title = TextEditingController();
    final details = TextEditingController();
    final accepted = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
      title: Text(type == 'artist' ? 'Add artist draft' : 'Add release draft'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: title, maxLength: 180, decoration: InputDecoration(labelText: type == 'artist' ? 'Artist name' : 'Release title')),
        TextField(controller: details, maxLength: 2000, maxLines: 3, decoration: InputDecoration(labelText: type == 'artist' ? 'Bio' : 'Release date or Spotify URL')),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Save draft')),
      ],
    ));
    if (accepted == true && title.text.trim().isNotEmpty) {
      setState(() => _busy = true);
      try {
        final name = title.text.trim();
        final slug = name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-').split('-').where((part) => part.isNotEmpty).join('-');
        if (type == 'artist') {
          await _client.from('artists').insert({'name': name, 'slug': slug, 'bio': details.text.trim(), 'is_published': false});
        } else {
          final value = details.text.trim();
          await _client.from('releases').insert({
            'title': name, 'slug': slug,
            'release_date': RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value) ? value : null,
            'spotify_url': value.startsWith('https://') ? value : null,
            'is_published': false,
          });
        }
        await _load();
        _notice('Draft saved.');
      } catch (_) { _notice('Draft could not be saved. Check required fields and owner permissions.', error: true); }
      finally { if (mounted) setState(() => _busy = false); }
    }
    title.dispose(); details.dispose();
  }

  void _notice(String message, {bool error = false}) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Text(message), backgroundColor: error ? HteColors.danger : HteColors.surfaceRaised,
  ));

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Founder Studio'), actions: [
      if (_sections[_selected] == 'Videos')
        IconButton(onPressed: _busy ? null : _submitYouTubeVideo, tooltip: 'Submit YouTube video for review', icon: const Icon(Icons.video_call_outlined)),
      if (_sections[_selected] == 'Artists' || _sections[_selected] == 'Releases')
        IconButton(onPressed: _busy ? null : () => _createSimple(_sections[_selected] == 'Artists' ? 'artist' : 'release'), tooltip: 'Add draft', icon: const Icon(Icons.add)),
      IconButton(onPressed: _busy || _loading ? null : _load, tooltip: 'Refresh', icon: const Icon(Icons.refresh)),
    ]),
    body: Column(children: [
      SizedBox(height: 58, child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12), children: [
        for (var i = 0; i < _sections.length; i++)
          Padding(padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 9), child: ChoiceChip(
            label: Text(_sections[i]), selected: _selected == i,
            onSelected: _busy ? null : (_) => setState(() { _selected = i; _load(); }),
            selectedColor: HteColors.gold.withValues(alpha: .2),
          )),
      ])),
      if (_busy) const LinearProgressIndicator(color: HteColors.gold),
      Expanded(child: _loading
        ? const Center(child: CircularProgressIndicator(color: HteColors.gold))
        : _error != null
          ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [Text(_error!, textAlign: TextAlign.center), const SizedBox(height: 12), OutlinedButton(onPressed: _load, child: const Text('Retry'))])))
          : _sections[_selected] == 'Overview' || _sections[_selected] == 'Analytics' || _sections[_selected] == 'Marketing'
            ? _summaryView()
            : _rows.isEmpty
              ? Center(child: Text(_sections[_selected] == 'Videos' || _sections[_selected] == 'Music' ? 'No submissions yet.' : 'Nothing to show yet.'))
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
                  itemCount: _rows.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 6),
                  itemBuilder: (context, i) => _row(_rows[i]),
                )),
    ]),
  );

  Widget _summaryView() => ListView(padding: const EdgeInsets.all(16), children: [
    for (final entry in _summary.entries)
      Card(color: HteColors.surface, child: ListTile(
        leading: const Icon(Icons.insights_outlined, color: HteColors.gold),
        title: Text(entry.key.replaceAll('_', ' ')),
        trailing: Text(entry.value?.toString() ?? '—', style: const TextStyle(color: HteColors.gold, fontWeight: FontWeight.bold)),
      )),
    if (_sections[_selected] == 'Analytics' && _summary.isEmpty)
      const Padding(padding: EdgeInsets.all(20), child: Text('No analytics data is available.')),
  ]);

  Widget _row(Map<String, dynamic> row) {
    final section = _sections[_selected];
    final title = (row['title'] ?? row['name'] ?? row['subject'] ?? row['booking_type'] ?? 'HTE item').toString();
    final subtitle = (row['artist'] ?? row['email'] ?? row['status'] ?? row['campaign_type'] ?? '').toString();
    final table = switch (section) {
      'Music' => 'tracks', 'Videos' => 'videos', 'Artists' => 'artists',
      'Releases' => 'releases', 'AI Ad Studio' => 'audio_ads', _ => '',
    };
    final canPublish = table.isNotEmpty && row.containsKey('is_published');
    return Card(color: HteColors.surface, child: ListTile(
      leading: Icon(canPublish ? (row['is_published'] == true ? Icons.check_circle : Icons.pending_outlined) : Icons.article_outlined, color: HteColors.gold),
      title: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Text(subtitle.isEmpty ? (row['created_at']?.toString() ?? '') : subtitle, maxLines: 2, overflow: TextOverflow.ellipsis),
      trailing: section == 'Videos'
        ? PopupMenuButton<String>(
            tooltip: 'Video actions',
            onSelected: (action) {
              if (action == 'preview') _previewVideo(row);
              if (action == 'publish') _setPublished(row, table);
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'preview', child: Text('Preview inside HTE Universe')),
              PopupMenuItem(value: 'publish', child: Text(row['is_published'] == true ? 'Unpublish' : 'Approve and publish')),
            ],
          )
        : canPublish
          ? TextButton(onPressed: _busy ? null : () => _setPublished(row, table), child: Text(row['is_published'] == true ? 'Unpublish' : 'Publish'))
        : section == 'Bookings'
          ? DropdownButton<String>(
              value: const ['pending','confirmed','declined','completed','cancelled'].contains(row['status']) ? row['status'] as String : 'pending',
              items: const ['pending','confirmed','declined','completed','cancelled'].map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
              onChanged: _busy ? null : (s) { if (s != null) _setBookingStatus(row, s); },
            )
          : null,
      isThreeLine: subtitle.isNotEmpty && row['created_at'] != null,
    ));
  }
}
