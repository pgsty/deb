#!/usr/bin/env python3
"""Stage one Mimus component's published sources or their frozen originals."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import tempfile


def digest(path):
    value = hashlib.sha256()
    with path.open('rb') as src:
        for block in iter(lambda: src.read(1024 * 1024), b''):
            value.update(block)
    return value.hexdigest()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--rpm', action='store_true', help='stage the matching RPM build scripts')
    parser.add_argument('component')
    parser.add_argument('destination', type=Path)
    parser.add_argument('sources', type=Path, nargs='*')
    args = parser.parse_args()
    recipe = Path(__file__).resolve().parent
    destination = args.destination
    entries = [line.split() for line in (recipe / 'mimus-19.sources.lock').read_text().splitlines()
               if line and not line.startswith('#')]
    selected = [row for row in entries if row[0] == args.component]
    if not selected:
        parser.error('unknown component: ' + args.component)
    destination.mkdir(parents=True, exist_ok=True)
    helpers = []
    product = 'mimus-19' if args.component == 'kernel' else 'mimus-19-' + args.component
    kernels = recipe.parent / 'kernels'
    deltas = [(name, sha) for _, sha, name, *_ in selected if name.endswith('.patch.gz')]
    # A plain PGXS extension can also be built from an isolated recipe.
    index = kernels / 'pg-sources.json'
    replay = json.loads(index.read_text()).get(product) if index.is_file() else None
    if replay or deltas or args.component == 'kernel':
        # Only the base and its ordered deltas participate in the Git tree check.
        # Packaging files such as the Babelfish stub are applied afterwards.
        base = (selected[0][2], selected[0][1])
        if not replay or list(replay['inputs'].items()) != [base, *deltas]:
            parser.error('inconsistent replay inputs for ' + product)
        helpers.extend(kernels / name for name in ('pg-source.py', 'pg-sources.json'))
        if args.component == 'kernel':
            helpers.append(kernels / 'split-sdk.sh')
    if args.rpm:
        names = ['mimus-kernel.sh'] if args.component == 'kernel' else ['mimus-extension.sh', 'mimus-19.sources.lock']
        helpers.extend(recipe / name for name in names)
    for helper in helpers:
        data = helper.read_bytes()
        output = destination / helper.name
        if output.exists() and output.read_bytes() == data:
            continue
        # Other rpmbuild processes may be reading the same source file.
        with tempfile.NamedTemporaryFile(dir=destination, delete=False) as handle:
            handle.write(data)
            temp = Path(handle.name)
        temp.chmod(0o644)
        os.replace(temp, output)
    for _, expected, name, *aliases in selected:
        output = destination / name
        if output.exists():
            if digest(output) != expected:
                raise SystemExit(f'{output}: existing file differs from the frozen SHA-256')
            continue
        candidates = (directory / candidate for directory in [recipe, destination, *args.sources]
                      for candidate in [name, *aliases])
        source = next((path for path in candidates if path.is_file() and digest(path) == expected), None)
        if source is None:
            raise SystemExit(f'missing {name} (SHA-256 {expected}); supply its source directory in MIMUS_INPUT')
        with tempfile.NamedTemporaryFile(dir=destination, delete=False) as handle:
            temp = Path(handle.name)
        try:
            shutil.copyfile(source, temp)
            if digest(temp) != expected:
                raise SystemExit(f'{source} changed while copying')
            temp.chmod(0o644)
            os.replace(temp, output)
        finally:
            if temp.exists():
                temp.unlink()


if __name__ == '__main__':
    main()
