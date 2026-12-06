"""One loopback-only origin for offline AVFoundation HLS fixture testing."""
import functools
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
import sys

root, port_file = sys.argv[1:]
handler = functools.partial(SimpleHTTPRequestHandler, directory=root)
with ThreadingHTTPServer(("127.0.0.1", 0), handler) as server:
    Path(port_file).write_text(str(server.server_port), encoding="utf-8")
    server.serve_forever()
