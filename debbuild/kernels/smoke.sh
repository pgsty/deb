#!/usr/bin/env bash
# Exercise installed packages and SDK in an isolated cluster as a non-root user.
set -euo pipefail
product=${1:?usage: smoke.sh PRODUCT [tde|babelfish|engine]}
part=${2:-}
prefix=/usr/$product
case "$product/$part" in
    orioledb-1[678]/|orioledb-1[678]/engine)
        prefix=/usr/oriole-${product##*-}
        part=engine
        preload=orioledb ;;
    pgtde-1[89]/|pgtde-1[89]/tde|mimus-19/tde)
        part=tde
        preload=pg_tde ;;
    babelfish-1[789]/|babelfish-1[789]/babelfish|mimus-19/babelfish)
        part=babelfish
        preload=babelfishpg_tds ;;
    *) echo "unsupported product/component: $product/$part" >&2; exit 2 ;;
esac
if (( EUID == 0 )); then echo "run as a non-root user" >&2; exit 2; fi
unset PGHOSTADDR PGSERVICE PGOPTIONS
export PATH=$prefix/bin:/usr/bin:/bin PGPORT=57542 PGUSER=postgres PGDATABASE=postgres LC_ALL=C
test -x "$prefix/bin/pg_config"
test "$(pg_config --bindir)" = "$prefix/bin"
test -s "$(pg_config --pgxs)"
test -s "$(pg_config --includedir-server)/postgres.h"
work=$(mktemp -d /tmp/pgsty-kernel.XXXXXXXX)
export PGHOST=$work PGDATA=$work/data
cd "$work"
cleanup() {
    local result=$?
    if (( result != 0 )) && [[ -f server.log ]]; then tail -20 server.log >&2; fi
    if [[ -f $PGDATA/postmaster.pid ]]; then pg_ctl -w -m fast stop; fi
    cd /
    rm -rf -- "$work"
    exit "$result"
}
trap cleanup EXIT
initdb -U postgres --auth-local=trust --auth-host=reject --no-sync -E UTF8 --locale=C >/dev/null
cat >> "$PGDATA/postgresql.conf" <<CONF
port=$PGPORT
listen_addresses=''
unix_socket_directories='$work'
shared_preload_libraries='$preload'
max_locks_per_transaction=128
CONF
if [[ $part == babelfish ]]; then
    cat >> "$PGDATA/postgresql.conf" <<CONF
babelfishpg_tds.listen_addresses='127.0.0.1'
babelfishpg_tds.port=51738
babelfishpg_tsql.database_name='bbftest'
babelfishpg_tsql.migration_mode='single-db'
CONF
fi
pg_ctl -l "$work/server.log" -w start
query() { psql -XqAt -v ON_ERROR_STOP=1 "$@"; }
query -c 'SELECT version()'
case "$part" in
    engine)
        query <<'SQL'
CREATE EXTENSION orioledb;
CREATE TABLE smoke(i int PRIMARY KEY) USING orioledb;
SQL
        ;;
    tde)
        query <<SQL
CREATE EXTENSION pg_tde;
SELECT pg_tde_add_database_key_provider_file('local','$work/keyring');
SELECT pg_tde_create_key_using_database_key_provider('testkey','local');
SELECT pg_tde_set_key_using_database_key_provider('testkey','local');
CREATE TABLE smoke(i int PRIMARY KEY) USING tde_heap;
SQL
        ;;
    babelfish)
        query <<'SQL'
CREATE ROLE bbf_admin LOGIN SUPERUSER CREATEDB CREATEROLE;
CREATE DATABASE bbftest OWNER bbf_admin;
SQL
        export PGDATABASE=bbftest
        query <<'SQL'
SET allow_system_table_mods=on;
CREATE EXTENSION babelfishpg_money;
CREATE EXTENSION babelfishpg_tds CASCADE;
GRANT ALL ON SCHEMA sys TO bbf_admin;
CALL sys.initialize_babelfish('bbf_admin');
SQL
        ;;
esac
if [[ $part != babelfish ]]; then
    query -c 'INSERT INTO smoke SELECT generate_series(1,1000)' -c 'CHECKPOINT'
fi
pg_ctl -m fast -w -l "$work/server.log" restart
query -c 'SELECT extname, extversion FROM pg_extension ORDER BY 1'
if [[ $part == babelfish ]]; then
    test "$(query -c "SELECT count(*) FROM pg_extension WHERE extname LIKE 'babelfishpg_%'")" = 4
    test "$(query -c "SELECT sys.db_id('master')")" = 1
else
    test "$(query -c 'SELECT count(*),sum(i) FROM smoke')" = '1000|500500'
    if [[ $part == tde ]]; then
        test "$(query -c "SELECT pg_tde_is_encrypted('smoke')")" = t
    fi
fi
echo "PASS $product $part restart"
