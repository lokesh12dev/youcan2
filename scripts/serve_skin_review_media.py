"""Serve audited source clips to the localhost Flutter review UI only.

This is a loopback development fixture, not member hosting. It never uploads
media, creates a storage account, or makes the source clips public.
"""

import argparse
import json
import re
import subprocess
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlsplit


EXPECTED_IDS = {f"V{number:03}" for number in range(1, 95)}
ALLOWED_ORIGINS = {"http://127.0.0.1:8650", "http://localhost:8650"}


def load_records(audit_path: Path, media_root: Path):
    source = audit_path.read_text(encoding="utf-8")
    match = re.search(
        r'<script id="audit" type="application/json">(.*?)</script>',
        source,
        re.DOTALL,
    )
    if match is None:
        raise ValueError("The editorial audit does not contain its source record data")
    rows = json.loads(match.group(1))
    if len(rows) != 94 or {row.get("id") for row in rows} != EXPECTED_IDS:
        raise ValueError("Expected exactly one source record for V001 through V094")

    root = media_root.resolve(strict=True)
    clips = {}
    for row in rows:
        relative = Path(row["file"])
        if relative.is_absolute() or ".." in relative.parts:
            raise ValueError(f"Unsafe source mapping for {row['id']}")
        path = (root / relative).resolve(strict=True)
        if not path.is_relative_to(root) or not path.is_file():
            raise ValueError(f"Missing or outside-root source for {row['id']}")
        if path.stat().st_size != int(row["bytes"]):
            raise ValueError(f"Source size changed for {row['id']}")
        clips[row["id"]] = path
    return clips


class LocalMediaServer(ThreadingHTTPServer):
    daemon_threads = True
    allow_reuse_address = True


def make_handler(clips):
    posters = {}
    poster_lock = threading.Lock()

    class Handler(BaseHTTPRequestHandler):
        server_version = "YouCanLocalMedia/1.0"

        def log_message(self, fmt, *args):
            # Log only route/status data; never print local filesystem paths.
            print(f"{self.command} {self.path.split('?')[0]} - {args[1]}")

        def _cors(self):
            origin = self.headers.get("Origin")
            if origin in ALLOWED_ORIGINS:
                self.send_header("Access-Control-Allow-Origin", origin)
                self.send_header("Vary", "Origin")
                self.send_header("Access-Control-Expose-Headers", "Accept-Ranges, Content-Range, Content-Length")

        def _allowed(self):
            expected_host = f"127.0.0.1:{self.server.server_port}"
            if self.headers.get("Host") != expected_host:
                self.send_error(403)
                return False
            origin = self.headers.get("Origin")
            if origin is not None and origin not in ALLOWED_ORIGINS:
                self.send_error(403)
                return False
            return True

        def do_OPTIONS(self):
            if not self._allowed():
                return
            self.send_response(204)
            self._cors()
            self.send_header("Access-Control-Allow-Methods", "GET, HEAD, OPTIONS")
            self.send_header("Access-Control-Allow-Headers", "Range")
            self.send_header("Access-Control-Max-Age", "600")
            self.end_headers()

        def do_HEAD(self):
            self._serve(send_body=False)

        def do_GET(self):
            self._serve(send_body=True)

        def _serve(self, send_body):
            if not self._allowed():
                return
            route = urlsplit(self.path).path
            if route == "/health":
                body = json.dumps({"status": "ok", "records": len(clips)}).encode()
                self.send_response(200)
                self._cors()
                self.send_header("Content-Type", "application/json; charset=utf-8")
                self.send_header("Content-Length", str(len(body)))
                self.send_header("Cache-Control", "no-store")
                self.end_headers()
                if send_body:
                    self.wfile.write(body)
                return

            match = re.fullmatch(r"/clip/(V\d{3})", route)
            poster_match = re.fullmatch(r"/poster/(V\d{3})", route)
            if poster_match:
                self._serve_poster(poster_match.group(1), send_body)
                return
            path = clips.get(match.group(1)) if match else None
            if path is None:
                self.send_error(404)
                return

            size = path.stat().st_size
            range_header = self.headers.get("Range")
            if range_header is None:
                start, end, status = 0, size - 1, 200
            else:
                parsed = re.fullmatch(r"bytes=(\d*)-(\d*)", range_header.strip())
                if not parsed or (not parsed.group(1) and not parsed.group(2)):
                    self._range_error(size)
                    return
                if parsed.group(1):
                    start = int(parsed.group(1))
                    end = int(parsed.group(2)) if parsed.group(2) else size - 1
                else:
                    suffix = int(parsed.group(2))
                    start, end = max(0, size - suffix), size - 1
                if start >= size or start > end:
                    self._range_error(size)
                    return
                end = min(end, size - 1)
                status = 206

            length = end - start + 1
            self.send_response(status)
            self._cors()
            self.send_header("Content-Type", "video/mp4")
            self.send_header("Content-Length", str(length))
            self.send_header("Accept-Ranges", "bytes")
            self.send_header("Cache-Control", "private, no-store")
            self.send_header("X-Content-Type-Options", "nosniff")
            if status == 206:
                self.send_header("Content-Range", f"bytes {start}-{end}/{size}")
            self.end_headers()
            if not send_body:
                return
            try:
                with path.open("rb") as clip:
                    clip.seek(start)
                    remaining = length
                    while remaining:
                        chunk = clip.read(min(256 * 1024, remaining))
                        if not chunk:
                            break
                        self.wfile.write(chunk)
                        remaining -= len(chunk)
            except (BrokenPipeError, ConnectionResetError):
                pass

        def _serve_poster(self, identifier, send_body):
            path = clips.get(identifier)
            if path is None:
                self.send_error(404)
                return
            with poster_lock:
                poster = posters.get(identifier)
                if poster is None:
                    try:
                        result = subprocess.run(
                            [
                                "ffmpeg", "-hide_banner", "-loglevel", "error", "-ss", "0.5",
                                "-i", str(path), "-frames:v", "1", "-vf", "scale=480:-2",
                                "-f", "image2pipe", "-vcodec", "mjpeg", "-q:v", "4", "pipe:1",
                            ],
                            check=True,
                            capture_output=True,
                            timeout=20,
                        )
                        poster = result.stdout
                        posters[identifier] = poster
                    except (OSError, subprocess.SubprocessError):
                        self.send_error(503, "Poster extraction is unavailable on this workstation")
                        return
            self.send_response(200)
            self._cors()
            self.send_header("Content-Type", "image/jpeg")
            self.send_header("Content-Length", str(len(poster)))
            self.send_header("Cache-Control", "private, max-age=3600")
            self.send_header("X-Content-Type-Options", "nosniff")
            self.end_headers()
            if send_body:
                self.wfile.write(poster)

        def _range_error(self, size):
            self.send_response(416)
            self._cors()
            self.send_header("Content-Range", f"bytes */{size}")
            self.send_header("Content-Length", "0")
            self.end_headers()

    return Handler


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--audit", type=Path, required=True, help="Existing private editorial audit HTML")
    parser.add_argument("--media-root", type=Path, required=True, help="Root directory containing source clips")
    parser.add_argument("--port", type=int, default=8651)
    args = parser.parse_args()
    clips = load_records(args.audit, args.media_root)
    server = LocalMediaServer(("127.0.0.1", args.port), make_handler(clips))
    print(f"Local-only video review ready at http://127.0.0.1:{args.port} ({len(clips)} source records)")
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        print("Local review server stopped")
    finally:
        server.server_close()


if __name__ == "__main__":
    main()
