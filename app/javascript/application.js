// Configure your import map in config/importmap.rb. Read more: https://github.com/rails/importmap-rails

import "trix"
import "@rails/actiontext"
import { start } from "@rails/activestorage"

start()

// Extract the raw APP1 (EXIF) segment bytes from a JPEG file, or null if absent.
function extractJpegExif(srcBytes) {
  var i = 2; // skip SOI FF D8
  while (i + 3 < srcBytes.length) {
    if (srcBytes[i] !== 0xFF) break;
    var marker = srcBytes[i + 1];
    var segLen = (srcBytes[i + 2] << 8) | srcBytes[i + 3];
    if (marker === 0xE1) return srcBytes.slice(i, i + 2 + segLen); // APP1
    if (marker === 0xDA || marker === 0xD9) break; // SOS / EOI
    i += 2 + segLen;
  }
  return null;
}

// Patch the EXIF orientation tag in-place to `value` (1 = normal/upright).
// Canvas drawImage already applies visual rotation, so the tag must be reset
// to avoid double-rotation in viewers that honour EXIF orientation.
function patchExifOrientation(app1, value) {
  if (app1.length < 14) return;
  var hdr = String.fromCharCode(app1[4], app1[5], app1[6], app1[7]);
  if (hdr !== "Exif") return;
  var t = 10; // tiff header offset inside app1
  var le = app1[t] === 0x49; // "II" = little-endian
  function r16(o) { return le ? (app1[o] | (app1[o+1] << 8)) : ((app1[o] << 8) | app1[o+1]); }
  function r32(o) { return (le ? (app1[o] | (app1[o+1]<<8) | (app1[o+2]<<16) | (app1[o+3]<<24)) : ((app1[o]<<24) | (app1[o+1]<<16) | (app1[o+2]<<8) | app1[o+3])) >>> 0; }
  var ifd = t + r32(t + 4);
  var n = r16(ifd);
  for (var j = 0; j < n; j++) {
    var e = ifd + 2 + j * 12;
    if (r16(e) === 0x0112) { // Orientation tag
      if (le) { app1[e+8] = value & 0xFF; app1[e+9] = 0; }
      else    { app1[e+8] = 0; app1[e+9] = value & 0xFF; }
      return;
    }
  }
}

// Splice `exifSegment` into a canvas-produced JPEG blob, replacing any JFIF
// APP0 header so the result is a clean EXIF JPEG.
function spliceExifIntoJpeg(exifSegment, destBytes) {
  // Skip any APP0 (JFIF) segments that canvas may have emitted.
  var start = 2;
  while (start + 3 < destBytes.length && destBytes[start] === 0xFF && destBytes[start+1] === 0xE0) {
    start += 2 + ((destBytes[start+2] << 8) | destBytes[start+3]);
  }
  var out = new Uint8Array(2 + exifSegment.length + destBytes.length - start);
  out.set(destBytes.slice(0, 2));
  out.set(exifSegment, 2);
  out.set(destBytes.slice(start), 2 + exifSegment.length);
  return new Blob([out], { type: "image/jpeg" });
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
        // Preserve EXIF from the original file if it was a JPEG.
        if (!file.type.startsWith("image/jpeg") && !file.type.startsWith("image/jpg")) {
          resolve(new File([blob], name, { type: "image/jpeg", lastModified: Date.now() }));
          return;
        }
        Promise.all([file.arrayBuffer(), blob.arrayBuffer()]).then(function(bufs) {
          var exif = extractJpegExif(new Uint8Array(bufs[0]));
          if (!exif) {
            resolve(new File([blob], name, { type: "image/jpeg", lastModified: Date.now() }));
            return;
          }
          patchExifOrientation(exif, 1);
          var finalBlob = spliceExifIntoJpeg(exif, new Uint8Array(bufs[1]));
          resolve(new File([finalBlob], name, { type: "image/jpeg", lastModified: Date.now() }));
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
