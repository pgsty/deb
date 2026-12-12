#!/usr/bin/env python3
"""Print a deduplicated, component-specific list of source mirror inputs."""
import argparse
import json
from pathlib import Path

root = Path(__file__).resolve().parent.parent
lock = json.loads((root / "kernels/pg-sources.json").read_text())


def inputs(target):
    if target in lock:
        yield from lock[target]["inputs"]
    elif target.endswith("-core") and target[:-5] in lock:
        yield from inputs(target[:-5])
    elif target.endswith("-bundle"):
        yield from inputs(target[:-7])
        yield from inputs(target[:-7] + "-extensions")
    elif target.endswith("-extensions") and target[:-11] in lock:
        product = target[:-11]
        if product.startswith("orioledb-"):
            yield from inputs("orioledb-engine")
        elif product.startswith("pgtde-"):
            yield from inputs(product + "-tde")
            yield from inputs(product + "-contrib")
        else:
            raise ValueError(target)
    elif target.endswith("-contrib") and target[:-8] in ("pgtde-18", "pgtde-19"):
        archive = next(f for f in inputs(target[:-8]) if f.endswith(".tar.gz"))
        version = archive[len("postgresql-"):-len(".tar.gz")]
        folder = "manifests" if root.name == "SPECS" else "pgtde"
        for row in (root / folder / f"pgtde-{version}-contrib.sha256").read_text().splitlines():
            yield row.split()[1]
    else:
        raise ValueError(target)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("targets", nargs="+")
    args = parser.parse_args()
    try:
        names = dict.fromkeys(name for target in args.targets for name in inputs(target))
    except ValueError as exc:
        parser.error("unknown product or component: " + str(exc))
    print(*names, sep="\n")
