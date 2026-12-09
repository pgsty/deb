#!/bin/bash
set -euo pipefail

# script to create debbuild.tar.gz and upload to pigsty.cc / pigsty.io

BIN_DIR="$(cd "$(dirname "$0")" && pwd)"
HOME_DIR="$(cd "${BIN_DIR}/.." && pwd)"
TMP_DIR="$HOME_DIR/tmp"
TARBALL_NAME="debbuild.tar.gz"

# Refuse a partial release when the checkout contains unstaged new recipes.
# ls-files below deliberately archives reviewed, indexed paths only.
untracked=$(git -C "${HOME_DIR}" ls-files --others --exclude-standard -- debbuild)
if [[ -n "$untracked" ]]; then
    printf 'Untracked recipe inputs under debbuild; review before publishing:\n%s\n' "$untracked" >&2
    exit 1
fi

# make tarball
echo "build tmp/${TARBALL_NAME}"
mkdir -p "${TMP_DIR}"
git -C "${HOME_DIR}" ls-files -z -- debbuild |
COPYFILE_DISABLE=1 gtar -zcf "${TMP_DIR}/${TARBALL_NAME}" \
    --exclude-vcs --exclude='.DS_Store' --exclude='._*' \
    --exclude='debbuild/SOURCES' --exclude='debbuild/*/build' \
    --exclude='*.deb' --exclude='*.ddeb' --exclude='*.changes' \
    --exclude='*.buildinfo' --exclude='*.log' \
    -C "${HOME_DIR}" --no-recursion --null -T -
cd "${TMP_DIR}"

# print info
ls -alh "${TARBALL_NAME}"
md5sum  "${TARBALL_NAME}"

# upload to cloud
cp "${TARBALL_NAME}" "$HOME/pgsty/repo/ext/spec/${TARBALL_NAME}"
rclone copyto "${TARBALL_NAME}" "cos:/repo-1304744452/ext/spec/${TARBALL_NAME}"
rclone copyto "${TARBALL_NAME}" "cf:/repo/ext/spec/${TARBALL_NAME}"

# you can get it from:
# https://repo.pigsty.cc/ext/spec/debbuild.tar.gz
# https://repo.pigsty.io/ext/spec/debbuild.tar.gz
