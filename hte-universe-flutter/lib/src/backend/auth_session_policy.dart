/// True when a saved native account should be imported before Flutter refreshes.
bool shouldImportNativeAuthSession({
  required bool hasNativeSession,
  required String? nativeUserId,
  required String? flutterUserId,
}) {
  if (!hasNativeSession) return false;
  return flutterUserId == null ||
      nativeUserId == null ||
      nativeUserId != flutterUserId;
}

/// Rejects delayed auth events after a newer account or sign-out has become current.
bool isCurrentFlutterAuthEvent({
  required bool signedOut,
  required String? eventUserId,
  required String? currentUserId,
}) {
  if (signedOut) return currentUserId == null;
  return eventUserId != null && eventUserId == currentUserId;
}
