import http.server
import os
import subprocess
import sys
import tempfile
import threading


class Fixture(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        self.send_response(200)
        self.end_headers()
        self.wfile.write(b"Hello from VID")


with tempfile.TemporaryDirectory() as tmp, http.server.HTTPServer(("127.0.0.1", 0), Fixture) as fixture:
    threading.Thread(target=fixture.serve_forever, daemon=True).start()
    url = f"http://127.0.0.1:{fixture.server_port}/"
    env = dict(os.environ, VID_TEST_URL=url, VID_EXAMPLE_DIR=tmp, no_proxy="127.0.0.1")
    subprocess.run([sys.argv[1], "--test"], env=env, timeout=10, check=True)
    fixture.shutdown()
