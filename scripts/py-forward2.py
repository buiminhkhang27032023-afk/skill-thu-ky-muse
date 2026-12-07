#!/usr/bin/env python3
"""Minimal TCP forwarder: listen on <listen_ip>:443, CONNECT <target>:443
via the egress proxy from HTTPS_PROXY env, then relay raw bytes both ways.
No credentials or keys are logged. Usage: py-forward2.py <target_host> <listen_ip>
"""
import os, socket, sys, threading, urllib.parse

target = sys.argv[1]
listen_ip = sys.argv[2]
proxy_url = os.environ.get("HTTPS_PROXY") or os.environ.get("https_proxy") or ""
p = urllib.parse.urlparse(proxy_url)
proxy_host, proxy_port = p.hostname, p.port or 3128
auth = ""
if p.username:
    import base64
    auth = "Proxy-Authorization: Basic " + base64.b64encode(
        f"{urllib.parse.unquote(p.username)}:{urllib.parse.unquote(p.password or '')}".encode()
    ).decode() + "\r\n"

def relay(src, dst):
    try:
        while True:
            data = src.recv(65536)
            if not data:
                break
            dst.sendall(data)
    except OSError:
        pass
    finally:
        try:
            dst.shutdown(socket.SHUT_WR)
        except OSError:
            pass

def handle(client):
    try:
        proxy = socket.create_connection((proxy_host, proxy_port), timeout=30)
        req = f"CONNECT {target}:443 HTTP/1.1\r\nHost: {target}:443\r\n{auth}\r\n"
        proxy.sendall(req.encode())
        resp = b""
        while b"\r\n\r\n" not in resp:
            chunk = proxy.recv(4096)
            if not chunk:
                raise OSError("proxy closed CONNECT")
            resp += chunk
        if b"200" not in resp.split(b"\r\n", 1)[0]:
            raise OSError("CONNECT failed")
        t1 = threading.Thread(target=relay, args=(client, proxy), daemon=True)
        t2 = threading.Thread(target=relay, args=(proxy, client), daemon=True)
        t1.start(); t2.start()
        t1.join(); t2.join()
    except OSError:
        pass
    finally:
        try:
            client.close()
        except OSError:
            pass

srv = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
srv.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
srv.bind((listen_ip, 443))
srv.listen(50)
while True:
    client, _ = srv.accept()
    threading.Thread(target=handle, args=(client,), daemon=True).start()
