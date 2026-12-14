# Grimoire in a container: a headless X server, a software Vulkan driver, and
# noVNC, so the desktop app runs on a server and is used from a browser.
#
#   docker build -f deploy/docker/Dockerfile -t grimoire:0.1.0 .
#
# Build it from the repository root. The release build needs NASM (the AVIF
# decoder), GTK 3 (the tray icon and menus), ALSA and PulseAudio headers
# (speech), and the wasm32-wasip2 target for the shipped plugins.

FROM rust:1.99.1-bookworm AS build
WORKDIR /src

# The system libraries `scripts/install-linux-build-deps.sh` installs, plus
# what a cargo release build needs on a bare image.
RUN apt-get update && apt-get install -y --no-install-recommends \
        build-essential pkg-config nasm cmake git ca-certificates \
        libasound2-dev libpulse-dev libgtk-3-dev \
    && rm -rf /var/lib/apt/lists/*

# The first-party plugins are WebAssembly components built for this target.
RUN rustup target add wasm32-wasip2

COPY . .

# `--locked` keeps the build on the lockfile the fork commits.
RUN cargo build --release --locked -p desktop \
    && bash scripts/build-shipped-plugins.sh

# ---------------------------------------------------------------------------

FROM debian:bookworm-slim

ENV DEBIAN_FRONTEND=noninteractive

# Runtime: the libraries the .deb declares as its dependencies
# (`[package.metadata.packager.deb]` in apps/desktop/Cargo.toml), the software
# Vulkan driver wgpu falls back to without a GPU, and the X/VNC stack.
RUN apt-get update && apt-get install -y --no-install-recommends \
        libxkbcommon-x11-0 libxcursor1 libxrandr2 libxi6 \
        libegl1 libvulkan1 libgtk-3-0 \
        libasound2 libpulse0 libayatana-appindicator3-1 \
        mesa-vulkan-drivers libgl1-mesa-dri \
        xvfb x11vnc novnc websockify xauth \
        fontconfig fonts-dejavu-core dbus-x11 \
        ca-certificates curl tini \
    && rm -rf /var/lib/apt/lists/*

RUN useradd --uid 10001 --create-home --shell /bin/bash grimoire \
    && install -d -o grimoire -g grimoire \
        /data/appdata /data/cache /data/config /data/work /workspace \
        /usr/local/lib/grimoire

COPY --from=build /src/target/release/grimoire /usr/local/bin/grimoire
# `resources_dir()` reads `/usr/local/lib/<binary>/plugins` on Linux, which is
# where a .deb puts them too.
COPY --from=build /src/apps/desktop/packaging/plugins /usr/local/lib/grimoire/plugins
COPY deploy/docker/entrypoint.sh /usr/local/bin/grimoire-entrypoint

RUN chmod 0755 /usr/local/bin/grimoire /usr/local/bin/grimoire-entrypoint \
    && chown -R grimoire:grimoire /usr/local/lib/grimoire

USER grimoire
WORKDIR /workspace

# wgpu without a GPU: Mesa's lavapipe Vulkan driver, and Mesa's GL as the
# fallback. XDG_* keeps everything the app writes inside the /data volume.
ENV DISPLAY=:99 \
    XDG_DATA_HOME=/data/appdata \
    XDG_CACHE_HOME=/data/cache \
    XDG_CONFIG_HOME=/data/config \
    XDG_RUNTIME_DIR=/tmp/grimoire-runtime \
    LIBGL_ALWAYS_SOFTWARE=1 \
    GALLIUM_DRIVER=llvmpipe \
    GRIMOIRE_WORKSPACE=/workspace

EXPOSE 6080

HEALTHCHECK --interval=15s --timeout=5s --start-period=60s --retries=4 \
    CMD curl -fsS http://127.0.0.1:6080/vnc.html -o /dev/null || exit 1

ENTRYPOINT ["/usr/bin/tini", "--", "/usr/local/bin/grimoire-entrypoint"]
