// Configure your import map in config/importmap.rb. Read more: https://github.com/rails/importmap-rails

import "trix"
import "@rails/actiontext"

const csrfToken = document.querySelector('meta[name="csrf-token"]').getAttribute('content');

function showLocationBlocked() {
  const el = document.getElementById('location-permission-overlay');
  if (el) el.classList.remove('hidden');
}

function hideLocationBlocked() {
  const el = document.getElementById('location-permission-overlay');
  if (el) el.classList.add('hidden');
}

function sendPing(position) {
  hideLocationBlocked();
  fetch("/location_pings", {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      "X-CSRF-Token": csrfToken
    },
    body: JSON.stringify({
      latitude: position.coords.latitude,
      longitude: position.coords.longitude
    })
  });
}

let locationWatchId = null;
let lastPingSentAt = 0;

function startLocationWatch() {
  if (!navigator.geolocation) return;
  if (locationWatchId !== null) {
    navigator.geolocation.clearWatch(locationWatchId);
  }
  locationWatchId = navigator.geolocation.watchPosition(
    (position) => {
      hideLocationBlocked();
      const now = Date.now();
      if (now - lastPingSentAt >= 60_000) {
        lastPingSentAt = now;
        sendPing(position);
      }
    },
    (err) => {
      if (err.code === err.PERMISSION_DENIED) showLocationBlocked();
    }
  );
}

window.retryLocationPermission = startLocationWatch;

if (document.getElementById('location-permission-overlay')) {
  startLocationWatch();
}
