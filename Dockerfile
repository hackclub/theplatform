# syntax=docker/dockerfile:1

FROM dhi.io/ruby:4-dev AS build

WORKDIR /rails

ENV RAILS_ENV="production" \
    BUNDLE_DEPLOYMENT="1" \
    BUNDLE_PATH="/usr/local/bundle" \
    BUNDLE_WITHOUT="development:test" \
    BUNDLE_VERSION="system"

RUN apt-get update -qq && \
    apt-get install --no-install-recommends -y libvips42 libyaml-dev pkg-config && \
    rm -rf /var/lib/apt/lists /var/cache/apt/archives

COPY --from=dhi.io/bun:1-dev /usr/bin/bun /usr/local/bin/bun

COPY Gemfile Gemfile.lock ./
RUN bundle install && \
    rm -rf ~/.bundle/ "${BUNDLE_PATH}"/ruby/*/cache "${BUNDLE_PATH}"/ruby/*/bundler/gems/*/.git && \
    bundle exec bootsnap precompile -j 1 --gemfile

COPY package.json bun.lock ./
RUN bun install --frozen-lockfile

COPY . .

RUN bun run build:css && \
    rm -rf node_modules && \
    bundle exec bootsnap precompile -j 1 app/ lib/ && \
    SECRET_KEY_BASE_DUMMY=1 ruby bin/rails assets:precompile

# the runtime image has no libvips, so ship it and the libs it needs that the runtime lacks
RUN mkdir -p /opt/vips /opt/jemalloc && \
    cp -L /usr/lib/*-linux-gnu/libjemalloc.so.2 /opt/jemalloc/ && \
    lib=$(ls /usr/lib/*-linux-gnu/libvips.so.42) && \
    for f in "$lib" $(ldd "$lib" | awk '/=>/ { print $3 }'); do \
      case "$(basename "$f")" in libc.so*|libm.so*|ld-linux*|libpthread*|libdl.so*|librt.so*|libstdc++*|libgcc_s*) ;; \
      *) cp -L "$f" /opt/vips/ ;; esac; \
    done

FROM dhi.io/ruby:4

WORKDIR /rails

ENV RAILS_ENV="production" \
    BUNDLE_DEPLOYMENT="1" \
    BUNDLE_PATH="/usr/local/bundle" \
    BUNDLE_WITHOUT="development:test" \
    BUNDLE_VERSION="system" \
    PORT="3000" \
    LD_LIBRARY_PATH="/opt/vips" \
    LD_PRELOAD="/opt/jemalloc/libjemalloc.so.2"

COPY --from=build /opt/vips /opt/vips
COPY --from=build /opt/jemalloc /opt/jemalloc
COPY --from=build --chown=65532:65532 /usr/local/bundle /usr/local/bundle
COPY --from=build --chown=65532:65532 /rails /rails

USER 65532:65532

EXPOSE 3000
HEALTHCHECK --interval=30s --timeout=5s --start-period=60s CMD ["ruby", "-rnet/http", "-e", "exit Net::HTTP.get_response(URI('http://127.0.0.1:3000/up')).is_a?(Net::HTTPSuccess)"]
ENTRYPOINT ["ruby", "bin/docker-entrypoint"]
CMD ["ruby", "bin/rails", "server"]
