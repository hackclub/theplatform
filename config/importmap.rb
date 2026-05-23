# Pin npm packages by running ./bin/importmap

pin "application"
pin "mapkick/bundle", to: "mapkick.bundle.js"
pin "underscore", to: "https://cdn.jsdelivr.net/npm/underscore@1.13.6/underscore-min.js"
pin "markerclustererplus", to: "https://cdn.jsdelivr.net/npm/markerclustererplus@2.1.4/dist/markerclusterer.min.js"
pin "trix"
pin "@rails/actiontext", to: "actiontext.esm.js"
pin "@rails/activestorage", to: "@rails--activestorage.js", preload: true
