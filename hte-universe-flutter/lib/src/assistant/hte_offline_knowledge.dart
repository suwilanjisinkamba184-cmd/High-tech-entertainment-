/// Small, deterministic HTE knowledge set available without a network or AI API.
/// Keep answers limited to stable, approved HTE product information.
class HteOfflineKnowledge {
  HteOfflineKnowledge._();

  static String? answerFor(String rawCommand) {
    final query = rawCommand
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (query.isEmpty) return null;

    if (query == 'help' ||
        query == 'commands' ||
        query == 'what can you do' ||
        query == 'what can hte assistant do') {
      return 'I can pause, resume, stop, skip or replay music; play a published HTE track or video; and open Home, Discover, Videos, Library or Account. I can also answer a small set of HTE questions stored on this device.';
    }
    if (query.contains('what is hte') ||
        query.contains('what is hte universe') ||
        query.contains('tell me about hte') ||
        query == 'about hte') {
      return 'HTE Universe is the public-facing platform for High-Tech Entertainment. It brings together music, beats, production, artist promotion, videos and bookings.';
    }
    if (query.contains('find music') ||
        query.contains('browse music') ||
        query == 'where is music' ||
        query == 'how do i find songs') {
      return 'Open Discover to browse published music. You can also say “play music” or “play” followed by a track or artist name.';
    }
    if (query.contains('find video') ||
        query.contains('browse video') ||
        query == 'where are videos' ||
        query == 'how do i watch videos') {
      return 'Open Videos to browse published HTE videos. You can also say “play video” followed by a title or artist name.';
    }
    if (query.contains('offline') ||
        query.contains('internet') ||
        query.contains('privacy') ||
        query.contains('microphone')) {
      return 'HTE voice recognition and speech output run on this device after the offline models are installed. The microphone is used only after you start an assistant session. This free assistant mode does not send prompts to a paid AI API. Published catalogue content may still require an internet connection.';
    }
    if (query.contains('install') && query.contains('voice')) {
      return 'Open HTE Assistant settings and choose Install offline voice models. The model download is a one-time setup. Wi-Fi is recommended to avoid mobile-data charges.';
    }
    return null;
  }
}
