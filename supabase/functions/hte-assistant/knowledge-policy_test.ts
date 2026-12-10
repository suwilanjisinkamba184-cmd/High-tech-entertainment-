import {
  allRetrievedFilesAreApproved,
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
