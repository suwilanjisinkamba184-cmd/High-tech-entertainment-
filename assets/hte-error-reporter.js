(() => {
  'use strict';
  const db = window.HTE_SUPABASE_CLIENT;
  if (!db || window.__HTE_ERROR_REPORTING_ACTIVE) return;
  window.__HTE_ERROR_REPORTING_ACTIVE = true;
  let sentInWindow = 0;
  let windowStartedAt = Date.now();
  let enabledUntil = 0;
  let monitoringEnabled = false;
  const redact = (value) => String(value ?? '')
    .replace(/[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}/gi, '[email]')
    .replace(/eyJ[A-Za-z0-9_-]{20,}/g, '[redacted-token]')
    .replace(/[\r\n\t]+/g, ' ')
    .trim().slice(0, 500);
  const sourcePath = (value) => {
    try { return new URL(value || location.href, location.href).pathname.slice(0, 120); }
    catch (_) { return 'window'; }
  };
  const report = async (code, message, source) => {
    if (Date.now() - windowStartedAt > 60000) { windowStartedAt = Date.now(); sentInWindow = 0; }
    if (sentInWindow >= 5) return;
    const safeMessage = redact(message);
    if (!safeMessage) return;
    try {
      const { data: sessionData } = await db.auth.getSession();
      if (!sessionData?.session) return;
      if (Date.now() > enabledUntil) {
        const { data, error } = await db.rpc('hte_error_reporting_enabled');
        monitoringEnabled = !error && data === true;
        enabledUntil = Date.now() + 60000;
      }
      if (!monitoringEnabled) return;
      sentInWindow += 1;
      await db.functions.invoke('hte-super-admin', { body: {
        operation: 'report_error',
        error_code: redact(code).slice(0, 80),
        message: safeMessage,
        source: redact(sourcePath(source)).slice(0, 120),
        route: location.pathname.slice(0, 200),
      } });
    } catch (_) { /* Diagnostics must never disrupt the app. */ }
  };
  window.addEventListener('error', (event) => {
    if (!event.message || event.message === 'Script error.') return;
    report('window_error', event.message, event.filename);
  });
  window.addEventListener('unhandledrejection', (event) => {
    const reason = event.reason;
    const message = reason instanceof Error ? reason.message : String(reason ?? 'Unhandled promise rejection');
    report('unhandled_rejection', message, 'promise');
  });
})();
