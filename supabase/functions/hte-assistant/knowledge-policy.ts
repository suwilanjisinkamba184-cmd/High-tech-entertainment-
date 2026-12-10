export type RetrievedFile = Record<string, unknown>;

export function parseAllowedFileIds(value: string | undefined): Set<string> {
  return new Set(
    (value ?? "").split(",").map((id) => id.trim()).filter(Boolean),
  );
}

export function allRetrievedFilesAreApproved(
  results: RetrievedFile[],
  allowedFileIds: Set<string>,
): boolean {
  if (results.length === 0 || allowedFileIds.size === 0) return false;
  return results.every((result) =>
    typeof result.file_id === "string" && allowedFileIds.has(result.file_id)
  );
}
