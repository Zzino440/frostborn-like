"""Controlla che nell'APK ci siano tutte le risorse che i suoi file citano. Lo lancia export_android.sh a ogni export.

Uso (dalla radice del progetto): python tools/godot/check_apk.py <file.apk>
Guarda gli [ext_resource] di scene e dati dentro l'APK e i preload/load degli script (letti dal progetto: nell'APK sono compilati).
Esce con 1 ed elenca quello che manca: sul PC non si vede, sul telefono spariscono gli oggetti (2026-12-25, rocce di calcare).
"""
import re
import sys
import zipfile
from pathlib import Path

apk = zipfile.ZipFile(sys.argv[1])
inside = {n[len("assets/"):] for n in apk.namelist() if n.startswith("assets/")}
missing = {}
for name in sorted(inside):
    if name.endswith((".tres", ".tscn")):
        text = apk.read("assets/" + name).decode("utf-8", "replace")
        found = re.findall(r'\[ext_resource[^\]]*\bpath="res://([^"]+)"', text)
    elif name.endswith((".gd", ".gdc")):
        source = Path(name[:-1] if name.endswith(".gdc") else name)
        if not source.is_file():
            continue
        code = "\n".join(l for l in source.read_text(encoding="utf-8").splitlines() if not l.lstrip().startswith("#"))
        found = re.findall(r'\b(?:pre)?load\("res://([^"%]+\.\w+)"\)', code)
        # cartella in una costante (preload(CRYPT_SOUNDS + "…")): stesso guaio (2026-12-30, le figure delle cripte)
        folders = dict(re.findall(r'const (\w+)(?::\s*\w+)?\s*:?=\s*"res://(assets/[^"%]*/)"', code))
        found += [folders[c] + f for c, f in re.findall(r'\b(?:pre)?load\((\w+)\s*\+\s*"([^"%]+)"\)', code) if c in folders]
        # nomi composti ("…/amb_thunder_0%d.ogg"): export_android.sh non li riconosce e scarta i file (2026-12-26, i tuoni)
        for path in re.findall(r'"res://(assets/[^"]*%\d*[ds][^"]*\.\w+)"', code):
            shape = re.compile(re.sub(r"%\d*[ds]", "[^/]+", re.escape(path)) + r"(\.import|\.remap)?")
            if not any(shape.fullmatch(n) for n in inside):
                missing.setdefault(path, name)
    else:
        continue
    for path in found:
        if not {path, path + ".import", path + ".remap", path + "c"} & inside:
            missing.setdefault(path, name)
for path, user in missing.items():
    print(f"MANCA {path}  (la usa {user})")
print(f"APK incompleto: {len(missing)} risorse mancanti, non installarlo" if missing else "APK ok: nessuna risorsa mancante")
sys.exit(1 if missing else 0)
