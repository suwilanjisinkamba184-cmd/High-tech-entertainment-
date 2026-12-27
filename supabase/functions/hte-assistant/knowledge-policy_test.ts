import {
  allRetrievedFilesAreApproved,
  createUserRateLimiter,
  hasAssistantRuntimeConfig,
  parseAllowedFileIds,
} from "./knowledge-policy.ts";

Deno.test("parses a comma-separated allowlist and trims whitespace", () => {
  const ids = parseAllowedFileIds(" file_A,\nfile_B ,, file_C ");
  if (ids.size !== 3 || !ids.has("file_A") || !ids.has("file_B") || !ids.has("file_C")) {
    throw new Error("Expected three normalized file IDs.");
  }
});

Deno.test("empty allowlist fails closed", () => {
  if (allRetrievedFilesAreApproved([{ file_id: "file_A" }], new Set())) {
    throw new Error("An empty allowlist must never approve retrieval.");
  }
});

Deno.test("empty retrieval fails closed", () => {
  if (allRetrievedFilesAreApproved([], new Set(["file_A"]))) {
    throw new Error("An empty retrieval must never approve an answer.");
  }
});

Deno.test("approves only when every retrieved file is allowlisted", () => {
  const allowed = new Set(["file_A", "file_B"]);
  if (!allRetrievedFilesAreApproved([{ file_id: "file_A" }, { file_id: "file_B" }], allowed)) {
    throw new Error("Expected fully approved retrieval to pass.");
  }
});

Deno.test("rejects unknown, missing, and mixed file IDs", () => {
  const allowed = new Set(["file_A"]);
  const cases = [
    [{ file_id: "file_B" }],
    [{ filename: "missing-id.txt" }],
    [{ file_id: "file_A" }, { file_id: "file_B" }],
  ];
  for (const results of cases) {
    if (allRetrievedFilesAreApproved(results, allowed)) {
      throw new Error("Unapproved retrieval must be rejected.");
    }
  }
});

Deno.test("rate-limits each authenticated user independently", () => {
  const allow = createUserRateLimiter(2, 60_000);
  if (!allow("user_A", 1_000) || !allow("user_A", 1_001)) {
    throw new Error("The first two requests should pass.");
  }
  if (allow("user_A", 1_002)) {
    throw new Error("The third request in the window should be rejected.");
  }
  if (!allow("user_B", 1_002)) {
    throw new Error("A different user should have an independent bucket.");
  }
  if (!allow("user_A", 61_000)) {
    throw new Error("The user bucket should reset after its window.");
  }
});


Deno.test("requires an explicit model and every approved knowledge credential", () => {
  const base = {
    openAiKey: "test-key",
    vectorStoreId: "vs_test",
    allowedFileIds: new Set(["file_A"]),
  };
  if (hasAssistantRuntimeConfig({ ...base, model: "" })) {
    throw new Error("An implicit model must never activate paid API usage.");
  }
  if (hasAssistantRuntimeConfig({ ...base, vectorStoreId: "", model: "test-model" })) {
    throw new Error("A vector store is required.");
  }
  if (hasAssistantRuntimeConfig({ ...base, allowedFileIds: new Set(), model: "test-model" })) {
    throw new Error("An approved file allowlist is required.");
  }
  if (!hasAssistantRuntimeConfig({ ...base, model: "explicit-test-model" })) {
    throw new Error("Complete explicit configuration should be accepted.");
  }
});
