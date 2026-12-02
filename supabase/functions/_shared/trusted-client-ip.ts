export function normalizeTrustedClientIp(value: string): string | null {
  const raw = value.trim();
  if (!raw || raw.length > 64) return null;
  if (/^[0-9.]+$/.test(raw)) {
    const octets = raw.split(".");
    if (octets.length !== 4 || !octets.every(part => /^(0|[1-9][0-9]{0,2})$/.test(part) && Number(part) <= 255)) return null;
    return octets.map(Number).join(".");
  }
  if (/^[0-9a-fA-F:]+$/.test(raw) && raw.includes(":")) {
    try { return new URL("http://[" + raw + "]/").hostname.slice(1, -1).toLowerCase(); }
    catch { return null; }
  }
  return null;
}
