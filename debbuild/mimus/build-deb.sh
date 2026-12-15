#!/usr/bin/env bash
set -euo pipefail
component=${1:?component required}
here=$(pwd -P)
suite=$(. /etc/os-release && echo "${VERSION_CODENAME:?missing distribution codename}")
out=${PKG_OUTPUT_DIR:-$HOME/ext/pkg}
mkdir -p "$out"
out=$(realpath "$out")
work=$(mktemp -d "${TMPDIR:-/tmp}/mimus-deb.XXXXXXXX")
echo "Building $component in $work"
kernel_version=$(dpkg-parsechangelog -l"$here/debian/changelog" -S Version)
kernel_binary="$kernel_version~$suite"
inputs=("${MIMUS_INPUT:-$here/../SOURCES}" "$here/../SOURCES" "$here/../../src"
        "$here/../pg_anon/patches" "$here/../babelfish/extensions")
if [[ $component == kernel ]]; then
    package=mimus-19
    version=${kernel_version%-*}
    python3 stage.py kernel "$work/archives" "${inputs[@]}"
    tree=$work/kernel
    python3 "$work/archives/pg-source.py" mimus-19 "$work/archives" "$tree"
    sed -i 's|"PostgreSQL \$PG_VERSION on |"PostgreSQL $PG_VERSION (Mimus '"$version"') on |' "$tree/configure" "$tree/configure.ac"
    cp -a debian "$tree/"
    cat "$tree/LICENSE" "$tree/COPYRIGHT" > "$tree/debian/copyright"
    cp "$work/archives/split-sdk.sh" "$tree/debian/"
    sed -i "1s/^[^;]*;/$package ($kernel_binary) $suite;/" "$tree/debian/changelog"
else
    read -r name version module < <(awk -v c="$component" '$1 == c {print;exit}' components/versions)
    [[ $name == "$component" ]]
    # Keep the component revision separate from the exact SDK dependency.
    revision=$(awk -v c="$component" '$1 == c {print $2}' components/revisions)
    if [[ ! $revision =~ ^[1-9][0-9]*PGSTY$ ]]; then
        echo "Missing, duplicate or invalid package revision for $component" >&2
        exit 1
    fi
    package=mimus-19-$component
    tree=$work/$package-$version
    mkdir -p "$tree/sources"
    python3 stage.py "$component" "$tree/sources" "${inputs[@]}"
    cp mimus-19.sources.lock "$tree/sources/"
    mkdir -p "$tree/debian/source"
    cp debian/source/format "$tree/debian/source/"
    cp mimus-extension.sh "$tree/debian/"
    install -m 0755 components/rules "$tree/debian/rules"
    sed "s/@KERNEL_VERSION@/$kernel_binary/g" "components/$component.control" > "$tree/debian/control"
    if [[ $component == postgis ]]; then
        # PGDG builds PostGIS with Jammy's native libraries and its backports on the other suites.
        if [[ $suite == jammy ]]; then
            geos_version=3.10.2 proj_version=8.2.1 proj_library=libproj22
        else
            geos_version=3.15.1 proj_version=9.9.0 proj_library=libproj25
        fi
        sed -i -e "s/@GEOS_VERSION@/$geos_version/g" -e "s/@PROJ_VERSION@/$proj_version/g" \
            -e "s/@PROJ_LIBRARY@/$proj_library/g" "$tree/debian/control"
    fi
    echo "$module" > "$tree/debian/module"
    # Preserve the original copyright and license texts in the Debian copyright file.
    primary=$(awk -v c="$component" '$1 == c {print $3;exit}' mimus-19.sources.lock)
    archive="$tree/sources/$primary"
    mapfile -t notices < <(tar -tf "$archive" | awk -F/ 'NF == 2 && tolower($2) ~ /^(copying|copyright|license|notice|third-party-licenses|3party-legal-notices)/ && $2 != ""')
    if (( ${#notices[@]} == 0 )); then echo "missing upstream copyright in $primary" >&2; exit 1; fi
    for notice in "${notices[@]}"; do tar -xOf "$archive" "$notice"; printf '\n'; done > "$tree/debian/copyright"
    cat > "$tree/debian/changelog" <<CHANGELOG
$package ($version-$revision~$suite) $suite; urgency=medium

  * Build against the Mimus $kernel_binary SDK.

 -- $(dpkg-parsechangelog -ldebian/changelog -S Maintainer)  $(dpkg-parsechangelog -ldebian/changelog -S Date)
CHANGELOG
fi
(cd "$tree" && dpkg-buildpackage -b -us -uc)
shopt -s nullglob
outputs=("$work"/*.deb "$work"/*.ddeb "$work"/*.buildinfo "$work"/*.changes)
cp -p "${outputs[@]}" "$out/"
rm -rf "$work"
