#!/usr/bin/env python3
"""Apply owner-authorized public media URLs to the Skin & Nutrition catalog.

The source audit is intentionally kept separate from the member catalog. This
script copies only the hosted clip/poster URLs and the publication decision into
`assets/skin/video_candidates.json`; the editorial record (claims to review,
safety notes, chapters) is preserved unchanged.

Usage:
    python3 scripts/publish_skin_video_library.py \
        --manifest /tmp/youcan-e2e/blob_manifest.json

The manifest maps each source id to its `clipUrl` and `posterUrl` from the
authorized public media store. The owner confirmed in writing on 2026-12-09 that written permission exists
for public distribution; that representation is recorded in `rightsStatus`
rather than claiming that provenance was independently verified here.
"""

import argparse
import json
from pathlib import Path

CATALOG = Path(__file__).resolve().parent.parent / "assets" / "skin" / "video_candidates.json"
RIGHTS_STATUS = "owner-confirmed written permission 2026-12-09"


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--manifest", required=True, type=Path)
    parser.add_argument("--catalog", type=Path, default=CATALOG)
    args = parser.parse_args()

    manifest = json.loads(args.manifest.read_text(encoding="utf-8"))
    records = json.loads(args.catalog.read_text(encoding="utf-8"))
    by_id = {record["id"]: record for record in records}
    if len(by_id) != len(records):
        raise SystemExit("Duplicate ids in the catalog")

    updated = 0
    for identifier, media in sorted(manifest.items()):
        record = by_id.get(identifier)
        if record is None:
            raise SystemExit(f"Manifest id {identifier} is not in the catalog")
        clip = media.get("clipUrl")
        poster = media.get("posterUrl")
        if not clip or not poster:
            continue
        if not clip.startswith("https://") or not poster.startswith("https://"):
            raise SystemExit(f"Refusing non-HTTPS media URL for {identifier}")
        record["textApproved"] = True
        record["mediaApproved"] = True
        record["publicationEligible"] = True
        record["rightsStatus"] = RIGHTS_STATUS
        record["publicVideoUrl"] = clip
        record["publicPosterUrl"] = poster
        updated += 1

    if updated != 94:
        raise SystemExit(f"Expected 94 published records, updated {updated}")

    args.catalog.write_text(json.dumps(records, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"Published {updated} records to {args.catalog}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
