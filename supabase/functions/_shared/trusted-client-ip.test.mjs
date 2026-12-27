import test from "node:test";
import assert from "node:assert/strict";
import { normalizeTrustedClientIp } from "./trusted-client-ip.mjs";

test("normalizes a valid IPv4 address", () => {
  assert.equal(normalizeTrustedClientIp("203.0.113.7"), "203.0.113.7");
});

test("normalizes a valid IPv6 address", () => {
  assert.equal(normalizeTrustedClientIp("2001:DB8::1"), "2001:db8::1");
});

test("rejects malformed and caller-supplied forwarded lists", () => {
  assert.equal(normalizeTrustedClientIp("203.000.113.7"), null);
  assert.equal(normalizeTrustedClientIp("999.1.1.1"), null);
  assert.equal(normalizeTrustedClientIp("203.0.113.7, 198.51.100.4"), null);
  assert.equal(normalizeTrustedClientIp("not-an-ip"), null);
  assert.equal(normalizeTrustedClientIp(""), null);
});
