import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'hte_voice_assistant_port.dart';

/// A spoken answer plus the approved HTE documents that support it.
class HteAssistantReply {
  const HteAssistantReply({required this.text, this.sources = const []});

  final String text;
  final List<String> sources;

  factory HteAssistantReply.fromPayload(Object? payload) {
    if (payload is Map) {
      final answer = payload['answer'];
      final error = payload['error'];
      final rawSources = payload['sources'];
      final sources = rawSources is List
          ? rawSources
                .whereType<String>()
                .map((source) => source.trim())
                .where((source) => source.isNotEmpty)
                .toList(growable: false)
          : const <String>[];
      if (answer is String && answer.trim().isNotEmpty) {
        return HteAssistantReply(text: answer.trim(), sources: sources);
      }
      if (error is String && error.trim().isNotEmpty) {
        return HteAssistantReply(text: error.trim());
      }
    }
    if (payload is String && payload.trim().isNotEmpty) {
      return HteAssistantReply(text: payload.trim());
    }
    return const HteAssistantReply(
      text:
          'The approved HTE knowledge sources do not contain an answer to that question.',
    );
  }
}

/// Flutter-owned assistant experience using local Sherpa-ONNX ASR and Kokoro/Piper TTS.
class HteAssistantPage extends StatefulWidget {
  const HteAssistantPage({required this.onCommand, super.key});

  final Future<HteAssistantReply> Function(String command) onCommand;

  @override
  State<HteAssistantPage> createState() => _HteAssistantPageState();
}

class _HteAssistantPageState extends State<HteAssistantPage> {
  final HteVoiceAssistantPort _voice = HteVoiceAssistantPort();
  StreamSubscription<Map<String, dynamic>>? _subscription;
  List<Map<String, dynamic>> _voices = const [];
  String _voiceId = '';
  String _status = 'Preparing HTE AI…';
  String _progress = '';
  String _transcript = '';
  String _response = '';
  List<String> _sources = const [];
  String? _error;
  bool _lowRam = false;
  bool _modelsReady = false;
  bool _loading = true;
  bool _installing = false;
  bool _starting = false;
  bool _listening = false;
  bool _speaking = false;

  @override
  void initState() {
    super.initState();
    _subscription = _voice.events.listen(
      _handleEvent,
      onError: (Object error) {
        if (mounted) {
          setState(() => _error = 'HTE AI voice events are unavailable.');
        }
      },
    );
    _loadVoiceOptions();
  }

  Future<void> _loadVoiceOptions() async {
    try {
      final options = await _voice.getVoiceOptions();
      final voices = (options['voices'] as List? ?? const [])
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList(growable: false);
      final recommended = options['recommendedVoiceId'] as String? ?? '';
      final selected = options['selectedVoiceId'] as String? ?? recommended;
      final voiceId = voices.any((voice) => voice['id'] == selected)
          ? selected
          : recommended;
      final ready = voiceId.isNotEmpty && await _voice.modelsReady(voiceId);
      if (!mounted) return;
      setState(() {
        _voices = voices;
        _voiceId = voiceId;
        _lowRam = options['lowRamDevice'] == true;
        _modelsReady = ready;
        _status = ready
            ? 'Offline voice models ready'
            : 'Install the offline voice models to begin';
        _loading = false;
      });
    } on PlatformException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message ?? 'HTE AI could not load its voice settings.';
        _loading = false;
      });
    }
  }

  void _handleEvent(Map<String, dynamic> event) {
    if (!mounted) return;
    final type = event['type'] as String? ?? '';
    final message = event['message'] as String? ?? '';
    switch (type) {
      case 'progress':
        setState(() => _progress = message);
        break;
      case 'status':
        setState(() => _status = message);
        break;
      case 'wake':
        setState(
          () => _status = 'HTE AI is awake — listening for your request',
        );
        break;
      case 'command':
        unawaited(_processCommand(message));
        break;
      case 'error':
        setState(() {
          _error = message;
          _status = 'Voice assistant error';
          _listening = false;
          _starting = false;
        });
        break;
    }
  }

  Future<void> _selectVoice(String? value) async {
    if (value == null || value == _voiceId || _listening || _installing) return;
    try {
      await _voice.saveVoice(value);
      final ready = await _voice.modelsReady(value);
      if (!mounted) return;
      setState(() {
        _voiceId = value;
        _modelsReady = ready;
        _progress = '';
        _error = null;
        _status = ready
            ? 'Offline voice models ready'
            : 'Install the selected voice models';
      });
    } on PlatformException catch (error) {
      if (mounted) {
        setState(
          () => _error = error.message ?? 'The voice could not be selected.',
        );
      }
    }
  }

  Future<void> _installModels() async {
    if (_voiceId.isEmpty || _installing) return;
    setState(() {
      _installing = true;
      _progress = 'Preparing secure offline voice installation…';
      _error = null;
    });
    try {
      await _voice.installModels(_voiceId);
      final ready = await _voice.modelsReady(_voiceId);
      if (!mounted) return;
      setState(() {
        _modelsReady = ready;
        _status = ready
            ? 'Offline voice models ready'
            : 'Voice model verification did not complete';
        if (!ready) {
          _error =
              'The downloaded voice files did not pass the final integrity check.';
        }
      });
    } on PlatformException catch (error) {
      if (mounted) {
        setState(
          () => _error =
              error.message ?? 'Offline voice models could not be installed.',
        );
      }
    } finally {
      if (mounted) setState(() => _installing = false);
    }
  }

  Future<void> _startListening() async {
    if (!_modelsReady || _starting || _listening) return;
    setState(() {
      _starting = true;
      _error = null;
      _status = 'Requesting microphone access…';
    });
    try {
      final granted = await _voice.requestMicrophonePermission();
      if (!granted) {
        throw PlatformException(
          code: 'microphone_permission_denied',
          message:
              'Microphone permission is required. Allow it in Android app settings, then try again.',
        );
      }
      await _voice.startListening(_voiceId);
      if (!mounted) return;
      setState(() {
        _listening = true;
        _status = 'Listening locally — say Hey HTE';
      });
      await _speak('HTE AI is ready. Say Hey HTE, then tell me what you need.');
    } on PlatformException catch (error) {
      if (mounted) {
        setState(() {
          _error = error.message ?? 'HTE AI could not start.';
          _status = 'Standby';
          _listening = false;
        });
      }
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  Future<void> _processCommand(String command) async {
    if (!mounted || command.trim().isEmpty) return;
    setState(() {
      _transcript = command;
      _status = 'Processing your request';
      _sources = const [];
      _error = null;
    });
    try {
      final reply = await widget.onCommand(command);
      if (!mounted) return;
      setState(() {
        _response = reply.text;
        _sources = reply.sources;
        _status = _listening
            ? 'Listening locally — say Hey HTE'
            : 'HTE AI is on standby';
      });
      if (_listening) await _speak(reply.text);
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = 'HTE AI could not complete that request: $error',
        );
      }
    }
  }

  Future<void> _speak(String text) async {
    if (!mounted || text.trim().isEmpty) return;
    setState(() => _speaking = true);
    try {
      await _voice.speak(text);
    } finally {
      if (mounted) setState(() => _speaking = false);
    }
  }

  Future<void> _stopSpeaking() async {
    try {
      await _voice.stopSpeaking();
    } on PlatformException catch (error) {
      if (mounted) {
        setState(
          () => _error = error.message ?? 'HTE AI speech could not be stopped.',
        );
      }
    }
    if (mounted) {
      setState(() {
        _speaking = false;
        _status = _listening
            ? 'Listening locally — say Hey HTE'
            : 'HTE AI is on standby';
      });
    }
  }

  Future<void> _stopListening() async {
    try {
      await _voice.stopListening();
    } on PlatformException {
      // The engine may already have stopped after a permission or capture error.
    }
    if (mounted) {
      setState(() {
        _listening = false;
        _starting = false;
        _speaking = false;
        _status = 'HTE AI is on standby';
      });
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    unawaited(_voice.stopSpeaking());
    if (_listening || _starting) unawaited(_voice.stopListening());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Map<String, dynamic>? selectedVoice;
    for (final voice in _voices) {
      if (voice['id'] == _voiceId) {
        selectedVoice = voice;
        break;
      }
    }
    final selectedVoiceDescription = selectedVoice?['description'] as String?;
    return Scaffold(
      backgroundColor: const Color(0xFF080A0D),
      appBar: AppBar(
        backgroundColor: const Color(0xFF080A0D),
        foregroundColor: Colors.white,
        title: const Text('HTE AI Voice Assistant'),
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFFC5A45A)),
            )
          : SafeArea(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFF151A20),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: const Color(0x66C5A45A)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(
                              Icons.graphic_eq_rounded,
                              color: Color(0xFFC5A45A),
                              size: 28,
                            ),
                            SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'LOCAL VOICE CORE',
                                style: TextStyle(
                                  color: Color(0xFFC5A45A),
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1.5,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _status,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 7),
                        Text(
                          'Wake phrase detection, speech recognition and voice output run on this device. The microphone is active only during an assistant session. Questions are answered from the HTE offline knowledge pack. No paid AI API is used.',
                          style: TextStyle(
                            color: Colors.grey.shade400,
                            fontSize: 12,
                            height: 1.45,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'ASSISTANT VOICE',
                    style: TextStyle(
                      color: Color(0xFFC5A45A),
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    initialValue: _voiceId.isEmpty ? null : _voiceId,
                    dropdownColor: const Color(0xFF151A20),
                    decoration: const InputDecoration(
                      filled: true,
                      fillColor: Color(0xFF151A20),
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      for (final voice in _voices)
                        DropdownMenuItem<String>(
                          value: voice['id'] as String,
                          enabled: !_lowRam || voice['lowMemory'] == true,
                          child: Text(
                            voice['label'] as String? ?? voice['id'] as String,
                          ),
                        ),
                    ],
                    onChanged: _listening || _installing ? null : _selectVoice,
                  ),
                  if (selectedVoiceDescription != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 7),
                      child: Text(
                        selectedVoiceDescription,
                        style: TextStyle(
                          color: Colors.grey.shade400,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  const SizedBox(height: 18),
                  if (!_modelsReady) ...[
                    Text(
                      _lowRam
                          ? 'Install the lightweight offline speech and Piper voice models. Allow approximately 160 MB of free storage.'
                          : 'Install the offline speech-recognition and selected voice models once. Allow approximately 450 MB of free storage for the full voice pack.',
                      style: TextStyle(
                        color: Colors.grey.shade400,
                        fontSize: 12,
                      ),
                    ),
                    if (_progress.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 9),
                        child: Text(
                          _progress,
                          style: const TextStyle(
                            color: Color(0xFFC5A45A),
                            fontSize: 11,
                          ),
                        ),
                      ),
                    if (_installing)
                      const Padding(
                        padding: EdgeInsets.only(top: 10),
                        child: LinearProgressIndicator(
                          color: Color(0xFFC5A45A),
                          backgroundColor: Color(0xFF30343A),
                        ),
                      ),
                    const SizedBox(height: 10),
                    FilledButton.icon(
                      onPressed: _installing ? null : _installModels,
                      icon: const Icon(Icons.download_rounded),
                      label: Text(
                        _installing
                            ? 'Installing voice models…'
                            : 'Install offline voice models',
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFC5A45A),
                        foregroundColor: Colors.black,
                      ),
                    ),
                  ] else ...[
                    FilledButton.icon(
                      onPressed: _starting
                          ? null
                          : (_listening ? _stopListening : _startListening),
                      icon: Icon(
                        _listening ? Icons.stop_rounded : Icons.mic_rounded,
                      ),
                      label: Text(
                        _starting
                            ? 'Starting…'
                            : (_listening
                                  ? 'Stop listening'
                                  : 'Start listening'),
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: _listening
                            ? const Color(0xFF8E3434)
                            : const Color(0xFFC5A45A),
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(50),
                      ),
                    ),
                    if (_speaking) ...[
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        onPressed: _stopSpeaking,
                        icon: const Icon(Icons.stop_circle_outlined),
                        label: const Text('Stop speaking'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: const BorderSide(color: Color(0xFFC5A45A)),
                          minimumSize: const Size.fromHeight(48),
                        ),
                      ),
                    ],
                  ],
                  if (_transcript.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    const Text(
                      'YOU SAID',
                      style: TextStyle(
                        color: Color(0xFFC5A45A),
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.1,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _transcript,
                      style: const TextStyle(color: Colors.white),
                    ),
                  ],
                  if (_response.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    const Text(
                      'HTE AI RESPONSE',
                      style: TextStyle(
                        color: Color(0xFFC5A45A),
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.1,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _response,
                      style: const TextStyle(color: Colors.white, height: 1.4),
                    ),
                    if (_sources.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      const Text(
                        'HTE SOURCES',
                        style: TextStyle(
                          color: Color(0xFFBFC3C7),
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1,
                          fontSize: 11,
                        ),
                      ),
                      const SizedBox(height: 5),
                      ..._sources.map(
                        (source) => Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Text(
                            source,
                            style: const TextStyle(
                              color: Color(0xFFBFC3C7),
                              fontSize: 12,
                              height: 1.3,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 16),
                    Text(
                      _error!,
                      style: const TextStyle(
                        color: Color(0xFFFFA0A0),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ],
              ),
            ),
    );
  }
}
