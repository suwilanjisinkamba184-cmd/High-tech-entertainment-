/// Founder Studio is restricted to the one active owner role.
///
/// The result is accepted only when the account that requested the role check
/// is still the authenticated account when the response arrives.
bool hasFounderStudioAccess({
  required String? requestedUserId,
  required String? currentUserId,
  required String? role,
}) {
  if (requestedUserId == null ||
      requestedUserId.isEmpty ||
      requestedUserId != currentUserId) {
    return false;
  }
  return role?.trim().toLowerCase() == 'owner';
}
