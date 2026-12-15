#!/usr/bin/env python3
"""proxy_connect_fixed.py — ProxyCommand HTTP CONNECT por el proxy :3130.

Copia de ~/workspace/llaves/scripts/proxy_connect.py con el relay
corregido: el original pone el socket en no-bloqueante y hace sendall(),
que lanza BlockingIOError en cuanto el proxy deja de drenar (~160 KB
subidos) y el handler lo trata como fatal. Aquí el relay usa dos hilos
con sockets bloqueantes: sendall() bloquea hasta drenar en vez de morir.
Sin valores secretos; credenciales solo de $HTTPS_PROXY como el original.
Uso: proxy_connect_fixed.py <host> <port>
"""
import base64
import os
import socket
import sys
import threading
import urllib.parse


def pump_stdin_to_sock(stdin_fd, s):
    try:
        while True:
            data = os.read(stdin_fd, 65536)
            if not data:
                break
            s.sendall(data)
    except OSError:
        pass
    finally:
        try:
            s.shutdown(socket.SHUT_WR)
        except OSError:
            pass


def pump_sock_to_stdout(s, out_fd):
    try:
        while True:
            data = s.recv(65536)
            if not data:
                break
            os.write(out_fd, data)
    except OSError:
        pass


def main():
    host, port = sys.argv[1], int(sys.argv[2])
    u = urllib.parse.urlparse(os.environ["HTTPS_PROXY"])
    proxy_host, proxy_port = u.hostname, 3130
    auth = ""
    if u.username:
        creds = f"{u.username}:{u.password or ''}"
        auth = "Proxy-Authorization: Basic " + base64.b64encode(creds.encode()).decode() + "\r\n"
    s = socket.create_connection((proxy_host, proxy_port), timeout=150)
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
    if " 200" not in status:
        sys.stderr.write(f"proxy: {status}\n")
        return 1
    rest = buf.split(b"\r\n\r\n", 1)[1]
    if rest:
        sys.stdout.buffer.write(rest)
        sys.stdout.buffer.flush()
    t1 = threading.Thread(target=pump_stdin_to_sock,
                          args=(sys.stdin.fileno(), s), daemon=True)
    t2 = threading.Thread(target=pump_sock_to_stdout,
                          args=(s, sys.stdout.fileno()), daemon=True)
    t1.start()
    t2.start()
    t1.join()
    t2.join()
    return 0


if __name__ == "__main__":
    sys.exit(main())
