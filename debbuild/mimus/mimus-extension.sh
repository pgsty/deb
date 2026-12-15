#!/usr/bin/env bash
# Shared by the Mimus RPM specs and Debian rules. Run in a private build tree.
set -euo pipefail
action=$1
component=$2
input=$(realpath "$3")
jobs=${MIMUS_JOBS:-1}
root=$PWD
prefix=/usr/mimus-19
export PG_CONFIG=$prefix/bin/pg_config PG_SRC=$prefix/lib/postgresql/pgxs USE_PGXS=1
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
    # Only the current component's lock entries select replay. RPM SOURCES
    # may also contain helpers and patches staged for other components.
    if [[ " ${files[*]} " == *".patch.gz "* ]]; then
        python3 "$input/pg-source.py" "mimus-19-$component" "$input" source
    else
        unpack "${files[0]}" source
    fi
    case $component in
        babelfish)
            test -s "$PG_SRC/src/backend/parser/gram.y"
            tsql=source/contrib/babelfishpg_tsql
            tests=source/contrib/babelfishpg_tds/src/backend/fault_injection
            cp "$input/mimus-babelfish-fault-injection.c" "$tests/fault_injection_stub.c"
            mv "$tests/fault_injection_tests.c" "$tests/fault_injection_tests.c.disabled"
            sed -i 's|^OBJS += antlr/libantlr_tsql.a$|SHLIB_LINK += antlr/libantlr_tsql.a\nSHLIB_PREREQS += antlr/libantlr_tsql.a|' "$tsql/Makefile"
            sed -i 's|/usr/local/include/antlr4-runtime|/usr/include/antlr4-runtime|g' "$tsql/antlr/CMakeLists.txt" "$tsql/Makefile"
            ;;
        documentdb)
            unpack "${files[1]}" decimal
            unpack "${files[2]}" bson
            patch -d source -p1 --fuzz=0 < "$input/${files[3]}"
            ;;
        anon)
            for patchfile in "${files[@]:1}"; do patch -d source -p1 --fuzz=0 < "$input/$patchfile"; done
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
if command -v llvm-config >/dev/null; then PATH="$(llvm-config --bindir):$PATH"; fi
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
documentdb)
    private="$root/local"
    export PKG_CONFIG_PATH="$private/lib/pkgconfig${PKG_CONFIG_PATH:+:$PKG_CONFIG_PATH}"
    if [[ $action == build ]]; then
        decimal="$root/decimal/LIBRARY"
        make -j"$jobs" -C "$decimal" CFLAGS="${CFLAGS:-} -fPIC -fno-lto" _CFLAGS_OPT=-fPIC CC=gcc CALL_BY_REF=0 GLOBAL_RND=0 GLOBAL_FLAGS=0 UNCHANGED_BINARY_FLAGS=0
        mkdir -p "$private/lib/pkgconfig"
        cat > "$private/lib/pkgconfig/intelmathlib.pc" <<PC
Name: intelmathlib
Description: Intel decimal floating point library
Version: 2.0
Cflags: -I$decimal/src
Libs: -L$decimal -lbid
PC
        cmake -S "$root/bson" -B "$root/bson-build" -DCMAKE_INSTALL_PREFIX="$private" -DCMAKE_INSTALL_LIBDIR=lib \
            -DCMAKE_BUILD_TYPE=Release -DCMAKE_POSITION_INDEPENDENT_CODE=ON -DENABLE_MONGOC=OFF \
            -DENABLE_TESTS=OFF -DENABLE_EXAMPLES=OFF
        cmake --build "$root/bson-build" --parallel "$jobs"
        cmake --install "$root/bson-build"
        echo '{ local: _end; __end__; _edata; edata; _etext; etext; __bss_start; __bss_start__; __bss_end__; };' > "$root/elf.map"
    fi
    ldflags="$("$PG_CONFIG" --ldflags) -Wl,--version-script=$root/elf.map"
    if printf 'int main(void){return 0;}' | cc -x c - -Wl,--undefined-version -o /dev/null 2>/dev/null; then ldflags+=" -Wl,--undefined-version"; fi
    # DocumentDB builds in GNU99. A PG19 SDK configured in GNU23 can expose
    # the bare C23 keyword where GNU99 needs GCC's equivalent builtin.
    sdk_config="$("$PG_CONFIG" --includedir-server)/pg_config.h"
    doc_opts=(PG_CONFIG="$PG_CONFIG" LDFLAGS="$ldflags")
    if grep -qx '#define HAVE_TYPEOF_UNQUAL 1' "$sdk_config" && ! grep -q '^#define typeof_unqual ' "$sdk_config"; then
        doc_opts+=(COPT="${COPT:-} -Dtypeof_unqual=__typeof_unqual__")
    fi
    for ext in pg_documentdb_core pg_documentdb pg_documentdb_extended_rum; do build_make -C "$ext" "${doc_opts[@]}"; done
    ;;
anon|vchord)
    export PATH="$HOME/.cargo/bin:$PATH"
    export RUSTUP_TOOLCHAIN=${RUSTUP_TOOLCHAIN:-1.100.1}
    export CARGO_TARGET_DIR="$root/target" PGRX_HOME="$root/pgrx"
    export PGRX_PG_CONFIG_PATH="$PG_CONFIG"
    export RUSTFLAGS="${RUSTFLAGS:-} -C link-arg=-Wl,--no-gc-sections"
    export CARGO_PROFILE_RELEASE_DEBUG=2 CARGO_PROFILE_RELEASE_STRIP=none
    if [[ $action == build ]]; then
        sha256sum Cargo.lock > "$root/cargo-lock.sha256"
        cargo fetch --locked
        export CARGO_NET_OFFLINE=true
        if [[ $component == anon ]]; then
            [[ $(cargo pgrx --version) == *' 0.20.1' ]]
            cargo pgrx init --pg19="$PG_CONFIG" --no-run
            cargo pgrx package --no-default-features --features pg19 --pg-config "$PG_CONFIG"
        else
            echo 'faf0b707aba2572d5f9569fcfe955901f332a9d812742ea17f8c13b4ad15172d  Cargo.lock' | sha256sum -c -
            clang_version=$(clang -dumpversion)
            if (( ${clang_version%%.*} < 16 )); then
                # Debian 12 and Ubuntu 22.04 can install Clang 19 alongside the system compiler.
                clang_version=19
                export CC=clang-19 CXX=clang++-19
            else
                export CC=clang CXX=clang++
            fi
            # pgrx checks the compiler against the loaded libclang when multiple LLVM versions coexist.
            clang_libdir=/usr/lib/llvm-${clang_version%%.*}/lib
            if [[ -d $clang_libdir ]]; then export LIBCLANG_PATH="$clang_libdir"; fi
            CLANG_PATH=$(command -v "$CC")
            export CLANG_PATH CLANG_NO_DEFAULT_CONFIG=1
            make build PG_CONFIG="$PG_CONFIG"
        fi
        sha256sum -c "$root/cargo-lock.sha256"
    elif [[ $component == anon ]]; then
        cp -a "$CARGO_TARGET_DIR/release/anon-pg19/." "$dest/"
        datadir="$dest$("$PG_CONFIG" --sharedir)/extension/anon"
        mkdir -p "$datadir"
        cp -a data/*.csv data/en_US/fake/*.csv data/en_US data/fr_FR "$datadir/"
    else make PG_CONFIG="$PG_CONFIG" DESTDIR="$dest" install
    fi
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
        babelfish) install -m 0644 THIRD-PARTY-LICENSES.txt "$licenses/" ;;
        pgtde) copy_licenses subprojects/libkmip "$licenses/libkmip" ;;
        documentdb)
            cp -a licenses "$licenses/"
            copy_licenses "$root/decimal" "$licenses/decimal"
            copy_licenses "$root/bson" "$licenses/bson"
            for notice in src/libbson/THIRD_PARTY_NOTICES src/libbson/src/jsonsl/LICENSE; do
                install -D -m 0644 "$root/bson/$notice" "$licenses/bson/$notice"
            done
            ;;
    esac
fi
