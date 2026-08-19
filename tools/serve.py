#!/usr/bin/env python3
"""Serve the web build on http://localhost:8080 from the project root."""
import http.server, socketserver, os
from pathlib import Path

os.chdir(Path(__file__).resolve().parent.parent)
PORT = 8080


class Handler(http.server.SimpleHTTPRequestHandler):
    extensions_map = {**http.server.SimpleHTTPRequestHandler.extensions_map,
                      '.webp': 'image/webp', '.json': 'application/json'}

    def end_headers(self):
        self.send_header('Cache-Control', 'no-store')
        super().end_headers()


with socketserver.TCPServer(('', PORT), Handler) as httpd:
    print(f'http://localhost:{PORT}/index.html   (Ctrl+C to stop)')
    httpd.serve_forever()
