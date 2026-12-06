#!/usr/bin/env bash
# Shared by the Mimus RPM specs and Debian rules. Run in a private build tree.
set -euo pipefail
action=$1
component=$2
input=$(realpath "$3")
jobs=${MIMUS_JOBS:-1}
root=$PWD
prefix=/usr/mimus-19
export PG_CONFIG=$prefix/bin/pg_config PG_SRC=$root/kernel USE_PGXS=1
export PATH="$prefix/bin:$PATH"
export cmake=/usr/bin/cmake
unpack() {
    local file=$1 directory=$2 strip=${3:-1}
    mkdir -p "$directory"
    tar -xf "$input/$file" -C "$directory" --strip-components="$strip"
}

if [[ $action == prepare ]]; then
    mapfile -t files < <(awk -v name="$component" '$1 == name {print $3}' "$input/mimus-19.sources.lock")
    test "${#files[@]}" -gt 0
    (cd "$input" && awk -v name="$component" '$1 == name {print $2 "  " $3}' mimus-19.sources.lock | sha256sum -c -)
    unpack "${files[0]}" source
    case $component in
        pgtde) unpack "${files[1]}" source/subprojects/libkmip 3 ;;
        babelfish)
            unpack "${files[1]}" kernel
            tsql=source/contrib/babelfishpg_tsql
            tests=source/contrib/babelfishpg_tds/src/backend/fault_injection
            cp "$input/${files[2]}" "$tests/fault_injection_stub.c"
            mv "$tests/fault_injection_tests.c" "$tests/fault_injection_tests.c.disabled"
            sed -i 's|^OBJS += antlr/libantlr_tsql.a$|SHLIB_LINK += antlr/libantlr_tsql.a\nSHLIB_PREREQS += antlr/libantlr_tsql.a|' "$tsql/Makefile"
            sed -i 's|/usr/local/include/antlr4-runtime|/usr/include/antlr4-runtime|g' "$tsql/antlr/CMakeLists.txt" "$tsql/Makefile"
            ;;
    esac
    exit 0
fi

[[ $action == build || $action == install ]] || exit 2
test -x "$PG_CONFIG"
test -f "$("$PG_CONFIG" --pgxs)"
cd source
# PGXS records the LLVM version chosen by the kernel. Debian installs tools in
# a versioned bindir that is often absent from the ordinary build PATH.
if command -v llvm-config >/dev/null; then export PATH="$(llvm-config --bindir):$PATH"; fi
if [[ $action == install ]]; then
    dest=$(realpath -m "${4:?missing DESTDIR}")
    mkdir -p "$dest"
fi
build_make() {
    if [[ $action == build ]]; then make -j"$jobs" "$@"
    else make "$@" DESTDIR="$dest" install
    fi
}

case "$component" in
pgtde)
    if [[ $action == build ]]; then
        meson setup "$root/tde-build" --buildtype=plain -Dpg_config="$PG_CONFIG"
        ninja -C "$root/tde-build" -j"$jobs"
    else DESTDIR="$dest" ninja -C "$root/tde-build" install
    fi
    ;;
babelfish)
    export PG_CFLAGS="${PG_CFLAGS:-} -Wno-error=date-time"
    export PG_CXXFLAGS="${PG_CXXFLAGS:-} -Wno-error=date-time"
    export ANTLR4_RUNTIME_INCLUDE_DIR=/usr/include/antlr4-runtime
    if [[ -d /usr/lib64 && -f /usr/lib64/libantlr4-runtime.so ]]; then antlr_libdir=/usr/lib64
    else antlr_libdir=/usr/lib/$(gcc -print-multiarch)
    fi
    opts=(PG_CONFIG="$PG_CONFIG" ANTLR4_RUNTIME_LIB_DIR="$antlr_libdir" BITCODE_CXXFLAGS="-std=c++17 -I/usr/include/antlr4-runtime -Wno-register")
    if [[ $action == build ]]; then
        make -C contrib/babelfishpg_tsql "${opts[@]}" src/pltsql_node/pltsql_nodetags.h src/pl_gram.h src/backend_parser/gram-backend.h src/backend_parser/kwlist_d.h
        make -j"$jobs" -C contrib/babelfishpg_tsql "${opts[@]}" antlr/libantlr_tsql.a
    fi
    for ext in money common tds tsql; do build_make -C "contrib/babelfishpg_$ext" "${opts[@]}"; done
    ;;
postgis)
    if [[ $action == build ]]; then
        ./configure --prefix="$prefix" --with-pgconfig="$PG_CONFIG" --without-raster --without-sfcgal --without-address-standardizer
    fi
    build_make
    ;;
*) build_make PG_CONFIG="$PG_CONFIG" OPTFLAGS= ;;
esac

if [[ $action == install ]]; then
    licenses="$dest$prefix/share/mimus/licenses/$component"
    mkdir -p "$licenses"
    copy_licenses() {
        mkdir -p "$2"
        find "$1" -maxdepth 1 -type f \( -iname 'license*' -o -iname 'copying*' -o -iname 'copyright*' -o -iname '*notice*' \) -exec cp -p {} "$2/" \;
    }
    copy_licenses . "$licenses"
    case $component in
        pgtde) copy_licenses subprojects/libkmip "$licenses/libkmip" ;;
    esac
fi
