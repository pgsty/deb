#!/bin/sh
# Print an opt-in source list for the Arrow and Groonga package intake builder.
set -eu
. /etc/os-release
case "$ID" in
    debian) component=main ;;
    ubuntu) component=universe ;;
    *) echo "Unsupported distribution: $ID" >&2; exit 1 ;;
esac
cat <<EOF
deb [signed-by=/usr/share/keyrings/pgsty-upstream-arrow.asc] https://packages.apache.org/artifactory/api/download/arrow/$ID/ $VERSION_CODENAME main
deb [signed-by=/usr/share/keyrings/pgsty-upstream-groonga.asc] https://packages.groonga.org/$ID/ $VERSION_CODENAME $component
EOF
