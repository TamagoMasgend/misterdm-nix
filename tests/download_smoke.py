#!/usr/bin/env python3
"""Exercise the packaged MDM launcher with a real loopback HTTP download."""

import argparse
import hashlib
import http.server
import json
import os
from pathlib import Path
import random
import re
import struct
import subprocess
import tempfile
import threading

SIZE = 3 << 20
ELF_MACHINE_X86_64 = 62


def fail(message):
    raise SystemExit(message)


def require_x86_64_elf(path):
    with path.open("rb") as stream:
        head = stream.read(20)
    if len(head) != 20 or head[:4] != b"\x7fELF" or head[4] != 2:
        fail(f"{path}: expected a 64-bit ELF executable")
    machine = struct.unpack_from("<H", head, 18)[0]
    if machine != ELF_MACHINE_X86_64:
        fail(f"{path}: expected x86-64 ELF machine 62, got {machine}")
    print(f"{path.name}: ELF x86-64")


def file_sha256(path):
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def serve(body):
    class Handler(http.server.BaseHTTPRequestHandler):
        protocol_version = "HTTP/1.1"

        def log_message(self, *args):
            pass

        def do_HEAD(self):
            self.answer(head=True)

        def do_GET(self):
            self.answer(head=False)

        def answer(self, head):
            if self.path != "/file":
                self.send_response(404)
                self.send_header("Content-Length", "0")
                self.end_headers()
                return

            start, end = 0, len(body) - 1
            match = re.fullmatch(r"bytes=(\d+)-(\d*)", self.headers.get("Range", ""))
            if match:
                start = int(match.group(1))
                end = min(int(match.group(2)) if match.group(2) else end, len(body) - 1)
                if start >= len(body) or start > end:
                    self.send_response(416)
                    self.send_header("Content-Range", f"bytes */{len(body)}")
                    self.send_header("Content-Length", "0")
                    self.end_headers()
                    return
                self.send_response(206)
                self.send_header("Content-Range", f"bytes {start}-{end}/{len(body)}")
            else:
                self.send_response(200)
            self.send_header("Content-Type", "application/octet-stream")
            self.send_header("Accept-Ranges", "bytes")
            self.send_header("Content-Length", str(end - start + 1))
            self.end_headers()
            if not head:
                try:
                    self.wfile.write(body[start : end + 1])
                except BrokenPipeError:
                    pass

    server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Handler)
    thread = threading.Thread(target=server.serve_forever, daemon=True)
    thread.start()
    return server, thread, f"http://127.0.0.1:{server.server_address[1]}/file"


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("bin_dir", type=Path)
    parser.add_argument("app_binary", type=Path, help="underlying app ELF, not its wrapper")
    parser.add_argument("expected_version")
    args = parser.parse_args()

    bin_dir = args.bin_dir.resolve()
    launcher = bin_dir / "misterdownloadmanager"
    app_binary = args.app_binary.resolve()
    programs = [launcher, app_binary] + [
        bin_dir / name
        for name in (
            "misterdownloadmanager-cli",
            "misterdownloadmanager-nmhost",
            "misterdownloadmanager-mcp",
        )
    ]
    for program in programs:
        if not program.is_file() or not os.access(program, os.X_OK):
            fail(f"{program}: missing or not executable")

    require_x86_64_elf(app_binary)
    for name in ("misterdownloadmanager-cli", "misterdownloadmanager-nmhost", "misterdownloadmanager-mcp"):
        require_x86_64_elf(bin_dir / name)
    if launcher != app_binary:
        with launcher.open("rb") as stream:
            if stream.read(2) != b"#!":
                fail(f"{launcher}: expected the packaged wrapper script")
        print(f"{launcher.name}: wrapper script; underlying ELF checked")

    version = subprocess.run(
        [str(bin_dir / "misterdownloadmanager-mcp"), "--version"],
        capture_output=True,
        text=True,
        timeout=30,
    )
    if version.returncode or version.stdout.split()[-1:] != [args.expected_version]:
        fail(f"misterdownloadmanager-mcp --version: {version.returncode} {version.stdout!r} {version.stderr!r}")
    print(version.stdout.strip())

    body = random.Random(668).randbytes(SIZE)
    expected_hash = hashlib.sha256(body).hexdigest()
    server, thread, url = serve(body)
    try:
        with tempfile.TemporaryDirectory(prefix="mdm-nix-download-") as work:
            root = Path(work)
            data = root / "data"
            downloads = root / "downloads"
            home = root / "home"
            for directory in (data, downloads, home, root / "config", root / "cache", root / "xdg-data", root / "state"):
                directory.mkdir()
            destination = downloads / "smoke.bin"
            env = dict(
                os.environ,
                HOME=str(home),
                XDG_CONFIG_HOME=str(root / "config"),
                XDG_CACHE_HOME=str(root / "cache"),
                XDG_DATA_HOME=str(root / "xdg-data"),
                XDG_STATE_HOME=str(root / "state"),
                MDM_DATA_DIR=str(data),
                MDM_DOWNLOADS=str(downloads),
                MDM_REMOTE="off",
                NO_PROXY="127.0.0.1,localhost",
                no_proxy="127.0.0.1,localhost",
            )
            result = subprocess.run(
                [
                    str(launcher),
                    "--cli",
                    "--json",
                    "get",
                    url,
                    "-o",
                    str(destination),
                    "--connections",
                    "4",
                    "--proxy",
                    "none",
                    "--checksum",
                    f"sha256:{expected_hash}",
                ],
                capture_output=True,
                text=True,
                timeout=120,
                env=env,
            )
            try:
                events = [json.loads(line) for line in result.stdout.splitlines() if line.strip()]
            except json.JSONDecodeError as error:
                fail(f"invalid JSON output: {error}: {result.stdout[-2000:]} {result.stderr[-2000:]}")
            if result.returncode or not events or events[-1].get("event") != "done":
                fail(f"download failed ({result.returncode}): {result.stdout[-2000:]} {result.stderr[-2000:]}")
            actual_hash = file_sha256(destination)
            if actual_hash != expected_hash:
                fail(f"downloaded file hash {actual_hash} != expected {expected_hash}")
            print(f"downloaded {SIZE} bytes whole; sha256={actual_hash}; event={events[-1]}")
    finally:
        server.shutdown()
        server.server_close()
        thread.join(timeout=5)


if __name__ == "__main__":
    main()
