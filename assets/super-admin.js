(() => {
  'use strict';
  const config = window.HTE_SUPABASE_CONFIG;
  const supabaseLib = window.supabase;
  if (!config?.url || !config?.publishableKey || !supabaseLib?.createClient) {
    const status = document.getElementById('sa-login-status');
    if (status) status.textContent = 'Supabase configuration is unavailable. The console remains locked.';
    return;
  }

  const db = window.HTE_SUPABASE_CLIENT || supabaseLib.createClient(config.url, config.publishableKey);
  const $ = (id) => document.getElementById(id);
  const login = $('sa-login');
  const denied = $('sa-denied');
  const consoleView = $('sa-console');
  const status = $('sa-global-status');
  const pageSize = 50;
  let offset = 0;
  let searchTimer;
  let activeSearch = '';
  let ownerEmail = '';
  let readOnlyPreviewEnabled = false;

  const escapeHtml = (value) => String(value ?? '').replace(/[&<>"']/g, (c) => ({
    '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;',
  })[c]);
  const formatDate = (value) => value ? new Date(value).toLocaleString() : 'Never';
  const blocked = (value) => !!value && new Date(value).getTime() > Date.now();
  const setStatus = (message, type = '') => {
    status.textContent = message;
    status.className = 'sa-status sa-global-status ' + type;
  };
  const invoke = async (operation, extra = {}) => {
    const { data, error } = await db.functions.invoke('hte-super-admin', { body: { operation, ...extra } });
    if (error) throw error;
    if (data?.error) throw new Error(data.error);
    return data || {};
  };

  async function verifyOwner() {
    const { data: sessionData, error: sessionError } = await db.auth.getSession();
    if (sessionError) throw sessionError;
    const session = sessionData?.session;
    if (!session) {
      login.hidden = false;
      denied.hidden = true;
      consoleView.hidden = true;
      $('sa-signout').hidden = true;
      return false;
    }
    const { data: isOwner, error } = await db.rpc('hte_is_owner');
    if (error) {
      login.hidden = false;
      denied.hidden = true;
      consoleView.hidden = true;
      $('sa-login-status').textContent = 'Owner verification is unavailable. The console stays locked until the Super Admin backend is deployed.';
      return false;
    }
    if (isOwner !== true) {
      login.hidden = true;
      denied.hidden = false;
      consoleView.hidden = true;
      $('sa-denied-message').textContent = 'This signed-in account is not the designated HTE owner. No administrative data was loaded.';
      $('sa-signout').hidden = false;
      return false;
    }
    ownerEmail = session.user.email || 'Owner session';
    $('sa-owner-email').textContent = ownerEmail;
    login.hidden = true;
    denied.hidden = true;
    consoleView.hidden = false;
    $('sa-signout').hidden = false;
    return true;
  }

  async function loadUsers() {
    $('sa-users').innerHTML = '<tr><td colspan="6" class="sa-empty">Loading users…</td></tr>';
    try {
      const result = await invoke('list_users', { search: activeSearch, limit: pageSize, offset });
      const users = Array.isArray(result.users) ? result.users : [];
      $('sa-user-count').textContent = users.length + ' users on this page';
      $('sa-page-label').textContent = 'Page ' + (Math.floor(offset / pageSize) + 1);
      $('sa-prev').disabled = offset === 0;
      $('sa-next').disabled = users.length < pageSize;
      if (!users.length) {
        $('sa-users').innerHTML = '<tr><td colspan="6" class="sa-empty">No users found for this search.</td></tr>';
        return;
      }
      $('sa-users').innerHTML = users.map((u) => {
        const id = escapeHtml(u.user_id);
        const name = escapeHtml(u.display_name || 'HTE member');
        const email = escapeHtml(u.email || 'No email');
        const isBlocked = blocked(u.banned_until);
        return '<tr>' +
          '<td><span class="sa-user-name">' + name + '</span><small>' + email + '</small></td>' +
          '<td>' + escapeHtml(formatDate(u.created_at)) + '</td>' +
          '<td>' + escapeHtml(formatDate(u.last_sign_in_at)) + '</td>' +
          '<td><span class="sa-state">Not tracked</span></td>' +
          '<td><span class="sa-state ' + (isBlocked ? 'blocked' : '') + '">' + (isBlocked ? 'Blocked' : 'Active') + '</span><small>' + escapeHtml(u.role || 'user') + '</small></td>' +
          '<td><div class="sa-row-actions">' +
          '<button class="sa-button sa-quiet" type="button" data-preview="' + id + '"' + (readOnlyPreviewEnabled ? '' : ' disabled title="Enable read-only preview in Feature controls"') + '>View</button>' +
          '<button class="sa-button sa-quiet" type="button" data-reset="' + id + '" data-email="' + email + '">Reset</button>' +
          '<button class="sa-button sa-quiet" type="button" data-block="' + id + '" data-blocked="' + String(isBlocked) + '">' + (isBlocked ? 'Unblock' : 'Block') + '</button>' +
          '</div></td></tr>';
      }).join('');
    } catch (error) {
      $('sa-users').innerHTML = '<tr><td colspan="6" class="sa-empty">Secure user directory unavailable: ' + escapeHtml(error.message) + '</td></tr>';
      $('sa-user-count').textContent = 'Unavailable';
      $('sa-next').disabled = true;
    }
  }

  async function loadFeatures() {
    const host = $('sa-features');
    host.innerHTML = '<p class="sa-empty">Loading feature flags…</p>';
    try {
      const result = await invoke('list_feature_flags');
      const flags = Array.isArray(result.flags) ? result.flags : [];
      const controlsEnabled = flags.some((flag) => flag.flag_key === 'founder_feature_controls' && flag.enabled === true);
      readOnlyPreviewEnabled = flags.some((flag) => flag.flag_key === 'founder_read_only_preview' && flag.enabled === true);
      host.innerHTML = flags.length ? flags.filter((flag) => flag.flag_key !== 'founder_session_tools').map((flag) => {
        const locked = !controlsEnabled && flag.flag_key !== 'founder_feature_controls';
        return '<label class="sa-feature-row"><span><strong>' + escapeHtml(flag.flag_key) + '</strong><p>' + escapeHtml(flag.description || '') + '</p></span>' +
          '<input type="checkbox" data-flag="' + escapeHtml(flag.flag_key) + '" ' + (flag.enabled ? 'checked' : '') + (locked ? ' disabled' : '') + ' aria-label="Enable ' + escapeHtml(flag.flag_key) + '"></label>';
      }).join('') : '<p class="sa-empty">No feature flags are registered.</p>';
      if (!controlsEnabled) host.insertAdjacentHTML('afterbegin', '<p class="sa-footnote">Feature controls are off. Enable this switch first; all other admin capabilities remain off until individually enabled.</p>');
    } catch (error) {
      host.innerHTML = '<p class="sa-empty">Feature controls unavailable: ' + escapeHtml(error.message) + '</p>';
    }
  }

  async function loadAudit() {
    const host = $('sa-audit');
    host.innerHTML = '<p class="sa-empty">Loading audit events…</p>';
    try {
      const result = await invoke('list_audit');
      const events = Array.isArray(result.events) ? result.events : [];
      host.innerHTML = events.length ? events.map((event) =>
        '<article class="sa-event"><div class="sa-event-meta">' + escapeHtml(formatDate(event.created_at)) + ' · ' + escapeHtml(event.outcome) + '</div>' +
        '<strong>' + escapeHtml(event.action) + '</strong><p>' + escapeHtml(event.target_type) + ' · ' + escapeHtml(event.target_id) + '</p></article>'
      ).join('') : '<p class="sa-empty">No administrative changes have been recorded yet.</p>';
    } catch (error) { host.innerHTML = '<p class="sa-empty">Audit history unavailable: ' + escapeHtml(error.message) + '</p>'; }
  }

  async function loadErrors() {
    const host = $('sa-errors');
    host.innerHTML = '<p class="sa-empty">Loading error events…</p>';
    try {
      const result = await invoke('list_errors');
      if (result.disabled) { host.innerHTML = '<p class="sa-empty">Error monitoring is off. Enable founder_error_monitoring in Feature controls to collect and view sanitised events.</p>'; return; }
      const events = Array.isArray(result.errors) ? result.errors : [];
      host.innerHTML = events.length ? events.map((event) =>
        '<article class="sa-event"><div class="sa-event-meta">' + escapeHtml(formatDate(event.created_at)) + ' · ' + escapeHtml(event.source) + ' · ' + escapeHtml(event.route) + '</div>' +
        '<strong>' + escapeHtml(event.error_code) + '</strong><p>' + escapeHtml(event.message) + '</p><p>Affected user ID: ' + escapeHtml(event.user_id || 'Unknown') + '</p></article>'
      ).join('') : '<p class="sa-empty">No error events have been collected yet.</p>';
    } catch (error) { host.innerHTML = '<p class="sa-empty">Error history unavailable: ' + escapeHtml(error.message) + '</p>'; }
  }

  async function loadAll() {
    if (!(await verifyOwner())) return;
    setStatus('Loading owner-only platform data…');
    await Promise.allSettled([loadUsers(), loadFeatures(), loadAudit(), loadErrors()]);
    setStatus('Owner access verified. Some panels may remain unavailable until the backend PR is merged and deployed.', 'success');
  }

  async function previewUser(userId) {
    const host = $('sa-preview');
    host.hidden = false;
    host.textContent = 'Loading safe read-only profile…';
    try {
      const result = await invoke('user_preview', { user_id: userId });
      const user = result.preview;
      if (!user) { host.textContent = 'No profile is available for this account.'; return; }
      const avatar = user.avatar_url && /^https?:\/\//i.test(user.avatar_url)
        ? '<img src="' + escapeHtml(user.avatar_url) + '" alt="" referrerpolicy="no-referrer">'
        : '';
      host.innerHTML = avatar + '<h3>Read-only member preview</h3>' +
        '<p><strong>' + escapeHtml(user.display_name || 'HTE member') + '</strong> · ' + escapeHtml(user.email) + '</p>' +
        '<p>' + escapeHtml(user.bio || 'No public bio supplied.') + '</p>' +
        '<p>Joined: ' + escapeHtml(formatDate(user.created_at)) + ' · Last login: ' + escapeHtml(formatDate(user.last_sign_in_at)) + '</p>' +
        '<p>Role: ' + escapeHtml(user.role || 'user') + ' · Access: ' + (blocked(user.banned_until) ? 'Blocked' : 'Active') + '</p>' +
        '<p class="sa-footnote">This preview does not create a user session, access private messages, or impersonate the member.</p>';
    } catch (error) { host.textContent = 'Read-only preview unavailable: ' + error.message; }
  }

  async function resetPassword(userId, email) {
    if (!email || !window.confirm('Send a password-reset email to ' + email + '?')) return;
    const { error } = await db.auth.resetPasswordForEmail(email, { redirectTo: location.origin + location.pathname.replace(/\/admin\/super-admin\.html$/, '') + '/account/' });
    if (error) { setStatus('Password-reset email was not sent: ' + error.message, 'error'); return; }
    try {
      await invoke('record_password_reset', { user_id: userId });
      setStatus('Password-reset email sent and audit event recorded.', 'success');
    } catch (error) {
      setStatus('Password-reset email was sent, but the audit record could not be confirmed: ' + error.message, 'error');
    }
    await loadAudit();
  }

  async function toggleBlock(userId, currentlyBlocked) {
    const reason = window.prompt((currentlyBlocked ? 'Reason for unblocking' : 'Reason for blocking') + ' this account:');
    if (!reason || !reason.trim()) return;
    const action = currentlyBlocked ? 'unblock_user' : 'block_user';
    if (!window.confirm('Confirm ' + (currentlyBlocked ? 'unblock' : 'block') + ' for this user?')) return;
    try {
      await invoke(action, { user_id: userId, reason: reason.trim() });
      setStatus('Account status updated and audit event recorded.', 'success');
      await Promise.all([loadUsers(), loadAudit()]);
    } catch (error) { setStatus('Account status was not changed: ' + error.message, 'error'); }
  }

  document.addEventListener('submit', async (event) => {
    if (!event.target.matches('#sa-login-form')) return;
    event.preventDefault();
    const form = event.target;
    const button = form.querySelector('button[type="submit"]');
    button.disabled = true;
    $('sa-login-status').textContent = 'Verifying sign-in and owner role…';
    try {
      const { error } = await db.auth.signInWithPassword({
        email: form.elements.email.value.trim(),
        password: form.elements.password.value,
      });
      if (error) throw error;
      const ok = await verifyOwner();
      if (ok) await loadAll();
    } catch (error) { $('sa-login-status').textContent = error.message || 'Sign-in failed.'; }
    finally { button.disabled = false; }
  });

  document.addEventListener('click', async (event) => {
    const tab = event.target.closest('[data-sa-tab]');
    if (tab) {
      document.querySelectorAll('[data-sa-tab]').forEach((button) => button.classList.toggle('active', button === tab));
      document.querySelectorAll('[data-sa-view]').forEach((view) => { view.hidden = view.dataset.saView !== tab.dataset.saTab; });
      return;
    }
    const preview = event.target.closest('[data-preview]');
    if (preview) return previewUser(preview.dataset.preview);
    const reset = event.target.closest('[data-reset]');
    if (reset) return resetPassword(reset.dataset.reset, reset.dataset.email);
    const block = event.target.closest('[data-block]');
    if (block) return toggleBlock(block.dataset.block, block.dataset.blocked === 'true');
    if (event.target.closest('#sa-refresh-users')) return loadUsers();
    if (event.target.closest('#sa-refresh-features')) return loadFeatures();
    if (event.target.closest('#sa-refresh-errors')) return loadErrors();
    if (event.target.closest('#sa-refresh-audit')) return loadAudit();
    if (event.target.closest('#sa-prev')) { offset = Math.max(0, offset - pageSize); return loadUsers(); }
    if (event.target.closest('#sa-next')) { offset += pageSize; return loadUsers(); }
    if (event.target.closest('#sa-signout')) {
      await db.auth.signOut({ scope: 'local' });
      login.hidden = false; denied.hidden = true; consoleView.hidden = true; $('sa-signout').hidden = true;
      $('sa-login-status').textContent = 'Signed out.';
    }
  });

  document.addEventListener('change', async (event) => {
    const toggle = event.target.closest('[data-flag]');
    if (!toggle) return;
    const previous = !toggle.checked;
    const reason = window.prompt('Why are you changing ' + toggle.dataset.flag + '?');
    if (!reason || !reason.trim() || !window.confirm('Confirm this feature change?')) {
      toggle.checked = previous;
      return;
    }
    toggle.disabled = true;
    try {
      await invoke('set_feature_flag', { flag_key: toggle.dataset.flag, enabled: toggle.checked, reason: reason.trim() });
      setStatus('Feature flag updated and audit event recorded.', 'success');
      await Promise.all([loadAudit(), loadFeatures()]);
    } catch (error) {
      toggle.checked = previous;
      setStatus('Feature flag was not changed: ' + error.message, 'error');
    } finally { toggle.disabled = false; }
  });

  $('sa-user-search').addEventListener('input', () => {
    clearTimeout(searchTimer);
    searchTimer = setTimeout(() => { activeSearch = $('sa-user-search').value.trim(); offset = 0; loadUsers(); }, 250);
  });

  db.auth.getSession().then(({ data }) => {
    if (data?.session) loadAll();
  });
  db.auth.onAuthStateChange((_event, session) => {
    if (session) setTimeout(loadAll, 0);
  });
})();
