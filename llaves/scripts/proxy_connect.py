#!/usr/bin/env python3
"""ProxyCommand helper: HTTP CONNECT through the runtime egress proxy (port 3130).

Usage: proxy_connect.py <host> <port>
Reads proxy host/credentials from $HTTPS_PROXY (same env every exec has).
No secrets are stored in this file.
"""
import base64
import os
import select
import socket
import sys
import time
import urllib.parse

LOG = None
def log(msg):
    if os.environ.get("DEBUG_PROXY"):
        with open("/tmp/proxy_connect.log", "a") as f:
            f.write(f"{time.time():.2f} {msg}\n")

def main():
    host, port = sys.argv[1], int(sys.argv[2])
    log(f"start {host}:{port} pid={os.getpid()}")
    u = urllib.parse.urlparse(os.environ["HTTPS_PROXY"])
    proxy_host, proxy_port = u.hostname, 3130
    log(f"proxy={proxy_host}:{proxy_port} user={u.username}")
    auth = ""
    if u.username:
        creds = f"{u.username}:{u.password or ''}"
        auth = "Proxy-Authorization: Basic " + base64.b64encode(creds.encode()).decode() + "\r\n"
    s = socket.create_connection((proxy_host, proxy_port), timeout=150)  # VIA4 2026-11-30: CONNECT del proxy tarda ~43 s (egress lento); 30 s mataba el mesh
    log("tcp connected to proxy")
    req = (f"CONNECT {host}:{port} HTTP/1.1\r\n"
           f"Host: {host}:{port}\r\n{auth}\r\n")
    s.sendall(req.encode())
    buf = b""
    while b"\r\n\r\n" not in buf:
        chunk = s.recv(4096)
        if not chunk:
            sys.stderr.write("proxy: EOF before headers\n")
            return 1
        buf += chunk
    status = buf.split(b"\r\n", 1)[0].decode(errors="replace")
    log(f"connect status: {status} buflen={len(buf)}")
    if " 200" not in status:
        sys.stderr.write(f"proxy: {status}\n")
        return 1
    # The header recv may have swallowed bytes after the headers (e.g. the
    # SSH banner): forward them before relaying.
    rest = buf.split(b"\r\n\r\n", 1)[1]
    if rest:
        sys.stdout.buffer.write(rest)
        sys.stdout.buffer.flush()
    s.setblocking(False)
    stdin_fd = sys.stdin.fileno()
    log("entering relay")
    while True:
        r, _, _ = select.select([stdin_fd, s], [], [], 60)
        if not r:
            log("relay idle timeout")
            return 0
        for src in r:
            try:
                # os.read = single raw read; BufferedReader.read(n) would
                # block trying to fill n bytes from the pipe.
                data = os.read(stdin_fd, 65536) if src == stdin_fd else s.recv(65536)
            except OSError as e:
                log(f"relay read error: {e}")
                return 0
            if not data:
                log("relay EOF")
                return 0
            try:
                if src == stdin_fd:
                    s.sendall(data)
                else:
                    os.write(1, data)
            except OSError as e:
                log(f"relay write error: {e}")
                return 0

if __name__ == "__main__":
    sys.exit(main())
