import 'media_url_policy.dart';

/// Keeps a supplied CDN poster and YouTube fallbacks as separate candidates.
/// Only exact URL duplicates are removed; equal file names on different hosts
/// are not equivalent and must not suppress a YouTube fallback.
List<String> htePosterCandidates({
  required String? suppliedThumbnailUrl,
  required String videoUrl,
}) {
  final candidates = <String>[];
  final seenUrls = <String>{};
  final supplied = HteMediaUrlPolicy.parseSecureUri(suppliedThumbnailUrl);
  if (supplied != null &&
      RegExp(
        r'\.(jpg|jpeg|png|webp)$',
        caseSensitive: false,
      ).hasMatch(supplied.path)) {
    final url = supplied.toString();
    if (seenUrls.add(url)) candidates.add(url);
  }
  for (final uri in HteMediaUrlPolicy.youtubeThumbnailCandidates(videoUrl)) {
    final url = uri.toString();
    if (seenUrls.add(url)) candidates.add(url);
  }
  return candidates.toList(growable: false);
}
