/// Formats player time without dropping the hour component on long tracks.
String formatHtePlayerTime(Duration value) {
  final totalSeconds = value.inSeconds < 0 ? 0 : value.inSeconds;
  final hours = totalSeconds ~/ 3600;
  final minutes = (totalSeconds ~/ 60) % 60;
  final seconds = totalSeconds % 60;
  final secondsText = seconds.toString().padLeft(2, '0');

  if (hours > 0) {
    return '$hours:${minutes.toString().padLeft(2, '0')}:$secondsText';
  }
  return '${totalSeconds ~/ 60}:$secondsText';
}
