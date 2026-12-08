"""Prepare a private, offline editorial workspace from the existing video audit."""

import argparse
import json
import os
import re
import secrets
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlsplit


ROUTES = {
    "Food recipes": "food",
    "Glow Drinks": "drink",
    "Homemade face masks": "topical",
    "DIY topical": "topical",
    "Skincare products": "product",
    "Daily routines": "routine",
    "Body care": "topical",
    "Hair care": "topical",
}

CHILLA_DRAFT = {
    "title": "Beetroot and oats chilla",
    "purpose": "Editorial candidate: document how the colored batter is made and cooked.",
    "equipment": ["Blender or grinder", "Mixing bowl", "Griddle", "Kitchen scale for validation"],
    "observed_actions": [
        "Beetroot and aromatics appear in the blending sequence.",
        "Oats and suji are shown before the colored batter.",
        "The batter is spread and cooked on a griddle.",
    ],
    "open_checks": [
        "Reproduce the batch and weigh edible ingredients and the finished batch.",
        "Measure cooking fat used and document whether it is retained.",
        "Record the number and weights of finished portions.",
        "Verify the exact suji package for wheat and check oat cross-contact separately.",
        "Review cooking and storage directions, then calculate nutrients on the verified basis.",
    ],
}


def prepare(existing, media_root):
    if {item["id"] for item in existing} != {f"V{i:03}" for i in range(1, 95)} or len(existing) != 94:
        raise ValueError("Expected 94 unique source occurrences")
    for item in existing:
        media = (media_root / item["file"]).resolve()
        if not media.is_relative_to(media_root) or not media.is_file():
            raise ValueError(f"Missing or outside the source directory: {item['id']}")
        route = ROUTES[item["category"]]
        readiness = ["Source analyzed", "Metadata prepared", "Rights verification required",
                     "Safety review required", "Chapter verification required"]
        if route in {"food", "drink"}:
            readiness.append("Recipe measurement required")
        if route == "product":
            readiness.append("Product identity verification required")
        if "hold" in item["disposition"].lower():
            readiness.append("Restricted")
        draft = CHILLA_DRAFT if item["id"] == "V052" else None
        if draft:
            readiness.append("Written lesson drafted")
        yield {
            **item,
            "intended_route": route,
            "readiness": readiness,
            "lesson_candidate": draft,
            "verified_chapters": [],
            "approved_text": False,
            "approved_media": False,
            "publication_eligible": False,
            "local_video": media.as_uri(),
        }


PAGE = """<!doctype html>
<html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width">
<title>YouCan · Private editorial review</title>
<style>
html{color-scheme:dark;background:#151312;color:#faf4ef;font:16px system-ui}
body{max-width:72rem;margin:auto;padding:1.25rem} a{color:#f4ae8c}
main{display:grid;gap:1.25rem;grid-template-columns:minmax(16rem,1fr) minmax(24rem,2fr)}
@media(max-width:700px){main{grid-template-columns:1fr}}
video{width:100%;max-height:55vh;background:#000} input,select,textarea,button{font:inherit;padding:.6rem}
label{display:block;margin:.6rem 0} select,textarea{width:100%;box-sizing:border-box}
section{min-width:0} pre{white-space:pre-wrap;overflow-wrap:anywhere;line-height:1.6}
</style>
<header><h1>Private editorial review</h1>
<p>Private source playback · All originals remain on hold. Candidate cues and creator claims are unverified.</p></header>
<main><section>
<label for="category">Source category</label><select id="category"></select>
<label for="filter">Filter by ID, title, route or readiness</label><input id="filter" type="search">
<label for="records">Source occurrence</label><select id="records" size="12"></select>
<p id="count" aria-live="polite"></p>
<label for="notes">Draft review notes for this occurrence</label><textarea id="notes" rows="5"></textarea>
<button id="download">Export notes locally</button>
<label for="import">Reopen notes export</label><input id="import" type="file" accept=".json">
<p id="notice" role="status"></p>
</section><section>
<h2 id="title"></h2><video id="video" controls preload="metadata" playsinline></video>
<p id="playback" role="status"></p>
<p><a id="original">Open original locally</a></p>
<section id="description-panel" aria-labelledby="description-title">
<h3 id="description-title">Source review notes</h3>
<p id="description"></p>
</section>
<h3>Candidate chapter anchors</h3><ol id="chapters"></ol>
<details open><summary>Evidence and readiness</summary><pre id="evidence"></pre></details>
</section></main>
<script id="audit" type="application/json">__AUDIT__</script>
<script>
const byId = id => document.getElementById(id);
const rows = JSON.parse(byId('audit').textContent);
const records = byId('records'), video = byId('video'), notes = byId('notes');
const category = byId('category');
const categories = [
  'Daily routines', 'Food recipes', 'Glow Drinks', 'Diet plans',
  'Homemade face masks', 'Commercial face masks', 'Skincare products',
  'Ingredient library', 'DIY topical', 'Body care', 'Hair care',
];
category.add(new Option(`All clips (${rows.length})`, ''));
for (const name of categories) {
  const count = rows.filter(row => row.category === name).length;
  category.add(new Option(`${name} (${count})`, name));
}
let decisions = Object.create(null);
let shownId;
let pendingCue;
video.addEventListener('error', () => {
  if (shownId) byId('playback').textContent = 'Playback unavailable in this browser. Try opening the original.';
});
video.addEventListener('loadedmetadata', () => {
  byId('playback').textContent = `${video.duration.toFixed(1)} seconds · Original source`;
  if (pendingCue !== undefined && pendingCue < video.duration) video.currentTime = pendingCue;
  pendingCue = undefined;
});
function show() {
  const row = rows.find(r => r.id === records.value);
  byId('title').textContent = row ? `${row.id} · ${row.title}` :
    category.value && !rows.some(r => r.category === category.value)
      ? `No original clips for ${category.value}` : 'No matching sources';
  if (shownId !== row?.id) {
    video.pause();
    shownId = row?.id;
    pendingCue = undefined;
    byId('playback').textContent = '';
    if (row) video.src = row.local_video;
    else { video.removeAttribute('src'); video.load(); }
  }
  video.hidden = !row;
  byId('original').hidden = !row;
  if (row) byId('original').href = row.local_video;
  notes.value = row ? decisions[row.id] ?? '' : '';
  notes.disabled = !row;
  byId('description-panel').hidden = !row;
  byId('description').textContent = row
    ? row.observed_summary || row.reviewed_detail || row.evidence_brief || 'No observations recorded yet.'
    : '';
  byId('chapters').replaceChildren();
  if (row) for (const cue of row.chapters) {
    const li = document.createElement('li'), button = document.createElement('button');
    button.textContent = `${(cue.start_ms / 1000).toFixed(2)} s · ${cue.cue}`;
    button.onclick = () => {
      const time = cue.start_ms / 1000;
      if (!video.readyState) pendingCue = time;
      else if (time < video.duration) video.currentTime = time;
    };
    li.append(button); byId('chapters').append(li);
  }
  const {local_video, chapters, ...evidence} = row ?? {};
  byId('evidence').textContent = row ? JSON.stringify(evidence, null, 2) : '';
}
function filter() {
  const previous = records.value, query = byId('filter').value.trim().toLowerCase();
  const matches = rows.filter(row => (!category.value || row.category === category.value) &&
    [row.id, row.title, row.category, row.intended_route, ...row.readiness]
      .join(' ').toLowerCase().includes(query));
  records.replaceChildren(...matches.map(row => new Option(`${row.id} · ${row.title}`, row.id)));
  records.value = matches.some(row => row.id === previous) ? previous : matches[0]?.id ?? '';
  byId('count').textContent = `${matches.length} of ${rows.length} source records`;
  show();
}
byId('filter').oninput = filter;
category.onchange = filter;
records.onchange = show;
notes.oninput = () => { if (records.value) decisions[records.value] = notes.value; };
byId('download').onclick = () => {
  const data = rows.filter(row => decisions[row.id]?.trim()).map(row =>
    ({id: row.id, sha256: row.sha256, note: decisions[row.id]}));
  const url = URL.createObjectURL(new Blob([JSON.stringify(data, null, 2)], {type: 'application/json'}));
  const a = document.createElement('a'); a.href = url; a.download = 'youcan-editorial-notes.json'; a.click();
  setTimeout(() => URL.revokeObjectURL(url), 1000);
};
byId('import').onchange = async event => {
  try {
    const imported = JSON.parse(await event.target.files[0].text());
    const valid = imported.filter(entry => typeof entry.note === 'string' &&
      rows.some(row => row.id === entry.id && row.sha256 === entry.sha256));
    for (const entry of valid) decisions[entry.id] = entry.note;
    byId('notice').textContent = `Imported ${valid.length} notes matched to source hashes.`;
    show();
  } catch (_) { byId('notice').textContent = 'Could not read the notes export.'; }
};
filter();
</script></html>
"""


def render(audit):
    encoded = json.dumps(audit, ensure_ascii=False).replace("<", "\\u003c")
    return PAGE.replace("__AUDIT__", encoded)


def serve(audit, media_root, port):
    # The capability URL is private to this process and is never part of the app.
    prefix = f"/{secrets.token_urlsafe(24)}/"
    files = {row["id"]: (media_root / row["file"]).resolve() for row in audit}
    page = render([dict(row, local_video=f'{prefix}clip/{row["id"]}') for row in audit]).encode()

    class ReviewHandler(BaseHTTPRequestHandler):
        def log_message(self, *_):
            pass

        def do_HEAD(self):
            self.respond(False)

        def do_GET(self):
            self.respond(True)

        def respond(self, send_body):
            if self.headers.get("Host") != f"127.0.0.1:{self.server.server_port}":
                self.send_error(403)
                return
            path = urlsplit(self.path).path
            if path == prefix:
                self.send_response(200)
                self.headers_for("text/html; charset=utf-8", len(page))
                self.end_headers()
                if send_body:
                    self.wfile.write(page)
                return
            if not path.startswith(f"{prefix}clip/"):
                self.send_error(404)
                return
            source = files.get(path.removeprefix(f"{prefix}clip/"))
            if source is None:
                self.send_error(404)
                return
            try:
                stream = source.open("rb")
            except OSError:
                self.send_error(404)
                return
            with stream:
                size = os.fstat(stream.fileno()).st_size
                requested = self.headers.get("Range")
                start, end = 0, size - 1
                if requested:
                    match = re.fullmatch(r"bytes=(\d{0,20})-(\d{0,20})", requested)
                    if match and any(match.groups()):
                        first, last = match.groups()
                        if first:
                            start = int(first)
                            end = min(int(last), end) if last else end
                        else:
                            start = max(0, size - int(last))
                    else:
                        start = size
                    if start > end:
                        self.send_response(416)
                        self.send_header("Content-Range", f"bytes */{size}")
                        self.end_headers()
                        return
                remaining = end - start + 1
                self.send_response(206 if requested else 200)
                self.headers_for("video/mp4", remaining)
                self.send_header("Accept-Ranges", "bytes")
                if requested:
                    self.send_header("Content-Range", f"bytes {start}-{end}/{size}")
                self.end_headers()
                if send_body:
                    stream.seek(start)
                    try:
                        while remaining and (chunk := stream.read(min(remaining, 128 * 1024))):
                            self.wfile.write(chunk)
                            remaining -= len(chunk)
                    except (BrokenPipeError, ConnectionResetError):
                        pass  # The browser changed clips or sought to a different range.

        def headers_for(self, mime, length):
            self.send_header("Content-Type", mime)
            self.send_header("Content-Length", str(length))
            self.send_header("Cache-Control", "no-store")
            self.send_header("Referrer-Policy", "no-referrer")
            self.send_header("Cross-Origin-Resource-Policy", "same-origin")
            self.send_header("X-Frame-Options", "DENY")

    with ThreadingHTTPServer(("127.0.0.1", port), ReviewHandler) as server:
        print(f"http://127.0.0.1:{server.server_port}{prefix}", flush=True)
        server.serve_forever()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("catalog", type=Path)
    parser.add_argument("media", type=Path)
    parser.add_argument("output", type=Path, nargs="?", help="Private HTML page outside the repository")
    parser.add_argument("--serve", type=int, metavar="PORT", help="Serve private review on 127.0.0.1")
    args = parser.parse_args()
    if (args.output is None) == (args.serve is None):
        parser.error("Specify an output file or --serve PORT")
    media_root = args.media.resolve(strict=True)
    audit = list(prepare(json.loads(args.catalog.read_text()), media_root))
    if args.serve is not None:
        serve(audit, media_root, args.serve)
        return
    output = args.output.resolve()
    if output.is_relative_to(Path(__file__).resolve().parents[1]):
        parser.error("Generate private review pages outside the repository")
    os.umask(0o077)
    with output.open("x", encoding="utf-8") as page:
        page.write(render(audit))
    print(f"{output}: {len(audit)} source records, none approved")


if __name__ == "__main__":
    main()
