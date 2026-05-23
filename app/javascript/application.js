// Configure your import map in config/importmap.rb. Read more: https://github.com/rails/importmap-rails

import "trix"
import "@rails/actiontext"

const csrfToken = document.querySelector('meta[name="csrf-token"]').getAttribute('content');

function showLocationBlocked() {
  console.warn('[location] Permission denied — showing blocked overlay');
  const el = document.getElementById('location-permission-overlay');
  if (el) el.classList.remove('hidden');
}

function hideLocationBlocked() {
  const el = document.getElementById('location-permission-overlay');
  if (el && !el.classList.contains('hidden')) {
    console.log('[location] Permission granted — hiding blocked overlay');
    el.classList.add('hidden');
  }
}

function sendPing(position) {
  hideLocationBlocked();
  const { latitude, longitude, accuracy } = position.coords;
  console.log(`[location] Sending ping — lat: ${latitude.toFixed(6)}, lng: ${longitude.toFixed(6)}, accuracy: ${accuracy?.toFixed(1)}m`);
  fetch("/location_pings", {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      "X-CSRF-Token": csrfToken
    },
    body: JSON.stringify({ latitude, longitude })
  }).then(res => {
    if (res.ok) {
      console.log(`[location] Ping accepted (${res.status})`);
    } else {
      console.warn(`[location] Ping rejected — HTTP ${res.status}`);
    }
  }).catch(err => {
    console.error('[location] Ping request failed:', err);
  });
}

let locationWatchId = null;
let lastPingSentAt = 0;
let permissionGranted = false;

function startLocationWatch() {
  if (!navigator.geolocation) {
    console.warn('[location] Geolocation API not available in this browser');
    return;
  }
  if (locationWatchId !== null) {
    console.log('[location] Clearing existing watchPosition before restarting');
    navigator.geolocation.clearWatch(locationWatchId);
  }
  console.log('[location] Starting watchPosition (throttle: 30s between pings)');
  locationWatchId = navigator.geolocation.watchPosition(
    (position) => {
      permissionGranted = true;
      hideLocationBlocked();
      const now = Date.now();
      const elapsed = now - lastPingSentAt;
      if (elapsed >= 30_000) {
        lastPingSentAt = now;
        sendPing(position);
      } else {
        console.log(`[location] Position update received — skipping ping (${Math.round((30_000 - elapsed) / 1000)}s until next)`);
      }
    },
    (err) => {
      if (err.code === 1 /* PERMISSION_DENIED */ && !permissionGranted) {
        showLocationBlocked();
      } else if (err.code !== 1) {
        console.warn(`[location] Geolocation error (code ${err.code}): ${err.message}`);
      }
    },
    { enableHighAccuracy: true }
  );
}

window.retryLocationPermission = function() {
  console.log('[location] Retrying location permission (user-initiated)');
  startLocationWatch();
};

if (document.getElementById('location-permission-overlay')) {
  // Only auto-start if permission is already granted — no dialog needed so no
  // user gesture required. For all other states, show the overlay and let the
  // button tap invoke startLocationWatch() directly as the user gesture.
  // watchPosition MUST be called synchronously from a click event on iOS Safari.
  //
  // Safari (especially iOS) does not support navigator.permissions.query for
  // 'geolocation' — it either rejects or returns non-standard results depending
  // on the version. We detect Safari and skip the Permissions API entirely,
  // always showing the overlay so the user gesture triggers watchPosition.
  const isSafari = /^((?!chrome|android).)*safari/i.test(navigator.userAgent);

  if (!isSafari && navigator.permissions) {
    navigator.permissions.query({ name: 'geolocation' }).then((status) => {
      if (status.state === 'granted') {
        permissionGranted = true;
        startLocationWatch();
      } else {
        showLocationBlocked();
      }
    }).catch(() => showLocationBlocked());
  } else {
    // Safari or no Permissions API — show overlay, let button tap handle it
    showLocationBlocked();
  }
}
