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
  // Call watchPosition directly instead of gating on the Permissions API.
  // Safari's permissions.query is buggy — it returns "prompt" even after the
  // user has granted permission, which causes the overlay to re-appear on
  // every page load. By calling watchPosition directly:
  //   - If already granted: succeeds silently, no prompt shown
  //   - If not yet asked: browser shows the native prompt automatically
  //   - If denied: error callback fires, we show the overlay
  startLocationWatch();
}
