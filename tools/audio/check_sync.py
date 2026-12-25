"""I colpi suonano quando entrano? Misura i file e legge i dati, senza Godot (docs/combat.md → «Come suona un colpo»).

  armi     il massimo del fruscio (ActionData.swing_sound, swing_at) cade appena prima dell'impatto; nel Giro mentre la lama gira
  nemici   lo sforzo montato su un colpo (meta `lands` del suono) riesce a caderci insieme: la mossa dura almeno tanto. EnemyMoves lo
           fa partire in tempo
  impatti  di armi e nemici: si sentono subito, niente silenzio in testa

Uso: python tools/audio/check_sync.py [-v]      -v = tutte le righe, non solo quelle fuori tempo
Riga finale `SYNC ok`; esce con 1 se qualcosa è fuori tempo. Si lancia con un'arma o una mossa nuova e dopo aver rifatto un suono.
"""
import re
import sys

from sound_kit import *

EARLY, LATE = -0.070, -0.010           # secondi fra il massimo del fruscio e l'impatto
GRACE = 0.03                           # quanto può sbagliare un nemico
SHARP = 0.04                           # entro quanto un impatto è già forte (6 dB sotto il massimo del suo primo quarto di secondo)
READ = 0.6                             # EnemyMoveData.READ: in mischia ci mette almeno tanto
MELEE = 0
wrong = 0


def say(ok: bool, line: str):
    global wrong
    wrong += not ok
    if not ok or "-v" in sys.argv:
        print(("  ok  " if ok else "  NO  ") + line)


def parts(f: Path) -> list[tuple[str, dict]]:
    """Risorsa principale e sotto-risorse di un .tres: (nome, campi), coi riferimenti sciolti in percorsi."""
    text = f.read_text(encoding="utf-8")
    ext = {ref: path for path, ref in re.findall(r'path="res://([^"]+)" id="([^"]+)"', text)}
    out = []
    for block in re.split(r"(?=^\[(?:sub_)?resource)", text, flags=re.M):
        who = re.match(r'\[(?:sub_resource[^\]]*id="([^"]+)"|resource)', block)
        if who:
            out.append((who[1] or "", {k: ext.get(v[13:-2], v) if v.startswith("ExtResource") else v for k, v in re.findall(r"^([\w/]+) = (.*)$", block, re.M)}))
    return out


def files(bank: str) -> list[str]:
    """Gli OGG di un randomizer (o quello solo), da assets/."""
    return [bank[7:]] if bank.endswith(".ogg") else re.findall(r'path="res://assets/([^"]+\.ogg)"', (ROOT / bank).read_text(encoding="utf-8"))


def lands(bank: str) -> float:
    found = None if bank.endswith(".ogg") else re.search(r"^metadata/lands = ([\d.]+)", (ROOT / bank).read_text(encoding="utf-8"), re.M)
    return float(found[1]) if found else 0.0


def swell(path: str) -> np.ndarray:
    """Inviluppo rms su 10 ms, un valore ogni 5."""
    return np.sqrt(np.convolve(own(path) ** 2, np.ones(441) / 441, "same"))[::220]


def weapons():
    for f in sorted((ROOT / "data/actions").glob("*.tres")):
        for who, d in parts(f):
            if "swing_sound" not in d:
                continue
            num = lambda key, usual=0.0: float(d.get(key, usual))
            speed = num("speed", 1.0)
            wait = max(num("swing_at") - num("chain_from"), 0.0) / speed
            blow = (num("impact_time") - num("chain_from")) / speed
            off = [wait + int(np.argmax(swell(p))) * 220 / SR - blow for p in files(d["swing_sound"])]
            low, high = (0.0, num("whirl") / speed) if "whirl" in d else (EARLY, LATE)
            say(all(low <= x <= high for x in off), f"{f.stem[7:]} {who or 's1'}: fruscio a " + " ".join(f"{x * 1000:+.0f}" for x in off) + " ms dall'impatto")


def foes():
    for f in sorted((ROOT / "data/enemies").glob("*.tres")) + sorted((ROOT / "data/crypts/moves").glob("*.tres")):
        for who, d in parts(f):
            windup = float(d.get("windup", 0.4))
            name = f"{f.stem} {who}".strip()
            if "attack_sound" in d and lands(d["attack_sound"]):
                say(abs(lands(d["attack_sound"]) - windup) <= GRACE, f"{name}: colpo a {windup:.2f} s, sforzo montato su {lands(d['attack_sound']):.2f}")
            if "sound" in d and lands(d["sound"]):
                warning = float(d.get("warning", 0.0))
                lead = warning if warning > 0.0 else max(windup, READ) if int(d.get("shape", MELEE)) == MELEE else windup
                say(lead >= lands(d["sound"]) - GRACE, f"{name}: colpo a {lead:.2f} s, sforzo montato su {lands(d['sound']):.2f}")


def impacts():
    banks = {f"game/systems/combat/sounds/{f.name}" for f in (ROOT / "game/systems/combat/sounds").glob("*.tres") if f.name.startswith(("hit_", "body_", "crit"))}
    for f in sorted((ROOT / "data/enemies").glob("*.tres")) + sorted((ROOT / "data/crypts/moves").glob("*.tres")):
        banks |= {d[key] for _, d in parts(f) for key in ("impact_sound", "bite_hit_sound") if key in d}
    for bank in sorted(b for b in banks if "shout" not in b):   # una voce si alza da sola
        for p in files(bank):
            e = swell(p)
            late = int(np.argmax(e > e[:50].max() * gain(-6.0))) * 220 / SR
            say(late <= SHARP, f"{Path(p).stem}: forte dopo {late * 1000:.0f} ms")


if __name__ == "__main__":
    for check in (weapons, foes, impacts):
        check()
    print("SYNC ok" if not wrong else f"SYNC {wrong} fuori tempo")
    sys.exit(min(wrong, 1))
