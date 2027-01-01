"""Collega i suoni ai nemici: scrive SOLO i campi sonori di data/enemies/*.tres (EnemyData), il resto non si tocca.

Uso: python tools/audio/wire_enemy_sounds.py [cartella del progetto]
Nelle mosse (EnemyMoveData, dentro gli stessi file) cambia i suoni segnaposto coi definitivi (SWAP), e alla fine dice quali
segnaposto non usa più nessuno.
Il suono dell'attacco è montato a tempo con l'impatto: fra i due montaggi (svelto e lento) sceglie quello più vicino a
`windup`. Si può rilanciare quando i dati dei nemici cambiano. I suoni del lupo restano quelli che ha.
"""
import re
import sys
from pathlib import Path

ROOT = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parents[2]
SOUNDS = "res://game/world/enemies/sounds/"
FIELDS = ("alert_sound", "attack_sound", "bite_hit_sound", "hit_sound", "body_sound", "death_sound", "step_sound", "idle_sound")
#          avvista    attacco: {impatto: suono}                                             sul PG        colpito       di che è fatto  muore         passi         da fermo
DEAD = ("draugr_alert", {0.39: "draugr_windup", 0.76: "draugr_windup_slow"}, "blow_blade", "draugr_hurt", "body_bone", "draugr_death", "draugr_step", "draugr_idle")
FROST = ("draugr_frost_alert", DEAD[1], "blow_ice", "draugr_hurt", "body_ice", "draugr_frost_death", "draugr_step", "draugr_frost_idle")
GUARD = ("guard_alert", {0.43: "guard_windup", 0.76: "guard_windup_slow"}, "blow_blade", "guard_hurt", "body_iron", "guard_death", "guard_step", "guard_idle")
MAN = ("raider_alert", {0.43: "raider_effort", 0.76: "raider_effort_slow"}, "blow_blade", "raider_hurt", "body_flesh", "raider_death", "raider_step", None)
KING = ("king_shout", {0.76: "guard_windup_slow", 0.85: "king_windup", 1.35: "king_windup_slow"})
THEIR = ("king_hurt", "body_iron", "king_death", "guard_step", "guard_idle")
WOLF = ("wolf_growl", {0.38: "wolf_bite"}, "wolf_bite_flesh", "wolf_hurt", "body_flesh", "wolf_death", "wolf_steps", "wolf_howl")
WHO = {
    "enemy_draugr": ("draugr_alert", {0.39: "draugr_punches"}, "blow_fist") + DEAD[3:],
    "enemy_draugr_axe": DEAD, "enemy_draugr_frost": FROST,
    "enemy_undead_guard": GUARD, "enemy_guard_chief": GUARD,
    "enemy_raider": MAN, "enemy_raider_chief": MAN,
    "enemy_archer": ("raider_alert", {0.85: "bow_draw"}, "arrow_body") + MAN[3:],
    "enemy_undead_archer": ("draugr_alert", {0.85: "bow_draw"}, "arrow_body") + DEAD[3:],
    "enemy_undead_raider": ("guard_alert", GUARD[1], "blow_blade", "guard_hurt", "body_bone", "guard_death", "draugr_step", "guard_idle"),
    "enemy_bear": ("bear_alert", {0.5: "bear_attack", 0.98: "bear_attack_slow"}, "blow_claw", "bear_hurt", "body_flesh", "bear_death", "bear_step", "bear_idle"),
    "enemy_wolf_alpha": WOLF, "enemy_wolf_frost": WOLF,
    "enemy_lord": ("king_shout", {1.35: "king_windup_slow"}, "blow_fist", "draugr_hurt", "body_iron", "king_death", "guard_step", "draugr_frost_idle"),
    "enemy_king_hunter": (*KING, "blow_fist", *THEIR), "enemy_king_smith": (*KING, "blow_fist", *THEIR),   # a mani nude
    "enemy_king_frost": (*KING, "blow_ice", *THEIR), "enemy_king_nameless": (*KING, "blow_blade", *THEIR),
}
SWAP = {"steel_hit": "blow_blade", "bear_roar": "bear_alert", "king_roar": "king_shout", "king_death": "king_death",
    "bow_draw": "bow_draw", "bow_shot": "arrow_shot", "shield_block": "shield_block",
    "draugr_swing": "attacco", "enemy_steps_heavy": "passo"}   # attacco, passo: quelli del nemico
IDLE_EVERY = {"draugr": "Vector2(9, 24)", "guard": "Vector2(9, 24)", "bear": "Vector2(12, 28)"}   # il lupo ulula di rado: 25-50 s


def path_of(name: str) -> str:
    """Dove sta un suono: le varianti sono .tres (nemici, combattimento), i suoni singoli .ogg in assets."""
    for folder in ("game/world/enemies/sounds", "game/systems/combat/sounds"):
        if (ROOT / folder / f"{name}.tres").exists() and (name not in SWAP or folder != "game/world/enemies/sounds"):
            return f"res://{folder}/{name}.tres"
    found = sorted((ROOT / "assets/third_party/freesound").glob(f"*/{name}.ogg"))
    if not found:
        sys.exit(f"manca il suono {name}")
    return "res://" + found[0].relative_to(ROOT).as_posix()


for enemy, bank in WHO.items():
    f = ROOT / "data/enemies" / f"{enemy}.tres"
    if not f.exists():
        continue
    text = f.read_text()
    head, body = text.rsplit("[resource]", 1)
    windup = float((re.search(r"^windup = ([\d.]+)", body, re.M) or [0, "0.4"])[1])
    picked = [bank[0], bank[1][min(bank[1], key=lambda t: abs(t - windup))], *bank[2:]]
    body = re.sub(r"^(%s|idle_sound_every) = .*\n" % "|".join(FIELDS), "", body, flags=re.M)
    for old, new in SWAP.items():            # prima i segnaposto delle mosse: così un suono non resta citato due volte
        new = {"attacco": picked[1], "passo": picked[6]}.get(new, new)
        head = head.replace(f'path="{SOUNDS}{old}.tres"', f'path="{path_of(new)}"')
    lines = []
    for field, name in zip(FIELDS, picked):
        if name is None:
            continue
        path = path_of(name)
        have = re.search(r'\[ext_resource [^\]]*path="%s" id="([^"]+)"\]' % re.escape(path), head)
        if have:
            ref = have[1]
        else:
            ref = "snd_" + field.replace("_sound", "")
            head = re.sub(r'\[ext_resource [^\]]*id="%s"\]\n' % ref, "", head)
            at = head.rfind("[ext_resource")
            at = head.index("\n", at) + 1
            head = head[:at] + f'[ext_resource type="AudioStream" path="{path}" id="{ref}"]\n' + head[at:]
        lines.append(f'{field} = ExtResource("{ref}")')
    kind = next((v for k, v in IDLE_EVERY.items() if picked[-1] and picked[-1].startswith(k)), None)
    if kind:
        lines.append(f"idle_sound_every = {kind}")
    whole = head + "[resource]" + body.rstrip("\n") + "\n" + "\n".join(lines) + "\n"
    # via i riferimenti a suoni che non usa più nessuno
    for m in re.finditer(r'\[ext_resource type="AudioStream"[^\]]* id="([^"]+)"\]\n', whole):
        if whole.count(f'ExtResource("{m[1]}")') == 0:
            whole = whole.replace(m[0], "")
    f.write_text(whole)
    print(f"{enemy:24} windup {windup:.2f}  " + " ".join(str(p) for p in picked))

used = "".join(f.read_text() for top in ("data", "game") for ext in ("*.tres", "*.tscn", "*.gd") for f in (ROOT / top).rglob(ext))
spare = [f.name for f in sorted((ROOT / "game/world/enemies/sounds").glob("*.tres")) if f"sounds/{f.name}" not in used]
print("non usati da nessuno: " + (", ".join(spare) or "nessuno"))
