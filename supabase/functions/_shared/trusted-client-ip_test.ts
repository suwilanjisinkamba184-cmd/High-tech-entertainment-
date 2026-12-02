import { assertEquals } from "jsr:@std/assert@1";
import { normalizeTrustedClientIp } from "./trusted-client-ip.ts";

Deno.test("normalizes IPv4 addresses", () => {
  assertEquals(normalizeTrustedClientIp("192.0.2.8"), "192.0.2.8");
});

Deno.test("normalizes IPv6 addresses", () => {
  assertEquals(normalizeTrustedClientIp("2001:DB8::1"), "2001:db8::1");
});

Deno.test("rejects forwarded IP chains", () => {
  assertEquals(normalizeTrustedClientIp("192.0.2.8, 10.0.0.1"), null);
});

Deno.test("rejects invalid IPv4 octets", () => {
  assertEquals(normalizeTrustedClientIp("256.0.2.1"), null);
});

Deno.test("rejects hostnames and empty values", () => {
  assertEquals(normalizeTrustedClientIp("example.com"), null);
  assertEquals(normalizeTrustedClientIp(""), null);
});
