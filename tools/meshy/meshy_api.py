"""Chiamate REST a Meshy per quello che il server MCP remoto non ha (Auto Split, UV unwrap…). Vedi docs/meshy.md.

La chiave si legge da MESHY_API_KEY (variabile d'ambiente dell'utente; su Windows anche da HKCU\\Environment se il
processo è partito prima che venisse impostata). Non viene mai stampata.

  python tools/meshy/meshy_api.py get  openapi/v1/print/split/<id>
  python tools/meshy/meshy_api.py post openapi/v1/print/split '{"input_task_id": "...", "mode": "by_parts", ...}'
  python tools/meshy/meshy_api.py wait openapi/v1/print/split/<id>        (fino a SUCCEEDED/FAILED, max 10 min)
Percorsi senza la / iniziale: Git Bash trasforma /openapi/... in un percorso di Windows.
  python tools/meshy/meshy_api.py download <url> <file>

Ogni POST spende crediti: lanciarlo solo dopo l'ok dell'utente (regola in TODO.md → "Urgente").
"""
import json
import os
import sys
import time
import urllib.request

BASE = "https://api.meshy.ai"


def key():
    k = os.environ.get("MESHY_API_KEY")
    if not k and sys.platform == "win32":
        import winreg
        try:
            with winreg.OpenKey(winreg.HKEY_CURRENT_USER, "Environment") as h:
                k = winreg.QueryValueEx(h, "MESHY_API_KEY")[0]
        except OSError:
            k = None
    if not k:
        sys.exit("MESHY_API_KEY non impostata (vedi docs/meshy.md)")
    return k


def call(method, path, body=None):
    path = "/" + path[path.find("openapi"):] if "openapi" in path else path
    req = urllib.request.Request(BASE + path, method=method, data=json.dumps(body).encode() if body else None,
                                 headers={"Authorization": "Bearer " + key(), "Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=60) as r:
        return json.loads(r.read().decode())


def main():
    cmd = sys.argv[1]
    if cmd == "get":
        print(json.dumps(call("GET", sys.argv[2]), indent=1))
    elif cmd == "post":
        print(json.dumps(call("POST", sys.argv[2], json.loads(sys.argv[3])), indent=1))
    elif cmd == "wait":
        end = time.time() + 600
        while True:
            r = call("GET", sys.argv[2])
            if r.get("status") in ("SUCCEEDED", "FAILED", "CANCELED") or time.time() > end:
                print(json.dumps(r, indent=1))
                return
            time.sleep(10)
    elif cmd == "download":
        urllib.request.urlretrieve(sys.argv[2], sys.argv[3])
        print("saved", sys.argv[3])


main()
