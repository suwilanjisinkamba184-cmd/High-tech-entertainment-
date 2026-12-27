// Optional, consent-gated Firebase Analytics for the HTE Universe website.
// Load only after defining window.HTE_FIREBASE_CONFIG and obtaining analytics consent.
// This module never initializes Firebase Authentication or a second user identity.

const FIREBASE_SDK_VERSION = "13.5.1";

async function startHteFirebaseAnalytics() {
  const config = window.HTE_FIREBASE_CONFIG;
  if (!config || window.HTE_ANALYTICS_CONSENT !== true) return null;

  const [{ initializeApp, getApps }, { getAnalytics, isSupported, setAnalyticsCollectionEnabled, logEvent }] =
    await Promise.all([
      import(`https://www.gstatic.com/firebasejs/${FIREBASE_SDK_VERSION}/firebase-app.js`),
      import(`https://www.gstatic.com/firebasejs/${FIREBASE_SDK_VERSION}/firebase-analytics.js`),
    ]);

  if (!(await isSupported())) return null;

  const app = getApps().find((candidate) => candidate.name === "hte-universe-analytics") ??
    initializeApp(config, "hte-universe-analytics");
  const analytics = getAnalytics(app);
  await setAnalyticsCollectionEnabled(analytics, true);
  logEvent(analytics, "page_view", {
    page_location: window.location.href,
    page_path: window.location.pathname,
    page_title: document.title,
  });
  return analytics;
}

if (typeof window !== "undefined") {
  window.HTE_FIREBASE_ANALYTICS_READY = startHteFirebaseAnalytics().catch((error) => {
    // Fail closed: analytics must never interfere with core website functionality.
    console.warn("HTE optional analytics did not initialise.", error);
    return null;
  });
}
