import 'package:flutter/services.dart';

/// Typed Dart boundary for the app-private on-device HTE speech engine.
class HteVoiceAssistantPort {
  static const MethodChannel _methods = MethodChannel('hte.universe/voice');
  static const EventChannel _events = EventChannel('hte.universe/voice-events');

  Stream<Map<String, dynamic>> get events => _events
      .receiveBroadcastStream()
      .where((event) => event is Map)
      .map((event) => Map<String, dynamic>.from(event as Map));

  Future<Map<String, dynamic>> getVoiceOptions() async {
    final value = await _methods.invokeMapMethod<String, dynamic>(
      'getVoiceOptions',
    );
    return value ?? const <String, dynamic>{};
  }

  Future<bool> modelsReady(String voiceId) async =>
      await _methods.invokeMethod<bool>('modelsReady', {'voiceId': voiceId}) ??
      false;

  Future<void> saveVoice(String voiceId) =>
      _methods.invokeMethod<void>('saveVoice', {'voiceId': voiceId});

  Future<bool> requestMicrophonePermission() async =>
      await _methods.invokeMethod<bool>('requestMicrophonePermission') ?? false;

  Future<void> installModels(String voiceId) =>
      _methods.invokeMethod<void>('installModels', {'voiceId': voiceId});

  Future<void> startListening(String voiceId) =>
      _methods.invokeMethod<void>('startListening', {'voiceId': voiceId});

  Future<void> speak(String text) =>
      _methods.invokeMethod<void>('speak', {'text': text});

  Future<void> stopSpeaking() => _methods.invokeMethod<void>('stopSpeaking');

  Future<void> stopListening() => _methods.invokeMethod<void>('stopListening');
}
