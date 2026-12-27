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

export function createUserRateLimiter(maxRequests: number, windowMs: number) {
  const buckets = new Map<string, { count: number; resetAt: number }>();
  return (userId: string, now = Date.now()): boolean => {
    if (!userId || maxRequests < 1 || windowMs < 1) return false;
    let bucket = buckets.get(userId);
    if (!bucket || now >= bucket.resetAt) {
      bucket = { count: 0, resetAt: now + windowMs };
      buckets.set(userId, bucket);
    }
    if (bucket.count >= maxRequests) return false;
    bucket.count += 1;
    if (buckets.size > 2_000) {
      for (const [id, value] of buckets) {
        if (now >= value.resetAt) buckets.delete(id);
      }
    }
    return true;
  };
};


export function hasAssistantRuntimeConfig(config: {
  openAiKey: string;
  vectorStoreId: string;
  allowedFileIds: ReadonlySet<string>;
  model: string;
}): boolean {
  return Boolean(
    config.openAiKey.trim() &&
    config.vectorStoreId.trim() &&
    config.allowedFileIds.size > 0 &&
    config.model.trim()
  );
}
