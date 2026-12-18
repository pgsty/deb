#!/usr/bin/env bash
# Exercise one installed IvorySQL pair, including the two parser modes.
set -Eeuo pipefail

if [[ -n "${1:-}" ]]; then
  [[ -f "$1" && "$1" == *.rpm ]]
  package=$(rpm -qp --qf '%{NAME}' "$1")
  [[ $package =~ ^ivorysql-(18|19)-contrib$ ]]
  IVORYSQL_ROOT="${IVORYSQL_ROOT:-/usr/ivory-${BASH_REMATCH[1]}}"
  dnf -y install "$1"
  dnf check
fi

root="${IVORYSQL_ROOT:-/usr/ivory-18}"
port="${IVORYSQL_TEST_PORT:-55432}"
ora_port=$((port + 1))
major="${root##*-}"
kernel="ivorysql-$major"
contrib="$kernel-contrib"
preload='liboracle_parser,ivorysql_ora,pgaudit,pg_cron,pg_hint_plan,pg_jieba,pg_show_plans,pg_stat_monitor,pg_textsearch,set_user,pg_readonly'
extensions=(
  postgis postgis_raster postgis_sfcgal postgis_topology pgrouting age ddlx
  http pgagent pgaudit pg_bigm pg_cron pg_curl pg_hint_plan pg_jieba
  pg_partman pgroonga pgroonga_database pg_show_plans pg_stat_monitor
  pg_textsearch plpgsql_check redis_fdw system_stats zhparser pg_profile
  pg_readonly pg_repack pgtt set_user
)
case "$major" in
  18)
    controls=39 modules=39 abi=5 version='PostgreSQL 18.7 (IvorySQL 5.7)'
    preload+=,pgnodemx
    extensions+=(address_standardizer address_standardizer_data_us postgis_tiger_geocoder
      vector vectorscale pg_bulkload pgnodemx pg_proctab)
    ;;
  19)
    controls=32 modules=34 abi=6 version='PostgreSQL 19.0 (IvorySQL 6.0)'
    preload+=,anon
    extensions+=(anon pg_track_settings)
    ;;
  *) echo "unsupported prefix: $root" >&2; exit 1 ;;
esac

if [[ -f /etc/redhat-release ]]; then
  rpm -q "$kernel" "$contrib"
  rpm -V "$contrib"
  deps=$(rpm -qR "$contrib")
  grep -Eq "^$kernel(\([^)]*\))?[[:space:]]+>=[[:space:]]+$abi[.]0$" <<< "$deps"
  grep -Eq "^$kernel(\([^)]*\))?[[:space:]]+<[[:space:]]+$((abi+1))[.]0$" <<< "$deps"
  files=$(rpm -ql "$contrib")
else
  dpkg-query -W "$kernel" "$contrib"
  verify=$(dpkg --verify "$kernel" "$contrib")
  # Some container images use dpkg path-exclude for documentation.
  [[ -z "$(sed -E '\|^missing[[:space:]]+/usr/share/doc/|d' <<< "$verify")" ]]
  files=$(dpkg -L "$contrib")
fi
[[ $(grep -c '/extension/[^/]*[.]control$' <<< "$files") == "$controls" ]]
[[ $(grep -c '/lib/postgresql/[^/]*[.]so$' <<< "$files") == "$modules" ]]
while read -r module; do
  deps=$(ldd "$module")
  if [[ "$deps" == *'not found'* ]]; then
    printf '%s\n' "$module" "$deps" >&2
    exit 1
  fi
done < <(find "$root/lib/postgresql" -maxdepth 1 -type f -name '*.so' | sort)

if [[ -n "${IVORYSQL_TEST_ROOT:-}" ]]; then
  tmp="$IVORYSQL_TEST_ROOT"
  mkdir -m 0700 "$tmp"
else
  tmp=$(mktemp -d /var/tmp/ivorysql-contrib.XXXXXX)
fi
echo "Test directory: $tmp"
chown postgres:postgres "$tmp"
runner=(runuser -u postgres -- env "PATH=$root/bin:$PATH" LC_ALL=C)
"${runner[@]}" "$root/bin/initdb" -D "$tmp/data" -U postgres --no-locale \
  -E UTF8 -A trust --no-sync -m oracle >"$tmp/initdb.log" 2>&1
cat >> "$tmp/data/postgresql.conf" <<EOF
listen_addresses = ''
unix_socket_directories = '$tmp'
port = $port
ivorysql.port = $ora_port
ivorysql.listen_addresses = ''
shared_preload_libraries = '$preload'
cron.database_name = 'postgres'
wal_level = logical
output_plugin_libraries = 'wal2json'
max_replication_slots = 10
EOF
stop() {
  "${runner[@]}" "$root/bin/pg_ctl" -D "$tmp/data" -m fast -w stop
}
"${runner[@]}" "$root/bin/pg_ctl" -D "$tmp/data" -l "$tmp/server.log" -w start ||
  { cat "$tmp/server.log" >&2; exit 1; }
trap stop EXIT

psql=("$root/bin/psql" -h "$tmp" -U postgres -d postgres -XAtq -v ON_ERROR_STOP=1)
sql=("${psql[@]}" -p "$port")
ora=("${psql[@]}" -p "$ora_port")
actual=$("${sql[@]}" -c 'SELECT version()')
echo "$actual"
[[ $actual == "$version on "* && $("${ora[@]}" -c 'SELECT version()') == "$actual" ]]
[[ $("${sql[@]}" -c 'SHOW ivorysql.compatible_mode') == pg ]]
[[ $("${ora[@]}" -c 'SHOW ivorysql.compatible_mode') == oracle ]]
"${sql[@]}" -c 'CREATE TEMP TABLE aliases(nextval integer); INSERT INTO aliases VALUES (42); SELECT aliases.nextval FROM aliases' | grep -Fx 42
"${ora[@]}" -c 'CREATE SEQUENCE ivory_seq; SELECT ivory_seq.nextval' | grep -Fx 1
"${sql[@]}" -c 'SET jit=on; SELECT pg_jit_available()' | grep -Fx t
"${sql[@]}" -c 'SET jit=on; SET jit_above_cost=0; SELECT sum(i) FROM generate_series(1,10) AS t(i)' | grep -Fx 55
"${sql[@]}" -c 'CREATE EXTENSION fuzzystrmatch; CREATE EXTENSION dblink'
for ext in "${extensions[@]}"; do
  opt=
  if [[ $ext == pg_proctab ]]; then opt="VERSION '0.0.10-compat'"; fi
  "${sql[@]}" -c "CREATE EXTENSION \"$ext\" $opt"
  printf '[ OK ] CREATE EXTENSION %s\n' "$ext"
done
names=$(printf '%s\n' "${extensions[@]}" | LC_ALL=C sort -u | paste -sd ,)
count=$("${sql[@]}" -c "SELECT count(*) FROM pg_extension WHERE extname = ANY (string_to_array('$names', ','))")
[[ "$count" == "${#extensions[@]}" ]]
"${sql[@]}" -c 'SELECT extname, extversion FROM pg_extension ORDER BY extname'
"${sql[@]}" <<'SQL'
SELECT postgis_lib_version(), postgis_sfcgal_version(), postgis_raster_lib_version(), pgr_version();
CREATE TABLE search_smoke(id int, body text);
INSERT INTO search_smoke VALUES (1,'IvorySQL 中文检索测试'), (2,'unrelated row');
CREATE INDEX search_smoke_idx ON search_smoke USING pgroonga(body);
SET enable_seqscan=off;
DO $$BEGIN
  IF (SELECT count(*) FROM search_smoke WHERE body &@ '中文检索') <> 1
    OR (SELECT extversion FROM pg_extension WHERE extname='pgroonga') <> '4.1.1'
  THEN RAISE EXCEPTION 'unexpected PGroonga result'; END IF;
END$$;
CREATE FUNCTION check_smoke() RETURNS integer LANGUAGE plpgsql AS $$ BEGIN RETURN 1; END $$;
SELECT count(*) FROM plpgsql_check_function_tb('check_smoke()');
SELECT * FROM pg_create_logical_replication_slot('ivory_test', 'wal2json', true);
LOAD 'pgtt';
CREATE GLOBAL TEMPORARY TABLE ivory_gtt_smoke (id integer) ON COMMIT PRESERVE ROWS;
INSERT INTO ivory_gtt_smoke VALUES (1);
SELECT * FROM ivory_gtt_smoke;
SELECT current_setting('pg_readonly.enabled', true);
SQL
"$root/bin/pg_repack" --version
if [[ "$major" == 18 ]]; then
  "${sql[@]}" <<'SQL'
SELECT current_setting('pgnodemx.cgroup_enabled');
SELECT '[1,2,3]'::vector <-> '[3,2,1]'::vector;
CREATE TABLE vectorscale_smoke (id integer, embedding vector(3));
INSERT INTO vectorscale_smoke SELECT i, ARRAY[i::real,1,1]::vector FROM generate_series(1,20) AS i;
CREATE INDEX vectorscale_smoke_idx ON vectorscale_smoke USING diskann(embedding vector_cosine_ops);
SET enable_seqscan=off;
SELECT id FROM vectorscale_smoke ORDER BY embedding <=> '[1,1,1]'::vector LIMIT 1;
SQL
  "$root/bin/pg_bulkload" --version
else
  "${sql[@]}" <<'SQL'
SELECT pg_track_settings_snapshot();
SELECT anon.init();
CREATE TABLE masking_smoke(id bigint, secret text, active boolean, score numeric);
INSERT INTO masking_smoke VALUES (1,'private',true,20.25), (2,'other',false,18.75);
SECURITY LABEL FOR anon ON COLUMN masking_smoke.secret IS 'MASKED WITH VALUE ''hidden''';
CREATE ROLE masking_owner;
ALTER TABLE masking_smoke OWNER TO masking_owner;
GRANT USAGE ON SCHEMA anon TO masking_owner;
SET ROLE masking_owner;
SELECT anon.anonymize_table('masking_smoke');
RESET ROLE;
DO $$BEGIN
  IF (SELECT count(*) FROM masking_smoke WHERE secret='hidden') <> 2
    OR (SELECT sum(score) FROM masking_smoke) <> 39
  THEN RAISE EXCEPTION 'unexpected anon result'; END IF;
END$$;
SQL
fi
stop
trap - EXIT
printf '[ OK ] %s, both parser modes, %s extensions, and functional smoke tests\n' "$contrib" "$count"
