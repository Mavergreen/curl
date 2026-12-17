# platform: macOS-only -- the Mavericks guest ships Python 2.7
"""Measure curl routing using two loopback endpoints and no outside network."""
from __future__ import print_function

import subprocess
import sys
import threading
try:
    from http.server import BaseHTTPRequestHandler, HTTPServer
except ImportError:
    from BaseHTTPServer import BaseHTTPRequestHandler, HTTPServer


class Handler(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def do_GET(self):
        self.send_response(200)
        self.end_headers()
        self.wfile.write(self.server.label)

    def do_CONNECT(self):
        self.server.connects.append(self.path)
        self.send_error(403)


def serve(label):
    server = HTTPServer(('127.0.0.1', 0), Handler)
    server.label = label
    server.connects = []
    thread = threading.Thread(target=server.serve_forever)
    thread.daemon = True
    thread.start()
    return server


origin = serve(b'origin')
proxy = serve(b'proxy')
target = '127.0.0.1:%d' % origin.server_port
via = 'http://127.0.0.1:%d' % proxy.server_port
for exe in sys.argv[1:]:
    command = [exe, '-q', '-sS', '--max-time', '5']
    for name, env, opts, expected in [
        ('direct', {}, [], b'origin'),
        ('http_proxy', {'http_proxy': via}, [], b'proxy'),
        ('HTTP_PROXY', {'HTTP_PROXY': via}, [], b'origin'),
        ('all_proxy', {'all_proxy': via}, [], b'proxy'),
        ('NO_PROXY', {'http_proxy': via, 'NO_PROXY': '127.0.0.1'}, [], b'origin'),
        ('explicit', {}, ['--proxy', via], b'proxy'),
        ('empty', {'http_proxy': via}, ['--proxy', ''], b'origin'),
        ('noproxy', {'http_proxy': via}, ['--noproxy', '*'], b'origin'),
    ]:
        actual = subprocess.check_output(command + opts + ['http://' + target], env=env)
        if actual != expected:
            sys.exit('%s %s expected %r, got %r' % (exe, name, expected, actual))
    for key in ('https_proxy', 'HTTPS_PROXY'):
        proxy.connects[:] = []
        attempt = subprocess.Popen(command + ['https://' + target], env={key: via},
                                   stdout=subprocess.PIPE, stderr=subprocess.PIPE)
        _, error = attempt.communicate()
        if not attempt.returncode or proxy.connects != [target]:
            sys.exit('%s %s expected a rejected CONNECT, got %r %r' %
                     (exe, key, proxy.connects, error))
    print('%s passed 10 proxy routing checks' % exe)
