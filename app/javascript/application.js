// Configure your import map in config/importmap.rb. Read more: https://github.com/rails/importmap-rails

import "trix"
import "@rails/actiontext"

const csrfToken = document.querySelector('meta[name="csrf-token"]').getAttribute('content');

function pingPosition() {
  if (navigator.geolocation) {
    navigator.geolocation.getCurrentPosition((position) => {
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
      })
    });
  }
}

pingPosition();
setInterval(pingPosition, 60*1000)
