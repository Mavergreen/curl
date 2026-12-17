# platform: macOS-only -- exercises Darwin curl on loopback
"""Loopback fixture for command-line transfers."""
import gzip
import zlib
import http.server
import subprocess
import sys
import threading
import time

body = b"\x00curl\xff"


class Handler(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        data = body
        if self.path in ("/gzip", "/deflate"):
            self.send_response(200)
            self.send_header("Content-Encoding", self.path[1:])
            data = gzip.compress(body) if self.path == "/gzip" else zlib.compress(body)[2:-4]
        elif self.path == "/redirect":
            self.send_response(302)
            self.send_header("Location", "/binary")
        elif self.path == "/slow":
            time.sleep(2)
            return
        elif self.path == "/binary":
            self.send_response(200)
        else:
            self.send_error(404)
            return
        self.end_headers()
        if self.path != "/redirect":
            self.wfile.write(data)


with http.server.HTTPServer(("127.0.0.1", 0), Handler) as server:
    threading.Thread(target=server.serve_forever, daemon=True).start()
    for path, status in [("redirect", 0), ("gzip", 0), ("deflate", 0), ("missing", 22), ("slow", 28)]:
        url = "http://127.0.0.1:%s/%s" % (server.server_port, path)
        p = subprocess.run([sys.argv[1], "-q", "-fsSL", "--compressed", "--noproxy", "*",
                            "--connect-timeout", "20", "--max-time", "1",
                            "--speed-limit", "1024", "--speed-time", "60", url],
                           stdout=subprocess.PIPE)
        if p.returncode != status or p.stdout != (body if not status else b""):
            raise SystemExit((path, p.returncode, p.stdout))
