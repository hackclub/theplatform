// Configure your import map in config/importmap.rb. Read more: https://github.com/rails/importmap-rails

import "trix"
import "@rails/actiontext"
import { start, DirectUpload } from "@rails/activestorage"

const UPLOAD_MAX_ATTEMPTS = 3;
const UPLOAD_RETRY_DELAY_MS = 3000;

function directUploadWithRetry(file, url, btn) {
  return new Promise(async (resolve, reject) => {
    for (let attempt = 1; attempt <= UPLOAD_MAX_ATTEMPTS; attempt++) {
      if (attempt > 1) {
        if (btn) btn.textContent = `Upload failed — retrying (${attempt}/${UPLOAD_MAX_ATTEMPTS})…`;
        await new Promise(r => setTimeout(r, UPLOAD_RETRY_DELAY_MS));
      }
      try {
        const blob = await new Promise((res, rej) => {
          new DirectUpload(file, url).create((err, b) => err ? rej(err) : res(b));
        });
        resolve(blob);
        return;
      } catch (err) {
        if (attempt === UPLOAD_MAX_ATTEMPTS) reject(err);
      }
    }
  });
}

// Must be registered before start() so this capture-phase listener fires first.
// start() also registers a capture-phase listener; whichever is registered first
// fires first. We call stopImmediatePropagation to block start() from running,
// then handle the upload ourselves with retry. form.submit() at the end is the
// native method, which doesn't fire JS submit events, so start() never sees it.
document.addEventListener("submit", async function (e) {
  const form = e.target;
  const inputs = Array.from(form.querySelectorAll("input[type=file][data-direct-upload-url]"))
    .filter(i => i.files.length > 0 && !i.disabled);
  if (!inputs.length) return;

  e.preventDefault();
  e.stopImmediatePropagation();

  const btn = form.querySelector("[type=submit]");
  const originalText = btn && btn.textContent;
  if (btn) { btn.disabled = true; btn.textContent = "Uploading…"; }

  try {
    for (const input of inputs) {
      const blob = await directUploadWithRetry(input.files[0], input.dataset.directUploadUrl, btn);
      const hidden = document.createElement("input");
      hidden.type = "hidden";
      hidden.name = input.name;
      hidden.value = blob.signed_id;
      input.insertAdjacentElement("afterend", hidden);
      input.disabled = true;
    }
    if (btn) btn.textContent = "Submitting…";
    form.submit();
  } catch (err) {
    if (btn) { btn.disabled = false; btn.textContent = originalText; }
    alert(`Error uploading file after ${UPLOAD_MAX_ATTEMPTS} attempts. Please check your connection and try again.`);
  }
}, true);

// Called after our submit listener so start()'s capture-phase listener is
// registered second and never fires for forms we intercept.
start()

function compressToJpeg(file) {
  return new Promise(function (resolve) {
    var MAX = 1920, QUALITY = 0.82;
    var img = new Image();
    var url = URL.createObjectURL(file);
    img.onload = function () {
      URL.revokeObjectURL(url);
      var w = img.width, h = img.height;
      if (w > MAX || h > MAX) {
        var ratio = Math.min(MAX / w, MAX / h);
        w = Math.round(w * ratio);
        h = Math.round(h * ratio);
      }
      var canvas = document.createElement("canvas");
      canvas.width = w; canvas.height = h;
      canvas.getContext("2d").drawImage(img, 0, 0, w, h);
      canvas.toBlob(function (blob) { if (!blob) { resolve(file); return; }
        var name = file.name.replace(/\.[^.]+$/, ".jpg");
        resolve(new File([blob], name, { type: "image/jpeg", lastModified: Date.now() }));
      }, "image/jpeg", QUALITY);
    };
    img.onerror = function () { resolve(file); };
    img.src = url;
  });
}

window.compressToJpeg = compressToJpeg;

window.openRow = function(event, url) {
  // Skip when the click landed on a nested interactive element — let those handle themselves.
  if (event.target.closest('a, button, input, select, textarea, label, [role="button"], [contenteditable]')) return;
  if (event.ctrlKey || event.metaKey) {
    window.open(url, '_blank');
  } else {
    window.location = url;
  }
};

// Global handler for direct-upload image inputs that don't have their own compression script.
// Inputs that manage their own compression set data-compress-self="true" to opt out.
var compressionTokens = new WeakMap();
document.addEventListener("change", async function (e) {
  var input = e.target;
  if (input.type !== "file") return;
  if (!input.dataset.directUploadUrl) return;
  if (input.dataset.compressSelf === "true") return;
  var file = input.files[0];
  if (!file || !file.type.startsWith("image/")) return;

  var token = (compressionTokens.get(input) || 0) + 1;
  compressionTokens.set(input, token);

  var btn = input.closest("form") && input.closest("form").querySelector("[type=submit]");
  var originalLabel = btn && btn.textContent;
  if (btn) { btn.disabled = true; btn.textContent = "Compressing…"; }

  try {
    var compressed = await compressToJpeg(file);
    if (compressionTokens.get(input) !== token) return;
    var dt = new DataTransfer();
    dt.items.add(compressed);
    input.files = dt.files;
  } finally {
    if (compressionTokens.get(input) === token) {
      if (btn) { btn.disabled = false; btn.textContent = originalLabel; }
    }
  }
});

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

// window.retryLocationPermission = function() {
//   console.log('[location] Retrying location permission (user-initiated)');
//   startLocationWatch();
// };

if (document.getElementById('location-permission-overlay')) {
  // Call watchPosition directly instead of gating on the Permissions API.
  // Safari's permissions.query is buggy — it returns "prompt" even after the
  // user has granted permission, which causes the overlay to re-appear on
  // every page load. By calling watchPosition directly:
  //   - If already granted: succeeds silently, no prompt shown
  //   - If not yet asked: browser shows the native prompt automatically
  //   - If denied: error callback fires, we show the overlay
  // startLocationWatch();
}
