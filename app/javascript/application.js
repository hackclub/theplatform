// Configure your import map in config/importmap.rb. Read more: https://github.com/rails/importmap-rails

import "trix";
import "@rails/actiontext";
import { start, DirectUpload } from "@rails/activestorage";

const UPLOAD_MAX_ATTEMPTS = 3;
const UPLOAD_RETRY_DELAY_MS = 3000;

async function directUploadWithRetry(file, url, btn) {
  for (let attempt = 1; attempt <= UPLOAD_MAX_ATTEMPTS; attempt++) {
    if (attempt > 1) {
      if (btn) btn.textContent = `Upload failed — retrying (${attempt}/${UPLOAD_MAX_ATTEMPTS})…`;
      await new Promise((r) => setTimeout(r, UPLOAD_RETRY_DELAY_MS));
    }
    try {
      return await new Promise((res, rej) => {
        new DirectUpload(file, url).create((err, b) => (err ? rej(err) : res(b)));
      });
    } catch (err) {
      if (attempt === UPLOAD_MAX_ATTEMPTS) throw err;
    }
  }
}

// Must be registered before start() so this capture-phase listener fires first.
// start() also registers a capture-phase listener; whichever is registered first
// fires first. We call stopImmediatePropagation to block start() from running,
// then handle the upload ourselves with retry. form.submit() at the end is the
// native method, which doesn't fire JS submit events, so start() never sees it.
document.addEventListener(
  "submit",
  async function (e) {
    const form = e.target;
    const inputs = Array.from(
      form.querySelectorAll("input[type=file][data-direct-upload-url]"),
    ).filter((i) => i.files.length > 0 && !i.disabled);
    if (!inputs.length) return;

    e.preventDefault();
    e.stopImmediatePropagation();

    const btn = form.querySelector("[type=submit]");
    const originalText = btn && btn.textContent;
    if (btn) {
      btn.disabled = true;
      btn.textContent = "Uploading…";
    }

    try {
      for (const input of inputs) {
        const blob = await directUploadWithRetry(
          input.files[0],
          input.dataset.directUploadUrl,
          btn,
        );
        const hidden = document.createElement("input");
        hidden.type = "hidden";
        hidden.name = input.name;
        hidden.value = blob.signed_id;
        input.insertAdjacentElement("afterend", hidden);
        input.disabled = true;
      }
      if (btn) btn.textContent = "Submitting…";
      form.submit();
    } catch {
      if (btn) {
        btn.disabled = false;
        btn.textContent = originalText;
      }
      alert(
        `Error uploading file after ${UPLOAD_MAX_ATTEMPTS} attempts. Please check your connection and try again.`,
      );
    }
  },
  true,
);

// Called after our submit listener so start()'s capture-phase listener is
// registered second and never fires for forms we intercept.
start();

function compressToJpeg(file) {
  return new Promise(function (resolve) {
    var MAX = 1920,
      QUALITY = 0.82;
    var img = new Image();
    var url = URL.createObjectURL(file);
    img.onload = function () {
      URL.revokeObjectURL(url);
      var w = img.width,
        h = img.height;
      if (w > MAX || h > MAX) {
        var ratio = Math.min(MAX / w, MAX / h);
        w = Math.round(w * ratio);
        h = Math.round(h * ratio);
      }
      var canvas = document.createElement("canvas");
      canvas.width = w;
      canvas.height = h;
      canvas.getContext("2d").drawImage(img, 0, 0, w, h);
      canvas.toBlob(
        function (blob) {
          if (!blob) {
            resolve(file);
            return;
          }
          var name = file.name.replace(/\.[^.]+$/, ".jpg");
          resolve(new File([blob], name, { type: "image/jpeg", lastModified: Date.now() }));
        },
        "image/jpeg",
        QUALITY,
      );
    };
    img.onerror = function () {
      resolve(file);
    };
    img.src = url;
  });
}

window.compressToJpeg = compressToJpeg;

window.openRow = function (event, url) {
  // Skip when the click landed on a nested interactive element — let those handle themselves.
  if (
    event.target.closest(
      'a, button, input, select, textarea, label, [role="button"], [contenteditable]',
    )
  )
    return;
  if (event.ctrlKey || event.metaKey) {
    window.open(url, "_blank");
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
  if (btn) {
    btn.disabled = true;
    btn.textContent = "Compressing…";
  }

  try {
    var compressed = await compressToJpeg(file);
    if (compressionTokens.get(input) !== token) return;
    var dt = new DataTransfer();
    dt.items.add(compressed);
    input.files = dt.files;
  } finally {
    if (compressionTokens.get(input) === token) {
      if (btn) {
        btn.disabled = false;
        btn.textContent = originalLabel;
      }
    }
  }
});
