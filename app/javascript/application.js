// Configure your import map in config/importmap.rb. Read more: https://github.com/rails/importmap-rails

import "trix"
import "@rails/actiontext"
import { start } from "@rails/activestorage"
import piexif from "piexifjs"

start()

function arrayBufferToBinaryString(buf) {
  var bytes = new Uint8Array(buf);
  var str = "";
  for (var i = 0; i < bytes.length; i++) str += String.fromCharCode(bytes[i]);
  return str;
}

function binaryStringToBlob(str) {
  var bytes = new Uint8Array(str.length);
  for (var i = 0; i < str.length; i++) bytes[i] = str.charCodeAt(i);
  return new Blob([bytes], { type: "image/jpeg" });
}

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
      canvas.toBlob(function (blob) {
        if (!blob) { resolve(file); return; }
        var name = file.name.replace(/\.[^.]+$/, ".jpg");
        var isJpeg = file.type === "image/jpeg" || file.type === "image/jpg";
        if (!isJpeg) {
          resolve(new File([blob], name, { type: "image/jpeg", lastModified: Date.now() }));
          return;
        }
        // Preserve EXIF from the original JPEG. Canvas drawImage already applies
        // visual orientation, so reset the orientation tag to 1 (upright) to
        // avoid double-rotation in viewers that honour EXIF.
        Promise.all([file.arrayBuffer(), blob.arrayBuffer()]).then(function(bufs) {
          try {
            var srcStr  = arrayBufferToBinaryString(bufs[0]);
            var destStr = arrayBufferToBinaryString(bufs[1]);
            var exifObj = piexif.load(srcStr);
            if (exifObj["0th"]) exifObj["0th"][piexif.ImageIFD.Orientation] = 1;
            var exifBytes = piexif.dump(exifObj);
            var finalStr  = piexif.insert(exifBytes, destStr);
            resolve(new File([binaryStringToBlob(finalStr)], name, { type: "image/jpeg", lastModified: Date.now() }));
          } catch (_) {
            resolve(new File([blob], name, { type: "image/jpeg", lastModified: Date.now() }));
          }
        });
      }, "image/jpeg", QUALITY);
    };
    img.onerror = function () { resolve(file); };
    img.src = url;
  });
}

window.compressToJpeg = compressToJpeg;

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
