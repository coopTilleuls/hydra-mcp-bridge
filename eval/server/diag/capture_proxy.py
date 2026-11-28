#!/usr/bin/env python3
# Logs request bodies and responses sent to OpenRouter, never the headers (they carry the key).
import http.server, sys, os, time, urllib.request

OUT = sys.argv[2]
UPSTREAM = 'https://openrouter.ai'
os.makedirs(OUT, exist_ok=True)


class H(http.server.BaseHTTPRequestHandler):
    def do_POST(self):
        body = self.rfile.read(int(self.headers.get('Content-Length', 0)))
        stamp = f'{time.time():.3f}'
        with open(f'{OUT}/{stamp}.req.json', 'wb') as f:
            f.write(body)
        headers = {k: v for k, v in self.headers.items() if k.lower() not in ('host', 'content-length', 'accept-encoding', 'connection')}
        req = urllib.request.Request(UPSTREAM + self.path, data=body, headers=headers, method='POST')
        try:
            resp = urllib.request.urlopen(req, timeout=300)
            status = resp.status
        except urllib.error.HTTPError as e:
            resp, status = e, e.code
        self.send_response(status)
        for k, v in resp.headers.items():
            if k.lower() not in ('transfer-encoding', 'connection', 'content-length', 'content-encoding'):
                self.send_header(k, v)
        self.send_header('Connection', 'close')
        self.end_headers()
        with open(f'{OUT}/{stamp}.resp.txt', 'wb') as log:
            while True:
                chunk = resp.read1(65536) if hasattr(resp, 'read1') else resp.read(65536)
                if not chunk:
                    break
                log.write(chunk)
                self.wfile.write(chunk)
                self.wfile.flush()

    def log_message(self, *a):
        pass


http.server.ThreadingHTTPServer(('127.0.0.1', int(sys.argv[1])), H).serve_forever()
