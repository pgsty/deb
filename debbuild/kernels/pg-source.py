#!/usr/bin/env python3
"""Verify and replay a frozen PGSTY source recipe in an empty build directory."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import subprocess
import tempfile


def digest(path):
    result = hashlib.sha256()
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            result.update(block)
    return result.hexdigest()


def tree(root):
    # No repository, global git configuration or index inside the package tree.
    def obj(kind, data):
        return hashlib.sha1(kind + b" %d\0" % len(data) + data).digest()

    def walk(folder):
        entries = []
        for path in folder.iterdir():
            key = name = os.fsencode(path.name)
            if path.is_symlink():
                mode, oid = b"120000", obj(b"blob", os.fsencode(os.readlink(path)))
            elif path.is_dir():
                mode, oid = b"40000", walk(path)
                if oid is None:
                    continue
                key += b"/"
            elif path.is_file():
                mode = b"100755" if path.stat().st_mode & 0o111 else b"100644"
                oid = obj(b"blob", path.read_bytes())
            else:
                raise ValueError("unexpected file: " + str(path))
            entries.append((key, mode + b" " + name + b"\0" + oid))
        if entries:
            return obj(b"tree", b"".join(data for _, data in sorted(entries)))
    return walk(root).hex()


def unpack(archive, dest):
    dest.mkdir(parents=True, exist_ok=True)
    if any(dest.iterdir()):
        raise SystemExit("source destination must be empty: " + str(dest))
    subprocess.run(["tar", "--no-same-owner", "--strip-components=1", "-xf",
                    str(archive.resolve()), "-C", str(dest)], check=True)


def replay(entry, directory, output):
    import gzip
    files = []
    for name, expected in entry["inputs"].items():
        path = directory / name
        if not path.is_file():
            raise SystemExit(f"missing {path}, run pig build get -m {name}")
        if digest(path) != expected:
            raise SystemExit("source SHA-256 mismatch: " + str(path))
        files.append(path)
    archives = [path for path in files if not path.name.endswith(".patch.gz")]
    if len(archives) != 1:
        raise ValueError("expected one source archive")
    unpack(archives[0], output)
    for patch in files:
        if patch == archives[0]:
            continue
        with gzip.open(patch, "rb") as data:
            subprocess.run(["git", "apply", "--binary", "--whitespace=nowarn", "-"],
                           input=data.read(), cwd=output, check=True,
                           env=dict(os.environ, GIT_CEILING_DIRECTORIES=str(output.resolve().parent)))
    actual = tree(output)
    if actual != entry["tree"]:
        raise SystemExit(f"source tree mismatch: {actual}, expected {entry['tree']}")
    print(f"verified {output}: {actual}")


def main():
    lock = json.loads(Path(__file__).with_name("pg-sources.json").read_text())
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("product", choices=lock)
    parser.add_argument("directory", type=Path, nargs="?")
    parser.add_argument("output", type=Path, nargs="?")
    args = parser.parse_args()
    entry = lock[args.product]
    if args.directory is None:
        print(*entry["inputs"], sep="\n")
    elif args.output is None:
        with tempfile.TemporaryDirectory() as temp:
            replay(entry, args.directory, Path(temp))
    else:
        replay(entry, args.directory, args.output)


if __name__ == "__main__":
    main()
