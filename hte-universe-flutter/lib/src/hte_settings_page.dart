import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'hte_theme.dart';

/// Flutter settings surface backed by the app's existing native preference store.
class HteSettingsPage extends StatefulWidget {
  const HteSettingsPage({super.key});

  @override
  State<HteSettingsPage> createState() => _HteSettingsPageState();
}

class _HteSettingsPageState extends State<HteSettingsPage> {
  static const MethodChannel _channel = MethodChannel('hte.universe/settings');
  static const MethodChannel _platformTools = MethodChannel(
    'hte.universe/platform_tools',
  );
  static const EventChannel _updateEvents = EventChannel(
    'hte.universe/update_progress',
  );
  StreamSubscription<dynamic>? _updateSubscription;
  List<Map<String, dynamic>> _downloads = [];
  Map<String, dynamic>? _updateInfo;
  bool _checkingUpdates = false;
  bool _downloadingUpdate = false;
  double? _updateProgress;
  String? _maintenanceMessage;
  String? _updateError;
  static const List<String> _eqLabels = [
    '31 Hz',
    '62 Hz',
    '125 Hz',
    '250 Hz',
    '500 Hz',
    '1 kHz',
    '2 kHz',
    '4 kHz',
    '8 kHz',
    '16 kHz',
  ];
  Map<String, dynamic> _values = {};
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
    _listenToUpdateProgress();
    _refreshDeviceTools();
  }

  @override
  void dispose() {
    _updateSubscription?.cancel();
    super.dispose();
  }

  void _listenToUpdateProgress() {
    _updateSubscription = _updateEvents.receiveBroadcastStream().listen((
      event,
    ) {
      if (event is! Map || !mounted) return;
      final downloaded = (event['downloaded'] as num?)?.toDouble() ?? 0;
      final total = (event['total'] as num?)?.toDouble() ?? 0;
      setState(
        () => _updateProgress = total > 0
            ? (downloaded / total).clamp(0.0, 1.0)
            : null,
      );
    }, onError: (_) {});
  }

  Future<void> _refreshDeviceTools() async {
    await _loadDownloads();
    await _checkForUpdates(silent: true);
  }

  Future<void> _loadDownloads() async {
    try {
      final rows = await _platformTools.invokeListMethod<dynamic>(
        'getDownloads',
      );
      if (!mounted) return;
      setState(
        () => _downloads =
            rows
                ?.whereType<Map>()
                .map((row) => Map<String, dynamic>.from(row))
                .toList() ??
            [],
      );
    } on PlatformException {
      if (mounted) {
        setState(
          () => _maintenanceMessage =
              'Device downloads are unavailable in this build.',
        );
      }
    } on MissingPluginException {
      if (mounted) {
        setState(
          () => _maintenanceMessage =
              'Device downloads are unavailable in this build.',
        );
      }
    }
  }

  Future<void> _checkForUpdates({bool silent = false}) async {
    if (_checkingUpdates) return;
    setState(() {
      _checkingUpdates = true;
      _updateError = null;
    });
    try {
      final info = await _platformTools.invokeMapMethod<String, dynamic>(
        'checkForUpdates',
      );
      if (mounted) setState(() => _updateInfo = info);
    } on PlatformException {
      if (mounted) {
        setState(
          () => _updateError = silent
              ? null
              : 'Updates could not be checked. Try again when online.',
        );
      }
    } on MissingPluginException {
      if (mounted && !silent) {
        setState(
          () => _updateError = 'App updates are unavailable in this build.',
        );
      }
    } finally {
      if (mounted) setState(() => _checkingUpdates = false);
    }
  }

  Future<void> _downloadUpdate() async {
    final info = _updateInfo;
    final url = info?['downloadUrl']?.toString();
    if (url == null || url.isEmpty) return;
    setState(() {
      _downloadingUpdate = true;
      _updateError = null;
      _updateProgress = 0;
    });
    try {
      final outcome = await _platformTools.invokeMapMethod<String, dynamic>(
        'downloadUpdate',
        {'url': url, 'size': info?['downloadSize'], 'sha256': info?['sha256']},
      );
      if (!mounted) return;
      setState(() {
        _updateInfo = {...?info, 'cachedUpdateSize': outcome?['size']};
        _maintenanceMessage =
            'Update downloaded and verified. Android will verify the signing certificate during installation.';
      });
    } on PlatformException catch (error) {
      if (mounted) {
        setState(
          () => _updateError =
              error.message ?? 'The update could not be downloaded.',
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _downloadingUpdate = false;
          _updateProgress = null;
        });
      }
    }
  }

  Future<void> _installUpdate() async {
    try {
      final opened =
          await _platformTools.invokeMethod<bool>('installUpdate') ?? false;
      if (mounted) {
        setState(
          () => _maintenanceMessage = opened
              ? 'Android opened the verified update installer.'
              : 'Allow HTE Universe to install updates in Android settings, then return here and tap Install again.',
        );
      }
    } on PlatformException catch (error) {
      if (mounted) {
        setState(
          () => _updateError =
              error.message ?? 'The installer could not be opened.',
        );
      }
    }
  }

  Future<void> _removeDownload(Map<String, dynamic> row) async {
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Remove this download?'),
        content: Text(
          'Remove ${row['title']?.toString() ?? 'this file'} from this device? The online catalogue item is not affected.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (accepted != true) return;
    try {
      await _platformTools.invokeMethod<void>('removeDownload', {
        'id': row['id'],
      });
      await _loadDownloads();
    } on PlatformException {
      if (mounted) {
        setState(
          () => _maintenanceMessage = 'The download could not be removed.',
        );
      }
    }
  }

  Future<void> _clearDownloads() async {
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete all downloads?'),
        content: const Text(
          'This removes HTE managed downloads from this device. It does not delete your online account or catalogue.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: FilledButton.styleFrom(backgroundColor: HteColors.danger),
            child: const Text('Delete downloads'),
          ),
        ],
      ),
    );
    if (accepted != true) return;
    try {
      await _platformTools.invokeMethod<void>('clearDownloads');
      await _loadDownloads();
      if (mounted) {
        setState(
          () => _maintenanceMessage =
              'All HTE downloads were removed from this device.',
        );
      }
    } on PlatformException {
      if (mounted) {
        setState(() => _maintenanceMessage = 'Downloads could not be cleared.');
      }
    }
  }

  Future<void> _clearTemporaryCache() async {
    try {
      await _platformTools.invokeMethod<void>('clearTemporaryCache');
      if (mounted) {
        setState(
          () => _maintenanceMessage =
              'Temporary cache cleared. Update downloads and offline music were preserved.',
        );
      }
    } on PlatformException {
      if (mounted) {
        setState(
          () => _maintenanceMessage = 'Temporary cache could not be cleared.',
        );
      }
    }
  }

  String _downloadSubtitle(Map<String, dynamic> item) {
    final status = (item['status'] ?? item['mediaType'] ?? 'Download')
        .toString();
    final downloadedBytes = item['downloadedBytes'];
    return downloadedBytes is num
        ? '$status · ${_formatBytes(downloadedBytes)}'
        : status;
  }

  String _formatBytes(Object? raw) {
    final bytes = (raw as num?)?.toDouble() ?? 0;
    if (bytes < 1024) return '${bytes.round()} B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  Future<void> _openTools(String method) async {
    try {
      await _platformTools.invokeMethod<void>(method);
    } on PlatformException {
      if (mounted) {
        setState(
          () => _maintenanceMessage = 'This device action could not be opened.',
        );
      }
    }
  }

  Future<void> _clearCachedUpdate() async {
    try {
      await _platformTools.invokeMethod<void>('clearUpdateCache');
      if (mounted) {
        setState(() {
          _updateInfo = {
            ...?_updateInfo,
            'cachedUpdateSize': null,
            'partialDownloadSize': 0,
          };
          _maintenanceMessage = 'Saved update files were cleared.';
        });
      }
    } on PlatformException {
      if (mounted) {
        setState(
          () =>
              _maintenanceMessage = 'Saved update files could not be cleared.',
        );
      }
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await _channel.invokeMapMethod<String, dynamic>(
        'getSettings',
      );
      if (!mounted) return;
      setState(() {
        _values = result ?? {};
        _loading = false;
      });
    } on PlatformException {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Settings are unavailable in this build.';
      });
    } on MissingPluginException {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Settings are unavailable in this build.';
      });
    }
  }

  Future<void> _set(String key, Object value) async {
    final previous = _values[key];
    setState(() {
      _values[key] = value;
      _saving = true;
    });
    try {
      if (key == 'notificationsEnabled' && value == true) {
        final granted =
            await _channel.invokeMethod<bool>('requestNotifications') ?? false;
        if (!granted && mounted) {
          setState(() {
            _values[key] = false;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Notification permission was not granted.'),
            ),
          );
        }
      } else {
        await _channel.invokeMethod<void>('setSetting', {
          'key': key,
          'value': value,
        });
      }
    } on PlatformException {
      if (!mounted) return;
      setState(() {
        _values[key] = previous;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('This preference could not be saved.')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
        });
      }
    }
  }

  bool _bool(String key, [bool fallback = false]) =>
      _values[key] as bool? ?? fallback;
  String _string(String key, String fallback) =>
      _values[key]?.toString() ?? fallback;
  double _number(String key, double fallback) =>
      (_values[key] as num?)?.toDouble() ?? fallback;

  Widget _toggle(
    String key,
    String title,
    String detail, {
    bool fallback = false,
  }) => SwitchListTile(
    value: _bool(key, fallback),
    onChanged: _saving ? null : (value) => _set(key, value),
    title: Text(title),
    subtitle: Text(
      detail,
      style: const TextStyle(color: HteColors.secondaryText),
    ),
    activeThumbColor: HteColors.gold,
  );

  Widget _choice(
    String key,
    String title,
    String detail,
    Map<String, String> options,
    String fallback,
  ) => ListTile(
    title: Text(title),
    subtitle: Text(
      detail,
      style: const TextStyle(color: HteColors.secondaryText),
    ),
    trailing: DropdownButton<String>(
      value: options.containsKey(_string(key, fallback))
          ? _string(key, fallback)
          : fallback,
      items: options.entries
          .map((e) => DropdownMenuItem(value: e.key, child: Text(e.value)))
          .toList(),
      onChanged: _saving
          ? null
          : (value) {
              if (value != null) _set(key, value);
            },
    ),
  );

  Widget _slider(
    String key,
    String title,
    double min,
    double max,
    double fallback, {
    String suffix = '',
  }) {
    final value = _number(key, fallback).clamp(min, max);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(title)),
              Text(
                '${value.toStringAsFixed(1)}$suffix',
                style: const TextStyle(color: HteColors.gold),
              ),
            ],
          ),
          Slider(
            value: value,
            min: min,
            max: max,
            divisions: ((max - min) * 2).round(),
            activeColor: HteColors.gold,
            onChanged: _saving
                ? null
                : (next) => setState(() => _values[key] = next),
            onChangeEnd: (next) => _set(key, next),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Settings'),
      actions: [
        IconButton(
          onPressed: _load,
          tooltip: 'Reload settings',
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: _loading
        ? const Center(child: CircularProgressIndicator(color: HteColors.gold))
        : _error != null
        ? Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_error!),
                const SizedBox(height: 12),
                OutlinedButton(onPressed: _load, child: const Text('Retry')),
              ],
            ),
          )
        : ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
            children: [
              if (_saving) const LinearProgressIndicator(color: HteColors.gold),
              _section('Playback & sound', [
                _toggle(
                  'backgroundPlayback',
                  'Background playback',
                  'Keep music playing when you leave HTE.',
                  fallback: true,
                ),
                _toggle(
                  'autoplayNext',
                  'Autoplay next track',
                  'Continue through the current queue.',
                  fallback: true,
                ),
                _toggle(
                  'notificationsEnabled',
                  'Notifications',
                  'Allow HTE Universe notifications.',
                ),
                _toggle(
                  'startupSoundEnabled',
                  'Startup sound',
                  'Play the HTE intro when the app opens.',
                  fallback: true,
                ),
                _toggle(
                  'reduceMotion',
                  'Reduce motion',
                  'Limit animated interface effects.',
                ),
                _toggle(
                  'personalisedRecommendations',
                  'Personalised recommendations',
                  'Use your listening activity to tailor suggestions.',
                  fallback: true,
                ),
                _choice(
                  'streamingQuality',
                  'Audio streaming quality',
                  'Choose how HTE streams audio.',
                  const {
                    'AUTO': 'Automatic',
                    'DATA SAVER': 'Data saver',
                    'NORMAL': 'Normal',
                    'HIGH': 'High',
                  },
                  'AUTO',
                ),
                _choice(
                  'videoQuality',
                  'Video quality',
                  'Choose the preferred video resolution.',
                  const {
                    'AUTO': 'Automatic',
                    'LOW': 'Low',
                    'MEDIUM': 'Medium',
                    'HIGH': 'High',
                  },
                  'AUTO',
                ),
              ]),
              _section('Network & downloads', [
                _toggle(
                  'dataSaver',
                  'Data saver',
                  'Restrict media downloads on metered mobile connections.',
                ),
                _choice(
                  'networkPolicy',
                  'Media download network',
                  'Choose when downloads may use mobile data.',
                  const {
                    'WIFI_ONLY': 'Wi-Fi only',
                    'WIFI_AND_MOBILE': 'Wi-Fi and mobile',
                  },
                  'WIFI_AND_MOBILE',
                ),
                _choice(
                  'updateNetworkPolicy',
                  'Update download network',
                  'Choose when app updates may download.',
                  const {
                    'WIFI_ONLY': 'Wi-Fi only',
                    'WIFI_AND_MOBILE': 'Wi-Fi and mobile',
                  },
                  'WIFI_ONLY',
                ),
                const ListTile(
                  title: Text('Audio download quality'),
                  subtitle: Text(
                    'Eligible HTE downloads use the approved master quality.',
                    style: TextStyle(color: HteColors.secondaryText),
                  ),
                ),
              ]),
              _section('Offline downloads', [
                ListTile(
                  leading: const Icon(
                    Icons.download_done_outlined,
                    color: HteColors.gold,
                  ),
                  title: Text(
                    _downloads.isEmpty
                        ? 'No HTE downloads on this device'
                        : '${_downloads.length} saved or in-progress items',
                  ),
                  trailing: IconButton(
                    onPressed: _loadDownloads,
                    tooltip: 'Refresh downloads',
                    icon: const Icon(Icons.refresh),
                  ),
                ),
                if (_maintenanceMessage != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Text(
                      _maintenanceMessage!,
                      style: const TextStyle(color: HteColors.secondaryText),
                    ),
                  ),
                for (final item in _downloads.take(8))
                  ListTile(
                    dense: true,
                    leading: Icon(
                      item['status'] == 'completed'
                          ? Icons.offline_pin_outlined
                          : Icons.downloading_outlined,
                      color: HteColors.silver,
                    ),
                    title: Text(
                      (item['title'] ?? 'HTE download').toString(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      _downloadSubtitle(item),
                      style: const TextStyle(color: HteColors.secondaryText),
                    ),
                    trailing: IconButton(
                      onPressed: _saving ? null : () => _removeDownload(item),
                      tooltip: 'Remove download',
                      icon: const Icon(
                        Icons.delete_outline,
                        color: HteColors.secondaryText,
                      ),
                    ),
                  ),
                if (_downloads.length > 8)
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16),
                    child: Text(
                      'Manage the full list in Library.',
                      style: TextStyle(color: HteColors.secondaryText),
                    ),
                  ),
                if (_downloads.isNotEmpty)
                  TextButton.icon(
                    onPressed: _saving ? null : _clearDownloads,
                    icon: const Icon(Icons.delete_sweep_outlined),
                    label: const Text('Delete all downloads'),
                  ),
              ]),
              _section('App updates', [
                ListTile(
                  leading: const Icon(
                    Icons.system_update_alt_rounded,
                    color: HteColors.gold,
                  ),
                  title: Text(
                    'Installed version · ${_updateInfo?['currentVersion'] ?? 'HTE Universe'}',
                  ),
                  subtitle: Text(
                    _updateInfo == null
                        ? 'Check for the latest signed HTE release.'
                        : 'Latest published version: ${_updateInfo?['latestVersion']?.toString() ?? 'Unavailable'}',
                    style: const TextStyle(color: HteColors.secondaryText),
                  ),
                  trailing: _checkingUpdates
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: HteColors.gold,
                          ),
                        )
                      : IconButton(
                          onPressed: _checkForUpdates,
                          tooltip: 'Check for updates',
                          icon: const Icon(Icons.refresh),
                        ),
                ),
                if (_updateInfo?['updateAvailable'] == true)
                  ListTile(
                    title: const Text(
                      'A newer HTE Universe release is available.',
                    ),
                    subtitle: Text(
                      (_updateInfo?['releaseNotes'] ?? '').toString(),
                    ),
                  ),
                if (_downloadingUpdate)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    child: LinearProgressIndicator(
                      value: _updateProgress,
                      color: HteColors.gold,
                    ),
                  ),
                if (_updateError != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Text(
                      _updateError!,
                      style: const TextStyle(color: HteColors.danger),
                    ),
                  ),
                if (_updateInfo?['updateAvailable'] == true &&
                    (_updateInfo?['cachedUpdateSize'] == null))
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: FilledButton.icon(
                      onPressed: _downloadingUpdate ? null : _downloadUpdate,
                      icon: const Icon(Icons.download_rounded),
                      label: Text(
                        _downloadingUpdate
                            ? 'Downloading and verifying…'
                            : ((_updateInfo?['partialDownloadSize'] as num?)
                                          ?.toInt() ??
                                      0) >
                                  0
                            ? 'Resume update download'
                            : 'Download update',
                      ),
                    ),
                  ),
                if (_updateInfo?['cachedUpdateSize'] != null) ...[
                  ListTile(
                    title: const Text('Verified installer ready'),
                    subtitle: Text(
                      _formatBytes(_updateInfo?['cachedUpdateSize']),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: FilledButton.icon(
                      onPressed: _installUpdate,
                      icon: const Icon(Icons.install_mobile_rounded),
                      label: const Text('Install update'),
                    ),
                  ),
                  TextButton(
                    onPressed: _clearCachedUpdate,
                    child: const Text('Clear saved update'),
                  ),
                ],
                if (_maintenanceMessage != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Text(
                      _maintenanceMessage!,
                      style: const TextStyle(color: HteColors.secondaryText),
                    ),
                  ),
              ]),
              _section('Device and storage', [
                ListTile(
                  leading: const Icon(
                    Icons.cleaning_services_outlined,
                    color: HteColors.gold,
                  ),
                  title: const Text('Clear temporary cache'),
                  subtitle: const Text(
                    'Keeps offline music and saved update installers.',
                    style: TextStyle(color: HteColors.secondaryText),
                  ),
                  trailing: IconButton(
                    onPressed: _clearTemporaryCache,
                    tooltip: 'Clear temporary cache',
                    icon: const Icon(Icons.delete_outline),
                  ),
                ),
                ListTile(
                  leading: const Icon(
                    Icons.health_and_safety_outlined,
                    color: HteColors.gold,
                  ),
                  title: const Text('Run device diagnostics'),
                  subtitle: const Text(
                    'Check installation, network, storage and media support.',
                    style: TextStyle(color: HteColors.secondaryText),
                  ),
                  onTap: () => _openTools('runDiagnostics'),
                ),
                ListTile(
                  leading: const Icon(
                    Icons.settings_applications_outlined,
                    color: HteColors.gold,
                  ),
                  title: const Text('Open Android app storage settings'),
                  subtitle: const Text(
                    'Android manages full app-data resets.',
                    style: TextStyle(color: HteColors.secondaryText),
                  ),
                  onTap: () => _openTools('openAppStorageSettings'),
                ),
              ]),
              _section('HTE Sonic', [
                _toggle(
                  'sonicEngineEnabled',
                  'Enable Sonic audio effects',
                  'Apply effects when the Media3 playback service next starts.',
                ),
                _slider(
                  'sonicBassBoostDb',
                  'Bass enhancement',
                  -6,
                  9,
                  0,
                  suffix: ' dB',
                ),
                _slider(
                  'sonicStereoWidth',
                  'Stereo width',
                  0,
                  1.5,
                  1,
                  suffix: '×',
                ),
                _slider(
                  'sonicCompressorAmount',
                  'Compressor',
                  0,
                  1,
                  0,
                  suffix: '%',
                ),
                _toggle(
                  'equalizerEnabled',
                  'Enable equalizer',
                  'Apply the selected ten-band sound profile.',
                ),
                _choice(
                  'equalizerPreset',
                  'Sound profile',
                  'Choose a saved equalizer curve.',
                  const {
                    'FLAT': 'Flat',
                    'BASS': 'Bass',
                    'VOCAL': 'Vocal',
                    'STUDIO': 'Studio',
                    'AFROBEAT': 'Afrobeat',
                    'DANCEHALL': 'Dancehall',
                    'DRILL': 'Drill',
                    'GOSPEL': 'Gospel',
                  },
                  'FLAT',
                ),
                ...List<Widget>.generate(_eqLabels.length, (i) {
                  final bands =
                      (_values['equalizerBands'] as List?)
                          ?.map((x) => (x as num).toInt())
                          .toList() ??
                      List<int>.filled(10, 0);
                  final bandValue = bands.length == 10 ? bands[i] : 0;
                  return ListTile(
                    dense: true,
                    title: Text(_eqLabels[i]),
                    subtitle: Slider(
                      value: bandValue.toDouble(),
                      min: -12,
                      max: 12,
                      divisions: 24,
                      activeColor: HteColors.gold,
                      onChanged: _saving
                          ? null
                          : (value) {
                              final next = [...bands];
                              next[i] = value.round();
                              setState(() => _values['equalizerBands'] = next);
                            },
                      onChangeEnd: (value) {
                        final next = [...bands];
                        next[i] = value.round();
                        _set('equalizerBands', next);
                      },
                    ),
                    trailing: Text('$bandValue dB'),
                  );
                }),
              ]),
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Preferences are stored locally on this device. Some audio effects depend on the capabilities of your phone.',
                  style: TextStyle(color: HteColors.secondaryText),
                ),
              ),
            ],
          ),
  );

  Widget _section(String title, List<Widget> children) => Card(
    color: HteColors.surface,
    margin: const EdgeInsets.symmetric(vertical: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 6),
          child: Text(
            title,
            style: const TextStyle(
              color: HteColors.gold,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        ...children,
      ],
    ),
  );
}
