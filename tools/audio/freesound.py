"""Freesound da riga di comando: cerca suoni CC0 e scarica le anteprime per analizzarle e sceglierle.

Serve la chiave API gratuita dell'utente (https://freesound.org/apiv2/apply) nella variabile d'ambiente
FREESOUND_API_KEY. Con la chiave si cerca e si scaricano le anteprime (MP3 ~128 kbps); gli originali li scarica
l'utente da loggato (servirebbe OAuth2), solo per quelli scelti.

Uso:
  python tools/audio/freesound.py search "wind mountain" [--min 60] [--max 600] [-n 15]
  python tools/audio/freesound.py preview <id> [<id> ...] --out <cartella>

`search` mostra solo suoni CC0 (filtro della ricerca e controllo della licenza di ognuno).
`preview` ricontrolla la licenza e salva <id>__<autore>__<nome>.mp3; rifiuta i suoni non CC0.
"""
import argparse
import io
import json
import os
import re
import sys
import urllib.parse
import urllib.request
from pathlib import Path

API = "https://freesound.org/apiv2"
FIELDS = "id,name,username,license,duration,previews,num_downloads,avg_rating,tags"


def _key() -> str:
    key = os.environ.get("FREESOUND_API_KEY", "")
    if not key:
        sys.exit("Manca FREESOUND_API_KEY (chiave da https://freesound.org/apiv2/apply).")
    return key


def _get(path: str, params: dict) -> dict:
    url = f"{API}{path}?{urllib.parse.urlencode(params)}"
    req = urllib.request.Request(url, headers={"Authorization": f"Token {_key()}", "User-Agent": "game-dev-tools"})
    with urllib.request.urlopen(req, timeout=30) as r:
        return json.load(r)


def _cc0(sound: dict) -> bool:
    return "publicdomain/zero" in sound.get("license", "") or sound.get("license", "") == "Creative Commons 0"


def search(query: str, min_dur: float, max_dur: float, n: int) -> None:
    flt = f'license:"Creative Commons 0" duration:[{min_dur} TO {max_dur}]'
    data = _get("/search/text/", {"query": query, "filter": flt, "fields": FIELDS, "page_size": n,
                                  "sort": "score"})
    print(f"{data.get('count', 0)} risultati CC0 per «{query}»; primi {len(data['results'])}:")
    for s in data["results"]:
        if not _cc0(s):
            continue
        print(f"{s['id']:>7}  {s['duration']:7.1f} s  dl {s['num_downloads']:>6}  voto {s['avg_rating']:.1f}  "
              f"{s['name'][:60]}  ({s['username']})  https://freesound.org/s/{s['id']}/")


def preview(ids: list[str], out: Path) -> None:
    out.mkdir(parents=True, exist_ok=True)
    for sid in ids:
        s = _get(f"/sounds/{sid}/", {"fields": FIELDS})
        if not _cc0(s):
            print(f"{sid}: licenza {s['license']}, non CC0: saltato")
            continue
        name = re.sub(r"[^A-Za-z0-9_-]+", "-", Path(s["name"]).stem)[:50]
        dest = out / f"{sid}__{s['username']}__{name}.mp3"
        req = urllib.request.Request(s["previews"]["preview-hq-mp3"], headers={"User-Agent": "game-dev-tools"})
        with urllib.request.urlopen(req, timeout=60) as r:
            dest.write_bytes(r.read())
        print(f"{sid}: {dest.name} ({dest.stat().st_size // 1024} KB, {s['duration']:.1f} s)")


def main() -> None:
    sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8")   # console di Windows in cp1252
    p = argparse.ArgumentParser()
    sub = p.add_subparsers(dest="cmd", required=True)
    s = sub.add_parser("search")
    s.add_argument("query")
    s.add_argument("--min", type=float, default=0)
    s.add_argument("--max", type=float, default=3600)
    s.add_argument("-n", type=int, default=15)
    v = sub.add_parser("preview")
    v.add_argument("ids", nargs="+")
    v.add_argument("--out", type=Path, required=True)
    a = p.parse_args()
    if a.cmd == "search":
        search(a.query, a.min, a.max, a.n)
    else:
        preview(a.ids, a.out)


if __name__ == "__main__":
    main()
