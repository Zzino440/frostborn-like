"""Tratti delle rune ricavati dai disegni (assets/ui/runes/*.svg: ogni tratto è un poligono di otto punti, quattro all'andata e
quattro al ritorno) e scritti in `strokes` di data/runes/*.tres: inizio e fine di ognuno, fra 0 e 1, nell'ordine in cui si
incidono (RuneStone). Da rilanciare se cambia un disegno.
Uso: python3 -I tools/rune_strokes.py
"""
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SIDE = 128.0

for svg in sorted((ROOT / "assets/ui/runes").glob("rune_*.svg")):
    path = re.search(r'\bd="([^"]+)"', svg.read_text(encoding="utf-8")).group(1)
    ends = []
    for part in path.split("M")[1:]:
        p = [tuple(map(float, xy.split())) for xy in part.strip("z ").split("L")]
        assert len(p) == 8, (svg.name, len(p))
        for a, b in ((p[0], p[7]), (p[3], p[4])):
            ends += [round((a[0] + b[0]) / 2 / SIDE, 3), round((a[1] + b[1]) / 2 / SIDE, 3)]
    data = ROOT / "data/runes" / (svg.stem + ".tres")
    text = data.read_bytes().decode("utf-8")
    eol = "\r\n" if "\r\n" in text else "\n"
    line = "strokes = PackedVector2Array(%s)" % ", ".join("%g" % v for v in ends)
    text = re.sub(r"\r?\nstrokes = [^\r\n]*", "", text)
    text, done = re.subn(r"(\r?\nglyph = [^\r\n]*)", lambda m: m.group(1) + eol + line, text)
    assert done == 1, data.name
    data.write_bytes(text.encode("utf-8"))
    print(svg.stem, len(ends) // 4, "tratti")
