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
