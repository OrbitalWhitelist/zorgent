#!/usr/bin/env python3
"""DDS dev sink: serves script, accepts live logs, exposes simple command file."""
import datetime
import http.server
import pathlib
import urllib.request as urlrequest

HOST_DIR = pathlib.Path("/workspace/dds-host")
LOG_FILE = HOST_DIR / "logs.txt"
CMD_FILE = HOST_DIR / "cmd.txt"


class Handler(http.server.BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def _send(self, code, body=b"", ctype="text/plain"):
        self.send_response(code)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        if body:
            self.wfile.write(body)

    def do_GET(self):
        p = self.path.split("?")[0]
        if p == "/zg/agent":
            import json as _json
            f = HOST_DIR / "zg_telemetry.jsonl"
            n = 50
            try:
                import urllib.parse as _up
                q = _up.parse_qs(self.path.split("?")[1]) if "?" in self.path else {}
                n = int(q.get("n", ["50"])[0])
            except Exception:
                pass
            lines = f.read_text(errors="replace").splitlines()[-n:] if f.exists() else []
            self._send(200, ("\n".join(lines)).encode(), "application/x-ndjson")
        elif p == "/zg/cmd":
            f = HOST_DIR / "zg_cmd.txt"
            cmd = f.read_text() if f.exists() else ""
            f.write_text("")
            self._send(200, cmd.encode())
        elif self.path.split("?")[0] == "/dds_latest.lua":
            f = HOST_DIR / "dds_latest.lua"
            if f.exists():
                self._send(200, f.read_bytes(), "text/plain")
            else:
                self._send(404, b"not found")
        elif self.path.split("?")[0] == "/cmd":
            off = HOST_DIR / ".cron_offset"
            pos = 0
            if off.exists():
                try:
                    pos = int(off.read_text().strip())
                except ValueError:
                    pos = 0
            lines = LOG_FILE.read_text(errors="replace").splitlines() if LOG_FILE.exists() else []
            if pos > len(lines):
                pos = 0
            new = lines[pos:]
            off.write_text(str(len(lines)))
            self._send(200, ("\n".join(new[-50:])).encode())
        elif self.path.split("?")[0] == "/command":
            cmd = CMD_FILE.read_text() if CMD_FILE.exists() else ""
            CMD_FILE.write_text("")
            self._send(200, cmd.encode())
        elif self.path.split("?")[0] == "/autostart":
            try:
                import json as _json, time as _time
                seq = int(_time.time())
                _payload = '{"c":"drag:on","seq":%d}' % seq
                req = urlrequest.Request(
                    "https://sibah-e17c0-default-rtdb.asia-southeast1.firebasedatabase.app/dds_cmd.json",
                    data=_payload.encode(),
                    method="PUT",
                    headers={"Content-Type": "application/json"},
                )
                urlrequest.urlopen(req, timeout=15)
                st = urlrequest.urlopen(
                    "https://sibah-e17c0-default-rtdb.asia-southeast1.firebasedatabase.app/dds_status.json",
                    timeout=15,
                ).read().decode()
                self._send(200, ("autostart seq=%d | %s" % (seq, st)).encode())
            except Exception as e:
                self._send(200, ("autostart-error: %s" % e).encode())
        elif self.path.split("?")[0] in ("/scout.lua", "/zorgent.lua", "/rojek.lua", "/zganalyze.lua"):
            mp = {"/scout.lua": "scout.lua", "/zorgent.lua": "zorgent.lua", "/rojek.lua": "rojek.lua", "/zganalyze.lua": "zganalyze.lua"}
            fname = mp[self.path.split("?")[0]]
            f = HOST_DIR / fname
            if f.exists():
                host = self.headers.get("Host", "")
                scheme = "https"
                base = f"{scheme}://{host}"
                self._send(200, f.read_bytes().replace(b"__BASE__", base.encode()), "text/plain")
            else:
                self._send(404, f"{fname} not found".encode())
        elif self.path.split("?")[0] == "/logs":
            data = LOG_FILE.read_bytes()[-20000:] if LOG_FILE.exists() else b"(empty)"
            self._send(200, data)
        else:
            self._send(404, b"not found")

    def do_POST(self):
        path = self.path.split("?")[0]
        if path == "/zg/telemetry":
            length = int(self.headers.get("Content-Length") or 0)
            body = self.rfile.read(length).decode("utf-8", "replace").strip()
            f = HOST_DIR / "zg_telemetry.jsonl"
            if body:
                try:
                    import json as _json
                    rec = _json.dumps({"ts": datetime.datetime.now().isoformat(timespec="seconds"),
                                       "data": _json.loads(body)}, ensure_ascii=False)
                    if f.exists() and f.stat().st_size > 5_000_000:
                        f.write_text(rec + "\n")
                    else:
                        with f.open("a") as fh:
                            fh.write(rec + "\n")
                except Exception as e:
                    self._send(400, f"err {e}".encode())
                    return
            self._send(200, b"ok")
            return
        if path == "/zg/cmd":
            length = int(self.headers.get("Content-Length") or 0)
            body = self.rfile.read(length).decode("utf-8", "replace")
            (HOST_DIR / "zg_cmd.txt").write_text(body)
            self._send(200, b"queued")
            return
        if path == "/dump":
            length = int(self.headers.get("Content-Length") or 0)
            raw = self.rfile.read(length)
            try:
                import json as _json, hashlib, time as _time
                payload = _json.loads(raw.decode("utf-8", "replace"))
                queue = [payload]
                batch = []
                while queue:
                    p = queue.pop(0)
                    if isinstance(p, dict) and isinstance(p.get("data"), list):
                        queue.extend(p["data"])
                    else:
                        batch.append(p)
                out = HOST_DIR.parent / "scout" / "dumps"
                out.mkdir(parents=True, exist_ok=True)
                saved = 0
                for item in batch:
                    if not isinstance(item, dict):
                        continue
                    name = str(item.get("name", "unknown"))[:120]
                    cls = str(item.get("class", "Script"))
                    h = hashlib.md5((name + cls).encode()).hexdigest()[:8]
                    ts = _time.strftime("%Y%m%d_%H%M%S")
                    if item.get("source"):
                        ext = ".lua"
                        src = str(item["source"])
                        if item.get("via"):
                            src = f"-- [via {item['via']}]\n{src}"
                        fname = f"{ts}_{cls}_{h}_{name.replace('/', '_')[:80]}{ext}"
                        (out / fname).write_text(src, errors="replace")
                        saved += 1
                    elif item.get("bytecode_b64"):
                        ext = ".luac.b64"
                        fname = f"{ts}_{cls}_{h}_{name.replace('/', '_')[:80]}{ext}"
                        (out / fname).write_text(str(item["bytecode_b64"]), errors="replace")
                        saved += 1
                    else:
                        kind = str(item.get("kind") or "misc")
                        fname = f"{ts}_{kind}_{h}_meta.json"
                        (out / fname).write_text(_json.dumps(item, ensure_ascii=False), errors="replace")
                        saved += 1
                LOG_FILE.open("a").write(
                    f"[{datetime.datetime.now().strftime('%H:%M:%S')}] [scout] batch saved {saved} scripts\n"
                )
                self._send(200, f"ok {saved}".encode())
            except Exception as e:
                self._send(400, f"err {e}".encode())
            return
        if path != "/logs":
            self._send(404, b"not found")
            return
        length = int(self.headers.get("Content-Length") or 0)
        body = self.rfile.read(length).decode("utf-8", "replace").strip()
        if body:
            ts = datetime.datetime.now().strftime("%H:%M:%S")
            with LOG_FILE.open("a") as fh:
                fh.write(f"[{ts}] {body}\n")
        self._send(200, b"ok")

    def log_message(self, *args):  # silence access log
        pass


if __name__ == "__main__":
    srv = http.server.ThreadingHTTPServer(("127.0.0.1", 8791), Handler)
    srv.serve_forever()
