"""Offline editorial reconciliation. Prints a private deterministic JSON report."""
import argparse
import csv
import hashlib
import json
import re
from collections import Counter
from pathlib import Path


def reconcile(root, inventory, catalog):
    root = root.resolve(strict=True)
    errors, metadata_changes, ids, paths, videos = [], [], {}, set(), {}
    with inventory.open(encoding="utf-8-sig", newline="") as stream:
        rows = list(csv.DictReader(stream))
    for row in rows:
        name, identifier = row["path"], row["id"]
        path = root / name
        if (not name or "\\" in name or Path(name).as_posix() != name
                or Path(name).is_absolute() or ".." in Path(name).parts
                or not path.resolve().is_relative_to(root) or name in paths):
            errors.append(f"invalid or duplicate path: {name}")
            continue
        paths.add(name)
        if identifier:
            if not re.fullmatch(r"[A-Za-z][A-Za-z0-9_-]*", identifier) or identifier in ids:
                errors.append(f"invalid or duplicate occurrence: {identifier}")
            ids[identifier] = row
        if not path.is_file():
            errors.append(f"missing: {name}")
            continue
        with path.open("rb") as stream:
            digest = hashlib.file_digest(stream, "sha256").hexdigest()
        if digest != row["sha256"] or path.stat().st_size != int(row["bytes"]):
            (metadata_changes if row["kind"] == "Finder metadata" else errors).append(f"changed: {name}")
    extras = sorted(p.relative_to(root).as_posix() for p in root.rglob("*")
                    if p.is_file() and p.relative_to(root).as_posix() not in paths)
    records = json.loads(catalog.read_text(encoding="utf-8"))
    for record in records:
        identifier = record["id"]
        row = ids.get(identifier, {})
        if (identifier in videos or row.get("kind") != "video" or
                (row.get("path"), row.get("sha256")) != (record["file"], record["sha256"])):
            errors.append(f"catalog occurrence mismatch: {identifier}")
        end = 0
        duration = record["technical"]["video_duration_ms"]
        for chapter in record["chapters"]:
            start, stop = chapter["start_ms"], chapter["end_ms"]
            if not (end <= start < stop <= duration):
                errors.append(f"invalid candidate range: {identifier} {start}:{stop}/{duration}")
            end = stop
        videos[identifier] = record["category"]
    if set(videos) != {r["id"] for r in rows if r["kind"] == "video"}:
        errors.append("video occurrence set mismatch")
    return dict(inventory=len(rows), bytes=sum(int(r["bytes"]) for r in rows),
                kinds=Counter(r["kind"] for r in rows), videoCategories=Counter(videos.values()),
                candidateChapters=sum(len(r["chapters"]) for r in records),
                extraFiles=extras, errors=errors, metadataChanges=metadata_changes, approvedForPublication=0)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    for arg in ["source", "inventory", "catalog"]:
        parser.add_argument(arg, type=Path)
    args = parser.parse_args()
    report = reconcile(args.source, args.inventory, args.catalog)
    print(json.dumps(report, indent=2, sort_keys=True))
    raise SystemExit(bool(report["errors"] or report["extraFiles"]))
