#!/usr/bin/env python3
"""Riconoscimenti del gioco: legge gli autori dai LICENSE.txt di assets/third_party e scrive game/main/title/credits_data.gd.

Si rilancia quando si aggiunge un'icona o un suono di altri:  python3 tools/build_credits.py
I .txt non finiscono nell'APK: per questo i nomi stanno in uno script.
"""
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "game/main/title/credits_data.gd"


def names(pattern, *files):
    text = "\n".join(f.read_text(encoding="utf-8") for f in files)
    found = {re.sub(r"\s+", " ", n).split(" - ")[0].strip(" .") for n in re.findall(pattern, text, re.M)}
    return ", ".join(sorted(found, key=str.lower))


THIRD = ROOT / "assets/third_party"
icons = names(r'^- [^\n]*?" di ([^(\n]+?) \(https', THIRD / "game_icons/LICENSE.txt")
# I suoni stanno in una cartella per argomento, ognuna col suo LICENSE.txt.
sounds = names(r'" di ([\w.\- ]+?)(?=[,;:)\n]|$| \()', *sorted((THIRD / "freesound").rglob("LICENSE*.txt")))

SECTIONS = [
    ("Icone", ["Da game-icons.net, licenza CC BY 3.0 (creativecommons.org/licenses/by/3.0), ricolorate.", "Autori: %s." % icons]),
    ("Suoni", ["Registrazioni di Freesound.org offerte in CC0, ritagliate e montate per il gioco.", "Grazie a: %s." % sounds,
               "Effetti di Darkworld Audio (Survival Effects) e di Kenney (kenney.nl, CC0)."]),
    ("Modelli e animazioni", ["Natura di Quaternius (quaternius.com, CC0).",
                              "Movimenti del personaggio: pacchetti Human di Kevin Iglesias (keviniglesias.com), con licenza."]),
    ("Caratteri", ["Barlow e Barlow Condensed di The Barlow Project Authors, licenza SIL Open Font 1.1."]),
    ("Motore", ["Godot Engine (godotengine.org), licenza MIT, di Juan Linietsky, Ariel Manzur e chi vi contribuisce.",
                "Terrain3D di Cory Petkovsek, Roope Palmroos e contributori, licenza MIT."]),
]

lines = ["class_name CreditsData",
         "## Riconoscimenti, una sezione alla volta: titolo e righe. Generato da tools/build_credits.py dai LICENSE.txt: non si",
         "## modifica a mano.", "", "const SECTIONS := ["]
for title, rows in SECTIONS:
    lines.append('\t["%s", [' % title)
    lines += ['\t\t"%s",' % row.replace('"', "'") for row in rows]
    lines.append("\t]],")
lines.append("]")
OUT.write_text("\n".join(lines) + "\n", encoding="utf-8")
print("Scritto", OUT.relative_to(ROOT))
