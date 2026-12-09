#!/bin/sh
set -eu

# Pinned by Lindera 7.2.0 (dictionary format 3) in the upstream Cargo.lock.
# Use curl so dictionary downloads honor the builder's proxy settings.
cache=${LINDERA_BUILD_DICTIONARY_CACHE_DIR:-$HOME/.cache/pg_search/lindera}
mkdir -p "$cache"
cache=$(cd "$cache" && pwd)
dictionary_dir="$cache/7.2.0-fmt3"
mkdir -p "$dictionary_dir"

fetch_dictionary() {
    archive="$dictionary_dir/$1"
    digest="$2"
    if [ -f "$archive" ] && printf '%s  %s\n' "$digest" "$archive" | sha256sum -c -; then
        return
    fi
    temporary=$(mktemp "$archive.XXXXXX")
    if ! curl --fail --location --retry 5 --connect-timeout 20 --max-time 600 \
        --output "$temporary" "${3:-https://lindera.dev/$1}" || \
        ! printf '%s  %s\n' "$digest" "$temporary" | sha256sum -c -; then
        rm -f "$temporary"
        return 1
    fi
    mv "$temporary" "$archive"
}

fetch_dictionary mecab-ipadic-2.7.0-20250920.tar.gz a7ba9f645ffe7094e56ae1c4a81d100df8fbb1e28bbe1792622e9728e162db3d
fetch_dictionary mecab-ko-dic-2.1.1-20180720.tar.gz fd62d3d6d8fa85145528065fabad4d7cb20f6b2201e71be4081a4e9701a5b330 \
    https://bitbucket.org/eunjeon/mecab-ko-dic/downloads/mecab-ko-dic-2.1.1-20180720.tar.gz
fetch_dictionary CC-CEDICT-MeCab-0.1.0-20261021.tar.gz 82ba796fc97b66cae97957855a583fded076f9cdbe0ad0c997f8293fe1bd7a7f
