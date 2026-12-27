(() => {
  'use strict';
  const link = document.querySelector('[data-owner-super-admin-link]');
  const db = window.HTE_SUPABASE_CLIENT;
  if (!link || !db) return;
  const refresh = async (session) => {
    link.hidden = true;
    if (!session) return;
    try {
      const { data, error } = await db.rpc('hte_is_owner');
      if (!error && data === true) link.hidden = false;
    } catch (_) { link.hidden = true; }
  };
  db.auth.getSession().then(({ data, error }) => { if (!error) refresh(data?.session); });
  db.auth.onAuthStateChange((_event, session) => { setTimeout(() => refresh(session), 0); });
})();
