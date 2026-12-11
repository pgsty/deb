#!/usr/bin/env bash
set -euo pipefail
prefix=/usr/mimus-19
jobs=${2:-1}
case "$1" in
build)
    if command -v llvm-config >/dev/null; then
        export PATH="$(llvm-config --bindir):$PATH"
    fi
    ./configure --prefix="$prefix" --with-llvm --with-ssl=openssl --with-libxml \
        --with-libxslt --with-icu --with-uuid=e2fs --with-lz4 --with-zstd \
        --with-liburing --with-libnuma --with-libcurl --with-gssapi --with-ldap \
        --with-pam --with-selinux --with-systemd --with-perl --with-python --with-tcl \
        --enable-nls --enable-dtrace --enable-tap-tests --with-system-tzdata=/usr/share/zoneinfo
    MAKELEVEL=0 make -C src/backend -j"$jobs" submake-generated-headers
    MAKELEVEL=0 make -j"$jobs"
    make -j"$jobs" -C contrib
    ;;
install)
    stage="$PWD/.mimus-install"
    rm -rf "$stage"
    mkdir -p "$stage"/{runtime,sdk,contrib}
    make -j"$jobs" DESTDIR="$stage/runtime" install
    make -j"$jobs" -C contrib DESTDIR="$stage/contrib" install
    base="$stage/runtime$prefix"
    licenses="$base/share/mimus/licenses/kernel"
    mkdir -p "$licenses"
    cp -p COPYRIGHT* LICENSE* "$licenses/"
    sdk="$stage/sdk$prefix"
    mkdir -p "$sdk/lib/postgresql"
    mv "$base/include" "$sdk/"
    mv "$base/lib/postgresql/pgxs" "$sdk/lib/postgresql/"
    mv "$base"/lib/*.a "$sdk/lib/"
    for link in "$base"/lib/*.so; do
        if [[ -L "$link" ]]; then mv "$link" "$sdk/lib/"; fi
    done
    if [[ -d "$base/lib/pkgconfig" ]]; then mv "$base/lib/pkgconfig" "$sdk/lib/"; fi
    ;;
*) echo "usage: $0 build|install [jobs]" >&2; exit 2 ;;
esac
