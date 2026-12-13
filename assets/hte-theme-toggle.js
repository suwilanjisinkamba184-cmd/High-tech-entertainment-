(() => {
  const KEY = 'hte-universe-theme';
  const root = document.documentElement;
  const readSaved = () => {
    try { return localStorage.getItem(KEY); } catch { return null; }
  };
  const saved = readSaved();
  const initial = saved === 'light' || saved === 'dark' ? saved :
    (window.matchMedia && window.matchMedia('(prefers-color-scheme: light)').matches ? 'light' : 'dark');

  const apply = (theme) => {
    root.dataset.theme = theme;
    root.style.colorScheme = theme;
    document.querySelectorAll('.hte-theme-toggle').forEach((button) => {
      const next = theme === 'dark' ? 'light' : 'dark';
      button.textContent = theme === 'dark' ? '☀ Light' : '☾ Dark';
      button.setAttribute('aria-label', 'Switch to ' + next + ' mode');
      button.setAttribute('aria-pressed', String(theme === 'light'));
      button.title = 'Switch to ' + next + ' mode';
    });
  };

  const makeButton = (host) => {
    if (!host || host.querySelector('.hte-theme-toggle')) return;
    const button = document.createElement('button');
    button.type = 'button';
    button.className = 'btn ghost hte-theme-toggle';
    button.addEventListener('click', () => {
      const next = root.dataset.theme === 'dark' ? 'light' : 'dark';
      try { localStorage.setItem(KEY, next); } catch {}
      apply(next);
    });
    host.appendChild(button);
  };

  const init = () => {
    apply(initial);
    // The appearance control belongs in Founder Studio Settings, not in
    // the public navigation, dashboard banner, media header or top actions.
    const settingsHeading = document.querySelector(
      '.admin-view[data-view="settings"] .admin-section-label'
    );
    if (settingsHeading) makeButton(settingsHeading);
    apply(root.dataset.theme || initial);
  };

  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', init, { once: true });
  } else {
    init();
  }
})();
