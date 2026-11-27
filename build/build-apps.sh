#!/bin/bash
# Build the applications into out/apps/<name>/ (a tree that is copied into the
# root file system), and fetch the NDI runtime. An application is rebuilt only
# when its source (commit, submodules or local changes) has changed. Caches for
# cargo, Go and npm are kept in cache/.
set -euo pipefail
cd "$(dirname "$0")/.."
TOP=$PWD
CACHE=$TOP/cache
OUT=$TOP/out/apps
mkdir -p "$CACHE/stamps" "$OUT"

export CARGO_HOME=$CACHE/cargo
export GOMODCACHE=$CACHE/go-mod GOCACHE=$CACHE/go-build GOFLAGS=-modcacherw GOTOOLCHAIN=local
export npm_config_cache=$CACHE/npm npm_config_update_notifier=false npm_config_fund=false npm_config_audit=false
export NUXT_TELEMETRY_DISABLED=1 CI=1

# Rebuild <name> with <function> when the state of <dir> changed.
build() {
    local name=$1 dir=$2 fn=$3 key
    key=$( { git -C "$dir" rev-parse HEAD; git -C "$dir" submodule status --recursive;
             git -C "$dir" status --porcelain --ignore-submodules=none -uno; } | sha256sum | cut -d' ' -f1)
    if [ -d "$OUT/$name" ] && [ "$(cat "$CACHE/stamps/$name" 2>/dev/null)" = "$key" ]; then
        echo "==> $name: up to date"
        return
    fi
    echo "==> $name: building"
    rm -rf "$OUT/$name" "$CACHE/stamps/$name"
    local D=$OUT/$name.tmp
    rm -rf "$D" && mkdir -p "$D"
    (cd "$dir" && "$fn" "$D")
    mv "$D" "$OUT/$name"
    echo "$key" > "$CACHE/stamps/$name"
}

moip_toolkit() {
    local D=$1
    make VERSION="$(git describe --tags --always)" all
    (cd frontend && npm ci && npm run build)
    install -D -m 755 bin/moip "$D/usr/bin/moip"
    install -D -m 755 bin/moip-engine "$D/usr/bin/moip-engine"
    mkdir -p "$D/usr/share/moip-toolkit"
    cp -r frontend/.output/public "$D/usr/share/moip-toolkit/public"
}

booth_display() {
    local D=$1
    npm --prefix controller/frontend ci
    make build
    install -D -m 755 controller/bin/display-controller "$D/usr/bin/display-controller"
    install -D -m 755 controller/bin/booth-core "$D/usr/bin/booth-core"
    install -D -m 644 config.yaml "$D/usr/share/booth-display/config.yaml"
}

dmxctl() {
    local D=$1
    # fail instead of embedding the "not built" placeholder of the web panel
    DMXCTL_REQUIRE_WEB=1 cargo build --release --locked
    install -D -m 755 target/release/dmxctl "$D/usr/bin/dmxctl"
}

build moip-toolkit apps/moip-toolkit moip_toolkit
build booth-display apps/booth-display booth_display
build dmxctl apps/dmxctl dmxctl

# NDI runtime (libndi.so.6) from the official NDI SDK for Linux. The installer is
# kept in cache/ndi; delete it (or run `make update-ndi`) to fetch the latest SDK.
# Running the build accepts the NDI SDK license.
ndi() {
    local sdk=$CACHE/ndi/Install_NDI_SDK_v6_Linux.tar.gz tmp
    if [ ! -f "$sdk" ]; then
        mkdir -p "$CACHE/ndi"
        curl -fL --retry 5 -o "$sdk.tmp" https://downloads.ndi.tv/SDK/NDI_SDK_Linux/Install_NDI_SDK_v6_Linux.tar.gz
        mv "$sdk.tmp" "$sdk"
    fi
    local key; key=$(sha256sum "$sdk" | cut -d' ' -f1)
    if [ -d "$OUT/ndi" ] && [ "$(cat "$CACHE/stamps/ndi" 2>/dev/null)" = "$key" ]; then
        echo "==> ndi: up to date"
        return
    fi
    echo "==> ndi: installing the runtime"
    tmp=$(mktemp -d)
    tar -C "$tmp" -xzf "$sdk"
    (cd "$tmp" && { yes || true; } | PAGER=cat sh Install_NDI_SDK_v6_Linux.sh >/dev/null)
    local S="$tmp/NDI SDK for Linux"
    rm -rf "$OUT/ndi"
    mkdir -p "$OUT/ndi/usr/local/lib" "$OUT/ndi/usr/share/doc/libndi"
    cp -P "$S"/lib/x86_64-linux-gnu/libndi.so.6* "$OUT/ndi/usr/local/lib/"
    find "$S" -maxdepth 1 -type f -iname '*licen*' -exec cp {} "$OUT/ndi/usr/share/doc/libndi/" \;
    rm -rf "$tmp"
    echo "$key" > "$CACHE/stamps/ndi"
}
ndi
