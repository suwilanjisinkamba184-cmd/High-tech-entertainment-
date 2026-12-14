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
  static const List<String> _eqLabels = ['31 Hz', '62 Hz', '125 Hz', '250 Hz', '500 Hz', '1 kHz', '2 kHz', '4 kHz', '8 kHz', '16 kHz'];
  Map<String, dynamic> _values = {};
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final result = await _channel.invokeMapMethod<String, dynamic>('getSettings');
      if (!mounted) return;
      setState(() { _values = result ?? {}; _loading = false; });
    } on PlatformException {
      if (!mounted) return;
      setState(() { _loading = false; _error = 'Settings are unavailable in this build.'; });
    } on MissingPluginException {
      if (!mounted) return;
      setState(() { _loading = false; _error = 'Settings are unavailable in this build.'; });
    }
  }

  Future<void> _set(String key, Object value) async {
    final previous = _values[key];
    setState(() { _values[key] = value; _saving = true; });
    try {
      if (key == 'notificationsEnabled' && value == true) {
        final granted = await _channel.invokeMethod<bool>('requestNotifications') ?? false;
        if (!granted && mounted) {
          setState(() { _values[key] = false; });
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Notification permission was not granted.')));
        }
      } else {
        await _channel.invokeMethod<void>('setSetting', {'key': key, 'value': value});
      }
    } on PlatformException {
      if (!mounted) return;
      setState(() { _values[key] = previous; });
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('This preference could not be saved.')));
    } finally {
      if (mounted) setState(() { _saving = false; });
    }
  }

  bool _bool(String key, [bool fallback = false]) => _values[key] as bool? ?? fallback;
  String _string(String key, String fallback) => _values[key]?.toString() ?? fallback;
  double _number(String key, double fallback) => (_values[key] as num?)?.toDouble() ?? fallback;

  Widget _toggle(String key, String title, String detail, {bool fallback = false}) => SwitchListTile(
    value: _bool(key, fallback),
    onChanged: _saving ? null : (value) => _set(key, value),
    title: Text(title),
    subtitle: Text(detail, style: const TextStyle(color: HteColors.secondaryText)),
    activeThumbColor: HteColors.gold,
  );

  Widget _choice(String key, String title, String detail, Map<String, String> options, String fallback) => ListTile(
    title: Text(title),
    subtitle: Text(detail, style: const TextStyle(color: HteColors.secondaryText)),
    trailing: DropdownButton<String>(
      value: options.containsKey(_string(key, fallback)) ? _string(key, fallback) : fallback,
      items: options.entries.map((e) => DropdownMenuItem(value: e.key, child: Text(e.value))).toList(),
      onChanged: _saving ? null : (value) { if (value != null) _set(key, value); },
    ),
  );

  Widget _slider(String key, String title, double min, double max, double fallback, {String suffix = ''}) {
    final value = _number(key, fallback).clamp(min, max);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [Expanded(child: Text(title)), Text('${value.toStringAsFixed(1)}$suffix', style: const TextStyle(color: HteColors.gold))]),
        Slider(value: value, min: min, max: max, divisions: ((max - min) * 2).round(), activeColor: HteColors.gold,
          onChanged: _saving ? null : (next) => setState(() => _values[key] = next),
          onChangeEnd: (next) => _set(key, next)),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Settings'), actions: [IconButton(onPressed: _load, tooltip: 'Reload settings', icon: const Icon(Icons.refresh))]),
    body: _loading
      ? const Center(child: CircularProgressIndicator(color: HteColors.gold))
      : _error != null
        ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [Text(_error!), const SizedBox(height: 12), OutlinedButton(onPressed: _load, child: const Text('Retry'))]))
        : ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 28), children: [
          if (_saving) const LinearProgressIndicator(color: HteColors.gold),
          _section('Playback & sound', [
            _toggle('backgroundPlayback', 'Background playback', 'Keep music playing when you leave HTE.', fallback: true),
            _toggle('autoplayNext', 'Autoplay next track', 'Continue through the current queue.', fallback: true),
            _toggle('notificationsEnabled', 'Notifications', 'Allow HTE Universe notifications.'),
            _toggle('startupSoundEnabled', 'Startup sound', 'Play the HTE intro when the app opens.', fallback: true),
            _toggle('reduceMotion', 'Reduce motion', 'Limit animated interface effects.'),
            _toggle('personalisedRecommendations', 'Personalised recommendations', 'Use your listening activity to tailor suggestions.', fallback: true),
            _choice('streamingQuality', 'Audio streaming quality', 'Choose how HTE streams audio.', const {'AUTO':'Automatic','DATA SAVER':'Data saver','NORMAL':'Normal','HIGH':'High'}, 'AUTO'),
            _choice('videoQuality', 'Video quality', 'Choose the preferred video resolution.', const {'AUTO':'Automatic','LOW':'Low','MEDIUM':'Medium','HIGH':'High'}, 'AUTO'),
          ]),
          _section('Network & downloads', [
            _toggle('dataSaver', 'Data saver', 'Restrict media downloads on metered mobile connections.'),
            _choice('networkPolicy', 'Media download network', 'Choose when downloads may use mobile data.', const {'WIFI_ONLY':'Wi-Fi only','WIFI_AND_MOBILE':'Wi-Fi and mobile'}, 'WIFI_AND_MOBILE'),
            _choice('updateNetworkPolicy', 'Update download network', 'Choose when app updates may download.', const {'WIFI_ONLY':'Wi-Fi only','WIFI_AND_MOBILE':'Wi-Fi and mobile'}, 'WIFI_ONLY'),
            const ListTile(title: Text('Audio download quality'), subtitle: Text('Eligible HTE downloads use the approved master quality.', style: TextStyle(color: HteColors.secondaryText))),
          ]),
          _section('HTE Sonic', [
            _toggle('sonicEngineEnabled', 'Enable Sonic audio effects', 'Apply effects when the Media3 playback service next starts.'),
            _slider('sonicBassBoostDb', 'Bass enhancement', -6, 9, 0, suffix: ' dB'),
            _slider('sonicStereoWidth', 'Stereo width', 0, 1.5, 1, suffix: '×'),
            _slider('sonicCompressorAmount', 'Compressor', 0, 1, 0, suffix: '%'),
            _toggle('equalizerEnabled', 'Enable equalizer', 'Apply the selected ten-band sound profile.'),
            _choice('equalizerPreset', 'Sound profile', 'Choose a saved equalizer curve.', const {'FLAT':'Flat','BASS':'Bass','VOCAL':'Vocal','STUDIO':'Studio','AFROBEAT':'Afrobeat','DANCEHALL':'Dancehall','DRILL':'Drill','GOSPEL':'Gospel'}, 'FLAT'),
            ...List<Widget>.generate(_eqLabels.length, (i) {
              final bands = (_values['equalizerBands'] as List?)?.map((x) => (x as num).toInt()).toList() ?? List<int>.filled(10, 0);
              final bandValue = bands.length == 10 ? bands[i] : 0;
              return ListTile(
                dense: true,
                title: Text(_eqLabels[i]),
                subtitle: Slider(value: bandValue.toDouble(), min: -12, max: 12, divisions: 24, activeColor: HteColors.gold,
                  onChanged: _saving ? null : (value) { final next = [...bands]; next[i] = value.round(); setState(() => _values['equalizerBands'] = next); },
                  onChangeEnd: (value) { final next = [...bands]; next[i] = value.round(); _set('equalizerBands', next); }),
                trailing: Text('$bandValue dB'),
              );
            }),
          ]),
          const Padding(padding: EdgeInsets.all(16), child: Text('Preferences are stored locally on this device. Some audio effects depend on the capabilities of your phone.', style: TextStyle(color: HteColors.secondaryText))),
        ]),
  );

  Widget _section(String title, List<Widget> children) => Card(
    color: HteColors.surface,
    margin: const EdgeInsets.symmetric(vertical: 8),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(padding: const EdgeInsets.fromLTRB(16, 18, 16, 6), child: Text(title, style: const TextStyle(color: HteColors.gold, fontWeight: FontWeight.bold))),
      ...children,
    ]),
  );
}
