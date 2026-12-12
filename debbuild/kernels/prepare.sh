#!/usr/bin/env bash
# Prepare one independent binary build from a pinned source tree.
set -euo pipefail
family=${PRODUCT%-*}
case "$family/$PART" in
    pgtde/core|pgtde/tde|pgtde/contrib|babelfish/core|babelfish/extensions|orioledb/core|orioledb/engine) ;;
    *) echo "unsupported component $PRODUCT/$PART" >&2; exit 2 ;;
esac
work="build-$PG_MAJOR-$PART"
[[ $1 == "$work" && $PG_MAJOR =~ ^1[6-9]$ && -n $SUITE ]]
root=$work/source
tool=../kernels/pg-source.py
version=$VERSION-${RELEASE}PGSTY~$SUITE
rm -rf -- "$work"
mkdir -p "$root"
package=$PRODUCT
case $PART in
    core)
        package=$PRODUCT-core
        python3 "$tool" "$PRODUCT" "$SOURCE_DIR" "$root"
        case $family in
            pgtde)
                sed -i 's/"PostgreSQL \$PG_VERSION on /"PostgreSQL '"$PG_VERSION"' (Percona Server for PostgreSQL '"$PG_VERSION.$PERCONA_RELEASE"') on /' "$root"/configure{,.ac} ;;
            babelfish)
                sed -E -i 's/(Babelfish|PostgreSQL) \$PG_VERSION on /PostgreSQL $PG_VERSION (Babelfish '"${VERSION//\~/-}"') on /' "$root"/configure{,.ac}
                if [[ $SUITE == resolute ]]; then
                    sed -i 's/(\*pltsql_is_partitioned_table_reloptions_allowed_hook_type)();/(*pltsql_is_partitioned_table_reloptions_allowed_hook_type)(Datum reloptions);/' "$root/src/include/access/reloptions.h"
                fi ;;
        esac
        # A builder updated by rsync may still have the former combined
        # package's install file and extension patches in debian/.
        mkdir "$root/debian"
        cp -a debian/{changelog,control*,copyright,post*,rules,source} "$root/debian/"
        if [[ $family != babelfish ]]; then
            mkdir "$root/debian/patches"
            cp debian/patches/series "$root/debian/patches/"
            while read -r file _; do
                [[ -z $file || $file == \#* ]] && continue
                cp "debian/patches/$file" "$root/debian/patches/"
            done < debian/patches/series
        fi
        cp ../kernels/split-sdk.sh "$root/debian/"
        ;;
    extensions)
        python3 "$tool" "$PRODUCT-extensions" "$SOURCE_DIR" "$root"
        cp -a extensions "$root/debian"
        if [[ $PG_MAJOR == 18 ]]; then
            cp pg18/*.patch "$root/debian/patches/"
            echo babelfish-6.2.0-pg18-tds-tls.patch >> "$root/debian/patches/series"
        fi
        for file in "$root"/contrib/babelfishpg_{common,money,tds,tsql}/Makefile; do
            sed -i '/^PG_CFLAGS += .*BBF_AFTER_WERROR_CFLAGS/! s|^\(PG_CFLAGS += .*-Werror\)|\1 $(BBF_AFTER_WERROR_CFLAGS)|' "$file"
        done
        if [[ $SUITE == resolute ]]; then
            sed -i -E 's/^([[:blank:]]*)char[[:blank:]]*\*pos;/\1const char *pos;/' "$root/contrib/babelfishpg_tds/src/backend/tds/tdsrpc.c"
        fi ;;
    engine)
        python3 "$tool" orioledb-engine "$SOURCE_DIR" "$root"
        grep -Fx "$PG_MAJOR: patches${PG_MAJOR}_$PATCHSET" "$root/.pgtags"
        cp -a engine "$root/debian" ;;
    tde)
        python3 "$tool" "$PRODUCT-tde" "$SOURCE_DIR" "$root/.pg_tde-src"
        patch -d "$root/.pg_tde-src" -p1 --fuzz=0 < patches/pgtde-wal-state.patch
        patch -d "$root/.pg_tde-src/fetools/pg$PG_MAJOR" -p1 --fuzz=0 --no-backup-if-mismatch < patches/pgtde-backup.patch
        cp -a tde "$root/debian" ;;
    contrib)
        package=$PRODUCT-contrib
        manifest="$PWD/pgtde-$PG_VERSION-contrib.sha256"
        (cd "$SOURCE_DIR" && sha256sum --check "$manifest")
        while read -r _ file; do
            case $file in
                postgis-*.tar.gz)
                    python3 "$tool" "$PRODUCT-postgis" "$SOURCE_DIR" "$root/.postgis-src"
                    continue ;;
                percona-postgis-*.patch.gz) continue ;;
                pgtde-sfcgal-config) install -m 0755 "$SOURCE_DIR/$file" "$root/.pgtde-sfcgal-config"; continue ;;
                percona-address-standardizer*) dir=address-standardizer ;;
                percona-postgis-tiger-geocoder*) dir=tiger-geocoder ;;
                percona-pgaudit*_set_user-*|set_user-*) dir=set_user ;;
                *) dir=${file#percona-}; dir=${dir%%-*} ;;
            esac
            mkdir "$root/.$dir-src"
            tar -xf "$SOURCE_DIR/$file" --strip-components=1 -C "$root/.$dir-src"
        done < "$manifest"
        for patch in patches/postgis-CVE-*.patch; do patch -p1 --fuzz=0 -d "$root/.postgis-src" < "$patch"; done
        cp -a contrib "$root/debian" ;;
esac
meta="$root/debian"
if [[ $PART != core ]]; then
    cp debian/copyright "$meta/"
    cp -R debian/source "$meta/"
fi
if [[ -f $meta/control.in ]]; then mv "$meta/control.in" "$meta/control"; fi
# Keep migration bounds fixed when a later upgrade changes the kernel revision.
case "$PRODUCT" in
    orioledb-*) first_split=1.10.3-3PGSTY~ ;;
    babelfish-17) first_split=5.7.0-3PGSTY~ ;;
    babelfish-18) first_split=6.2.0-4PGSTY~ ;;
    babelfish-19) first_split=7.0.0~alpha1-2PGSTY~ ;;
    pgtde-18) first_split=18.7-5PGSTY~ ;;
    pgtde-19) first_split=19.0-5PGSTY~ ;;
esac
# Only substitute package metadata, never patch bodies or upstream sources.
for file in "$meta"/{control,rules,copyright,install,lintian-overrides}; do
    [[ -f $file ]] || continue
    sed -i -e "s|@PG_MAJOR@|$PG_MAJOR|g" -e "s|@PG_VERSION@|$PG_VERSION|g" \
      -e "s|@BBF_VERSION@|$VERSION|g" -e "s|@VERSION@|$VERSION|g" \
      -e "s|@PGTDE_VERSION@|${PGTDE_VERSION:-}|g" -e "s|@PERCONA_RELEASE@|${PERCONA_RELEASE:-}|g" \
      -e "s|@KERNEL_VERSION@|$version|g" -e "s|@FIRST_SPLIT@|$first_split|g" \
      -e "s|@PATCHSET@|${PATCHSET:-}|g" -e "s|@PRODUCT@|$PRODUCT|g" -e "s|@PACKAGE@|$package|g" "$file"
done
if [[ $family == pgtde ]]; then
    sed -e "s|@PERCONA_RELEASE@|$PERCONA_RELEASE|g" -e "s|pgtde-@PG_MAJOR@|$package|g" -e "s|@PG_VERSION@|$PG_VERSION|g" \
        -e "s|@PGTDE_VERSION@|$PGTDE_VERSION|g" -e "s|@PKG_REV@|${RELEASE}PGSTY~$SUITE|g" debian/changelog > "$meta/changelog.new"
    mv "$meta/changelog.new" "$meta/changelog"
else
    cat > "$meta/changelog" <<EOF
$package ($version) $SUITE; urgency=medium

  * Build $PART for PostgreSQL $PG_VERSION using the matched kernel and SDK.

 -- Ruohang Feng <rh@vonng.com>  Sat, 12 Dec 2026 19:00:00 +0800
EOF
fi

# Preserve the old package history only for the original binary package name.
if [[ $PART == engine ]]; then
    echo >> "$meta/changelog"
    sed "s/^orioledb-18 /$package /" debian/changelog >> "$meta/changelog"
elif [[ $PART == extensions ]]; then
    append_history() {
        echo >> "$meta/changelog"
        sed -e "s|@DEB_VERSION@|$VERSION-${2}PGSTY|g" -e "s|@CODENAME@|$SUITE|g" \
            -e "s|@PG_MAJOR@|$PG_MAJOR|g" -e "s|@PG_VERSION@|$PG_VERSION|g" \
            -e "s|@BBF_VERSION@|$VERSION|g" "$1" >> "$meta/changelog"
    }
    case $PG_MAJOR in
        19) append_history changelog 1 ;;
        18) append_history changelog 3; append_history pg18/changelog 2; append_history debian/changelog 1 ;;
        17) append_history changelog 2; append_history debian/changelog 1 ;;
    esac
fi
