import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'backend/auth_repository.dart';
import 'backend/catalogue_repository.dart';
import 'backend/library_repository.dart';
import 'hte_theme.dart';
import 'media/android_audio_playback_port.dart';
import 'media/android_media_ports.dart';
import 'media/media_models.dart';
import 'media/media_ports.dart';
import 'media/media_url_policy.dart';
import 'media/poster_candidates.dart';
import 'media/player_time_format.dart';

enum HteDestination {
  home('Home', Icons.home_outlined, Icons.home_rounded),
  discover('Discover', Icons.explore_outlined, Icons.explore_rounded),
  videos('Videos', Icons.ondemand_video_outlined, Icons.ondemand_video_rounded),
  library('Library', Icons.library_music_outlined, Icons.library_music_rounded),
  account('Account', Icons.person_outline_rounded, Icons.person_rounded);

  const HteDestination(this.label, this.icon, this.selectedIcon);

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

class HteShell extends StatefulWidget {
  const HteShell({required this.backendConfigured, super.key});

  final bool backendConfigured;

  @override
  State<HteShell> createState() => _HteShellState();
}

class _HteShellState extends State<HteShell> {
  int _selectedIndex = 0;
  late Future<HteCatalogue> _catalogueFuture;
  final HteAndroidAudioPlaybackPort _audioPort = HteAndroidAudioPlaybackPort();
  late final Stream<HtePlaybackSnapshot> _playbackSnapshots;
  StreamSubscription<HtePlaybackSnapshot>? _playbackSubscription;
  HtePlaybackSnapshot? _latestPlaybackSnapshot;

  @override
  void initState() {
    super.initState();
    _catalogueFuture = _loadCatalogue();
    _playbackSnapshots = _audioPort.snapshots.handleError((Object _) {});
    _playbackSubscription = _playbackSnapshots.listen((snapshot) {
      if (!mounted) return;
      setState(() => _latestPlaybackSnapshot = snapshot);
    });
  }

  @override
  void dispose() {
    _playbackSubscription?.cancel();
    _audioPort.dispose();
    super.dispose();
  }

  Future<HteCatalogue> _loadCatalogue() {
    if (!widget.backendConfigured) return Future.value(HteCatalogue.empty);
    return HteCatalogueRepository().load();
  }

  void _refreshCatalogue() {
    setState(() => _catalogueFuture = _loadCatalogue());
  }

  // Shared shell-level feedback for actions initiated outside the Library page.
  // The catalogue page keeps its own scoped helper for its independent actions.
  void _showLibraryMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  void _selectDestination(int index) {
    if (index < 0 || index >= HteDestination.values.length) return;
    setState(() => _selectedIndex = index);
  }

  Future<void> _playTrack(HteTrack track, List<HteTrack> queue) async {
    final candidates = queue.isEmpty ? [track] : queue;
    final playable = candidates.where((item) =>
        HteMediaUrlPolicy.directAudioUri(item.audioUrl ?? item.sourceUrl) != null).toList();
    final trackSource = track.audioUrl ?? track.sourceUrl;
    final selectedUrl = HteMediaUrlPolicy.directAudioUri(trackSource);
    if (selectedUrl == null) {
      final spotifyUrl = HteMediaUrlPolicy.spotifyTrackUri(trackSource);
      if (spotifyUrl != null) {
        try {
          await const MethodChannel('hte.universe/media').invokeMethod<void>(
            'openExternalUrl',
            {'url': spotifyUrl.toString()},
          );
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text(
                'Opening this track in Spotify. Playback is handled by Spotify; return to HTE Universe to keep browsing.',
              )),
            );
          }
        } on PlatformException {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Spotify could not be opened on this device.')),
            );
          }
        }
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('This track needs an official provider player or a direct HTE audio file.')),
      );
      return;
    }
    final items = playable.map((item) => HteMediaItem(
      id: item.id,
      title: item.title,
      artist: item.artist,
      sourceUrl: HteMediaUrlPolicy.directAudioUri(item.audioUrl ?? item.sourceUrl)!.toString(),
      artworkUrl: item.coverUrl,
    )).toList(growable: false);
    final selectedIndex = items.indexWhere((item) => item.id == track.id);
    try {
      await _audioPort.setQueue(items, startIndex: selectedIndex < 0 ? 0 : selectedIndex);
    } on PlatformException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('The Android player is unavailable. Please try again.')),
        );
      }
    }
  }

  Future<void> _downloadTrack(HteTrack track) async {
    if (!canRequestHteTrackDownload(track)) {
      _showLibraryMessage('This track is not cleared for download yet.');
      return;
    }
    try {
      await HteAndroidOfflineMediaPort().openTrackDownloadPage(track.id);
      _showLibraryMessage(
        'Opening secure HTE delivery. Download permission and temporary file creation are checked by HTE.',
      );
    } on PlatformException {
      _showLibraryMessage('The secure download page could not be opened. Please try again.');
    } on MissingPluginException {
      _showLibraryMessage('Secure downloads are unavailable on this build.');
    }
  }

  Future<void> _playVideo(HteVideo video) async {
    final youtubeId = video.youtubeId ?? HteMediaUrlPolicy.youtubeVideoId(video.videoUrl);
    final url = youtubeId == null ? video.videoUrl : 'https://www.youtube.com/watch?v=$youtubeId';
    try {
      await HteAndroidVideoPlaybackPort().open(HteMediaItem(
        id: video.id,
        title: video.title,
        artist: video.artist ?? 'HTE Universe',
        sourceUrl: url,
        artworkUrl: video.thumbnailUrl,
        sourcePlatform: youtubeId == null ? 'video' : 'youtube',
      ));
    } on PlatformException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('This video could not be opened on this device.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      _HomePage(
        catalogueFuture: _catalogueFuture,
        backendConfigured: widget.backendConfigured,
        onDiscover: () => _selectDestination(1),
        onVideos: () => _selectDestination(2),
        onRetry: _refreshCatalogue,
        onPlayTrack: (track, queue) => _playTrack(track, queue),
        onPlayVideo: _playVideo,
      ),
      _CataloguePage(
        title: 'Discover music',
        isVideo: false,
        catalogueFuture: _catalogueFuture,
        backendConfigured: widget.backendConfigured,
        onRetry: _refreshCatalogue,
        onPlayTrack: (track, queue) => _playTrack(track, queue),
        onPlayVideo: _playVideo,
        onDownloadTrack: _downloadTrack,
      ),
      _CataloguePage(
        title: 'Official videos',
        isVideo: true,
        catalogueFuture: _catalogueFuture,
        backendConfigured: widget.backendConfigured,
        onRetry: _refreshCatalogue,
        onPlayTrack: (track, queue) => _playTrack(track, queue),
        onPlayVideo: _playVideo,
        onDownloadTrack: _downloadTrack,
      ),
      _LibraryPage(
        backendConfigured: widget.backendConfigured,
        onAccount: () => _selectDestination(4),
        onPlayTrack: (track, queue) => _playTrack(track, queue),
      ),
      _AccountPage(backendConfigured: widget.backendConfigured),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 720;
        final page = IndexedStack(index: _selectedIndex, children: pages);

        if (compact) {
          return Scaffold(
            body: SafeArea(child: page),
            bottomNavigationBar: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _MiniPlayer(port: _audioPort, snapshots: _playbackSnapshots, initialSnapshot: _latestPlaybackSnapshot),
                NavigationBar(
              selectedIndex: _selectedIndex,
              onDestinationSelected: _selectDestination,
              destinations: [
                for (final destination in HteDestination.values)
                  NavigationDestination(
                    icon: Icon(destination.icon),
                    selectedIcon: Icon(destination.selectedIcon),
                    label: destination.label,
                  ),
              ],
                ),
              ],
            ),
          );
        }

        return Scaffold(
          body: SafeArea(
            child: Row(
              children: [
                NavigationRail(
                  minWidth: 88,
                  selectedIndex: _selectedIndex,
                  onDestinationSelected: _selectDestination,
                  labelType: NavigationRailLabelType.all,
                  leading: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 16, 12, 32),
                    child: Column(
                      children: [
                        SvgPicture.asset(
                          'assets/brand/high-tech-logo.svg',
                          width: 54,
                          height: 54,
                          semanticsLabel: 'HTE Universe logo',
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'HTE',
                          style: TextStyle(
                            color: HteColors.gold,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 2,
                          ),
                        ),
                      ],
                    ),
                  ),
                  destinations: [
                    for (final destination in HteDestination.values)
                      NavigationRailDestination(
                        icon: Icon(destination.icon),
                        selectedIcon: Icon(destination.selectedIcon),
                        label: Text(destination.label),
                      ),
                  ],
                ),
                const VerticalDivider(width: 1, thickness: 1),
                Expanded(
                  child: Column(
                    children: [
                      Expanded(
                        child: Align(
                          alignment: Alignment.topCenter,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 1240),
                            child: page,
                          ),
                        ),
                      ),
                      _MiniPlayer(port: _audioPort, snapshots: _playbackSnapshots, initialSnapshot: _latestPlaybackSnapshot),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _MiniPlayer extends StatelessWidget {
  const _MiniPlayer({required this.port, required this.snapshots, required this.initialSnapshot});

  final HteAndroidAudioPlaybackPort port;
  final Stream<HtePlaybackSnapshot> snapshots;
  final HtePlaybackSnapshot? initialSnapshot;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<HtePlaybackSnapshot>(
      stream: snapshots,
      initialData: initialSnapshot,
      builder: (context, state) {
        final snapshot = state.data;
        final item = snapshot?.currentItem;
        if (item == null) return const SizedBox.shrink();
        final artwork = HteMediaUrlPolicy.parseSecureUri(item.artworkUrl);

        return InkWell(
          onTap: () => showModalBottomSheet<void>(
            context: context,
            isScrollControlled: true,
            backgroundColor: HteColors.obsidian,
            builder: (_) => _ExpandedPlayer(port: port, snapshots: snapshots, initialSnapshot: state.data ?? initialSnapshot),
          ),
          child: Container(
            decoration: BoxDecoration(
              color: HteColors.surface,
              border: Border(
                top: BorderSide(color: HteColors.gold.withValues(alpha: .58), width: 1),
              ),
              boxShadow: [
                BoxShadow(color: Colors.black.withValues(alpha: .35), blurRadius: 18, offset: const Offset(0, -5)),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 9, 10, 9),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(9),
                    child: SizedBox(
                      width: 43,
                      height: 43,
                      child: artwork == null
                        ? const ColoredBox(color: HteColors.surfaceRaised,
                            child: Icon(Icons.graphic_eq_rounded, color: HteColors.gold))
                        : Image.network(artwork.toString(), fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => const ColoredBox(color: HteColors.surfaceRaised,
                              child: Icon(Icons.graphic_eq_rounded, color: HteColors.gold))),
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: HteColors.primaryText, fontWeight: FontWeight.w700, fontSize: 12)),
                        const SizedBox(height: 2),
                        Text(item.artist, maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: HteColors.secondaryText, fontSize: 10)),
                      ],
                    ),
                  ),
                  IconButton(tooltip: 'Previous track', onPressed: () => port.skipPrevious(),
                    icon: const Icon(Icons.skip_previous_rounded, color: HteColors.silver)),
                  Container(
                    decoration: const BoxDecoration(shape: BoxShape.circle, color: HteColors.gold),
                    child: IconButton(
                      tooltip: snapshot?.isPlaying == true ? 'Pause' : 'Play',
                      onPressed: () => snapshot?.isPlaying == true ? port.pause() : port.play(),
                      icon: Icon(snapshot?.isPlaying == true ? Icons.pause_rounded : Icons.play_arrow_rounded,
                        color: HteColors.obsidian),
                    ),
                  ),
                  IconButton(tooltip: 'Next track', onPressed: () => port.skipNext(),
                    icon: const Icon(Icons.skip_next_rounded, color: HteColors.silver)),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ExpandedPlayer extends StatelessWidget {
  const _ExpandedPlayer({required this.port, required this.snapshots, required this.initialSnapshot});

  final HteAndroidAudioPlaybackPort port;
  final Stream<HtePlaybackSnapshot> snapshots;
  final HtePlaybackSnapshot? initialSnapshot;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: StreamBuilder<HtePlaybackSnapshot>(
      stream: snapshots,
      initialData: initialSnapshot,
      builder: (context, state) {
        final snapshot = state.data;
        final item = snapshot?.currentItem;
        if (item == null) {
          return const SizedBox(height: 260, child: Center(
            child: Text('Nothing is playing', style: TextStyle(color: HteColors.secondaryText))));
        }
        final artwork = HteMediaUrlPolicy.parseSecureUri(item.artworkUrl);
        final durationMs = snapshot?.duration.inMilliseconds ?? 0;
        final positionMs = snapshot?.position.inMilliseconds ?? 0;
        final max = durationMs > 0 ? durationMs.toDouble() : 1.0;
        final value = positionMs.toDouble().clamp(0.0, max);

        return LayoutBuilder(
          builder: (context, constraints) {
            final viewport = MediaQuery.sizeOf(context);
            final availableWidth = constraints.maxWidth.isFinite
                ? constraints.maxWidth
                : viewport.width;
            final availableHeight = constraints.maxHeight.isFinite
                ? constraints.maxHeight
                : viewport.height;
            final artworkSize = math.min(
              280.0,
              math.min(
                math.max(120.0, availableWidth - 44),
                math.max(120.0, availableHeight * .34),
              ),
            ).toDouble();

            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(22, 12, 22, 26),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: constraints.maxHeight.isFinite
                      ? math.max(0.0, constraints.maxHeight - 38).toDouble()
                      : 0.0,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(children: [
                      IconButton(onPressed: () => Navigator.of(context).pop(),
                        tooltip: 'Close player',
                        icon: const Icon(Icons.keyboard_arrow_down_rounded, color: HteColors.silver, size: 30)),
                      const Expanded(child: Text('NOW PLAYING', textAlign: TextAlign.center,
                        style: TextStyle(color: HteColors.goldHighlight, fontSize: 10,
                          letterSpacing: 2, fontWeight: FontWeight.w800))),
                      const SizedBox(width: 48),
                    ]),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: HteColors.gold.withValues(alpha: .6)),
                        boxShadow: [BoxShadow(color: HteColors.gold.withValues(alpha: .14), blurRadius: 26)],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(19),
                        child: SizedBox.square(
                          dimension: artworkSize,
                          child: artwork == null
                            ? const ColoredBox(color: HteColors.surfaceRaised,
                                child: Icon(Icons.graphic_eq_rounded, color: HteColors.gold, size: 80))
                            : Image.network(artwork.toString(), fit: BoxFit.cover,
                                errorBuilder: (_, _, _) => const ColoredBox(color: HteColors.surfaceRaised,
                                  child: Icon(Icons.graphic_eq_rounded, color: HteColors.gold, size: 80))),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(item.title, maxLines: 2, overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: HteColors.primaryText, fontSize: 22, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 5),
                    Text(item.artist, maxLines: 2, overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: HteColors.secondaryText, fontSize: 14)),
                    const SizedBox(height: 14),
                    Slider(
                      value: value,
                      max: max,
                      onChanged: durationMs > 0
                        ? (next) => port.seek(Duration(milliseconds: next.round()))
                        : null,
                      activeColor: HteColors.gold,
                      inactiveColor: HteColors.divider,
                    ),
                    Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                      Text(formatHtePlayerTime(snapshot?.position ?? Duration.zero),
                        style: const TextStyle(color: HteColors.secondaryText, fontSize: 11)),
                      Text(formatHtePlayerTime(snapshot?.duration ?? Duration.zero),
                        style: const TextStyle(color: HteColors.secondaryText, fontSize: 11)),
                    ]),
                    const SizedBox(height: 10),
                    Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                      IconButton(
                        tooltip: snapshot?.shuffleEnabled == true ? 'Turn shuffle off' : 'Turn shuffle on',
                        onPressed: () => port.setShuffle(!(snapshot?.shuffleEnabled ?? false)),
                        icon: Icon(Icons.shuffle_rounded,
                          color: snapshot?.shuffleEnabled == true ? HteColors.gold : HteColors.secondaryText),
                      ),
                      IconButton(tooltip: 'Previous track', onPressed: () => port.skipPrevious(),
                        icon: const Icon(Icons.skip_previous_rounded, color: HteColors.primaryText, size: 34)),
                      Container(
                        decoration: const BoxDecoration(shape: BoxShape.circle, color: HteColors.gold),
                        child: IconButton(
                          iconSize: 34,
                          tooltip: snapshot?.isPlaying == true ? 'Pause' : 'Play',
                          onPressed: () => snapshot?.isPlaying == true ? port.pause() : port.play(),
                          icon: Icon(snapshot?.isPlaying == true ? Icons.pause_rounded : Icons.play_arrow_rounded,
                            color: HteColors.obsidian),
                        ),
                      ),
                      IconButton(tooltip: 'Next track', onPressed: () => port.skipNext(),
                        icon: const Icon(Icons.skip_next_rounded, color: HteColors.primaryText, size: 34)),
                      IconButton(
                        tooltip: switch (snapshot?.repeatMode) {
                          'all' => 'Repeat all',
                          'one' => 'Repeat one',
                          _ => 'Repeat off',
                        },
                        onPressed: () => port.setRepeatMode(switch (snapshot?.repeatMode) {
                          'off' => HteRepeatMode.all,
                          'all' => HteRepeatMode.one,
                          _ => HteRepeatMode.off,
                        }),
                        icon: Icon(
                          snapshot?.repeatMode == 'one' ? Icons.repeat_one_rounded : Icons.repeat_rounded,
                          color: snapshot?.repeatMode != null && snapshot?.repeatMode != 'off'
                              ? HteColors.gold : HteColors.secondaryText,
                        ),
                      ),
                    ]),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: snapshot?.queue.isNotEmpty == true
                            ? () => showModalBottomSheet<void>(
                                context: context,
                                showDragHandle: true,
                                backgroundColor: HteColors.obsidian,
                                builder: (sheetContext) => SafeArea(
                                  child: SizedBox(
                                    height: math.min(MediaQuery.sizeOf(sheetContext).height * .58, 440).toDouble(),
                                    child: Column(
                                      children: [
                                        const ListTile(
                                          title: Text('Up next', style: TextStyle(
                                            color: HteColors.primaryText, fontWeight: FontWeight.w800)),
                                        ),
                                        Expanded(
                                          child: ListView.separated(
                                            itemCount: snapshot!.queue.length,
                                            separatorBuilder: (_, _) => const Divider(height: 1, color: HteColors.divider),
                                            itemBuilder: (context, index) {
                                              final queued = snapshot.queue[index];
                                              final selected = index == snapshot.currentQueueIndex;
                                              return ListTile(
                                                selected: selected,
                                                leading: Icon(selected ? Icons.graphic_eq_rounded : Icons.music_note_rounded,
                                                  color: selected ? HteColors.gold : HteColors.secondaryText),
                                                title: Text(queued.title, maxLines: 1, overflow: TextOverflow.ellipsis,
                                                  style: TextStyle(color: selected ? HteColors.gold : HteColors.primaryText)),
                                                subtitle: Text(queued.artist, maxLines: 1, overflow: TextOverflow.ellipsis),
                                                onTap: () {
                                                  port.setQueue(snapshot.queue, startIndex: index);
                                                  Navigator.of(sheetContext).pop();
                                                },
                                              );
                                            },
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              )
                            : null,
                        icon: const Icon(Icons.queue_music_rounded),
                        label: Text('Queue · ${snapshot?.queue.length ?? 0}'),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    ),
  );
}

class _HomePage extends StatelessWidget {
  const _HomePage({
    required this.catalogueFuture,
    required this.backendConfigured,
    required this.onDiscover,
    required this.onVideos,
    required this.onRetry,
    required this.onPlayTrack,
    required this.onPlayVideo,
  });

  final Future<HteCatalogue> catalogueFuture;
  final bool backendConfigured;
  final VoidCallback onDiscover;
  final VoidCallback onVideos;
  final VoidCallback onRetry;
  final void Function(HteTrack track, List<HteTrack> queue) onPlayTrack;
  final ValueChanged<HteVideo> onPlayVideo;

  @override
  Widget build(BuildContext context) => FutureBuilder<HteCatalogue>(
    future: catalogueFuture,
    builder: (context, snapshot) {
      final catalogue = snapshot.data ?? HteCatalogue.empty;
      final featured = catalogue.tracks.isNotEmpty ? catalogue.tracks.first : null;
      final heroImage = catalogue.releases.isNotEmpty ? catalogue.releases.first.coverUrl : featured?.coverUrl;
      final heroUri = HteMediaUrlPolicy.parseSecureUri(heroImage);
      final textScale = MediaQuery.textScalerOf(context).scale(1.0);
      final heroHeight = 304.0 + (500.0 * (textScale - 1.0).clamp(0.0, 1.0));

      return ListView(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 38),
        children: [
          Row(children: [
            Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: HteColors.gold.withValues(alpha: .8), width: 1.5),
                boxShadow: [BoxShadow(color: HteColors.gold.withValues(alpha: .22), blurRadius: 18)],
              ),
              child: SvgPicture.asset('assets/brand/high-tech-logo.svg', width: 44, height: 44,
                semanticsLabel: 'HTE Universe logo'),
            ),
            const SizedBox(width: 12),
            const Expanded(child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('HTE UNIVERSE', style: TextStyle(color: HteColors.primaryText,
                  fontWeight: FontWeight.w900, letterSpacing: 2.1, fontSize: 16)),
                SizedBox(height: 3),
                Text('MUSIC. CREATIVITY. CONNECTION.', style: TextStyle(
                  color: HteColors.secondaryText, fontSize: 9, letterSpacing: 1.35)),
              ],
            )),
            Container(
              decoration: BoxDecoration(color: HteColors.surfaceRaised, shape: BoxShape.circle,
                border: Border.all(color: HteColors.divider)),
              child: IconButton(tooltip: 'Discover music and videos', onPressed: onDiscover,
                icon: const Icon(Icons.search_rounded, color: HteColors.gold)),
            ),
          ]),
          const SizedBox(height: 20),
          InkWell(
            onTap: onDiscover,
            borderRadius: BorderRadius.circular(18),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
              decoration: BoxDecoration(color: HteColors.surfaceRaised,
                borderRadius: BorderRadius.circular(18), border: Border.all(color: HteColors.divider)),
              child: const Row(children: [
                Icon(Icons.search_rounded, color: HteColors.secondaryText, size: 20),
                SizedBox(width: 10),
                Expanded(child: Text('Search music, artists and videos',
                  style: TextStyle(color: HteColors.secondaryText, fontSize: 13))),
                Icon(Icons.graphic_eq_rounded, color: HteColors.gold, size: 19),
              ]),
            ),
          ),
          const SizedBox(height: 20),
          Container(
            // Give the hero room to preserve readable copy and both actions
            // when Android's accessibility text scaling is increased.
            height: heroHeight,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: HteColors.gold.withValues(alpha: .55)),
              gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
                colors: [Color(0xFF30220D), Color(0xFF15110C), Color(0xFF08090B)]),
              boxShadow: [BoxShadow(color: HteColors.gold.withValues(alpha: .16), blurRadius: 28, spreadRadius: 1)],
            ),
            child: Stack(fit: StackFit.expand, children: [
              if (heroUri != null)
                Image.network(heroUri.toString(), fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const SizedBox.shrink()),
              DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(
                begin: Alignment.centerLeft, end: Alignment.centerRight,
                colors: [
                  const Color(0xFF050607).withValues(alpha: .96),
                  const Color(0xFF050607).withValues(alpha: .76),
                  const Color(0xFF050607).withValues(alpha: .18),
                ],
              ))),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 18, 18),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  const Row(children: [
                    Icon(Icons.auto_awesome, color: HteColors.gold, size: 14),
                    SizedBox(width: 7),
                    Expanded(child: Text('THE SOUND OF AFRICA', maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: HteColors.goldHighlight,
                        fontSize: 9, letterSpacing: 1.8, fontWeight: FontWeight.w800))),
                  ]),
                  Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('Feel the Music.\nLive the Vibes.', style: TextStyle(
                      color: Colors.white, fontSize: 27, height: 1.08,
                      fontWeight: FontWeight.w900, letterSpacing: -.6)),
                    const SizedBox(height: 8),
                    Text(featured == null ? 'Discover music, artists and official videos.' : 'Featured now · ${featured.artist}',
                      maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: HteColors.silver, fontSize: 11)),
                    const SizedBox(height: 14),
                    Wrap(spacing: 9, children: [
                      FilledButton.icon(onPressed: onDiscover,
                        icon: const Icon(Icons.explore_rounded, size: 17), label: const Text('Explore')),
                      OutlinedButton.icon(onPressed: onVideos,
                        icon: const Icon(Icons.play_circle_outline_rounded, size: 17), label: const Text('Videos')),
                    ]),
                  ]),
                ]),
              ),
              Positioned(right: 16, top: 16, child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(color: Colors.black.withValues(alpha: .58),
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(color: HteColors.gold.withValues(alpha: .45))),
                child: const Text('HTE ORIGINAL', style: TextStyle(color: HteColors.goldHighlight,
                  fontSize: 8, letterSpacing: 1.2, fontWeight: FontWeight.w800)),
              )),
            ]),
          ),
          const SizedBox(height: 24),
          if (!backendConfigured)
            const _StatusPanel(icon: Icons.cloud_off_outlined, title: 'Catalogue connection unavailable',
              detail: 'The app shell is available, but Supabase configuration could not be loaded.')
          else if (snapshot.hasError)
            _StatusPanel(icon: Icons.cloud_off_outlined, title: 'Could not load the catalogue',
              detail: 'Check your connection and retry. Published data remains protected by Supabase policies.',
              action: onRetry)
          else if (!snapshot.hasData)
            const _StatusPanel(icon: Icons.sync, title: 'Loading the HTE catalogue',
              detail: 'Connecting to published music, artists and videos.', loading: true)
          else ...[
            _PremiumSectionHeading(title: 'Trending today',
              subtitle: 'Official music from the HTE catalogue', actionLabel: 'See all', onAction: onDiscover),
            if (catalogue.tracks.isEmpty)
              const _EmptyPanel(title: 'New music is on the way',
                detail: 'Published tracks will appear here when available.')
            else
              SizedBox(height: 190, child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: catalogue.tracks.take(12).length,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (context, index) {
                  final track = catalogue.tracks[index];
                  final artwork = HteMediaUrlPolicy.parseSecureUri(track.coverUrl);
                  return SizedBox(width: 138, child: InkWell(
                    onTap: () => onPlayTrack(track, catalogue.tracks),
                    borderRadius: BorderRadius.circular(16),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(child: Container(
                        width: 138,
                        decoration: BoxDecoration(color: HteColors.surfaceRaised,
                          borderRadius: BorderRadius.circular(16), border: Border.all(color: HteColors.divider)),
                        clipBehavior: Clip.antiAlias,
                        child: Stack(fit: StackFit.expand, children: [
                          if (artwork != null)
                            Image.network(artwork.toString(), fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => const Center(
                                child: Icon(Icons.music_note_rounded, color: HteColors.gold, size: 34))),
                          const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(
                            begin: Alignment.topCenter, end: Alignment.bottomCenter,
                            colors: [Colors.transparent, Color(0xAA000000)]))),
                          const Positioned(right: 9, bottom: 9, child: CircleAvatar(
                            radius: 17, backgroundColor: HteColors.gold,
                            child: Icon(Icons.play_arrow_rounded, color: HteColors.obsidian))),
                        ]),
                      )),
                      const SizedBox(height: 8),
                      Text(track.title, maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: HteColors.primaryText, fontWeight: FontWeight.w700, fontSize: 12)),
                      Text(track.artist, maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: HteColors.secondaryText, fontSize: 10)),
                    ]),
                  ));
                },
              )),
            if (catalogue.artists.isNotEmpty) ...[
              const SizedBox(height: 24),
              _PremiumSectionHeading(title: 'Featured artists',
                subtitle: 'Discover the people behind the sound', actionLabel: 'Explore', onAction: onDiscover),
              SizedBox(height: 112, child: ListView.separated(
                scrollDirection: Axis.horizontal, itemCount: catalogue.artists.take(12).length,
                separatorBuilder: (_, _) => const SizedBox(width: 18),
                itemBuilder: (context, index) {
                  final artist = catalogue.artists[index];
                  final imageUri = HteMediaUrlPolicy.parseSecureUri(artist.imageUrl);
                  return SizedBox(
                    width: 76,
                    child: InkWell(
                      onTap: onDiscover,
                      borderRadius: BorderRadius.circular(14),
                      child: Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(2),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: HteColors.gold.withValues(alpha: .8),
                                width: 1.3,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: HteColors.gold.withValues(alpha: .12),
                                  blurRadius: 12,
                                ),
                              ],
                            ),
                            child: ClipOval(
                              child: SizedBox(
                                width: 58,
                                height: 58,
                                child: imageUri == null
                                    ? const ColoredBox(
                                        color: HteColors.surfaceRaised,
                                        child: Icon(Icons.person_rounded, color: HteColors.gold),
                                      )
                                    : Image.network(
                                        imageUri.toString(),
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, _, _) => const ColoredBox(
                                          color: HteColors.surfaceRaised,
                                          child: Icon(Icons.person_rounded, color: HteColors.gold),
                                        ),
                                      ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 7),
                          Text(
                            artist.name,
                            maxLines: 2,
                            textAlign: TextAlign.center,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: HteColors.primaryText,
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              )),
            ],
            if (catalogue.videos.isNotEmpty) ...[
              const SizedBox(height: 22),
              _PremiumSectionHeading(title: 'Watch on HTE',
                subtitle: 'Official videos and performances', actionLabel: 'All videos', onAction: onVideos),
              SizedBox(height: 150, child: ListView.separated(
                scrollDirection: Axis.horizontal, itemCount: catalogue.videos.take(8).length,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (context, index) {
                  final video = catalogue.videos[index];
                  final poster = HteMediaUrlPolicy.parseSecureUri(video.thumbnailUrl);
                  return SizedBox(width: 220, child: InkWell(
                    onTap: () => onPlayVideo(video), borderRadius: BorderRadius.circular(16),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(child: ClipRRect(borderRadius: BorderRadius.circular(16),
                        child: Stack(fit: StackFit.expand, children: [
                          if (poster != null)
                            Image.network(poster.toString(), fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => const ColoredBox(color: HteColors.surfaceRaised)),
                          const ColoredBox(color: Color(0x26000000)),
                          const Center(child: CircleAvatar(radius: 19, backgroundColor: HteColors.gold,
                            child: Icon(Icons.play_arrow_rounded, color: HteColors.obsidian))),
                        ]))),
                      const SizedBox(height: 7),
                      Text(video.title, maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: HteColors.primaryText, fontWeight: FontWeight.w700, fontSize: 12)),
                    ]),
                  ));
                },
              )),
            ],
            const SizedBox(height: 20),
            Wrap(spacing: 8, runSpacing: 8, children: [
              _CountPill(label: 'Tracks', count: catalogue.tracks.length),
              _CountPill(label: 'Videos', count: catalogue.videos.length),
              _CountPill(label: 'Releases', count: catalogue.releases.length),
              _CountPill(label: 'Artists', count: catalogue.artists.length),
            ]),
          ],
        ],
      );
    },
  );
}

class _PremiumSectionHeading extends StatelessWidget {
  const _PremiumSectionHeading({required this.title, required this.subtitle,
    required this.actionLabel, required this.onAction});

  final String title;
  final String subtitle;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: Theme.of(context).textTheme.titleLarge?.copyWith(
          color: HteColors.primaryText, fontWeight: FontWeight.w800)),
        const SizedBox(height: 3),
        Text(subtitle, style: Theme.of(context).textTheme.bodySmall?.copyWith(
          color: HteColors.secondaryText, fontSize: 10)),
      ])),
      TextButton(onPressed: onAction, child: Text(actionLabel, style: const TextStyle(
        color: HteColors.goldHighlight, fontSize: 11, fontWeight: FontWeight.w700))),
    ]),
  );
}
class _CataloguePage extends StatefulWidget {
  const _CataloguePage({
    required this.title,
    required this.isVideo,
    required this.catalogueFuture,
    required this.backendConfigured,
    required this.onRetry,
    required this.onPlayTrack,
    required this.onPlayVideo,
    required this.onDownloadTrack,
  });

  final String title;
  final bool isVideo;
  final Future<HteCatalogue> catalogueFuture;
  final bool backendConfigured;
  final VoidCallback onRetry;
  final void Function(HteTrack track, List<HteTrack> queue) onPlayTrack;
  final ValueChanged<HteVideo> onPlayVideo;
  final ValueChanged<HteTrack> onDownloadTrack;

  @override
  State<_CataloguePage> createState() => _CataloguePageState();
}

class _CataloguePageState extends State<_CataloguePage> {
  String _query = '';
  HteLibraryRepository? _library;
  HteLibraryRepository get _libraryRepository => _library ??= HteLibraryRepository();

  void _showLibraryMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _saveFavourite(HteTrack track) async {
    if (!widget.backendConfigured) {
      _showLibraryMessage('Your library is unavailable right now. Please try again later.');
      return;
    }
    if (HteAuthRepository.currentUser == null) {
      _showLibraryMessage('Sign in from Account to save tracks to your favourites.');
      return;
    }
    try {
      await _libraryRepository.addFavorite(track.id);
      _showLibraryMessage('Added to your favourites.');
    } catch (_) {
      _showLibraryMessage('Could not save this track. Please try again.');
    }
  }

  Future<void> _addTrackToPlaylist(HteTrack track) async {
    if (!widget.backendConfigured) {
      _showLibraryMessage('Your library is unavailable right now. Please try again later.');
      return;
    }
    if (HteAuthRepository.currentUser == null) {
      _showLibraryMessage('Sign in from Account to use playlists.');
      return;
    }
    try {
      final playlists = await _libraryRepository.loadPlaylists();
      if (!mounted) return;
      if (playlists.isEmpty) {
        _showLibraryMessage('Create a playlist in Library before adding tracks.');
        return;
      }
      final selected = await showDialog<HtePlaylist>(
        context: context,
        builder: (dialogContext) => SimpleDialog(
          title: const Text('Add to playlist'),
          children: [
            for (final playlist in playlists)
              SimpleDialogOption(
                onPressed: () => Navigator.of(dialogContext).pop(playlist),
                child: Text(playlist.name),
              ),
          ],
        ),
      );
      if (selected == null || !mounted) return;
      await _libraryRepository.addTrackToPlaylist(selected.id, track.id);
      _showLibraryMessage('Added to ${selected.name}.');
    } catch (_) {
      _showLibraryMessage('Could not add this track to the playlist. Please try again.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 24, 22, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.title, style: Theme.of(context).textTheme.headlineMedium),
              const SizedBox(height: 14),
              TextField(
                onChanged: (value) => setState(() => _query = value.trim().toLowerCase()),
                decoration: InputDecoration(
                  hintText: widget.isVideo ? 'Search official videos' : 'Search tracks, artists or genres',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear search',
                          onPressed: () => setState(() => _query = ''),
                          icon: const Icon(Icons.close),
                        ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: !widget.backendConfigured
              ? const _StatusPanel(
                  icon: Icons.cloud_off_outlined,
                  title: 'Catalogue unavailable',
                  detail: 'Supabase configuration is missing or failed to initialize.',
                )
              : FutureBuilder<HteCatalogue>(
                  future: widget.catalogueFuture,
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return _StatusPanel(
                        icon: Icons.cloud_off_outlined,
                        title: 'Could not load catalogue',
                        detail: 'Check your internet connection and retry.',
                        action: widget.onRetry,
                      );
                    }
                    if (!snapshot.hasData) {
                      return const _StatusPanel(
                        icon: Icons.sync,
                        title: 'Loading catalogue',
                        detail: 'Fetching published HTE content.',
                        loading: true,
                      );
                    }
                    final catalogue = snapshot.data!;
                    if (widget.isVideo) {
                      final videos = catalogue.videos.where((video) {
                        final text = '${video.title} ${video.artist ?? ''} ${video.description ?? ''}'.toLowerCase();
                        return text.contains(_query);
                      }).toList(growable: false);
                      if (videos.isEmpty) {
                        return _EmptyPanel(
                          title: _query.isEmpty ? 'No published videos yet' : 'No videos match this search',
                          detail: _query.isEmpty ? 'Official video entries will appear here when published.' : 'Try another title or artist.',
                        );
                      }
                      return ListView.separated(
                        padding: const EdgeInsets.fromLTRB(22, 4, 22, 28),
                        itemCount: videos.length,
                        separatorBuilder: (_, _) => const Divider(height: 20),
                        itemBuilder: (context, index) {
                          final video = videos[index];
                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: _HtePoster(
                              thumbnailUrl: video.thumbnailUrl,
                              videoUrl: video.videoUrl,
                            ),
                            title: Text(video.title, maxLines: 2, overflow: TextOverflow.ellipsis),
                            subtitle: Text(video.artist ?? 'HTE Universe'),
                            onTap: () => widget.onPlayVideo(video),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.ondemand_video_outlined, color: HteColors.gold),
                              ],
                            ),
                          );
                        },
                      );
                    }

                    final tracks = catalogue.tracks.where((track) {
                      final text = '${track.title} ${track.artist} ${track.genre ?? ''}'.toLowerCase();
                      return text.contains(_query);
                    }).toList(growable: false);
                    if (tracks.isEmpty) {
                      return _EmptyPanel(
                        title: _query.isEmpty ? 'No published tracks yet' : 'No tracks match this search',
                        detail: _query.isEmpty ? 'Published HTE tracks will appear here.' : 'Try another song, artist or genre.',
                      );
                    }
                    return ListView.separated(
                      padding: const EdgeInsets.fromLTRB(22, 4, 22, 28),
                      itemCount: tracks.length,
                      separatorBuilder: (_, _) => const Divider(height: 20),
                      itemBuilder: (context, index) {
                        final track = tracks[index];
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: _TrackArtwork(url: track.coverUrl),
                          title: Text(track.title, maxLines: 2, overflow: TextOverflow.ellipsis),
                          subtitle: Text(track.genre == null || track.genre!.isEmpty
                              ? track.artist
                              : '${track.artist} · ${track.genre}'),
                          onTap: () => widget.onPlayTrack(track, tracks),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (canRequestHteTrackDownload(track))
                                IconButton(
                                  tooltip: 'Download ${track.title}',
                                  onPressed: () => widget.onDownloadTrack(track),
                                  icon: const Icon(Icons.download_outlined, color: HteColors.gold),
                                ),
                              PopupMenuButton<String>(
                                tooltip: 'Save or organise ${track.title}',
                                onSelected: (value) {
                                  if (value == 'favourite') _saveFavourite(track);
                                  if (value == 'playlist') _addTrackToPlaylist(track);
                                },
                                itemBuilder: (context) => const [
                                  PopupMenuItem(
                                    value: 'favourite',
                                    child: Text('Save to favourites'),
                                  ),
                                  PopupMenuItem(
                                    value: 'playlist',
                                    child: Text('Add to playlist'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _LibraryPage extends StatelessWidget {
  const _LibraryPage({
    required this.backendConfigured,
    required this.onAccount,
    required this.onPlayTrack,
  });

  final bool backendConfigured;
  final VoidCallback onAccount;
  final void Function(HteTrack track, List<HteTrack> queue) onPlayTrack;

  @override
  Widget build(BuildContext context) {
    if (!backendConfigured) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 16, 22, 8),
            child: Align(
              alignment: Alignment.centerRight,
              child: OutlinedButton.icon(
                onPressed: () => _showOfflineDownloads(context),
                icon: const Icon(Icons.download_done_outlined),
                label: const Text('Offline downloads'),
              ),
            ),
          ),
          const Expanded(
            child: _StatusPanel(
              icon: Icons.cloud_off_outlined,
              title: 'Online library unavailable',
              detail: 'Your local offline downloads remain available below.',
            ),
          ),
        ],
      );
    }

    return StreamBuilder<AuthState>(
      stream: HteAuthRepository.authChanges,
      builder: (context, snapshot) {
        final user = snapshot.data?.session?.user ?? HteAuthRepository.currentUser;
        if (user == null) {
          return Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(28),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.library_music_outlined, size: 46, color: HteColors.gold),
                    const SizedBox(height: 18),
                    Text('Your library', style: Theme.of(context).textTheme.headlineMedium),
                    const SizedBox(height: 12),
                    Text(
                      'Sign in to save favourite tracks and build your own playlists across your HTE devices.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 22),
                    FilledButton.icon(
                      onPressed: onAccount,
                      icon: const Icon(Icons.person_outline),
                      label: const Text('Sign in to your account'),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: () => _showOfflineDownloads(context),
                      icon: const Icon(Icons.download_done_outlined),
                      label: const Text('View offline downloads'),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        return _SignedInLibrary(
          key: ValueKey(user.id),
          onPlayTrack: onPlayTrack,
          onOpenDownloads: () => _showOfflineDownloads(context),
        );
      },
    );
  }
}

void _showOfflineDownloads(BuildContext context) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _OfflineDownloadsSheet(backendConfigured: widget.backendConfigured),
  );
}

class _OfflineDownloadsSheet extends StatefulWidget {
  const _OfflineDownloadsSheet({required this.backendConfigured});

  final bool backendConfigured;

  @override
  State<_OfflineDownloadsSheet> createState() => _OfflineDownloadsSheetState();
}

class _OfflineDownloadsSheetState extends State<_OfflineDownloadsSheet> {
  final HteAndroidOfflineMediaPort _downloads = HteAndroidOfflineMediaPort();
  late Future<List<Map<Object?, Object?>>> _future;

  @override
  void initState() {
    super.initState();
    _future = _downloads.listDownloads();
  }

  Future<void> _refresh() async {
    final next = _downloads.listDownloads();
    setState(() => _future = next);
    try {
      await next;
    } catch (_) {
      // FutureBuilder presents the safe error state.
    }
  }

  Future<void> _remove(Map<Object?, Object?> record) async {
    final id = record['id'];
    if (id is! num) return;
    try {
      await _downloads.removeDownloadById(id.toInt());
      await _refresh();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Download removed from this device.')),
        );
      }
    } on PlatformException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not remove this download. Please try again.')),
        );
      }
    }
  }

  Future<void> _retry(Map<Object?, Object?> record) async {
    final mediaId = record['mediaId']?.toString().trim() ?? '';
    final oldId = record['id'];
    final title = record['title']?.toString() ?? 'HTE download';
    if (!RegExp(r'^[0-9a-fA-F-]{36}
    final id = record['id'];
    if (id is! num) return;
    try {
      // Native validates completion, audio type and the app-owned local URI.
      // This also supports legacy records that predate stable media IDs.
      await _downloads.playDownloadById(id.toInt());
      if (mounted) Navigator.of(context).pop();
    } on PlatformException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('This offline track could not be played.')),
        );
      }
    }
  }

  String _sizeLabel(int bytes) {
    if (bytes <= 0) return '';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  @override
  Widget build(BuildContext context) {
    return FractionallySizedBox(
      heightFactor: 0.82,
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 4, 16, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Offline downloads', style: Theme.of(context).textTheme.titleLarge),
                        const SizedBox(height: 3),
                        Text(
                          'App-managed downloads · available without signing in',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Refresh downloads',
                    onPressed: _refresh,
                    icon: const Icon(Icons.refresh),
                  ),
                ],
              ),
            ),
            Expanded(
              child: FutureBuilder<List<Map<Object?, Object?>>>(
                future: _future,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return _StatusPanel(
                      icon: Icons.cloud_off_outlined,
                      title: 'Downloads unavailable',
                      detail: 'Android could not read the local download list.',
                      action: _refresh,
                    );
                  }
                  if (!snapshot.hasData) {
                    return const _StatusPanel(
                      icon: Icons.sync,
                      title: 'Loading offline downloads',
                      detail: 'Reading files saved on this phone.',
                      loading: true,
                    );
                  }
                  final records = snapshot.data!;
                  if (records.isEmpty) {
                    return ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(22),
                      children: const [
                        SizedBox(height: 70),
                        _EmptyPanel(
                          title: 'No offline downloads yet',
                          detail: 'App-managed audio downloads appear here. Browser downloads are saved in your system Downloads folder.',
                        ),
                      ],
                    );
                  }
                  return RefreshIndicator(
                    onRefresh: _refresh,
                    child: ListView.separated(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
                      itemCount: records.length,
                      separatorBuilder: (_, _) => const Divider(height: 12),
                      itemBuilder: (context, index) {
                        final record = records[index];
                        final title = record['title']?.toString() ?? 'HTE download';
                        final status = record['status']?.toString() ?? 'Unknown';
                        final mediaType = record['mediaType']?.toString() ?? 'audio';
                        final localUri = record['localUri']?.toString() ?? '';
                        final id = record['id'];
                        final mediaId = record['mediaId']?.toString() ?? '';
                        final canRetry = widget.backendConfigured && status.toLowerCase() == 'failed' &&
                            mediaType.toLowerCase() == 'audio' &&
                            RegExp(r'^[0-9a-fA-F-]{36} = (record['downloadedBytes'] as num?)?.toInt() ?? 0;
                        final total = (record['totalBytes'] as num?)?.toInt() ?? -1;
                        final downloaded = status.toLowerCase() == 'downloaded';
                        final canPlay = downloaded && mediaType.toLowerCase() == 'audio' && localUri.isNotEmpty && id is num;
                        final progress = total > 0 ? (received / total).clamp(0.0, 1.0).toDouble() : null;
                        final detail = [
                          status,
                          if (_sizeLabel(received).isNotEmpty) _sizeLabel(received),
                          if (total > 0) 'of ${_sizeLabel(total)}',
                        ].join(' · ');
                        return Column(
                          children: [
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: CircleAvatar(
                                backgroundColor: HteColors.surface,
                                child: Icon(
                                  mediaType.toLowerCase() == 'video'
                                      ? Icons.movie_outlined
                                      : Icons.music_note_rounded,
                                  color: HteColors.gold,
                                ),
                              ),
                              title: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis),
                              subtitle: Text(detail, maxLines: 2, overflow: TextOverflow.ellipsis),
                              trailing: Wrap(
                                spacing: 0,
                                children: [
                                  if (canRetry)
                                    IconButton(
                                      tooltip: 'Retry with a fresh authorised URL',
                                      onPressed: () => _retry(record),
                                      icon: const Icon(Icons.refresh, color: HteColors.gold),
                                    ),
                                  if (canPlay)
                                    IconButton(
                                      tooltip: 'Play offline',
                                      onPressed: () => _play(record),
                                      icon: const Icon(Icons.play_circle_outline, color: HteColors.gold),
                                    ),
                                  IconButton(
                                    tooltip: 'Remove download',
                                    onPressed: id is num ? () => _remove(record) : null,
                                    icon: const Icon(Icons.delete_outline),
                                  ),
                                ],
                              ),
                            ),
                            if (progress != null && !downloaded)
                              LinearProgressIndicator(value: progress),
                            if (mediaType.toLowerCase() == 'video')
                              const Align(
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  'Video downloads are not enabled in this release.',
                                  style: TextStyle(color: HteColors.secondaryText, fontSize: 11),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SignedInLibrary extends StatefulWidget {
  const _SignedInLibrary({
    required this.onPlayTrack,
    required this.onOpenDownloads,
    super.key,
  });

  final void Function(HteTrack track, List<HteTrack> queue) onPlayTrack;
  final VoidCallback onOpenDownloads;

  @override
  State<_SignedInLibrary> createState() => _SignedInLibraryState();
}

class _SignedInLibraryState extends State<_SignedInLibrary> {
  final HteLibraryRepository _repository = HteLibraryRepository();
  late Future<HteLibrarySnapshot> _future;

  @override
  void initState() {
    super.initState();
    _future = _repository.load();
    HteLibraryRepository.revision.addListener(_onLibraryChanged);
  }

  @override
  void dispose() {
    HteLibraryRepository.revision.removeListener(_onLibraryChanged);
    super.dispose();
  }

  void _onLibraryChanged() {
    if (mounted) _refresh();
  }

  Future<void> _refresh() async {
    final next = _repository.load();
    setState(() => _future = next);
    try {
      await next;
    } catch (_) {
      // FutureBuilder presents a safe, customer-friendly error state.
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<_PlaylistDraft?> _promptPlaylist({HtePlaylist? playlist}) async {
    final name = TextEditingController(text: playlist?.name ?? '');
    final description = TextEditingController(text: playlist?.description ?? '');
    final result = await showDialog<_PlaylistDraft>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(playlist == null ? 'Create playlist' : 'Rename playlist'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              autofocus: true,
              maxLength: 80,
              decoration: const InputDecoration(labelText: 'Playlist name'),
            ),
            TextField(
              controller: description,
              maxLength: 240,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Description (optional)'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final value = name.text.trim();
              if (value.isEmpty) return;
              Navigator.of(dialogContext).pop(
                _PlaylistDraft(name: value, description: description.text.trim()),
              );
            },
            child: Text(playlist == null ? 'Create' : 'Save'),
          ),
        ],
      ),
    );
    name.dispose();
    description.dispose();
    return result;
  }

  Future<void> _createPlaylist() async {
    final draft = await _promptPlaylist();
    if (draft == null) return;
    try {
      await _repository.createPlaylist(name: draft.name, description: draft.description);
      await _refresh();
      _showMessage('Playlist created.');
    } catch (_) {
      _showMessage('Could not create the playlist. Please try again.');
    }
  }

  Future<void> _renamePlaylist(HtePlaylist playlist) async {
    final draft = await _promptPlaylist(playlist: playlist);
    if (draft == null) return;
    try {
      await _repository.renamePlaylist(
        playlistId: playlist.id,
        name: draft.name,
        description: draft.description,
      );
      await _refresh();
      _showMessage('Playlist updated.');
    } catch (_) {
      _showMessage('Could not update the playlist. Please try again.');
    }
  }

  Future<void> _deletePlaylist(HtePlaylist playlist) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete playlist?'),
        content: Text('“${playlist.name}” and its saved track list will be deleted.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _repository.deletePlaylist(playlist.id);
      await _refresh();
      _showMessage('Playlist deleted.');
    } catch (_) {
      _showMessage('Could not delete the playlist. Please try again.');
    }
  }

  Future<void> _removeFavourite(HteTrack track) async {
    try {
      await _repository.removeFavorite(track.id);
      _showMessage('Removed from favourites.');
    } catch (_) {
      _showMessage('Could not remove this favourite. Please try again.');
    }
  }

  Future<void> _openPlaylist(HtePlaylist playlist) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => _PlaylistTracksSheet(
        playlist: playlist,
        repository: _repository,
        onPlayTrack: widget.onPlayTrack,
        onChanged: _refresh,
      ),
    );
    if (mounted) await _refresh();
  }

  Widget _buildFavourites(List<HteTrack> tracks) {
    return RefreshIndicator(
      onRefresh: _refresh,
      child: tracks.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(22),
              children: const [
                SizedBox(height: 100),
                _EmptyPanel(
                  title: 'No favourites saved yet',
                  detail: 'Use the track menu in Discover to save music here.',
                ),
              ],
            )
          : ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(22, 8, 22, 28),
              itemCount: tracks.length,
              separatorBuilder: (_, _) => const Divider(height: 18),
              itemBuilder: (context, index) {
                final track = tracks[index];
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: _TrackArtwork(url: track.coverUrl),
                  title: Text(track.title, maxLines: 2, overflow: TextOverflow.ellipsis),
                  subtitle: Text(track.artist),
                  onTap: () => widget.onPlayTrack(track, tracks),
                  trailing: IconButton(
                    tooltip: 'Remove ${track.title} from favourites',
                    onPressed: () => _removeFavourite(track),
                    icon: const Icon(Icons.favorite, color: HteColors.gold),
                  ),
                );
              },
            ),
    );
  }

  Widget _buildPlaylists(List<HtePlaylist> playlists) {
    return RefreshIndicator(
      onRefresh: _refresh,
      child: playlists.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(22),
              children: const [
                SizedBox(height: 100),
                _EmptyPanel(
                  title: 'No playlists yet',
                  detail: 'Create a playlist, then add tracks from Discover.',
                ),
              ],
            )
          : ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(22, 8, 22, 28),
              itemCount: playlists.length,
              separatorBuilder: (_, _) => const Divider(height: 18),
              itemBuilder: (context, index) {
                final playlist = playlists[index];
                final count = playlist.trackCount.toString() +
                    (playlist.trackCount == 1 ? ' track' : ' tracks');
                final description = playlist.description;
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const CircleAvatar(
                    backgroundColor: HteColors.surface,
                    child: Icon(Icons.queue_music_rounded, color: HteColors.gold),
                  ),
                  title: Text(playlist.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text(
                    '$count${description == null || description.isEmpty ? '' : ' · $description'}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onTap: () => _openPlaylist(playlist),
                  trailing: PopupMenuButton<String>(
                    tooltip: 'Playlist actions',
                    onSelected: (value) {
                      if (value == 'rename') _renamePlaylist(playlist);
                      if (value == 'delete') _deletePlaylist(playlist);
                    },
                    itemBuilder: (context) => const [
                      PopupMenuItem(value: 'rename', child: Text('Rename')),
                      PopupMenuItem(value: 'delete', child: Text('Delete')),
                    ],
                  ),
                );
              },
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 24, 22, 14),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 10,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Your library', style: Theme.of(context).textTheme.headlineMedium),
                    const SizedBox(height: 4),
                    Text('Favourites and playlists', style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
                OutlinedButton.icon(
                  onPressed: widget.onOpenDownloads,
                  icon: const Icon(Icons.download_done_outlined),
                  label: const Text('Downloads'),
                ),
                FilledButton.icon(
                  onPressed: _createPlaylist,
                  icon: const Icon(Icons.add),
                  label: const Text('New playlist'),
                ),
              ],
            ),
          ),
          const TabBar(
            tabs: [
              Tab(icon: Icon(Icons.favorite_border), text: 'Favourites'),
              Tab(icon: Icon(Icons.queue_music), text: 'Playlists'),
            ],
          ),
          Expanded(
            child: FutureBuilder<HteLibrarySnapshot>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return _StatusPanel(
                    icon: Icons.cloud_off_outlined,
                    title: 'Could not load your library',
                    detail: 'Check your connection and try again.',
                    action: _refresh,
                  );
                }
                if (!snapshot.hasData) {
                  return const _StatusPanel(
                    icon: Icons.sync,
                    title: 'Loading your library',
                    detail: 'Fetching your saved tracks and playlists.',
                    loading: true,
                  );
                }
                final library = snapshot.data!;
                return TabBarView(
                  children: [
                    _buildFavourites(library.favourites),
                    _buildPlaylists(library.playlists),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _PlaylistTracksSheet extends StatefulWidget {
  const _PlaylistTracksSheet({
    required this.playlist,
    required this.repository,
    required this.onPlayTrack,
    required this.onChanged,
  });

  final HtePlaylist playlist;
  final HteLibraryRepository repository;
  final void Function(HteTrack track, List<HteTrack> queue) onPlayTrack;
  final VoidCallback onChanged;

  @override
  State<_PlaylistTracksSheet> createState() => _PlaylistTracksSheetState();
}

class _PlaylistTracksSheetState extends State<_PlaylistTracksSheet> {
  late Future<List<HteTrack>> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.repository.loadPlaylistTracks(widget.playlist.id);
  }

  Future<void> _reload() async {
    final next = widget.repository.loadPlaylistTracks(widget.playlist.id);
    setState(() => _future = next);
    widget.onChanged();
    try {
      await next;
    } catch (_) {
      // FutureBuilder presents a safe error state.
    }
  }

  Future<void> _removeTrack(HteTrack track) async {
    try {
      await widget.repository.removeTrackFromPlaylist(widget.playlist.id, track.id);
      await _reload();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not remove this track. Please try again.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.76,
        child: Column(
          children: [
            ListTile(
              title: Text(widget.playlist.name),
              subtitle: Text('${widget.playlist.trackCount} saved tracks'),
            ),
            Expanded(
              child: FutureBuilder<List<HteTrack>>(
                future: _future,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return const _StatusPanel(
                      icon: Icons.cloud_off_outlined,
                      title: 'Could not load this playlist',
                      detail: 'Check your connection and try again.',
                    );
                  }
                  if (!snapshot.hasData) {
                    return const _StatusPanel(
                      icon: Icons.sync,
                      title: 'Loading playlist',
                      detail: 'Fetching saved tracks.',
                      loading: true,
                    );
                  }
                  final tracks = snapshot.data!;
                  if (tracks.isEmpty) {
                    return const _EmptyPanel(
                      title: 'This playlist is empty',
                      detail: 'Add tracks from Discover to start listening.',
                    );
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(22, 4, 22, 28),
                    itemCount: tracks.length,
                    separatorBuilder: (_, _) => const Divider(height: 18),
                    itemBuilder: (context, index) {
                      final track = tracks[index];
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: _TrackArtwork(url: track.coverUrl),
                        title: Text(track.title, maxLines: 2, overflow: TextOverflow.ellipsis),
                        subtitle: Text(track.artist),
                        onTap: () => widget.onPlayTrack(track, tracks),
                        trailing: IconButton(
                          tooltip: 'Remove ${track.title} from playlist',
                          onPressed: () => _removeTrack(track),
                          icon: const Icon(Icons.remove_circle_outline, color: HteColors.secondaryText),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlaylistDraft {
  const _PlaylistDraft({required this.name, required this.description});

  final String name;
  final String description;
}

class _AccountPage extends StatefulWidget {
  const _AccountPage({required this.backendConfigured});

  final bool backendConfigured;

  @override
  State<_AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<_AccountPage> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;
  String? _message;

  Future<void> _openMemberCenter() async {
    try {
      await HteAuthRepository.openMemberCenter(
        backendConfigured: widget.backendConfigured,
      );
    } on MissingPluginException {
      if (mounted) setState(() => _error = 'The full account centre is not available in this build.');
    } on PlatformException {
      if (mounted) setState(() => _error = 'The full account centre could not be opened. Please try again.');
    }
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action, {String? successMessage}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
      _message = null;
    });
    try {
      await action();
      if (mounted && successMessage != null) setState(() => _message = successMessage);
    } catch (error) {
      if (mounted) setState(() => _error = _safeAuthError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _safeAuthError(Object error) {
    if (error is AuthException) {
      final message = error.message.toLowerCase();
      if (message.contains('invalid login') || message.contains('invalid credentials')) {
        return 'The email or password is incorrect.';
      }
      if (message.contains('email not confirmed')) {
        return 'Please confirm your email address before signing in.';
      }
      if (message.contains('already registered') || message.contains('already exists')) {
        return 'An account already exists for this email. Try signing in.';
      }
      if (message.contains('rate limit') || message.contains('too many')) {
        return 'Too many attempts. Please wait a moment and try again.';
      }
    }
    return 'The account request failed. Check your connection and try again.';
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.backendConfigured) {
      return const _StatusPanel(
        icon: Icons.cloud_off_outlined,
        title: 'Account service unavailable',
        detail: 'Supabase could not be initialized. Retry the app after checking configuration and internet access.',
      );
    }

    return StreamBuilder<AuthState>(
      stream: HteAuthRepository.authChanges,
      builder: (context, snapshot) {
        final user = snapshot.data?.session?.user ?? HteAuthRepository.currentUser;
        return Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(26),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(Icons.account_circle_outlined, size: 48, color: HteColors.gold),
                  const SizedBox(height: 16),
                  Text(
                    user == null ? 'HTE member account' : 'Your HTE account',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: _busy ? null : _openMemberCenter,
                    icon: const Icon(Icons.manage_accounts_outlined),
                    label: const Text('Open full account centre'),
                  ),
                  const SizedBox(height: 12),
                  if (user != null) ...[
                    Text(user.email ?? 'Signed-in HTE member', textAlign: TextAlign.center),
                    const SizedBox(height: 20),
                    const _StatusPanel(
                      icon: Icons.verified_user_outlined,
                      title: 'Signed in',
                      detail: 'Founder Studio access is still enforced by Supabase roles and row-level security.',
                    ),
                    const SizedBox(height: 18),
                    const _AccountNotifications(),
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      onPressed: _busy ? null : () => _run(HteAuthRepository.signOut),
                      icon: const Icon(Icons.logout),
                      label: const Text('Sign out'),
                    ),
                  ] else ...[
                    TextField(
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [AutofillHints.email],
                      decoration: const InputDecoration(labelText: 'Email address'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _password,
                      obscureText: true,
                      autofillHints: const [AutofillHints.password],
                      decoration: const InputDecoration(labelText: 'Password'),
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: _busy
                          ? null
                          : () => _run(
                                () => HteAuthRepository.signInWithPassword(
                                  email: _email.text,
                                  password: _password.text,
                                ),
                              ),
                      child: Text(_busy ? 'Please wait…' : 'Sign in'),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: _busy
                          ? null
                          : () => _run(
                                () => HteAuthRepository.signUp(
                                  email: _email.text,
                                  password: _password.text,
                                ),
                                successMessage: 'Account request submitted. If email confirmation is enabled, check your inbox.',
                              ),
                      child: const Text('Create account'),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: _busy ? null : () => _run(HteAuthRepository.signInWithGoogle),
                      icon: const Icon(Icons.login),
                      label: const Text('Continue with Google'),
                    ),
                  ],
                  if (_busy) ...[
                    const SizedBox(height: 16),
                    const LinearProgressIndicator(),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 14),
                    Text(_error!, style: const TextStyle(color: HteColors.danger), textAlign: TextAlign.center),
                  ],
                  if (_message != null) ...[
                    const SizedBox(height: 14),
                    Text(_message!, style: const TextStyle(color: HteColors.gold), textAlign: TextAlign.center),
                  ],
                  const SizedBox(height: 18),
                  Text(
                    'Use your existing HTE Universe account. Authentication and permissions remain managed by Supabase.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: HteColors.secondaryText),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _AccountNotifications extends StatefulWidget {
  const _AccountNotifications();

  @override
  State<_AccountNotifications> createState() => _AccountNotificationsState();
}

class _AccountNotificationsState extends State<_AccountNotifications> {
  late Future<List<Map<String, dynamic>>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<Map<String, dynamic>>> _load() async {
    final rows = await Supabase.instance.client
        .from('app_notifications')
        .select('id,title,body,category,created_at')
        .order('created_at', ascending: false)
        .limit(50);
    return rows.map((row) => Map<String, dynamic>.from(row as Map)).toList(growable: false);
  }

  void _refresh() => setState(() => _future = _load());

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Map<String, dynamic>>>(
    future: _future,
    builder: (context, snapshot) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            const Icon(Icons.notifications_active_outlined, color: HteColors.gold, size: 19),
            const SizedBox(width: 8),
            Expanded(child: Text('Notifications', style: Theme.of(context).textTheme.titleMedium)),
            IconButton(
              tooltip: 'Refresh notifications',
              onPressed: _refresh,
              icon: const Icon(Icons.refresh_rounded, size: 19),
            ),
          ]),
          if (snapshot.hasError)
            const _StatusPanel(
              icon: Icons.cloud_off_outlined,
              title: 'Notifications unavailable',
              detail: 'Your notifications could not be loaded. Check your connection and try again.',
            )
          else if (!snapshot.hasData)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(child: CircularProgressIndicator(color: HteColors.gold)),
            )
          else if (snapshot.data!.isEmpty)
            const _EmptyPanel(
              title: 'You are all caught up',
              detail: 'HTE announcements and account updates will appear here.',
            )
          else
            for (final notification in snapshot.data!.take(8))
              Card(
                color: HteColors.surface,
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
                  leading: CircleAvatar(
                    backgroundColor: HteColors.surfaceRaised,
                    child: Icon(
                      switch (notification['category']?.toString()) {
                        'release' => Icons.new_releases_outlined,
                        'account' => Icons.person_outline_rounded,
                        _ => Icons.campaign_outlined,
                      },
                      color: HteColors.gold,
                      size: 19,
                    ),
                  ),
                  title: Text(
                    notification['title']?.toString() ?? 'HTE Universe',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 4),
                      Text(notification['body']?.toString() ?? '',
                        maxLines: 4, overflow: TextOverflow.ellipsis),
                      if (DateTime.tryParse(notification['created_at']?.toString() ?? '') case final date?)
                        Padding(
                          padding: const EdgeInsets.only(top: 5),
                          child: Text(
                            date.toLocal().toString().substring(0, 16),
                            style: const TextStyle(color: HteColors.secondaryText, fontSize: 10),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
        ],
      );
    },
  );
}

class _HtePoster extends StatefulWidget {
  const _HtePoster({required this.thumbnailUrl, required this.videoUrl});

  final String? thumbnailUrl;
  final String videoUrl;

  @override
  State<_HtePoster> createState() => _HtePosterState();
}

class _HtePosterState extends State<_HtePoster> {
  int _index = 0;
  bool _advancing = false;

  List<String> get _candidates => htePosterCandidates(
        suppliedThumbnailUrl: widget.thumbnailUrl,
        videoUrl: widget.videoUrl,
      );

  @override
  Widget build(BuildContext context) {
    final candidates = _candidates;
    if (_index >= candidates.length) {
      return const SizedBox(
        width: 72,
        height: 52,
        child: Icon(Icons.ondemand_video_outlined, color: HteColors.gold),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        width: 72,
        height: 52,
        child: Image.network(
          candidates[_index],
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) {
            if (!_advancing && _index < candidates.length - 1) {
              _advancing = true;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) setState(() => _index += 1);
                _advancing = false;
              });
            } else if (_index == candidates.length - 1 && !_advancing) {
              _advancing = true;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) setState(() => _index = candidates.length);
                _advancing = false;
              });
            }
            return const Icon(Icons.ondemand_video_outlined, color: HteColors.gold);
          },
        ),
      ),
    );
  }
}

class _TrackArtwork extends StatelessWidget {
  const _TrackArtwork({required this.url});

  final String? url;

  @override
  Widget build(BuildContext context) {
    final uri = HteMediaUrlPolicy.parseSecureUri(url);
    if (uri == null) {
      return const CircleAvatar(
        backgroundColor: HteColors.surfaceRaised,
        child: Icon(Icons.music_note, color: HteColors.gold),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        width: 52,
        height: 52,
        child: Image.network(
          uri.toString(),
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => const Icon(Icons.music_note, color: HteColors.gold),
        ),
      ),
    );
  }
}

class _StatusPanel extends StatelessWidget {
  const _StatusPanel({
    required this.icon,
    required this.title,
    required this.detail,
    this.action,
    this.loading = false,
  });

  final IconData icon;
  final String title;
  final String detail;
  final VoidCallback? action;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: HteColors.surface,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: HteColors.gold),
                const SizedBox(width: 10),
                Expanded(child: Text(title, style: Theme.of(context).textTheme.titleLarge)),
              ],
            ),
            const SizedBox(height: 8),
            Text(detail, style: Theme.of(context).textTheme.bodyMedium),
            if (loading) ...[
              const SizedBox(height: 14),
              const LinearProgressIndicator(),
            ],
            if (action != null) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: action,
                icon: const Icon(Icons.refresh),
                label: const Text('Retry'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _EmptyPanel extends StatelessWidget {
  const _EmptyPanel({required this.title, required this.detail});

  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.search_off, size: 36, color: HteColors.secondaryText),
              const SizedBox(height: 12),
              Text(title, style: Theme.of(context).textTheme.titleLarge, textAlign: TextAlign.center),
              const SizedBox(height: 8),
              Text(detail, style: Theme.of(context).textTheme.bodyMedium, textAlign: TextAlign.center),
            ],
          ),
        ),
      );
}

class _CountPill extends StatelessWidget {
  const _CountPill({required this.label, required this.count});

  final String label;
  final int count;

  @override
  Widget build(BuildContext context) => Chip(
        label: Text('$label · $count'),
        avatar: const Icon(Icons.circle, size: 8, color: HteColors.gold),
        side: const BorderSide(color: HteColors.divider),
        backgroundColor: HteColors.surfaceRaised,
      );
}


).hasMatch(mediaId)) return;
    try {
      // Ask the Edge Function for a new signed URL; never reuse a failed/expired URL.
      final freshUrl = await HteCatalogueRepository().prepareTemporaryTrackDownload(mediaId);
      final newId = await _downloads.enqueueTemporaryDownload(
        downloadUrl: freshUrl.toString(),
        title: title,
        mediaId: mediaId,
      );
      if (oldId is num && newId != null) {
        await _downloads.removeDownloadById(oldId.toInt());
      }
      await _refresh();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('A fresh authorised download has been queued.')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('A fresh authorised download could not be created. Check the connection and try again.')),
        );
      }
    }
  }

  Future<void> _play(Map<Object?, Object?> record) async {
    final id = record['id'];
    if (id is! num) return;
    try {
      // Native validates completion, audio type and the app-owned local URI.
      // This also supports legacy records that predate stable media IDs.
      await _downloads.playDownloadById(id.toInt());
      if (mounted) Navigator.of(context).pop();
    } on PlatformException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('This offline track could not be played.')),
        );
      }
    }
  }

  String _sizeLabel(int bytes) {
    if (bytes <= 0) return '';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  @override
  Widget build(BuildContext context) {
    return FractionallySizedBox(
      heightFactor: 0.82,
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 4, 16, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Offline downloads', style: Theme.of(context).textTheme.titleLarge),
                        const SizedBox(height: 3),
                        Text(
                          'App-managed downloads · available without signing in',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Refresh downloads',
                    onPressed: _refresh,
                    icon: const Icon(Icons.refresh),
                  ),
                ],
              ),
            ),
            Expanded(
              child: FutureBuilder<List<Map<Object?, Object?>>>(
                future: _future,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return _StatusPanel(
                      icon: Icons.cloud_off_outlined,
                      title: 'Downloads unavailable',
                      detail: 'Android could not read the local download list.',
                      action: _refresh,
                    );
                  }
                  if (!snapshot.hasData) {
                    return const _StatusPanel(
                      icon: Icons.sync,
                      title: 'Loading offline downloads',
                      detail: 'Reading files saved on this phone.',
                      loading: true,
                    );
                  }
                  final records = snapshot.data!;
                  if (records.isEmpty) {
                    return ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(22),
                      children: const [
                        SizedBox(height: 70),
                        _EmptyPanel(
                          title: 'No offline downloads yet',
                          detail: 'App-managed audio downloads appear here. Browser downloads are saved in your system Downloads folder.',
                        ),
                      ],
                    );
                  }
                  return RefreshIndicator(
                    onRefresh: _refresh,
                    child: ListView.separated(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
                      itemCount: records.length,
                      separatorBuilder: (_, _) => const Divider(height: 12),
                      itemBuilder: (context, index) {
                        final record = records[index];
                        final title = record['title']?.toString() ?? 'HTE download';
                        final status = record['status']?.toString() ?? 'Unknown';
                        final mediaType = record['mediaType']?.toString() ?? 'audio';
                        final localUri = record['localUri']?.toString() ?? '';
                        final id = record['id'];
                        final received = (record['downloadedBytes'] as num?)?.toInt() ?? 0;
                        final total = (record['totalBytes'] as num?)?.toInt() ?? -1;
                        final downloaded = status.toLowerCase() == 'downloaded';
                        final canPlay = downloaded && mediaType.toLowerCase() == 'audio' && localUri.isNotEmpty && id is num;
                        final progress = total > 0 ? (received / total).clamp(0.0, 1.0).toDouble() : null;
                        final detail = [
                          status,
                          if (_sizeLabel(received).isNotEmpty) _sizeLabel(received),
                          if (total > 0) 'of ${_sizeLabel(total)}',
                        ].join(' · ');
                        return Column(
                          children: [
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: CircleAvatar(
                                backgroundColor: HteColors.surface,
                                child: Icon(
                                  mediaType.toLowerCase() == 'video'
                                      ? Icons.movie_outlined
                                      : Icons.music_note_rounded,
                                  color: HteColors.gold,
                                ),
                              ),
                              title: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis),
                              subtitle: Text(detail, maxLines: 2, overflow: TextOverflow.ellipsis),
                              trailing: Wrap(
                                spacing: 0,
                                children: [
                                  if (canPlay)
                                    IconButton(
                                      tooltip: 'Play offline',
                                      onPressed: () => _play(record),
                                      icon: const Icon(Icons.play_circle_outline, color: HteColors.gold),
                                    ),
                                  IconButton(
                                    tooltip: 'Remove download',
                                    onPressed: id is num ? () => _remove(record) : null,
                                    icon: const Icon(Icons.delete_outline),
                                  ),
                                ],
                              ),
                            ),
                            if (progress != null && !downloaded)
                              LinearProgressIndicator(value: progress),
                            if (mediaType.toLowerCase() == 'video')
                              const Align(
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  'Video downloads are not enabled in this release.',
                                  style: TextStyle(color: HteColors.secondaryText, fontSize: 11),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SignedInLibrary extends StatefulWidget {
  const _SignedInLibrary({
    required this.onPlayTrack,
    required this.onOpenDownloads,
    super.key,
  });

  final void Function(HteTrack track, List<HteTrack> queue) onPlayTrack;
  final VoidCallback onOpenDownloads;

  @override
  State<_SignedInLibrary> createState() => _SignedInLibraryState();
}

class _SignedInLibraryState extends State<_SignedInLibrary> {
  final HteLibraryRepository _repository = HteLibraryRepository();
  late Future<HteLibrarySnapshot> _future;

  @override
  void initState() {
    super.initState();
    _future = _repository.load();
    HteLibraryRepository.revision.addListener(_onLibraryChanged);
  }

  @override
  void dispose() {
    HteLibraryRepository.revision.removeListener(_onLibraryChanged);
    super.dispose();
  }

  void _onLibraryChanged() {
    if (mounted) _refresh();
  }

  Future<void> _refresh() async {
    final next = _repository.load();
    setState(() => _future = next);
    try {
      await next;
    } catch (_) {
      // FutureBuilder presents a safe, customer-friendly error state.
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<_PlaylistDraft?> _promptPlaylist({HtePlaylist? playlist}) async {
    final name = TextEditingController(text: playlist?.name ?? '');
    final description = TextEditingController(text: playlist?.description ?? '');
    final result = await showDialog<_PlaylistDraft>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(playlist == null ? 'Create playlist' : 'Rename playlist'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              autofocus: true,
              maxLength: 80,
              decoration: const InputDecoration(labelText: 'Playlist name'),
            ),
            TextField(
              controller: description,
              maxLength: 240,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Description (optional)'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final value = name.text.trim();
              if (value.isEmpty) return;
              Navigator.of(dialogContext).pop(
                _PlaylistDraft(name: value, description: description.text.trim()),
              );
            },
            child: Text(playlist == null ? 'Create' : 'Save'),
          ),
        ],
      ),
    );
    name.dispose();
    description.dispose();
    return result;
  }

  Future<void> _createPlaylist() async {
    final draft = await _promptPlaylist();
    if (draft == null) return;
    try {
      await _repository.createPlaylist(name: draft.name, description: draft.description);
      await _refresh();
      _showMessage('Playlist created.');
    } catch (_) {
      _showMessage('Could not create the playlist. Please try again.');
    }
  }

  Future<void> _renamePlaylist(HtePlaylist playlist) async {
    final draft = await _promptPlaylist(playlist: playlist);
    if (draft == null) return;
    try {
      await _repository.renamePlaylist(
        playlistId: playlist.id,
        name: draft.name,
        description: draft.description,
      );
      await _refresh();
      _showMessage('Playlist updated.');
    } catch (_) {
      _showMessage('Could not update the playlist. Please try again.');
    }
  }

  Future<void> _deletePlaylist(HtePlaylist playlist) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete playlist?'),
        content: Text('“${playlist.name}” and its saved track list will be deleted.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _repository.deletePlaylist(playlist.id);
      await _refresh();
      _showMessage('Playlist deleted.');
    } catch (_) {
      _showMessage('Could not delete the playlist. Please try again.');
    }
  }

  Future<void> _removeFavourite(HteTrack track) async {
    try {
      await _repository.removeFavorite(track.id);
      _showMessage('Removed from favourites.');
    } catch (_) {
      _showMessage('Could not remove this favourite. Please try again.');
    }
  }

  Future<void> _openPlaylist(HtePlaylist playlist) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => _PlaylistTracksSheet(
        playlist: playlist,
        repository: _repository,
        onPlayTrack: widget.onPlayTrack,
        onChanged: _refresh,
      ),
    );
    if (mounted) await _refresh();
  }

  Widget _buildFavourites(List<HteTrack> tracks) {
    return RefreshIndicator(
      onRefresh: _refresh,
      child: tracks.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(22),
              children: const [
                SizedBox(height: 100),
                _EmptyPanel(
                  title: 'No favourites saved yet',
                  detail: 'Use the track menu in Discover to save music here.',
                ),
              ],
            )
          : ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(22, 8, 22, 28),
              itemCount: tracks.length,
              separatorBuilder: (_, _) => const Divider(height: 18),
              itemBuilder: (context, index) {
                final track = tracks[index];
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: _TrackArtwork(url: track.coverUrl),
                  title: Text(track.title, maxLines: 2, overflow: TextOverflow.ellipsis),
                  subtitle: Text(track.artist),
                  onTap: () => widget.onPlayTrack(track, tracks),
                  trailing: IconButton(
                    tooltip: 'Remove ${track.title} from favourites',
                    onPressed: () => _removeFavourite(track),
                    icon: const Icon(Icons.favorite, color: HteColors.gold),
                  ),
                );
              },
            ),
    );
  }

  Widget _buildPlaylists(List<HtePlaylist> playlists) {
    return RefreshIndicator(
      onRefresh: _refresh,
      child: playlists.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(22),
              children: const [
                SizedBox(height: 100),
                _EmptyPanel(
                  title: 'No playlists yet',
                  detail: 'Create a playlist, then add tracks from Discover.',
                ),
              ],
            )
          : ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(22, 8, 22, 28),
              itemCount: playlists.length,
              separatorBuilder: (_, _) => const Divider(height: 18),
              itemBuilder: (context, index) {
                final playlist = playlists[index];
                final count = playlist.trackCount.toString() +
                    (playlist.trackCount == 1 ? ' track' : ' tracks');
                final description = playlist.description;
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const CircleAvatar(
                    backgroundColor: HteColors.surface,
                    child: Icon(Icons.queue_music_rounded, color: HteColors.gold),
                  ),
                  title: Text(playlist.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text(
                    '$count${description == null || description.isEmpty ? '' : ' · $description'}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onTap: () => _openPlaylist(playlist),
                  trailing: PopupMenuButton<String>(
                    tooltip: 'Playlist actions',
                    onSelected: (value) {
                      if (value == 'rename') _renamePlaylist(playlist);
                      if (value == 'delete') _deletePlaylist(playlist);
                    },
                    itemBuilder: (context) => const [
                      PopupMenuItem(value: 'rename', child: Text('Rename')),
                      PopupMenuItem(value: 'delete', child: Text('Delete')),
                    ],
                  ),
                );
              },
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 24, 22, 14),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 10,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Your library', style: Theme.of(context).textTheme.headlineMedium),
                    const SizedBox(height: 4),
                    Text('Favourites and playlists', style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
                OutlinedButton.icon(
                  onPressed: widget.onOpenDownloads,
                  icon: const Icon(Icons.download_done_outlined),
                  label: const Text('Downloads'),
                ),
                FilledButton.icon(
                  onPressed: _createPlaylist,
                  icon: const Icon(Icons.add),
                  label: const Text('New playlist'),
                ),
              ],
            ),
          ),
          const TabBar(
            tabs: [
              Tab(icon: Icon(Icons.favorite_border), text: 'Favourites'),
              Tab(icon: Icon(Icons.queue_music), text: 'Playlists'),
            ],
          ),
          Expanded(
            child: FutureBuilder<HteLibrarySnapshot>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return _StatusPanel(
                    icon: Icons.cloud_off_outlined,
                    title: 'Could not load your library',
                    detail: 'Check your connection and try again.',
                    action: _refresh,
                  );
                }
                if (!snapshot.hasData) {
                  return const _StatusPanel(
                    icon: Icons.sync,
                    title: 'Loading your library',
                    detail: 'Fetching your saved tracks and playlists.',
                    loading: true,
                  );
                }
                final library = snapshot.data!;
                return TabBarView(
                  children: [
                    _buildFavourites(library.favourites),
                    _buildPlaylists(library.playlists),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _PlaylistTracksSheet extends StatefulWidget {
  const _PlaylistTracksSheet({
    required this.playlist,
    required this.repository,
    required this.onPlayTrack,
    required this.onChanged,
  });

  final HtePlaylist playlist;
  final HteLibraryRepository repository;
  final void Function(HteTrack track, List<HteTrack> queue) onPlayTrack;
  final VoidCallback onChanged;

  @override
  State<_PlaylistTracksSheet> createState() => _PlaylistTracksSheetState();
}

class _PlaylistTracksSheetState extends State<_PlaylistTracksSheet> {
  late Future<List<HteTrack>> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.repository.loadPlaylistTracks(widget.playlist.id);
  }

  Future<void> _reload() async {
    final next = widget.repository.loadPlaylistTracks(widget.playlist.id);
    setState(() => _future = next);
    widget.onChanged();
    try {
      await next;
    } catch (_) {
      // FutureBuilder presents a safe error state.
    }
  }

  Future<void> _removeTrack(HteTrack track) async {
    try {
      await widget.repository.removeTrackFromPlaylist(widget.playlist.id, track.id);
      await _reload();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not remove this track. Please try again.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.76,
        child: Column(
          children: [
            ListTile(
              title: Text(widget.playlist.name),
              subtitle: Text('${widget.playlist.trackCount} saved tracks'),
            ),
            Expanded(
              child: FutureBuilder<List<HteTrack>>(
                future: _future,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return const _StatusPanel(
                      icon: Icons.cloud_off_outlined,
                      title: 'Could not load this playlist',
                      detail: 'Check your connection and try again.',
                    );
                  }
                  if (!snapshot.hasData) {
                    return const _StatusPanel(
                      icon: Icons.sync,
                      title: 'Loading playlist',
                      detail: 'Fetching saved tracks.',
                      loading: true,
                    );
                  }
                  final tracks = snapshot.data!;
                  if (tracks.isEmpty) {
                    return const _EmptyPanel(
                      title: 'This playlist is empty',
                      detail: 'Add tracks from Discover to start listening.',
                    );
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(22, 4, 22, 28),
                    itemCount: tracks.length,
                    separatorBuilder: (_, _) => const Divider(height: 18),
                    itemBuilder: (context, index) {
                      final track = tracks[index];
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: _TrackArtwork(url: track.coverUrl),
                        title: Text(track.title, maxLines: 2, overflow: TextOverflow.ellipsis),
                        subtitle: Text(track.artist),
                        onTap: () => widget.onPlayTrack(track, tracks),
                        trailing: IconButton(
                          tooltip: 'Remove ${track.title} from playlist',
                          onPressed: () => _removeTrack(track),
                          icon: const Icon(Icons.remove_circle_outline, color: HteColors.secondaryText),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlaylistDraft {
  const _PlaylistDraft({required this.name, required this.description});

  final String name;
  final String description;
}

class _AccountPage extends StatefulWidget {
  const _AccountPage({required this.backendConfigured});

  final bool backendConfigured;

  @override
  State<_AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<_AccountPage> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;
  String? _message;

  Future<void> _openMemberCenter() async {
    try {
      await HteAuthRepository.openMemberCenter(
        backendConfigured: widget.backendConfigured,
      );
    } on MissingPluginException {
      if (mounted) setState(() => _error = 'The full account centre is not available in this build.');
    } on PlatformException {
      if (mounted) setState(() => _error = 'The full account centre could not be opened. Please try again.');
    }
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action, {String? successMessage}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
      _message = null;
    });
    try {
      await action();
      if (mounted && successMessage != null) setState(() => _message = successMessage);
    } catch (error) {
      if (mounted) setState(() => _error = _safeAuthError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _safeAuthError(Object error) {
    if (error is AuthException) {
      final message = error.message.toLowerCase();
      if (message.contains('invalid login') || message.contains('invalid credentials')) {
        return 'The email or password is incorrect.';
      }
      if (message.contains('email not confirmed')) {
        return 'Please confirm your email address before signing in.';
      }
      if (message.contains('already registered') || message.contains('already exists')) {
        return 'An account already exists for this email. Try signing in.';
      }
      if (message.contains('rate limit') || message.contains('too many')) {
        return 'Too many attempts. Please wait a moment and try again.';
      }
    }
    return 'The account request failed. Check your connection and try again.';
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.backendConfigured) {
      return const _StatusPanel(
        icon: Icons.cloud_off_outlined,
        title: 'Account service unavailable',
        detail: 'Supabase could not be initialized. Retry the app after checking configuration and internet access.',
      );
    }

    return StreamBuilder<AuthState>(
      stream: HteAuthRepository.authChanges,
      builder: (context, snapshot) {
        final user = snapshot.data?.session?.user ?? HteAuthRepository.currentUser;
        return Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(26),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(Icons.account_circle_outlined, size: 48, color: HteColors.gold),
                  const SizedBox(height: 16),
                  Text(
                    user == null ? 'HTE member account' : 'Your HTE account',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: _busy ? null : _openMemberCenter,
                    icon: const Icon(Icons.manage_accounts_outlined),
                    label: const Text('Open full account centre'),
                  ),
                  const SizedBox(height: 12),
                  if (user != null) ...[
                    Text(user.email ?? 'Signed-in HTE member', textAlign: TextAlign.center),
                    const SizedBox(height: 20),
                    const _StatusPanel(
                      icon: Icons.verified_user_outlined,
                      title: 'Signed in',
                      detail: 'Founder Studio access is still enforced by Supabase roles and row-level security.',
                    ),
                    const SizedBox(height: 18),
                    const _AccountNotifications(),
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      onPressed: _busy ? null : () => _run(HteAuthRepository.signOut),
                      icon: const Icon(Icons.logout),
                      label: const Text('Sign out'),
                    ),
                  ] else ...[
                    TextField(
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [AutofillHints.email],
                      decoration: const InputDecoration(labelText: 'Email address'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _password,
                      obscureText: true,
                      autofillHints: const [AutofillHints.password],
                      decoration: const InputDecoration(labelText: 'Password'),
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: _busy
                          ? null
                          : () => _run(
                                () => HteAuthRepository.signInWithPassword(
                                  email: _email.text,
                                  password: _password.text,
                                ),
                              ),
                      child: Text(_busy ? 'Please wait…' : 'Sign in'),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: _busy
                          ? null
                          : () => _run(
                                () => HteAuthRepository.signUp(
                                  email: _email.text,
                                  password: _password.text,
                                ),
                                successMessage: 'Account request submitted. If email confirmation is enabled, check your inbox.',
                              ),
                      child: const Text('Create account'),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: _busy ? null : () => _run(HteAuthRepository.signInWithGoogle),
                      icon: const Icon(Icons.login),
                      label: const Text('Continue with Google'),
                    ),
                  ],
                  if (_busy) ...[
                    const SizedBox(height: 16),
                    const LinearProgressIndicator(),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 14),
                    Text(_error!, style: const TextStyle(color: HteColors.danger), textAlign: TextAlign.center),
                  ],
                  if (_message != null) ...[
                    const SizedBox(height: 14),
                    Text(_message!, style: const TextStyle(color: HteColors.gold), textAlign: TextAlign.center),
                  ],
                  const SizedBox(height: 18),
                  Text(
                    'Use your existing HTE Universe account. Authentication and permissions remain managed by Supabase.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: HteColors.secondaryText),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _AccountNotifications extends StatefulWidget {
  const _AccountNotifications();

  @override
  State<_AccountNotifications> createState() => _AccountNotificationsState();
}

class _AccountNotificationsState extends State<_AccountNotifications> {
  late Future<List<Map<String, dynamic>>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<Map<String, dynamic>>> _load() async {
    final rows = await Supabase.instance.client
        .from('app_notifications')
        .select('id,title,body,category,created_at')
        .order('created_at', ascending: false)
        .limit(50);
    return rows.map((row) => Map<String, dynamic>.from(row as Map)).toList(growable: false);
  }

  void _refresh() => setState(() => _future = _load());

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Map<String, dynamic>>>(
    future: _future,
    builder: (context, snapshot) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            const Icon(Icons.notifications_active_outlined, color: HteColors.gold, size: 19),
            const SizedBox(width: 8),
            Expanded(child: Text('Notifications', style: Theme.of(context).textTheme.titleMedium)),
            IconButton(
              tooltip: 'Refresh notifications',
              onPressed: _refresh,
              icon: const Icon(Icons.refresh_rounded, size: 19),
            ),
          ]),
          if (snapshot.hasError)
            const _StatusPanel(
              icon: Icons.cloud_off_outlined,
              title: 'Notifications unavailable',
              detail: 'Your notifications could not be loaded. Check your connection and try again.',
            )
          else if (!snapshot.hasData)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(child: CircularProgressIndicator(color: HteColors.gold)),
            )
          else if (snapshot.data!.isEmpty)
            const _EmptyPanel(
              title: 'You are all caught up',
              detail: 'HTE announcements and account updates will appear here.',
            )
          else
            for (final notification in snapshot.data!.take(8))
              Card(
                color: HteColors.surface,
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
                  leading: CircleAvatar(
                    backgroundColor: HteColors.surfaceRaised,
                    child: Icon(
                      switch (notification['category']?.toString()) {
                        'release' => Icons.new_releases_outlined,
                        'account' => Icons.person_outline_rounded,
                        _ => Icons.campaign_outlined,
                      },
                      color: HteColors.gold,
                      size: 19,
                    ),
                  ),
                  title: Text(
                    notification['title']?.toString() ?? 'HTE Universe',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 4),
                      Text(notification['body']?.toString() ?? '',
                        maxLines: 4, overflow: TextOverflow.ellipsis),
                      if (DateTime.tryParse(notification['created_at']?.toString() ?? '') case final date?)
                        Padding(
                          padding: const EdgeInsets.only(top: 5),
                          child: Text(
                            date.toLocal().toString().substring(0, 16),
                            style: const TextStyle(color: HteColors.secondaryText, fontSize: 10),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
        ],
      );
    },
  );
}

class _HtePoster extends StatefulWidget {
  const _HtePoster({required this.thumbnailUrl, required this.videoUrl});

  final String? thumbnailUrl;
  final String videoUrl;

  @override
  State<_HtePoster> createState() => _HtePosterState();
}

class _HtePosterState extends State<_HtePoster> {
  int _index = 0;
  bool _advancing = false;

  List<String> get _candidates => htePosterCandidates(
        suppliedThumbnailUrl: widget.thumbnailUrl,
        videoUrl: widget.videoUrl,
      );

  @override
  Widget build(BuildContext context) {
    final candidates = _candidates;
    if (_index >= candidates.length) {
      return const SizedBox(
        width: 72,
        height: 52,
        child: Icon(Icons.ondemand_video_outlined, color: HteColors.gold),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        width: 72,
        height: 52,
        child: Image.network(
          candidates[_index],
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) {
            if (!_advancing && _index < candidates.length - 1) {
              _advancing = true;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) setState(() => _index += 1);
                _advancing = false;
              });
            } else if (_index == candidates.length - 1 && !_advancing) {
              _advancing = true;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) setState(() => _index = candidates.length);
                _advancing = false;
              });
            }
            return const Icon(Icons.ondemand_video_outlined, color: HteColors.gold);
          },
        ),
      ),
    );
  }
}

class _TrackArtwork extends StatelessWidget {
  const _TrackArtwork({required this.url});

  final String? url;

  @override
  Widget build(BuildContext context) {
    final uri = HteMediaUrlPolicy.parseSecureUri(url);
    if (uri == null) {
      return const CircleAvatar(
        backgroundColor: HteColors.surfaceRaised,
        child: Icon(Icons.music_note, color: HteColors.gold),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        width: 52,
        height: 52,
        child: Image.network(
          uri.toString(),
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => const Icon(Icons.music_note, color: HteColors.gold),
        ),
      ),
    );
  }
}

class _StatusPanel extends StatelessWidget {
  const _StatusPanel({
    required this.icon,
    required this.title,
    required this.detail,
    this.action,
    this.loading = false,
  });

  final IconData icon;
  final String title;
  final String detail;
  final VoidCallback? action;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: HteColors.surface,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: HteColors.gold),
                const SizedBox(width: 10),
                Expanded(child: Text(title, style: Theme.of(context).textTheme.titleLarge)),
              ],
            ),
            const SizedBox(height: 8),
            Text(detail, style: Theme.of(context).textTheme.bodyMedium),
            if (loading) ...[
              const SizedBox(height: 14),
              const LinearProgressIndicator(),
            ],
            if (action != null) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: action,
                icon: const Icon(Icons.refresh),
                label: const Text('Retry'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _EmptyPanel extends StatelessWidget {
  const _EmptyPanel({required this.title, required this.detail});

  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.search_off, size: 36, color: HteColors.secondaryText),
              const SizedBox(height: 12),
              Text(title, style: Theme.of(context).textTheme.titleLarge, textAlign: TextAlign.center),
              const SizedBox(height: 8),
              Text(detail, style: Theme.of(context).textTheme.bodyMedium, textAlign: TextAlign.center),
            ],
          ),
        ),
      );
}

class _CountPill extends StatelessWidget {
  const _CountPill({required this.label, required this.count});

  final String label;
  final int count;

  @override
  Widget build(BuildContext context) => Chip(
        label: Text('$label · $count'),
        avatar: const Icon(Icons.circle, size: 8, color: HteColors.gold),
        side: const BorderSide(color: HteColors.divider),
        backgroundColor: HteColors.surfaceRaised,
      );
}


).hasMatch(mediaId);
                        final received = (record['downloadedBytes'] as num?)?.toInt() ?? 0;
                        final total = (record['totalBytes'] as num?)?.toInt() ?? -1;
                        final downloaded = status.toLowerCase() == 'downloaded';
                        final canPlay = downloaded && mediaType.toLowerCase() == 'audio' && localUri.isNotEmpty && id is num;
                        final progress = total > 0 ? (received / total).clamp(0.0, 1.0).toDouble() : null;
                        final detail = [
                          status,
                          if (_sizeLabel(received).isNotEmpty) _sizeLabel(received),
                          if (total > 0) 'of ${_sizeLabel(total)}',
                        ].join(' · ');
                        return Column(
                          children: [
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: CircleAvatar(
                                backgroundColor: HteColors.surface,
                                child: Icon(
                                  mediaType.toLowerCase() == 'video'
                                      ? Icons.movie_outlined
                                      : Icons.music_note_rounded,
                                  color: HteColors.gold,
                                ),
                              ),
                              title: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis),
                              subtitle: Text(detail, maxLines: 2, overflow: TextOverflow.ellipsis),
                              trailing: Wrap(
                                spacing: 0,
                                children: [
                                  if (canPlay)
                                    IconButton(
                                      tooltip: 'Play offline',
                                      onPressed: () => _play(record),
                                      icon: const Icon(Icons.play_circle_outline, color: HteColors.gold),
                                    ),
                                  IconButton(
                                    tooltip: 'Remove download',
                                    onPressed: id is num ? () => _remove(record) : null,
                                    icon: const Icon(Icons.delete_outline),
                                  ),
                                ],
                              ),
                            ),
                            if (progress != null && !downloaded)
                              LinearProgressIndicator(value: progress),
                            if (mediaType.toLowerCase() == 'video')
                              const Align(
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  'Video downloads are not enabled in this release.',
                                  style: TextStyle(color: HteColors.secondaryText, fontSize: 11),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SignedInLibrary extends StatefulWidget {
  const _SignedInLibrary({
    required this.onPlayTrack,
    required this.onOpenDownloads,
    super.key,
  });

  final void Function(HteTrack track, List<HteTrack> queue) onPlayTrack;
  final VoidCallback onOpenDownloads;

  @override
  State<_SignedInLibrary> createState() => _SignedInLibraryState();
}

class _SignedInLibraryState extends State<_SignedInLibrary> {
  final HteLibraryRepository _repository = HteLibraryRepository();
  late Future<HteLibrarySnapshot> _future;

  @override
  void initState() {
    super.initState();
    _future = _repository.load();
    HteLibraryRepository.revision.addListener(_onLibraryChanged);
  }

  @override
  void dispose() {
    HteLibraryRepository.revision.removeListener(_onLibraryChanged);
    super.dispose();
  }

  void _onLibraryChanged() {
    if (mounted) _refresh();
  }

  Future<void> _refresh() async {
    final next = _repository.load();
    setState(() => _future = next);
    try {
      await next;
    } catch (_) {
      // FutureBuilder presents a safe, customer-friendly error state.
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<_PlaylistDraft?> _promptPlaylist({HtePlaylist? playlist}) async {
    final name = TextEditingController(text: playlist?.name ?? '');
    final description = TextEditingController(text: playlist?.description ?? '');
    final result = await showDialog<_PlaylistDraft>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(playlist == null ? 'Create playlist' : 'Rename playlist'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              autofocus: true,
              maxLength: 80,
              decoration: const InputDecoration(labelText: 'Playlist name'),
            ),
            TextField(
              controller: description,
              maxLength: 240,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Description (optional)'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final value = name.text.trim();
              if (value.isEmpty) return;
              Navigator.of(dialogContext).pop(
                _PlaylistDraft(name: value, description: description.text.trim()),
              );
            },
            child: Text(playlist == null ? 'Create' : 'Save'),
          ),
        ],
      ),
    );
    name.dispose();
    description.dispose();
    return result;
  }

  Future<void> _createPlaylist() async {
    final draft = await _promptPlaylist();
    if (draft == null) return;
    try {
      await _repository.createPlaylist(name: draft.name, description: draft.description);
      await _refresh();
      _showMessage('Playlist created.');
    } catch (_) {
      _showMessage('Could not create the playlist. Please try again.');
    }
  }

  Future<void> _renamePlaylist(HtePlaylist playlist) async {
    final draft = await _promptPlaylist(playlist: playlist);
    if (draft == null) return;
    try {
      await _repository.renamePlaylist(
        playlistId: playlist.id,
        name: draft.name,
        description: draft.description,
      );
      await _refresh();
      _showMessage('Playlist updated.');
    } catch (_) {
      _showMessage('Could not update the playlist. Please try again.');
    }
  }

  Future<void> _deletePlaylist(HtePlaylist playlist) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete playlist?'),
        content: Text('“${playlist.name}” and its saved track list will be deleted.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _repository.deletePlaylist(playlist.id);
      await _refresh();
      _showMessage('Playlist deleted.');
    } catch (_) {
      _showMessage('Could not delete the playlist. Please try again.');
    }
  }

  Future<void> _removeFavourite(HteTrack track) async {
    try {
      await _repository.removeFavorite(track.id);
      _showMessage('Removed from favourites.');
    } catch (_) {
      _showMessage('Could not remove this favourite. Please try again.');
    }
  }

  Future<void> _openPlaylist(HtePlaylist playlist) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => _PlaylistTracksSheet(
        playlist: playlist,
        repository: _repository,
        onPlayTrack: widget.onPlayTrack,
        onChanged: _refresh,
      ),
    );
    if (mounted) await _refresh();
  }

  Widget _buildFavourites(List<HteTrack> tracks) {
    return RefreshIndicator(
      onRefresh: _refresh,
      child: tracks.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(22),
              children: const [
                SizedBox(height: 100),
                _EmptyPanel(
                  title: 'No favourites saved yet',
                  detail: 'Use the track menu in Discover to save music here.',
                ),
              ],
            )
          : ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(22, 8, 22, 28),
              itemCount: tracks.length,
              separatorBuilder: (_, _) => const Divider(height: 18),
              itemBuilder: (context, index) {
                final track = tracks[index];
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: _TrackArtwork(url: track.coverUrl),
                  title: Text(track.title, maxLines: 2, overflow: TextOverflow.ellipsis),
                  subtitle: Text(track.artist),
                  onTap: () => widget.onPlayTrack(track, tracks),
                  trailing: IconButton(
                    tooltip: 'Remove ${track.title} from favourites',
                    onPressed: () => _removeFavourite(track),
                    icon: const Icon(Icons.favorite, color: HteColors.gold),
                  ),
                );
              },
            ),
    );
  }

  Widget _buildPlaylists(List<HtePlaylist> playlists) {
    return RefreshIndicator(
      onRefresh: _refresh,
      child: playlists.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(22),
              children: const [
                SizedBox(height: 100),
                _EmptyPanel(
                  title: 'No playlists yet',
                  detail: 'Create a playlist, then add tracks from Discover.',
                ),
              ],
            )
          : ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(22, 8, 22, 28),
              itemCount: playlists.length,
              separatorBuilder: (_, _) => const Divider(height: 18),
              itemBuilder: (context, index) {
                final playlist = playlists[index];
                final count = playlist.trackCount.toString() +
                    (playlist.trackCount == 1 ? ' track' : ' tracks');
                final description = playlist.description;
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const CircleAvatar(
                    backgroundColor: HteColors.surface,
                    child: Icon(Icons.queue_music_rounded, color: HteColors.gold),
                  ),
                  title: Text(playlist.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text(
                    '$count${description == null || description.isEmpty ? '' : ' · $description'}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onTap: () => _openPlaylist(playlist),
                  trailing: PopupMenuButton<String>(
                    tooltip: 'Playlist actions',
                    onSelected: (value) {
                      if (value == 'rename') _renamePlaylist(playlist);
                      if (value == 'delete') _deletePlaylist(playlist);
                    },
                    itemBuilder: (context) => const [
                      PopupMenuItem(value: 'rename', child: Text('Rename')),
                      PopupMenuItem(value: 'delete', child: Text('Delete')),
                    ],
                  ),
                );
              },
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 24, 22, 14),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 10,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Your library', style: Theme.of(context).textTheme.headlineMedium),
                    const SizedBox(height: 4),
                    Text('Favourites and playlists', style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
                OutlinedButton.icon(
                  onPressed: widget.onOpenDownloads,
                  icon: const Icon(Icons.download_done_outlined),
                  label: const Text('Downloads'),
                ),
                FilledButton.icon(
                  onPressed: _createPlaylist,
                  icon: const Icon(Icons.add),
                  label: const Text('New playlist'),
                ),
              ],
            ),
          ),
          const TabBar(
            tabs: [
              Tab(icon: Icon(Icons.favorite_border), text: 'Favourites'),
              Tab(icon: Icon(Icons.queue_music), text: 'Playlists'),
            ],
          ),
          Expanded(
            child: FutureBuilder<HteLibrarySnapshot>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return _StatusPanel(
                    icon: Icons.cloud_off_outlined,
                    title: 'Could not load your library',
                    detail: 'Check your connection and try again.',
                    action: _refresh,
                  );
                }
                if (!snapshot.hasData) {
                  return const _StatusPanel(
                    icon: Icons.sync,
                    title: 'Loading your library',
                    detail: 'Fetching your saved tracks and playlists.',
                    loading: true,
                  );
                }
                final library = snapshot.data!;
                return TabBarView(
                  children: [
                    _buildFavourites(library.favourites),
                    _buildPlaylists(library.playlists),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _PlaylistTracksSheet extends StatefulWidget {
  const _PlaylistTracksSheet({
    required this.playlist,
    required this.repository,
    required this.onPlayTrack,
    required this.onChanged,
  });

  final HtePlaylist playlist;
  final HteLibraryRepository repository;
  final void Function(HteTrack track, List<HteTrack> queue) onPlayTrack;
  final VoidCallback onChanged;

  @override
  State<_PlaylistTracksSheet> createState() => _PlaylistTracksSheetState();
}

class _PlaylistTracksSheetState extends State<_PlaylistTracksSheet> {
  late Future<List<HteTrack>> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.repository.loadPlaylistTracks(widget.playlist.id);
  }

  Future<void> _reload() async {
    final next = widget.repository.loadPlaylistTracks(widget.playlist.id);
    setState(() => _future = next);
    widget.onChanged();
    try {
      await next;
    } catch (_) {
      // FutureBuilder presents a safe error state.
    }
  }

  Future<void> _removeTrack(HteTrack track) async {
    try {
      await widget.repository.removeTrackFromPlaylist(widget.playlist.id, track.id);
      await _reload();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not remove this track. Please try again.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.76,
        child: Column(
          children: [
            ListTile(
              title: Text(widget.playlist.name),
              subtitle: Text('${widget.playlist.trackCount} saved tracks'),
            ),
            Expanded(
              child: FutureBuilder<List<HteTrack>>(
                future: _future,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return const _StatusPanel(
                      icon: Icons.cloud_off_outlined,
                      title: 'Could not load this playlist',
                      detail: 'Check your connection and try again.',
                    );
                  }
                  if (!snapshot.hasData) {
                    return const _StatusPanel(
                      icon: Icons.sync,
                      title: 'Loading playlist',
                      detail: 'Fetching saved tracks.',
                      loading: true,
                    );
                  }
                  final tracks = snapshot.data!;
                  if (tracks.isEmpty) {
                    return const _EmptyPanel(
                      title: 'This playlist is empty',
                      detail: 'Add tracks from Discover to start listening.',
                    );
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(22, 4, 22, 28),
                    itemCount: tracks.length,
                    separatorBuilder: (_, _) => const Divider(height: 18),
                    itemBuilder: (context, index) {
                      final track = tracks[index];
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: _TrackArtwork(url: track.coverUrl),
                        title: Text(track.title, maxLines: 2, overflow: TextOverflow.ellipsis),
                        subtitle: Text(track.artist),
                        onTap: () => widget.onPlayTrack(track, tracks),
                        trailing: IconButton(
                          tooltip: 'Remove ${track.title} from playlist',
                          onPressed: () => _removeTrack(track),
                          icon: const Icon(Icons.remove_circle_outline, color: HteColors.secondaryText),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlaylistDraft {
  const _PlaylistDraft({required this.name, required this.description});

  final String name;
  final String description;
}

class _AccountPage extends StatefulWidget {
  const _AccountPage({required this.backendConfigured});

  final bool backendConfigured;

  @override
  State<_AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<_AccountPage> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;
  String? _message;

  Future<void> _openMemberCenter() async {
    try {
      await HteAuthRepository.openMemberCenter(
        backendConfigured: widget.backendConfigured,
      );
    } on MissingPluginException {
      if (mounted) setState(() => _error = 'The full account centre is not available in this build.');
    } on PlatformException {
      if (mounted) setState(() => _error = 'The full account centre could not be opened. Please try again.');
    }
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action, {String? successMessage}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
      _message = null;
    });
    try {
      await action();
      if (mounted && successMessage != null) setState(() => _message = successMessage);
    } catch (error) {
      if (mounted) setState(() => _error = _safeAuthError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _safeAuthError(Object error) {
    if (error is AuthException) {
      final message = error.message.toLowerCase();
      if (message.contains('invalid login') || message.contains('invalid credentials')) {
        return 'The email or password is incorrect.';
      }
      if (message.contains('email not confirmed')) {
        return 'Please confirm your email address before signing in.';
      }
      if (message.contains('already registered') || message.contains('already exists')) {
        return 'An account already exists for this email. Try signing in.';
      }
      if (message.contains('rate limit') || message.contains('too many')) {
        return 'Too many attempts. Please wait a moment and try again.';
      }
    }
    return 'The account request failed. Check your connection and try again.';
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.backendConfigured) {
      return const _StatusPanel(
        icon: Icons.cloud_off_outlined,
        title: 'Account service unavailable',
        detail: 'Supabase could not be initialized. Retry the app after checking configuration and internet access.',
      );
    }

    return StreamBuilder<AuthState>(
      stream: HteAuthRepository.authChanges,
      builder: (context, snapshot) {
        final user = snapshot.data?.session?.user ?? HteAuthRepository.currentUser;
        return Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(26),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(Icons.account_circle_outlined, size: 48, color: HteColors.gold),
                  const SizedBox(height: 16),
                  Text(
                    user == null ? 'HTE member account' : 'Your HTE account',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: _busy ? null : _openMemberCenter,
                    icon: const Icon(Icons.manage_accounts_outlined),
                    label: const Text('Open full account centre'),
                  ),
                  const SizedBox(height: 12),
                  if (user != null) ...[
                    Text(user.email ?? 'Signed-in HTE member', textAlign: TextAlign.center),
                    const SizedBox(height: 20),
                    const _StatusPanel(
                      icon: Icons.verified_user_outlined,
                      title: 'Signed in',
                      detail: 'Founder Studio access is still enforced by Supabase roles and row-level security.',
                    ),
                    const SizedBox(height: 18),
                    const _AccountNotifications(),
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      onPressed: _busy ? null : () => _run(HteAuthRepository.signOut),
                      icon: const Icon(Icons.logout),
                      label: const Text('Sign out'),
                    ),
                  ] else ...[
                    TextField(
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [AutofillHints.email],
                      decoration: const InputDecoration(labelText: 'Email address'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _password,
                      obscureText: true,
                      autofillHints: const [AutofillHints.password],
                      decoration: const InputDecoration(labelText: 'Password'),
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: _busy
                          ? null
                          : () => _run(
                                () => HteAuthRepository.signInWithPassword(
                                  email: _email.text,
                                  password: _password.text,
                                ),
                              ),
                      child: Text(_busy ? 'Please wait…' : 'Sign in'),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: _busy
                          ? null
                          : () => _run(
                                () => HteAuthRepository.signUp(
                                  email: _email.text,
                                  password: _password.text,
                                ),
                                successMessage: 'Account request submitted. If email confirmation is enabled, check your inbox.',
                              ),
                      child: const Text('Create account'),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: _busy ? null : () => _run(HteAuthRepository.signInWithGoogle),
                      icon: const Icon(Icons.login),
                      label: const Text('Continue with Google'),
                    ),
                  ],
                  if (_busy) ...[
                    const SizedBox(height: 16),
                    const LinearProgressIndicator(),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 14),
                    Text(_error!, style: const TextStyle(color: HteColors.danger), textAlign: TextAlign.center),
                  ],
                  if (_message != null) ...[
                    const SizedBox(height: 14),
                    Text(_message!, style: const TextStyle(color: HteColors.gold), textAlign: TextAlign.center),
                  ],
                  const SizedBox(height: 18),
                  Text(
                    'Use your existing HTE Universe account. Authentication and permissions remain managed by Supabase.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: HteColors.secondaryText),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _AccountNotifications extends StatefulWidget {
  const _AccountNotifications();

  @override
  State<_AccountNotifications> createState() => _AccountNotificationsState();
}

class _AccountNotificationsState extends State<_AccountNotifications> {
  late Future<List<Map<String, dynamic>>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<Map<String, dynamic>>> _load() async {
    final rows = await Supabase.instance.client
        .from('app_notifications')
        .select('id,title,body,category,created_at')
        .order('created_at', ascending: false)
        .limit(50);
    return rows.map((row) => Map<String, dynamic>.from(row as Map)).toList(growable: false);
  }

  void _refresh() => setState(() => _future = _load());

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Map<String, dynamic>>>(
    future: _future,
    builder: (context, snapshot) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            const Icon(Icons.notifications_active_outlined, color: HteColors.gold, size: 19),
            const SizedBox(width: 8),
            Expanded(child: Text('Notifications', style: Theme.of(context).textTheme.titleMedium)),
            IconButton(
              tooltip: 'Refresh notifications',
              onPressed: _refresh,
              icon: const Icon(Icons.refresh_rounded, size: 19),
            ),
          ]),
          if (snapshot.hasError)
            const _StatusPanel(
              icon: Icons.cloud_off_outlined,
              title: 'Notifications unavailable',
              detail: 'Your notifications could not be loaded. Check your connection and try again.',
            )
          else if (!snapshot.hasData)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(child: CircularProgressIndicator(color: HteColors.gold)),
            )
          else if (snapshot.data!.isEmpty)
            const _EmptyPanel(
              title: 'You are all caught up',
              detail: 'HTE announcements and account updates will appear here.',
            )
          else
            for (final notification in snapshot.data!.take(8))
              Card(
                color: HteColors.surface,
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
                  leading: CircleAvatar(
                    backgroundColor: HteColors.surfaceRaised,
                    child: Icon(
                      switch (notification['category']?.toString()) {
                        'release' => Icons.new_releases_outlined,
                        'account' => Icons.person_outline_rounded,
                        _ => Icons.campaign_outlined,
                      },
                      color: HteColors.gold,
                      size: 19,
                    ),
                  ),
                  title: Text(
                    notification['title']?.toString() ?? 'HTE Universe',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 4),
                      Text(notification['body']?.toString() ?? '',
                        maxLines: 4, overflow: TextOverflow.ellipsis),
                      if (DateTime.tryParse(notification['created_at']?.toString() ?? '') case final date?)
                        Padding(
                          padding: const EdgeInsets.only(top: 5),
                          child: Text(
                            date.toLocal().toString().substring(0, 16),
                            style: const TextStyle(color: HteColors.secondaryText, fontSize: 10),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
        ],
      );
    },
  );
}

class _HtePoster extends StatefulWidget {
  const _HtePoster({required this.thumbnailUrl, required this.videoUrl});

  final String? thumbnailUrl;
  final String videoUrl;

  @override
  State<_HtePoster> createState() => _HtePosterState();
}

class _HtePosterState extends State<_HtePoster> {
  int _index = 0;
  bool _advancing = false;

  List<String> get _candidates => htePosterCandidates(
        suppliedThumbnailUrl: widget.thumbnailUrl,
        videoUrl: widget.videoUrl,
      );

  @override
  Widget build(BuildContext context) {
    final candidates = _candidates;
    if (_index >= candidates.length) {
      return const SizedBox(
        width: 72,
        height: 52,
        child: Icon(Icons.ondemand_video_outlined, color: HteColors.gold),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        width: 72,
        height: 52,
        child: Image.network(
          candidates[_index],
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) {
            if (!_advancing && _index < candidates.length - 1) {
              _advancing = true;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) setState(() => _index += 1);
                _advancing = false;
              });
            } else if (_index == candidates.length - 1 && !_advancing) {
              _advancing = true;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) setState(() => _index = candidates.length);
                _advancing = false;
              });
            }
            return const Icon(Icons.ondemand_video_outlined, color: HteColors.gold);
          },
        ),
      ),
    );
  }
}

class _TrackArtwork extends StatelessWidget {
  const _TrackArtwork({required this.url});

  final String? url;

  @override
  Widget build(BuildContext context) {
    final uri = HteMediaUrlPolicy.parseSecureUri(url);
    if (uri == null) {
      return const CircleAvatar(
        backgroundColor: HteColors.surfaceRaised,
        child: Icon(Icons.music_note, color: HteColors.gold),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        width: 52,
        height: 52,
        child: Image.network(
          uri.toString(),
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => const Icon(Icons.music_note, color: HteColors.gold),
        ),
      ),
    );
  }
}

class _StatusPanel extends StatelessWidget {
  const _StatusPanel({
    required this.icon,
    required this.title,
    required this.detail,
    this.action,
    this.loading = false,
  });

  final IconData icon;
  final String title;
  final String detail;
  final VoidCallback? action;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: HteColors.surface,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: HteColors.gold),
                const SizedBox(width: 10),
                Expanded(child: Text(title, style: Theme.of(context).textTheme.titleLarge)),
              ],
            ),
            const SizedBox(height: 8),
            Text(detail, style: Theme.of(context).textTheme.bodyMedium),
            if (loading) ...[
              const SizedBox(height: 14),
              const LinearProgressIndicator(),
            ],
            if (action != null) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: action,
                icon: const Icon(Icons.refresh),
                label: const Text('Retry'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _EmptyPanel extends StatelessWidget {
  const _EmptyPanel({required this.title, required this.detail});

  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.search_off, size: 36, color: HteColors.secondaryText),
              const SizedBox(height: 12),
              Text(title, style: Theme.of(context).textTheme.titleLarge, textAlign: TextAlign.center),
              const SizedBox(height: 8),
              Text(detail, style: Theme.of(context).textTheme.bodyMedium, textAlign: TextAlign.center),
            ],
          ),
        ),
      );
}

class _CountPill extends StatelessWidget {
  const _CountPill({required this.label, required this.count});

  final String label;
  final int count;

  @override
  Widget build(BuildContext context) => Chip(
        label: Text('$label · $count'),
        avatar: const Icon(Icons.circle, size: 8, color: HteColors.gold),
        side: const BorderSide(color: HteColors.divider),
        backgroundColor: HteColors.surfaceRaised,
      );
}


).hasMatch(mediaId)) return;
    try {
      // Ask the Edge Function for a new signed URL; never reuse a failed/expired URL.
      final freshUrl = await _catalogue.prepareTemporaryTrackDownload(mediaId);
      final newId = await _downloads.enqueueTemporaryDownload(
        downloadUrl: freshUrl.toString(),
        title: title,
        mediaId: mediaId,
      );
      if (oldId is num && newId != null) {
        await _downloads.removeDownloadById(oldId.toInt());
      }
      await _refresh();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('A fresh authorised download has been queued.')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('A fresh authorised download could not be created. Check the connection and try again.')),
        );
      }
    }
  }

  Future<void> _play(Map<Object?, Object?> record) async {
    final id = record['id'];
    if (id is! num) return;
    try {
      // Native validates completion, audio type and the app-owned local URI.
      // This also supports legacy records that predate stable media IDs.
      await _downloads.playDownloadById(id.toInt());
      if (mounted) Navigator.of(context).pop();
    } on PlatformException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('This offline track could not be played.')),
        );
      }
    }
  }

  String _sizeLabel(int bytes) {
    if (bytes <= 0) return '';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  @override
  Widget build(BuildContext context) {
    return FractionallySizedBox(
      heightFactor: 0.82,
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 4, 16, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Offline downloads', style: Theme.of(context).textTheme.titleLarge),
                        const SizedBox(height: 3),
                        Text(
                          'App-managed downloads · available without signing in',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Refresh downloads',
                    onPressed: _refresh,
                    icon: const Icon(Icons.refresh),
                  ),
                ],
              ),
            ),
            Expanded(
              child: FutureBuilder<List<Map<Object?, Object?>>>(
                future: _future,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return _StatusPanel(
                      icon: Icons.cloud_off_outlined,
                      title: 'Downloads unavailable',
                      detail: 'Android could not read the local download list.',
                      action: _refresh,
                    );
                  }
                  if (!snapshot.hasData) {
                    return const _StatusPanel(
                      icon: Icons.sync,
                      title: 'Loading offline downloads',
                      detail: 'Reading files saved on this phone.',
                      loading: true,
                    );
                  }
                  final records = snapshot.data!;
                  if (records.isEmpty) {
                    return ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(22),
                      children: const [
                        SizedBox(height: 70),
                        _EmptyPanel(
                          title: 'No offline downloads yet',
                          detail: 'App-managed audio downloads appear here. Browser downloads are saved in your system Downloads folder.',
                        ),
                      ],
                    );
                  }
                  return RefreshIndicator(
                    onRefresh: _refresh,
                    child: ListView.separated(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
                      itemCount: records.length,
                      separatorBuilder: (_, _) => const Divider(height: 12),
                      itemBuilder: (context, index) {
                        final record = records[index];
                        final title = record['title']?.toString() ?? 'HTE download';
                        final status = record['status']?.toString() ?? 'Unknown';
                        final mediaType = record['mediaType']?.toString() ?? 'audio';
                        final localUri = record['localUri']?.toString() ?? '';
                        final id = record['id'];
                        final received = (record['downloadedBytes'] as num?)?.toInt() ?? 0;
                        final total = (record['totalBytes'] as num?)?.toInt() ?? -1;
                        final downloaded = status.toLowerCase() == 'downloaded';
                        final canPlay = downloaded && mediaType.toLowerCase() == 'audio' && localUri.isNotEmpty && id is num;
                        final progress = total > 0 ? (received / total).clamp(0.0, 1.0).toDouble() : null;
                        final detail = [
                          status,
                          if (_sizeLabel(received).isNotEmpty) _sizeLabel(received),
                          if (total > 0) 'of ${_sizeLabel(total)}',
                        ].join(' · ');
                        return Column(
                          children: [
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: CircleAvatar(
                                backgroundColor: HteColors.surface,
                                child: Icon(
                                  mediaType.toLowerCase() == 'video'
                                      ? Icons.movie_outlined
                                      : Icons.music_note_rounded,
                                  color: HteColors.gold,
                                ),
                              ),
                              title: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis),
                              subtitle: Text(detail, maxLines: 2, overflow: TextOverflow.ellipsis),
                              trailing: Wrap(
                                spacing: 0,
                                children: [
                                  if (canPlay)
                                    IconButton(
                                      tooltip: 'Play offline',
                                      onPressed: () => _play(record),
                                      icon: const Icon(Icons.play_circle_outline, color: HteColors.gold),
                                    ),
                                  IconButton(
                                    tooltip: 'Remove download',
                                    onPressed: id is num ? () => _remove(record) : null,
                                    icon: const Icon(Icons.delete_outline),
                                  ),
                                ],
                              ),
                            ),
                            if (progress != null && !downloaded)
                              LinearProgressIndicator(value: progress),
                            if (mediaType.toLowerCase() == 'video')
                              const Align(
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  'Video downloads are not enabled in this release.',
                                  style: TextStyle(color: HteColors.secondaryText, fontSize: 11),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SignedInLibrary extends StatefulWidget {
  const _SignedInLibrary({
    required this.onPlayTrack,
    required this.onOpenDownloads,
    super.key,
  });

  final void Function(HteTrack track, List<HteTrack> queue) onPlayTrack;
  final VoidCallback onOpenDownloads;

  @override
  State<_SignedInLibrary> createState() => _SignedInLibraryState();
}

class _SignedInLibraryState extends State<_SignedInLibrary> {
  final HteLibraryRepository _repository = HteLibraryRepository();
  late Future<HteLibrarySnapshot> _future;

  @override
  void initState() {
    super.initState();
    _future = _repository.load();
    HteLibraryRepository.revision.addListener(_onLibraryChanged);
  }

  @override
  void dispose() {
    HteLibraryRepository.revision.removeListener(_onLibraryChanged);
    super.dispose();
  }

  void _onLibraryChanged() {
    if (mounted) _refresh();
  }

  Future<void> _refresh() async {
    final next = _repository.load();
    setState(() => _future = next);
    try {
      await next;
    } catch (_) {
      // FutureBuilder presents a safe, customer-friendly error state.
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<_PlaylistDraft?> _promptPlaylist({HtePlaylist? playlist}) async {
    final name = TextEditingController(text: playlist?.name ?? '');
    final description = TextEditingController(text: playlist?.description ?? '');
    final result = await showDialog<_PlaylistDraft>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(playlist == null ? 'Create playlist' : 'Rename playlist'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              autofocus: true,
              maxLength: 80,
              decoration: const InputDecoration(labelText: 'Playlist name'),
            ),
            TextField(
              controller: description,
              maxLength: 240,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Description (optional)'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final value = name.text.trim();
              if (value.isEmpty) return;
              Navigator.of(dialogContext).pop(
                _PlaylistDraft(name: value, description: description.text.trim()),
              );
            },
            child: Text(playlist == null ? 'Create' : 'Save'),
          ),
        ],
      ),
    );
    name.dispose();
    description.dispose();
    return result;
  }

  Future<void> _createPlaylist() async {
    final draft = await _promptPlaylist();
    if (draft == null) return;
    try {
      await _repository.createPlaylist(name: draft.name, description: draft.description);
      await _refresh();
      _showMessage('Playlist created.');
    } catch (_) {
      _showMessage('Could not create the playlist. Please try again.');
    }
  }

  Future<void> _renamePlaylist(HtePlaylist playlist) async {
    final draft = await _promptPlaylist(playlist: playlist);
    if (draft == null) return;
    try {
      await _repository.renamePlaylist(
        playlistId: playlist.id,
        name: draft.name,
        description: draft.description,
      );
      await _refresh();
      _showMessage('Playlist updated.');
    } catch (_) {
      _showMessage('Could not update the playlist. Please try again.');
    }
  }

  Future<void> _deletePlaylist(HtePlaylist playlist) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete playlist?'),
        content: Text('“${playlist.name}” and its saved track list will be deleted.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _repository.deletePlaylist(playlist.id);
      await _refresh();
      _showMessage('Playlist deleted.');
    } catch (_) {
      _showMessage('Could not delete the playlist. Please try again.');
    }
  }

  Future<void> _removeFavourite(HteTrack track) async {
    try {
      await _repository.removeFavorite(track.id);
      _showMessage('Removed from favourites.');
    } catch (_) {
      _showMessage('Could not remove this favourite. Please try again.');
    }
  }

  Future<void> _openPlaylist(HtePlaylist playlist) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => _PlaylistTracksSheet(
        playlist: playlist,
        repository: _repository,
        onPlayTrack: widget.onPlayTrack,
        onChanged: _refresh,
      ),
    );
    if (mounted) await _refresh();
  }

  Widget _buildFavourites(List<HteTrack> tracks) {
    return RefreshIndicator(
      onRefresh: _refresh,
      child: tracks.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(22),
              children: const [
                SizedBox(height: 100),
                _EmptyPanel(
                  title: 'No favourites saved yet',
                  detail: 'Use the track menu in Discover to save music here.',
                ),
              ],
            )
          : ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(22, 8, 22, 28),
              itemCount: tracks.length,
              separatorBuilder: (_, _) => const Divider(height: 18),
              itemBuilder: (context, index) {
                final track = tracks[index];
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: _TrackArtwork(url: track.coverUrl),
                  title: Text(track.title, maxLines: 2, overflow: TextOverflow.ellipsis),
                  subtitle: Text(track.artist),
                  onTap: () => widget.onPlayTrack(track, tracks),
                  trailing: IconButton(
                    tooltip: 'Remove ${track.title} from favourites',
                    onPressed: () => _removeFavourite(track),
                    icon: const Icon(Icons.favorite, color: HteColors.gold),
                  ),
                );
              },
            ),
    );
  }

  Widget _buildPlaylists(List<HtePlaylist> playlists) {
    return RefreshIndicator(
      onRefresh: _refresh,
      child: playlists.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(22),
              children: const [
                SizedBox(height: 100),
                _EmptyPanel(
                  title: 'No playlists yet',
                  detail: 'Create a playlist, then add tracks from Discover.',
                ),
              ],
            )
          : ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(22, 8, 22, 28),
              itemCount: playlists.length,
              separatorBuilder: (_, _) => const Divider(height: 18),
              itemBuilder: (context, index) {
                final playlist = playlists[index];
                final count = playlist.trackCount.toString() +
                    (playlist.trackCount == 1 ? ' track' : ' tracks');
                final description = playlist.description;
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const CircleAvatar(
                    backgroundColor: HteColors.surface,
                    child: Icon(Icons.queue_music_rounded, color: HteColors.gold),
                  ),
                  title: Text(playlist.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text(
                    '$count${description == null || description.isEmpty ? '' : ' · $description'}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onTap: () => _openPlaylist(playlist),
                  trailing: PopupMenuButton<String>(
                    tooltip: 'Playlist actions',
                    onSelected: (value) {
                      if (value == 'rename') _renamePlaylist(playlist);
                      if (value == 'delete') _deletePlaylist(playlist);
                    },
                    itemBuilder: (context) => const [
                      PopupMenuItem(value: 'rename', child: Text('Rename')),
                      PopupMenuItem(value: 'delete', child: Text('Delete')),
                    ],
                  ),
                );
              },
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 24, 22, 14),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 10,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Your library', style: Theme.of(context).textTheme.headlineMedium),
                    const SizedBox(height: 4),
                    Text('Favourites and playlists', style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
                OutlinedButton.icon(
                  onPressed: widget.onOpenDownloads,
                  icon: const Icon(Icons.download_done_outlined),
                  label: const Text('Downloads'),
                ),
                FilledButton.icon(
                  onPressed: _createPlaylist,
                  icon: const Icon(Icons.add),
                  label: const Text('New playlist'),
                ),
              ],
            ),
          ),
          const TabBar(
            tabs: [
              Tab(icon: Icon(Icons.favorite_border), text: 'Favourites'),
              Tab(icon: Icon(Icons.queue_music), text: 'Playlists'),
            ],
          ),
          Expanded(
            child: FutureBuilder<HteLibrarySnapshot>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return _StatusPanel(
                    icon: Icons.cloud_off_outlined,
                    title: 'Could not load your library',
                    detail: 'Check your connection and try again.',
                    action: _refresh,
                  );
                }
                if (!snapshot.hasData) {
                  return const _StatusPanel(
                    icon: Icons.sync,
                    title: 'Loading your library',
                    detail: 'Fetching your saved tracks and playlists.',
                    loading: true,
                  );
                }
                final library = snapshot.data!;
                return TabBarView(
                  children: [
                    _buildFavourites(library.favourites),
                    _buildPlaylists(library.playlists),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _PlaylistTracksSheet extends StatefulWidget {
  const _PlaylistTracksSheet({
    required this.playlist,
    required this.repository,
    required this.onPlayTrack,
    required this.onChanged,
  });

  final HtePlaylist playlist;
  final HteLibraryRepository repository;
  final void Function(HteTrack track, List<HteTrack> queue) onPlayTrack;
  final VoidCallback onChanged;

  @override
  State<_PlaylistTracksSheet> createState() => _PlaylistTracksSheetState();
}

class _PlaylistTracksSheetState extends State<_PlaylistTracksSheet> {
  late Future<List<HteTrack>> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.repository.loadPlaylistTracks(widget.playlist.id);
  }

  Future<void> _reload() async {
    final next = widget.repository.loadPlaylistTracks(widget.playlist.id);
    setState(() => _future = next);
    widget.onChanged();
    try {
      await next;
    } catch (_) {
      // FutureBuilder presents a safe error state.
    }
  }

  Future<void> _removeTrack(HteTrack track) async {
    try {
      await widget.repository.removeTrackFromPlaylist(widget.playlist.id, track.id);
      await _reload();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not remove this track. Please try again.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.76,
        child: Column(
          children: [
            ListTile(
              title: Text(widget.playlist.name),
              subtitle: Text('${widget.playlist.trackCount} saved tracks'),
            ),
            Expanded(
              child: FutureBuilder<List<HteTrack>>(
                future: _future,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return const _StatusPanel(
                      icon: Icons.cloud_off_outlined,
                      title: 'Could not load this playlist',
                      detail: 'Check your connection and try again.',
                    );
                  }
                  if (!snapshot.hasData) {
                    return const _StatusPanel(
                      icon: Icons.sync,
                      title: 'Loading playlist',
                      detail: 'Fetching saved tracks.',
                      loading: true,
                    );
                  }
                  final tracks = snapshot.data!;
                  if (tracks.isEmpty) {
                    return const _EmptyPanel(
                      title: 'This playlist is empty',
                      detail: 'Add tracks from Discover to start listening.',
                    );
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(22, 4, 22, 28),
                    itemCount: tracks.length,
                    separatorBuilder: (_, _) => const Divider(height: 18),
                    itemBuilder: (context, index) {
                      final track = tracks[index];
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: _TrackArtwork(url: track.coverUrl),
                        title: Text(track.title, maxLines: 2, overflow: TextOverflow.ellipsis),
                        subtitle: Text(track.artist),
                        onTap: () => widget.onPlayTrack(track, tracks),
                        trailing: IconButton(
                          tooltip: 'Remove ${track.title} from playlist',
                          onPressed: () => _removeTrack(track),
                          icon: const Icon(Icons.remove_circle_outline, color: HteColors.secondaryText),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlaylistDraft {
  const _PlaylistDraft({required this.name, required this.description});

  final String name;
  final String description;
}

class _AccountPage extends StatefulWidget {
  const _AccountPage({required this.backendConfigured});

  final bool backendConfigured;

  @override
  State<_AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<_AccountPage> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;
  String? _message;

  Future<void> _openMemberCenter() async {
    try {
      await HteAuthRepository.openMemberCenter(
        backendConfigured: widget.backendConfigured,
      );
    } on MissingPluginException {
      if (mounted) setState(() => _error = 'The full account centre is not available in this build.');
    } on PlatformException {
      if (mounted) setState(() => _error = 'The full account centre could not be opened. Please try again.');
    }
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action, {String? successMessage}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
      _message = null;
    });
    try {
      await action();
      if (mounted && successMessage != null) setState(() => _message = successMessage);
    } catch (error) {
      if (mounted) setState(() => _error = _safeAuthError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _safeAuthError(Object error) {
    if (error is AuthException) {
      final message = error.message.toLowerCase();
      if (message.contains('invalid login') || message.contains('invalid credentials')) {
        return 'The email or password is incorrect.';
      }
      if (message.contains('email not confirmed')) {
        return 'Please confirm your email address before signing in.';
      }
      if (message.contains('already registered') || message.contains('already exists')) {
        return 'An account already exists for this email. Try signing in.';
      }
      if (message.contains('rate limit') || message.contains('too many')) {
        return 'Too many attempts. Please wait a moment and try again.';
      }
    }
    return 'The account request failed. Check your connection and try again.';
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.backendConfigured) {
      return const _StatusPanel(
        icon: Icons.cloud_off_outlined,
        title: 'Account service unavailable',
        detail: 'Supabase could not be initialized. Retry the app after checking configuration and internet access.',
      );
    }

    return StreamBuilder<AuthState>(
      stream: HteAuthRepository.authChanges,
      builder: (context, snapshot) {
        final user = snapshot.data?.session?.user ?? HteAuthRepository.currentUser;
        return Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(26),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(Icons.account_circle_outlined, size: 48, color: HteColors.gold),
                  const SizedBox(height: 16),
                  Text(
                    user == null ? 'HTE member account' : 'Your HTE account',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: _busy ? null : _openMemberCenter,
                    icon: const Icon(Icons.manage_accounts_outlined),
                    label: const Text('Open full account centre'),
                  ),
                  const SizedBox(height: 12),
                  if (user != null) ...[
                    Text(user.email ?? 'Signed-in HTE member', textAlign: TextAlign.center),
                    const SizedBox(height: 20),
                    const _StatusPanel(
                      icon: Icons.verified_user_outlined,
                      title: 'Signed in',
                      detail: 'Founder Studio access is still enforced by Supabase roles and row-level security.',
                    ),
                    const SizedBox(height: 18),
                    const _AccountNotifications(),
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      onPressed: _busy ? null : () => _run(HteAuthRepository.signOut),
                      icon: const Icon(Icons.logout),
                      label: const Text('Sign out'),
                    ),
                  ] else ...[
                    TextField(
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [AutofillHints.email],
                      decoration: const InputDecoration(labelText: 'Email address'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _password,
                      obscureText: true,
                      autofillHints: const [AutofillHints.password],
                      decoration: const InputDecoration(labelText: 'Password'),
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: _busy
                          ? null
                          : () => _run(
                                () => HteAuthRepository.signInWithPassword(
                                  email: _email.text,
                                  password: _password.text,
                                ),
                              ),
                      child: Text(_busy ? 'Please wait…' : 'Sign in'),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: _busy
                          ? null
                          : () => _run(
                                () => HteAuthRepository.signUp(
                                  email: _email.text,
                                  password: _password.text,
                                ),
                                successMessage: 'Account request submitted. If email confirmation is enabled, check your inbox.',
                              ),
                      child: const Text('Create account'),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: _busy ? null : () => _run(HteAuthRepository.signInWithGoogle),
                      icon: const Icon(Icons.login),
                      label: const Text('Continue with Google'),
                    ),
                  ],
                  if (_busy) ...[
                    const SizedBox(height: 16),
                    const LinearProgressIndicator(),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 14),
                    Text(_error!, style: const TextStyle(color: HteColors.danger), textAlign: TextAlign.center),
                  ],
                  if (_message != null) ...[
                    const SizedBox(height: 14),
                    Text(_message!, style: const TextStyle(color: HteColors.gold), textAlign: TextAlign.center),
                  ],
                  const SizedBox(height: 18),
                  Text(
                    'Use your existing HTE Universe account. Authentication and permissions remain managed by Supabase.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: HteColors.secondaryText),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _AccountNotifications extends StatefulWidget {
  const _AccountNotifications();

  @override
  State<_AccountNotifications> createState() => _AccountNotificationsState();
}

class _AccountNotificationsState extends State<_AccountNotifications> {
  late Future<List<Map<String, dynamic>>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<Map<String, dynamic>>> _load() async {
    final rows = await Supabase.instance.client
        .from('app_notifications')
        .select('id,title,body,category,created_at')
        .order('created_at', ascending: false)
        .limit(50);
    return rows.map((row) => Map<String, dynamic>.from(row as Map)).toList(growable: false);
  }

  void _refresh() => setState(() => _future = _load());

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Map<String, dynamic>>>(
    future: _future,
    builder: (context, snapshot) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            const Icon(Icons.notifications_active_outlined, color: HteColors.gold, size: 19),
            const SizedBox(width: 8),
            Expanded(child: Text('Notifications', style: Theme.of(context).textTheme.titleMedium)),
            IconButton(
              tooltip: 'Refresh notifications',
              onPressed: _refresh,
              icon: const Icon(Icons.refresh_rounded, size: 19),
            ),
          ]),
          if (snapshot.hasError)
            const _StatusPanel(
              icon: Icons.cloud_off_outlined,
              title: 'Notifications unavailable',
              detail: 'Your notifications could not be loaded. Check your connection and try again.',
            )
          else if (!snapshot.hasData)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(child: CircularProgressIndicator(color: HteColors.gold)),
            )
          else if (snapshot.data!.isEmpty)
            const _EmptyPanel(
              title: 'You are all caught up',
              detail: 'HTE announcements and account updates will appear here.',
            )
          else
            for (final notification in snapshot.data!.take(8))
              Card(
                color: HteColors.surface,
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
                  leading: CircleAvatar(
                    backgroundColor: HteColors.surfaceRaised,
                    child: Icon(
                      switch (notification['category']?.toString()) {
                        'release' => Icons.new_releases_outlined,
                        'account' => Icons.person_outline_rounded,
                        _ => Icons.campaign_outlined,
                      },
                      color: HteColors.gold,
                      size: 19,
                    ),
                  ),
                  title: Text(
                    notification['title']?.toString() ?? 'HTE Universe',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 4),
                      Text(notification['body']?.toString() ?? '',
                        maxLines: 4, overflow: TextOverflow.ellipsis),
                      if (DateTime.tryParse(notification['created_at']?.toString() ?? '') case final date?)
                        Padding(
                          padding: const EdgeInsets.only(top: 5),
                          child: Text(
                            date.toLocal().toString().substring(0, 16),
                            style: const TextStyle(color: HteColors.secondaryText, fontSize: 10),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
        ],
      );
    },
  );
}

class _HtePoster extends StatefulWidget {
  const _HtePoster({required this.thumbnailUrl, required this.videoUrl});

  final String? thumbnailUrl;
  final String videoUrl;

  @override
  State<_HtePoster> createState() => _HtePosterState();
}

class _HtePosterState extends State<_HtePoster> {
  int _index = 0;
  bool _advancing = false;

  List<String> get _candidates => htePosterCandidates(
        suppliedThumbnailUrl: widget.thumbnailUrl,
        videoUrl: widget.videoUrl,
      );

  @override
  Widget build(BuildContext context) {
    final candidates = _candidates;
    if (_index >= candidates.length) {
      return const SizedBox(
        width: 72,
        height: 52,
        child: Icon(Icons.ondemand_video_outlined, color: HteColors.gold),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        width: 72,
        height: 52,
        child: Image.network(
          candidates[_index],
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) {
            if (!_advancing && _index < candidates.length - 1) {
              _advancing = true;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) setState(() => _index += 1);
                _advancing = false;
              });
            } else if (_index == candidates.length - 1 && !_advancing) {
              _advancing = true;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) setState(() => _index = candidates.length);
                _advancing = false;
              });
            }
            return const Icon(Icons.ondemand_video_outlined, color: HteColors.gold);
          },
        ),
      ),
    );
  }
}

class _TrackArtwork extends StatelessWidget {
  const _TrackArtwork({required this.url});

  final String? url;

  @override
  Widget build(BuildContext context) {
    final uri = HteMediaUrlPolicy.parseSecureUri(url);
    if (uri == null) {
      return const CircleAvatar(
        backgroundColor: HteColors.surfaceRaised,
        child: Icon(Icons.music_note, color: HteColors.gold),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        width: 52,
        height: 52,
        child: Image.network(
          uri.toString(),
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => const Icon(Icons.music_note, color: HteColors.gold),
        ),
      ),
    );
  }
}

class _StatusPanel extends StatelessWidget {
  const _StatusPanel({
    required this.icon,
    required this.title,
    required this.detail,
    this.action,
    this.loading = false,
  });

  final IconData icon;
  final String title;
  final String detail;
  final VoidCallback? action;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: HteColors.surface,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: HteColors.gold),
                const SizedBox(width: 10),
                Expanded(child: Text(title, style: Theme.of(context).textTheme.titleLarge)),
              ],
            ),
            const SizedBox(height: 8),
            Text(detail, style: Theme.of(context).textTheme.bodyMedium),
            if (loading) ...[
              const SizedBox(height: 14),
              const LinearProgressIndicator(),
            ],
            if (action != null) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: action,
                icon: const Icon(Icons.refresh),
                label: const Text('Retry'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _EmptyPanel extends StatelessWidget {
  const _EmptyPanel({required this.title, required this.detail});

  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.search_off, size: 36, color: HteColors.secondaryText),
              const SizedBox(height: 12),
              Text(title, style: Theme.of(context).textTheme.titleLarge, textAlign: TextAlign.center),
              const SizedBox(height: 8),
              Text(detail, style: Theme.of(context).textTheme.bodyMedium, textAlign: TextAlign.center),
            ],
          ),
        ),
      );
}

class _CountPill extends StatelessWidget {
  const _CountPill({required this.label, required this.count});

  final String label;
  final int count;

  @override
  Widget build(BuildContext context) => Chip(
        label: Text('$label · $count'),
        avatar: const Icon(Icons.circle, size: 8, color: HteColors.gold),
        side: const BorderSide(color: HteColors.divider),
        backgroundColor: HteColors.surfaceRaised,
      );
}


