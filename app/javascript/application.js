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
let permissionGranted = false; // true once Permissions API or a successful fix confirms 'granted'

function startLocationWatch() {
  if (!navigator.geolocation) {
    console.warn('[location] Geolocation API not available in this browser');
    return;
  }
  if (locationWatchId !== null) {
    console.log('[location] Clearing existing watchPosition before restarting');
    navigator.geolocation.clearWatch(locationWatchId);
  }
  console.log('[location] Starting watchPosition (throttle: 60s between pings)');
  locationWatchId = navigator.geolocation.watchPosition(
    (position) => {
      permissionGranted = true;
      hideLocationBlocked();
      const now = Date.now();
      const elapsed = now - lastPingSentAt;
      if (elapsed >= 60_000) {
        lastPingSentAt = now;
        sendPing(position);
      } else {
        console.log(`[location] Position update received — skipping ping (${Math.round((60_000 - elapsed) / 1000)}s until next)`);
      }
    },
    (err) => {
      if (err.code === 1 /* PERMISSION_DENIED */ && !permissionGranted) {
        // Safari can return PERMISSION_DENIED from watchPosition even when the
        // site is set to "Allow" (OS-level vs browser-level grant mismatch).
        // We suppress the overlay if the Permissions API already confirmed 'granted'.
        showLocationBlocked();
      } else if (err.code !== 1) {
        console.warn(`[location] Geolocation error (code ${err.code}): ${err.message}`);
      }
    }
  );
}

window.retryLocationPermission = function() {
  console.log('[location] Retrying location permission (user-initiated)');
  startLocationWatch();
};

if (document.getElementById('location-permission-overlay')) {
  console.log('[location] Location overlay found — starting watch');

  // Use the Permissions API as the source of truth where available.
  // Safari can return PERMISSION_DENIED from watchPosition even when the
  // site is set to "Allow" (e.g. OS-level vs browser-level grant mismatch).
  // If the API reports 'granted', we trust it and never show the overlay.
  if (navigator.permissions) {
    navigator.permissions.query({ name: 'geolocation' }).then((status) => {
      if (status.state === 'granted') permissionGranted = true;
      if (status.state === 'denied') showLocationBlocked();

      status.addEventListener('change', () => {
        if (status.state === 'granted') { permissionGranted = true; hideLocationBlocked(); }
        if (status.state === 'denied')  { permissionGranted = false; showLocationBlocked(); }
      });
    }).catch(() => {});
  }

  startLocationWatch();
}
