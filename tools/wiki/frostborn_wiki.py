"""Copia locale del Frostborn: Coop Survival Wiki (Fandom), per consultarlo con Grep.

Scarica il testo (wikitext) di tutte le pagine dall'API MediaWiki del wiki in
docs/research/frostborn-wiki/pages/ (fuori da git) e scrive index.tsv con titolo e data
dell'ultima modifica. Rilancialo per aggiornare. Uso: python -I tools/wiki/frostborn_wiki.py
"""
import json
import re
import sys
import time
import urllib.parse
import urllib.request
from pathlib import Path

API = "https://frostborn-coop-survival.fandom.com/api.php"
OUT = Path(__file__).resolve().parents[2] / "docs" / "research" / "frostborn-wiki"
PAGES = OUT / "pages"


def get(params):
    params = {**params, "format": "json", "formatversion": "2"}
    req = urllib.request.Request(API + "?" + urllib.parse.urlencode(params), headers={"User-Agent": "Mozilla/5.0"})
    with urllib.request.urlopen(req, timeout=60) as r:
        data = json.load(r)
    time.sleep(0.5)
    return data


def all_titles():
    titles, cont = [], {}
    while True:
        data = get({"action": "query", "list": "allpages", "aplimit": "500", "apfilterredir": "nonredirects", **cont})
        titles += [p["title"] for p in data["query"]["allpages"]]
        if "continue" not in data:
            return titles
        cont = data["continue"]


def file_name(title):
    return re.sub(r'[<>:"/\\|?*]', "_", title).replace(" ", "_") + ".wiki"


def main():
    PAGES.mkdir(parents=True, exist_ok=True)
    titles = all_titles()
    rows = []
    for i in range(0, len(titles), 50):
        data = get({"action": "query", "prop": "revisions", "rvprop": "content|timestamp", "rvslots": "main",
                    "titles": "|".join(titles[i:i + 50])})
        for page in data["query"]["pages"]:
            rev = page["revisions"][0]
            name = file_name(page["title"])
            url = "https://frostborn-coop-survival.fandom.com/wiki/" + urllib.parse.quote(page["title"].replace(" ", "_"))
            header = f"<!-- {page['title']} | {url} | ultima modifica {rev['timestamp']} -->\n"
            (PAGES / name).write_text(header + rev["slots"]["main"]["content"], encoding="utf-8")
            rows.append(f"{page['title']}\t{rev['timestamp'][:10]}\tpages/{name}")
        print(f"{min(i + 50, len(titles))}/{len(titles)}", file=sys.stderr)
    rows.sort(key=str.lower)
    (OUT / "index.tsv").write_text("titolo\tultima modifica\tfile\n" + "\n".join(rows) + "\n", encoding="utf-8")
    print(f"WIKI ok: {len(rows)} pagine in {PAGES}")


if __name__ == "__main__":
    main()
