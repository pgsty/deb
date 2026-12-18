#!/usr/bin/env bash
# Build the external IvorySQL modules for exactly one private server ABI.
set -Eeuo pipefail

PGROOT="${IVORYSQL_ROOT:-/usr/ivory-18}"
PG_MAJOR="${PGROOT##*-}"
PG_CONFIG="${PGROOT}/bin/pg_config"
JOBS="${IVORYSQL_BUILD_JOBS:-${RPM_BUILD_NCPUS:-4}}"
SOURCE_DIR="${PWD}/sources"
WORK_DIR="${PWD}/work"
STAGE_DIR="${PWD}/stage"
LOG_DIR="${PWD}/logs"
SFCGAL_CONFIG="${PWD}/sfcgal-config-pkgconf"
export PATH="${PGROOT}/bin:${PATH}" PG_CONFIG

fail() {
  printf '[FAIL] %s\n' "$*" >&2
  exit 1
}

require_file() {
  [[ -f "$1" ]] || fail "missing file: $1"
}

run_step() {
  local name="$1"
  local status
  shift
  printf '[BUILD] %s\n' "${name}"
  set +e
  (set -Eeuo pipefail; set -x; "$@") >"${LOG_DIR}/${name}.log" 2>&1
  status=$?
  set -e
  if [[ "${status}" -ne 0 ]]; then
    tail -100 "${LOG_DIR}/${name}.log" >&2
    fail "${name}; full log: ${LOG_DIR}/${name}.log"
  fi
  printf '[ OK ] %s\n' "${name}"
}

build_pgxs() {
  local directory="$1"
  shift
  make -C "${directory}" -j"${JOBS}" PG_CONFIG="${PG_CONFIG}" USE_PGXS=1 "$@"
  make -C "${directory}" PG_CONFIG="${PG_CONFIG}" USE_PGXS=1 \
    DESTDIR="${STAGE_DIR}" "$@" install
}

build_pgagent() {
  local source="${WORK_DIR}/pgagent"
  local build="${source}/build-ivory"
  mkdir -p "${build}"
  (
    cd "${build}"
    cmake \
      -DMAJOR_VERSION=4 \
      -DMINOR_VERSION=2 \
      -DPGAGENT_SOURCE_DIR="${source}" \
      -P "${source}/cmake/MakeExt.cmake"
  )
  install -d "${STAGE_DIR}${PGROOT}/share/postgresql/extension"
  install -m 0644 "${build}/pgagent--4.2.sql" "${build}/pgagent.control" \
    "${STAGE_DIR}${PGROOT}/share/postgresql/extension/"
}

build_pg_jieba() {
  local source="${WORK_DIR}/pg_jieba"
  local build="${source}/build-ivory"
  cmake -S "${source}" -B "${build}" \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_POLICY_VERSION_MINIMUM=3.5 \
    -DCMAKE_INSTALL_PREFIX="${PGROOT}" \
    -DPG_JIEBA_POSTGRESQL_DIR="${PGROOT}" \
    -DPostgreSQL_EXECUTABLE="${PGROOT}/bin/postgres" \
    -DPostgreSQL_INCLUDE_DIR="${PGROOT}/include/postgresql" \
    -DPostgreSQL_TYPE_INCLUDE_DIR="${PGROOT}/include/postgresql/server" \
    -DPostgreSQL_LIBRARY="${PGROOT}/lib/libpq.so" \
    -DPostgreSQL_PG_CONFIG="${PG_CONFIG}"
  cmake --build "${build}" -j"${JOBS}"
  DESTDIR="${STAGE_DIR}" cmake --install "${build}"
}

build_pgroonga() {
  local source="${WORK_DIR}/pgroonga"
  if [[ -e /etc/redhat-release && "$(rpm --eval '%{rhel}')" == 8 ]]; then
    export CC=/opt/rh/gcc-toolset-15/root/usr/bin/gcc CFLAGS="${CFLAGS:-} -std=gnu17"
  fi
  # PGroonga uses Meson and emits shared modules, without PGXS bitcode.
  meson setup "${source}/build-ivory" "${source}" \
    -Dinstall_to_postgresql=true -Dmessage_pack=enabled -Dtest=false \
    -Dxxhash=enabled -Dpg_config="${PG_CONFIG}"
  meson compile -C "${source}/build-ivory" -j"${JOBS}"
  DESTDIR="${STAGE_DIR}" meson install -C "${source}/build-ivory"
}

build_pgrouting() {
  local source="${WORK_DIR}/pgrouting"
  local build="${source}/build-ivory"
  cmake -S "${source}" -B "${build}" \
    -DCMAKE_BUILD_TYPE=Release \
    -DWITH_DOC=OFF -DWITH_ALL_DOC=OFF \
    -DPOSTGRESQL_PG_CONFIG="${PG_CONFIG}" \
    -DPOSTGRESQL_EXECUTABLE="${PGROOT}/bin/postgres" \
    -DPOSTGRESQL_INCLUDE_DIR="${PGROOT}/include/postgresql/server"
  cmake --build "${build}" -j"${JOBS}"
  DESTDIR="${STAGE_DIR}" cmake --install "${build}"
}

build_postgis_rpm() {
  local directory="${WORK_DIR}/postgis"
  local geos_prefix proj_prefix gdal_prefix
  local geotiff_prefix=/usr/libgeotiff17

  if [[ "$(rpm --eval '%{rhel}')" == 8 ]]; then
    geos_prefix=/usr/geos314
    proj_prefix=/usr/proj96
    gdal_prefix=/usr/gdal38
  else
    geos_prefix=/usr/geos315
    proj_prefix=/usr/proj99
    gdal_prefix=/usr/gdal313
    if [[ $PG_MAJOR == 18 ]]; then
      patch -d "${directory}" -p1 --fuzz=0 < "${PWD}/ivorysql-postgis-3.5.4-gdal313.patch"
    fi
  fi

  require_file "${SFCGAL_CONFIG}"
  chmod +x "${SFCGAL_CONFIG}"
  (
    cd "${directory}"
    ./autogen.sh
    CFLAGS="${CFLAGS:-} -I${gdal_prefix}/include -I${geotiff_prefix}/include" \
    LDFLAGS="${LDFLAGS:-} -Wl,-rpath,${geos_prefix}/lib64 -Wl,-rpath,${proj_prefix}/lib64 -Wl,-rpath,${gdal_prefix}/lib -L${geos_prefix}/lib64 -L${proj_prefix}/lib64 -L${gdal_prefix}/lib -L${geotiff_prefix}/lib -L/usr/lib64" \
    PKG_CONFIG_PATH="${proj_prefix}/lib64/pkgconfig:${geotiff_prefix}/lib/pkgconfig:${gdal_prefix}/lib/pkgconfig:/usr/lib64/pkgconfig${PKG_CONFIG_PATH:+:${PKG_CONFIG_PATH}}" \
      ./configure \
        --prefix="${PGROOT}" \
        --bindir="${PGROOT}/bin" \
        --datadir="${PGROOT}/share/postgresql" \
        --mandir="${PGROOT}/share/man" \
        --with-pgconfig="${PG_CONFIG}" \
        --with-projdir="${proj_prefix}" \
        --with-geosconfig="${geos_prefix}/bin/geos-config" \
        --with-gdalconfig="${gdal_prefix}/bin/gdal-config" \
        --with-sfcgal="${SFCGAL_CONFIG}" \
        --with-protobuf \
        --enable-rpath
    make -j"${JOBS}"
    make DESTDIR="${STAGE_DIR}" install
  )
}

build_postgis() {
  local directory="${WORK_DIR}/postgis"
  if [[ -e /etc/redhat-release ]]; then
    build_postgis_rpm
    return
  fi
  local sfcgal_config

  # GDAL 3.13 removed MIN from cpl_port.h; use PostgreSQL's equivalent macro.
  if [[ $PG_MAJOR == 18 ]]; then
    sed -i 's/num_bands = MIN(/num_bands = Min(/g' \
      "${directory}/raster/rt_pg/rtpg_geometry.c"
  fi

  if command -v sfcgal-config >/dev/null 2>&1; then
    sfcgal_config="$(command -v sfcgal-config)"
  else
    require_file "${SFCGAL_CONFIG}"
    chmod +x "${SFCGAL_CONFIG}"
    sfcgal_config="${SFCGAL_CONFIG}"
  fi

  (
    cd "${directory}"
    ./autogen.sh
    ./configure \
      --prefix="${PGROOT}" \
      --bindir="${PGROOT}/bin" \
      --datadir="${PGROOT}/share/postgresql" \
      --mandir="${PGROOT}/share/man" \
      --with-pgconfig="${PG_CONFIG}" \
      --with-geosconfig="$(command -v geos-config)" \
      --with-gdalconfig="$(command -v gdal-config)" \
      --with-sfcgal="${sfcgal_config}" \
      --with-protobuf
    make -j"${JOBS}"
    make DESTDIR="${STAGE_DIR}" install
  )
}

build_zhparser() {
  local directory="${WORK_DIR}/zhparser"
  if [[ -e /etc/debian_version ]]; then
    build_pgxs "$directory" SCWS_HOME=/usr
  elif [[ -f /usr/include/scws/scws.h ]]; then
    build_pgxs "${directory}" PG_CPPFLAGS=-I/usr/include/scws SHLIB_LINK=-lscws
  else
    build_pgxs "${directory}"
  fi
}

build_pg_repack() {
  local source="${WORK_DIR}/pg_repack"
  local pg_version
  # The upstream Makefile's unescaped awk $2 mishandles IvorySQL's suffix.
  pg_version="$("${PG_CONFIG}" --version | awk '{print $2}')"
  make -C "${source}" -j"${JOBS}" PG_CONFIG="${PG_CONFIG}" USE_PGXS=1 \
    VERSION="${pg_version}"
  make -C "${source}" PG_CONFIG="${PG_CONFIG}" USE_PGXS=1 \
    VERSION="${pg_version}" DESTDIR="${STAGE_DIR}" install
}

build_vectorscale() {
  local source="${WORK_DIR}/vectorscale"
  local lock_expected=a8d26a2e48dd483bf16187b63bb9f55aac0aaa9e3d670518ffed01be038f1eb0
  export PATH="${HOME}/.cargo/bin:${PATH}"
  [[ "$(cargo pgrx --version)" == 'cargo-pgrx 0.19.2' ]] || \
    fail 'cargo-pgrx 0.19.2 is required; run pig build pgrx -v 0.19.2 first'
  [[ "$(sha256sum "${source}/Cargo.lock" | cut -d ' ' -f1)" == "${lock_expected}" ]] || \
    fail 'unexpected vectorscale Cargo.lock'
  (
    cd "${source}/pgvectorscale"
    export PGRX_HOME="${source}/pgrx-home"
    export CARGO_TARGET_DIR="${source}/target"
    export CARGO_BUILD_JOBS="${IVORYSQL_CARGO_BUILD_JOBS:-${JOBS}}"
    export CARGO_PROFILE_RELEASE_DEBUG=2 CARGO_PROFILE_RELEASE_STRIP=none
    export RUSTFLAGS="${RUSTFLAGS:-} -C link-arg=-Wl,--no-gc-sections"
    if [[ "$(uname -m)" == x86_64 ]]; then
      export RUSTFLAGS="${RUSTFLAGS} -C target-feature=+avx2,+fma"
    fi
    cargo pgrx init --pg18="${PG_CONFIG}" --no-run
    CARGO_NET_GIT_FETCH_WITH_CLI=true cargo fetch --locked
    CARGO_NET_OFFLINE=true CARGO_NET_GIT_FETCH_WITH_CLI=true \
      cargo pgrx package -v --no-default-features --features pg18,build_parallel \
      --pg-config "${PG_CONFIG}"
  )
  [[ "$(sha256sum "${source}/Cargo.lock" | cut -d ' ' -f1)" == "${lock_expected}" ]] || \
    fail 'vectorscale Cargo.lock changed during build'
  local package="${source}/target/release/vectorscale-pg18${PGROOT}"
  install -m 0755 "${package}/lib/postgresql/vectorscale-0.9.1.so" \
    "${STAGE_DIR}${PGROOT}/lib/postgresql/"
  install -m 0644 "${package}/share/postgresql/extension/"* \
    "${STAGE_DIR}${PGROOT}/share/postgresql/extension/"
}

# IvorySQL 6.0 inserts tdhasrowid before the flexible array. Attribute rows
# start at offset 34 + 8 * natts. Bindgen must allow 2-byte aligned rows
# while retaining the server's field offsets, size and pgrx's checks.
prepare_anon_bindings() {
  local inc manifest
  inc="$("$PG_CONFIG" --includedir-server)"
  mkdir compat
  {
    echo '#if __has_include("postgres.h")'
    echo '#include "postgres.h"'
    sed -e '/^CATALOG(pg_attribute,/i #pragma pack(push, 2)' \
        -e '/^} FormData_pg_attribute;/a #pragma pack(pop)' \
        "$inc/catalog/pg_attribute.h"
    echo '#endif'
  } > compat/ivory-attribute.h
  export BINDGEN_EXTRA_CLANG_ARGS="${BINDGEN_EXTRA_CLANG_ARGS:-} -I$inc -include $PWD/compat/ivory-attribute.h"

  # Generate compile-time Rust assertions from the unmodified C headers.
  cat > compat/layout.c <<'EOF'
#include "postgres.h"
#include "access/tupdesc.h"
#undef printf
#define OFFSET(type, field) \
  printf("assert!(core::mem::offset_of!(%s, %s) == %zu);\n", #type, #field, offsetof(type, field))
int main(void) {
  printf("const _: () = { use pgrx::pg_sys::{FormData_pg_attribute, TupleDescData, CompactAttribute};\n");
  printf("assert!(core::mem::size_of::<FormData_pg_attribute>() == %zu);\n", sizeof(FormData_pg_attribute));
  printf("assert!(core::mem::align_of::<FormData_pg_attribute>() == 2);\n");
  printf("assert!(core::mem::size_of::<CompactAttribute>() == %zu);\n", sizeof(CompactAttribute));
  OFFSET(TupleDescData, compact_attrs);
  OFFSET(FormData_pg_attribute, attrelid);
  OFFSET(FormData_pg_attribute, attname);
  OFFSET(FormData_pg_attribute, atttypid);
  OFFSET(FormData_pg_attribute, attlen);
  OFFSET(FormData_pg_attribute, attnum);
  OFFSET(FormData_pg_attribute, atttypmod);
  OFFSET(FormData_pg_attribute, attndims);
  OFFSET(FormData_pg_attribute, attbyval);
  OFFSET(FormData_pg_attribute, attalign);
  OFFSET(FormData_pg_attribute, attstorage);
  OFFSET(FormData_pg_attribute, attcompression);
  OFFSET(FormData_pg_attribute, attnotnull);
  OFFSET(FormData_pg_attribute, atthasdef);
  OFFSET(FormData_pg_attribute, atthasmissing);
  OFFSET(FormData_pg_attribute, attidentity);
  OFFSET(FormData_pg_attribute, attgenerated);
  OFFSET(FormData_pg_attribute, attisdropped);
  OFFSET(FormData_pg_attribute, attislocal);
  OFFSET(FormData_pg_attribute, attisinvisible);
  OFFSET(FormData_pg_attribute, attinhcount);
  OFFSET(FormData_pg_attribute, attcollation);
  printf("};\n");
  return 0;
}
EOF
  cc -I"$inc" compat/layout.c -o compat/layout
  printf '\n' >> src/lib.rs
  compat/layout >> src/lib.rs

  # Patch only a build-local copy. The != operator implicitly borrows the
  # packed OID, so take its value into an aligned temporary before comparing.
  manifest="$(cargo metadata --offline --locked --format-version=1 --no-default-features --features pg19 |
    python3 -c 'import json,sys; p,=[x for x in json.load(sys.stdin)["packages"] if x["name"]=="pgrx" and x["version"]=="0.20.1"];print(p["manifest_path"])')"
  cp -a "$(dirname "$manifest")" compat/pgrx
  grep -Fq 'if att.atttypid != array_of_composite_type_oid {' compat/pgrx/src/heap_tuple.rs
  sed -i 's/if att.atttypid != array_of_composite_type_oid {/if { att.atttypid } != array_of_composite_type_oid {/' compat/pgrx/src/heap_tuple.rs
  printf '\n[patch.crates-io]\npgrx = { path = "compat/pgrx" }\n' >> Cargo.toml
  sed -i '/^name = "pgrx"$/,/^$/ { /^source = /d; /^checksum = /d; }' Cargo.lock
}

build_anon() {
  local source="${WORK_DIR}/anon"
  local package="${source}/target/release/anon-pg19${PGROOT}"
  local extensions="${STAGE_DIR}${PGROOT}/share/postgresql/extension"
  export PATH="${HOME}/.cargo/bin:${PATH}"
  [[ "$(cargo pgrx --version)" == 'cargo-pgrx 0.20.1' ]] || \
    fail 'cargo-pgrx 0.20.1 is required for anon'
  (
    cd "$source"
    export PGRX_HOME="$source/pgrx-home" CARGO_TARGET_DIR="$source/target"
    export CARGO_BUILD_JOBS="${IVORYSQL_CARGO_BUILD_JOBS:-${JOBS}}"
    export CARGO_PROFILE_RELEASE_DEBUG=2 CARGO_PROFILE_RELEASE_STRIP=none
    export RUSTFLAGS="${RUSTFLAGS:-} -C link-arg=-Wl,--no-gc-sections"
    cargo pgrx init --pg19="$PG_CONFIG" --no-run
    cargo fetch --locked
    prepare_anon_bindings
    sha256sum Cargo.lock > Cargo.lock.sha256
    cargo fetch --offline --locked
    CARGO_NET_OFFLINE=true cargo pgrx package --no-default-features \
      --features pg19 --pg-config "$PG_CONFIG"
    sha256sum -c Cargo.lock.sha256
  )
  install -m 0755 "$package/lib/postgresql/anon.so" "$STAGE_DIR$PGROOT/lib/postgresql/"
  install -m 0644 "$package/share/postgresql/extension/"anon{.control,*.sql} "$extensions/"
  install -d "$extensions/anon"
  install -m 0644 "$source"/data/*.csv "$source"/data/en_US/fake/*.csv "$extensions/anon/"
  cp -a "$source"/data/{en_US,fr_FR} "$extensions/anon/"
}

verify_stage() {
  local extension_dir="${STAGE_DIR}${PGROOT}/share/postgresql/extension"
  local module_dir="${STAGE_DIR}${PGROOT}/lib/postgresql"
  local expected_controls="${WORK_DIR}/expected.controls"
  local actual_controls="${WORK_DIR}/actual.controls"
  local expected_modules="${WORK_DIR}/expected.modules"
  local actual_modules="${WORK_DIR}/actual.modules"

  cp "${PWD}/expected-controls.txt" "${expected_controls}"

  cp "${PWD}/expected-modules.txt" "${expected_modules}"

  LC_ALL=C sort -u -o "${expected_controls}" "${expected_controls}"
  LC_ALL=C sort -u -o "${expected_modules}" "${expected_modules}"

  find "${extension_dir}" -maxdepth 1 -type f -name '*.control' \
    -exec basename {} .control \; | LC_ALL=C sort -u >"${actual_controls}"
  find "${module_dir}" -maxdepth 1 -type f -name '*.so' \
    -exec basename {} \; | LC_ALL=C sort -u >"${actual_modules}"
  diff -u "${expected_controls}" "${actual_controls}"
  diff -u "${expected_modules}" "${actual_modules}"

  local plpgsql_version ddlx_version
  if [[ "$PG_MAJOR" == 18 ]]; then
    plpgsql_version='2[.]8'
    ddlx_version='0[.]31'
  else
    plpgsql_version='2[.]11'
    ddlx_version='0[.]32'
  fi
  grep -Eq "^default_version[[:space:]]*=[[:space:]]*'?${plpgsql_version}'?([[:space:]]|$)" \
    "${extension_dir}/plpgsql_check.control"
  grep -Eq "^default_version[[:space:]]*=[[:space:]]*'?${ddlx_version}'?([[:space:]]|$)" \
    "${extension_dir}/ddlx.control"

  while IFS= read -r module; do
    if ldd "${module}" | grep 'not found' >/dev/null; then
      ldd "${module}" >&2
      fail "unresolved shared-library dependency in ${module}"
    fi
  done < <(find "${module_dir}" -maxdepth 1 -type f -name '*.so' | sort)

  find "${STAGE_DIR}" -type f -print0 | sort -z | \
    xargs -0 sha256sum | sed "s#  ${STAGE_DIR}/#  #" >"${PWD}/FILES.sha256"
  printf '[ OK ] verified extension controls and shared modules\n'
}

main() {
  [[ "$PG_MAJOR" == 18 || "$PG_MAJOR" == 19 ]] || fail "unsupported prefix: $PGROOT"
  [[ -x "$PG_CONFIG" ]] || fail "IvorySQL pg_config not found: $PG_CONFIG"
  [[ "$("$PG_CONFIG" --version)" == *"PostgreSQL $PG_MAJOR."* ]] || \
    fail "wrong server version: $("$PG_CONFIG" --version)"
  [[ "$("$PG_CONFIG" --pkglibdir)" == "$PGROOT/lib/postgresql" ]] || fail 'wrong module path'
  mkdir "$WORK_DIR" "$STAGE_DIR" "$LOG_DIR"
  sha256sum -c SOURCES.sha256

  local project archive
  while read -r project archive; do
    mkdir "$WORK_DIR/$project"
    tar -xzf "$SOURCE_DIR/$archive" --strip-components=1 -C "$WORK_DIR/$project"
  done < projects.txt

  patch -d "$WORK_DIR/postgis" -p1 --fuzz=0 < postgis-CVE-2026-144604.patch
  patch -d "$WORK_DIR/postgis" -p1 --fuzz=0 < postgis-CVE-2026-144605.patch
  if [[ $PG_MAJOR == 19 ]]; then
    patch -d "$WORK_DIR/anon" -p1 --fuzz=0 < pg-anon-3.4.0-pgrx-0.20.1.patch
    patch -d "$WORK_DIR/anon" -p1 --fuzz=0 < pg-anon-3.4.0-sql-order.patch
    patch -d "$WORK_DIR/zhparser" -p1 --fuzz=0 < zhparser-2.3-pg19-lsyscache.patch
    patch -d "$WORK_DIR/pg_curl" -p1 --fuzz=0 < pg_curl-2.5.0-minimal-reset.patch
  fi

  while read -r project archive; do
    case "$project" in
      anon|vectorscale) continue ;;  # Build Rust after the PGXS modules.
      pgagent|pg_jieba|pgroonga|pgrouting|postgis|zhparser|pg_repack)
        run_step "$project" "build_$project" ;;
      vector) run_step vector build_pgxs "$WORK_DIR/vector" OPTFLAGS= ;;
      *) run_step "$project" build_pgxs "$WORK_DIR/$project" ;;
    esac
  done < projects.txt
  if [[ $PG_MAJOR == 18 ]]; then
    run_step vectorscale build_vectorscale
  else
    run_step anon build_anon
  fi
  verify_stage
}

main "$@"
