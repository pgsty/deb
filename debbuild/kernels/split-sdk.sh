#!/usr/bin/env bash
# Split a private-prefix install without copying, relinking or rebuilding it.
set -euo pipefail
runtime=$1
development=$2
prefix=$3
base=$runtime$prefix
sdk=$development$prefix
test -x "$base/bin/pg_config"
test -s "$base/include/postgresql/server/postgres.h" || test -s "$base/include/server/postgres.h"
test -s "$base/lib/postgresql/pgxs/src/makefiles/pgxs.mk"
mkdir -p "$sdk/lib/postgresql"
mv "$base/include" "$sdk/"
mv "$base/lib/postgresql/pgxs" "$sdk/lib/postgresql/"
mv "$base"/lib/*.a "$sdk/lib/"
for link in "$base"/lib/*.so; do
    if [[ -L $link ]]; then mv "$link" "$sdk/lib/"; fi
done
if [[ -d $base/lib/pkgconfig ]]; then mv "$base/lib/pkgconfig" "$sdk/lib/"; fi

# T-SQL generates its parser from these exact kernel inputs. Keep the
# original paths under PGXS so extension builders never need the server tree.
case "$prefix" in
    /usr/babelfish-*|/usr/mimus-*)
        files=(src/backend/parser/{gram.y,scan.l} src/backend/utils/errcodes.txt
               src/backend/utils/mb/Unicode/*.map src/tools/{gen_keywordlist.pl,PerfectHash.pm})
        for optional in src/include/lib/qunique.h src/tools/fix-old-flex-code.pl; do
            if [[ -f $optional ]]; then files+=("$optional"); fi
        done
        cp --parents "${files[@]}" "$sdk/lib/postgresql/pgxs/"
        ;;
esac

# TDE owns the six public names. Keep the native backend needed by pg_tde_upgrade.
if [[ $prefix == /usr/pgtde-* ]]; then
    mv "$base/bin/pg_upgrade" "$base/bin/pg_upgrade-core"
    rm "$base"/bin/{pg_basebackup,pg_checksums,pg_resetwal,pg_rewind,pg_waldump}
fi
