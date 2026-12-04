#!/usr/bin/env python3
"""Lightweight LocalSend v2 CLI/daemon bridge for I-Shell.
Commands:
  discover [--port 53317] [--timeout 1.5]   -> JSON list of peers on LAN
  send-text <ip> <port> <protocol> <alias> <text>
  send-file <ip> <port> <protocol> <alias> <filepath>
  serve <alias> <download_dir> <port>       -> runs HTTP v2 receiver, printing JSON events
"""
import http.server
import json
import mimetypes
import os
import socket
import ssl
import struct
import sys
import threading
import time
import urllib.request
import uuid

MULTICAST_GROUP = "224.0.0.167"


def local_ip() -> str:
    try:
        s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        s.connect(("8.8.8.8", 80))
        ip = s.getsockname()[0]
        s.close()
        return ip
    except Exception:
        return "127.0.0.1"


def probe_peer(ip: str, port: int, timeout: float = 0.35):
    for proto in ("https", "http"):
        url = f"{proto}://{ip}:{port}/api/localsend/v2/info"
        try:
            ctx = ssl._create_unverified_context() if proto == "https" else None
            req = urllib.request.Request(url, method="GET")
            with urllib.request.urlopen(req, timeout=timeout, context=ctx) as resp:
                data = json.loads(resp.read().decode("utf-8"))
                return {
                    "ip": ip,
                    "port": port,
                    "protocol": proto,
                    "alias": data.get("alias", ip),
                    "deviceModel": data.get("deviceModel", "Device"),
                    "deviceType": data.get("deviceType", "desktop"),
                    "fingerprint": data.get("fingerprint", ip),
                }
        except Exception:
            continue
    return None


def discover(port: int = 53317, timeout: float = 1.4):
    my_ip = local_ip()
    peers = {}
    lock = threading.Lock()

    # 1) Listen briefly for multicast announcements
    def listen_mcast():
        try:
            sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM, socket.IPPROTO_UDP)
            sock.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
            sock.bind(("", port))
            mreq = struct.pack("4sl", socket.inet_aton(MULTICAST_GROUP), socket.INADDR_ANY)
            sock.setsockopt(socket.IPPROTO_IP, socket.IP_ADD_MEMBERSHIP, mreq)
            sock.settimeout(timeout)
            end = time.time() + timeout
            while time.time() < end:
                try:
                    data, addr = sock.recvfrom(4096)
                    if addr[0] == my_ip:
                        continue
                    info = json.loads(data.decode("utf-8"))
                    p = {
                        "ip": addr[0],
                        "port": info.get("port", port),
                        "protocol": info.get("protocol", "https"),
                        "alias": info.get("alias", addr[0]),
                        "deviceModel": info.get("deviceModel", "Device"),
                        "deviceType": info.get("deviceType", "desktop"),
                        "fingerprint": info.get("fingerprint", addr[0]),
                    }
                    with lock:
                        peers[addr[0]] = p
                except socket.timeout:
                    break
                except Exception:
                    continue
            sock.close()
        except Exception:
            pass

    t_mcast = threading.Thread(target=listen_mcast, daemon=True)
    t_mcast.start()

    # 2) Fast TCP port scan on local /24 subnet
    prefix = ".".join(my_ip.split(".")[:3])
    open_ips = []
    scan_lock = threading.Lock()

    def check_tcp(ip: str):
        if ip == my_ip:
            return
        s = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
        s.settimeout(0.18)
        try:
            if s.connect_ex((ip, port)) == 0:
                with scan_lock:
                    open_ips.append(ip)
        except Exception:
            pass
        finally:
            s.close()

    threads = []
    for i in range(1, 255):
        t = threading.Thread(target=check_tcp, args=(f"{prefix}.{i}",), daemon=True)
        t.start()
        threads.append(t)
    for t in threads:
        t.join(timeout=0.4)

    for ip in open_ips:
        p = probe_peer(ip, port, 0.5)
        if p:
            with lock:
                peers[ip] = p

    t_mcast.join(timeout=0.3)
    print(json.dumps(list(peers.values())))


def send_payload(ip: str, port: int, proto: str, alias: str, files_meta: dict, file_blobs: dict):
    ctx = ssl._create_unverified_context() if proto == "https" else None
    prep_url = f"{proto}://{ip}:{port}/api/localsend/v2/prepare-upload"
    body = json.dumps({
        "info": {
            "alias": alias or socket.gethostname(),
            "version": "2.1",
            "deviceModel": "Linux",
            "deviceType": "desktop",
            "fingerprint": str(uuid.getnode()),
            "port": port,
            "protocol": "http",
            "download": False,
        },
        "files": files_meta,
    }).encode("utf-8")
    req = urllib.request.Request(prep_url, data=body, headers={"Content-Type": "application/json"}, method="POST")
    with urllib.request.urlopen(req, timeout=15, context=ctx) as resp:
        prep = json.loads(resp.read().decode("utf-8"))

    session_id = prep["sessionId"]
    tokens = prep["files"]
    for fid, token in tokens.items():
        up_url = f"{proto}://{ip}:{port}/api/localsend/v2/upload?sessionId={session_id}&fileId={fid}&token={token}"
        blob = file_blobs[fid]
        up_req = urllib.request.Request(up_url, data=blob, headers={"Content-Type": "application/octet-stream"}, method="POST")
        with urllib.request.urlopen(up_req, timeout=60, context=ctx) as resp:
            resp.read()
    print(json.dumps({"ok": True}))


def send_text(ip: str, port: int, proto: str, alias: str, text: str):
    fid = str(uuid.uuid4())
    raw = text.encode("utf-8")
    meta = {
        fid: {
            "id": fid,
            "fileName": "clipboard.txt",
            "size": len(raw),
            "fileType": "text/plain",
            "preview": text[:120],
        }
    }
    send_payload(ip, port, proto, alias, meta, {fid: raw})


def send_file(ip: str, port: int, proto: str, alias: str, path: str):
    path = os.path.expanduser(path)
    fid = str(uuid.uuid4())
    with open(path, "rb") as f:
        raw = f.read()
    mime, _ = mimetypes.guess_type(path)
    meta = {
        fid: {
            "id": fid,
            "fileName": os.path.basename(path),
            "size": len(raw),
            "fileType": mime or "application/octet-stream",
        }
    }
    send_payload(ip, port, proto, alias, meta, {fid: raw})


def serve(alias: str, download_dir: str, port: int):
    dl_dir = os.path.expanduser(download_dir)
    os.makedirs(dl_dir, exist_ok=True)
    fp = str(uuid.getnode())
    sessions = {}

    class Handler(http.server.BaseHTTPRequestHandler):
        def log_message(self, *args):
            pass

        def _json(self, code: int, obj):
            raw = json.dumps(obj).encode("utf-8")
            self.send_response(code)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(raw)))
            self.end_headers()
            self.wfile.write(raw)

        def do_GET(self):
            if self.path.startswith("/api/localsend/v2/info"):
                self._json(200, {
                    "alias": alias,
                    "version": "2.1",
                    "deviceModel": "I-Shell",
                    "deviceType": "desktop",
                    "fingerprint": fp,
                    "download": False,
                })
            else:
                self._json(404, {"error": "not found"})

        def do_POST(self):
            length = int(self.headers.get("Content-Length", "0"))
            raw = self.rfile.read(length) if length > 0 else b""
            if self.path.startswith("/api/localsend/v2/prepare-upload"):
                req = json.loads(raw.decode("utf-8"))
                sid = str(uuid.uuid4())
                tokens = {}
                files = {}
                for fid, fmeta in req.get("files", {}).items():
                    tok = str(uuid.uuid4())
                    tokens[fid] = tok
                    files[fid] = {"name": os.path.basename(fmeta.get("fileName", "file")), "type": fmeta.get("fileType", ""), "token": tok}
                sessions[sid] = {"sender": req.get("info", {}).get("alias", self.client_address[0]), "files": files}
                self._json(200, {"sessionId": sid, "files": tokens})
            elif self.path.startswith("/api/localsend/v2/upload"):
                from urllib.parse import parse_qs, urlparse
                qs = parse_qs(urlparse(self.path).query)
                sid = qs.get("sessionId", [""])[0]
                fid = qs.get("fileId", [""])[0]
                tok = qs.get("token", [""])[0]
                sess = sessions.get(sid)
                if not sess or fid not in sess["files"] or sess["files"][fid]["token"] != tok:
                    self._json(403, {"error": "invalid session"})
                    return
                finfo = sess["files"][fid]
                if finfo["type"] == "text/plain" and finfo["name"] == "clipboard.txt":
                    txt = raw.decode("utf-8", errors="replace")
                    print(json.dumps({"event": "text", "sender": sess["sender"], "text": txt}), flush=True)
                else:
                    dest = os.path.join(dl_dir, finfo["name"])
                    base, ext = os.path.splitext(dest)
                    n = 1
                    while os.path.exists(dest):
                        dest = f"{base}_{n}{ext}"
                        n += 1
                    with open(dest, "wb") as f:
                        f.write(raw)
                    print(json.dumps({"event": "file", "sender": sess["sender"], "path": dest, "name": os.path.basename(dest)}), flush=True)
                self._json(200, {"ok": True})
            else:
                self._json(404, {"error": "not found"})

    srv = http.server.ThreadingHTTPServer(("0.0.0.0", port), Handler)
    print(json.dumps({"event": "ready", "ip": local_ip(), "port": port}), flush=True)
    srv.serve_forever()


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else ""
    if cmd == "discover":
        discover(int(sys.argv[2]) if len(sys.argv) > 2 else 53317)
    elif cmd == "send-text":
        send_text(sys.argv[2], int(sys.argv[3]), sys.argv[4], sys.argv[5], sys.argv[6])
    elif cmd == "send-file":
        send_file(sys.argv[2], int(sys.argv[3]), sys.argv[4], sys.argv[5], sys.argv[6])
    elif cmd == "serve":
        serve(sys.argv[2], sys.argv[3], int(sys.argv[4]))
    else:
        sys.exit(1)
