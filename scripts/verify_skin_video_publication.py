#!/usr/bin/env python3
"""Verify every published Skin & Nutrition clip and poster over HTTPS.

Checks that all 94 catalog records carry the publication gates and HTTPS media
URLs, that no two records share a URL, and that each clip answers a range
request with 206 while each poster returns a JPEG. Run after a deployment:

    python3 scripts/verify_skin_video_publication.py
"""

import argparse
import concurrent.futures
import json
import urllib.error
import urllib.request
from pathlib import Path

CATALOG = Path(__file__).resolve().parent.parent / "assets" / "skin" / "video_candidates.json"


def fetch(record: dict, kind: str) -> tuple[str, str, str | None]:
    if kind == "clip":
        url = record.get("publicVideoUrl")
        headers = {"Range": "bytes=0-1"}
        expected = 206
    else:
        url = record.get("publicPosterUrl")
        headers = {}
        expected = 200
    if not isinstance(url, str) or not url.startswith("https://"):
        return record["id"], kind, "missing HTTPS URL"
    request = urllib.request.Request(url, headers=headers)
    try:
        with urllib.request.urlopen(request, timeout=45) as response:
            response.read(2)
            if response.status != expected:
                return record["id"], kind, f"expected {expected}, got {response.status}"
            content_type = response.headers.get("Content-Type", "")
            if kind == "clip" and "video/mp4" not in content_type:
                return record["id"], kind, f"unexpected type {content_type!r}"
            if kind == "poster" and "image/jpeg" not in content_type:
                return record["id"], kind, f"unexpected type {content_type!r}"
            if kind == "clip" and not response.headers.get("Content-Range"):
                return record["id"], kind, "missing Content-Range"
    except (urllib.error.URLError, TimeoutError, OSError) as error:
        return record["id"], kind, str(error)
    return record["id"], kind, None


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--catalog", type=Path, default=CATALOG)
    args = parser.parse_args()

    records = json.loads(args.catalog.read_text(encoding="utf-8"))
    if len(records) != 94:
        raise SystemExit(f"Expected 94 records, found {len(records)}")
    for record in records:
        if not (record.get("textApproved") and record.get("mediaApproved") and record.get("publicationEligible")):
            raise SystemExit(f"Publication gates are not open for {record['id']}")

    clip_urls = [record.get("publicVideoUrl") for record in records]
    poster_urls = [record.get("publicPosterUrl") for record in records]
    if len(set(clip_urls)) != 94 or len(set(poster_urls)) != 94:
        raise SystemExit("Published media URLs are not unique")

    failures = []
    with concurrent.futures.ThreadPoolExecutor(max_workers=8) as executor:
        jobs = [(record, kind) for record in records for kind in ("clip", "poster")]
        for identifier, kind, error in executor.map(lambda job: fetch(*job), jobs):
            if error:
                failures.append((identifier, kind, error))

    if failures:
        for identifier, kind, error in failures[:20]:
            print(f"FAIL {identifier} {kind}: {error}")
        print(f"{len(failures)} of {len(records) * 2} media checks failed")
        return 1
    print(f"Verified {len(records)} clips (206 + video/mp4) and {len(records)} posters (200 + image/jpeg)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
