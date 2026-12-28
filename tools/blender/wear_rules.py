"""Numeri comuni dei capi, in un posto solo (docs/character.md → «Standard dei capi»).
Li leggono split_wear.py, i controlli (wear_lengths.py, wear_check.py) e la skill asset-outfit.
Per cambiare uno standard si cambia il numero qui: niente numeri uguali copiati negli script.

    NS = {"__name__": "wear_rules"}; exec(open(".../tools/blender/wear_rules.py", encoding="utf-8").read(), NS)
"""
import bpy

SLOTS = ("head", "chest", "hands", "legs", "feet", "back")  # ItemData.Slot
CM = 0.01

# --- Linee: frazioni lungo l'osso tra due giunture (corpo v07 tra parentesi), «Regole dei capi» ---
FOREARM = 0.42        # gomito → polso: inizio dei guanti (0,55)
WAIST = 0.134         # B-spine → B-chest: cima delle braghe (1,09)
HEM = 0.33            # ginocchio → anca: orlo più basso del torso (0,65)
ROBE = (0.35, 0.80)   # caviglia → ginocchio: dove può finire una veste lunga (mago, 2026-12-28): sotto la cima degli stivali e sopra il collo del piede, mai a mezzo ginocchio
SLEEVE_CUT = 0.015    # taglio della manica 1,5 cm oltre la linea dei guanti (0,565): il guanto parte nei 2 cm prima
SHORT_SLEEVE = 0.065  # manica corta: finisce almeno 6,5 cm prima del taglio (0,50), avambraccio nudo voluto
LEG_CUT = 0.83        # caviglia → ginocchio: taglio delle braghe (0,435): lo stivale arriva nei 2 cm sopra
GLOVE_START = 0.002   # i guanti delle basi partono 2 mm oltre la linea dei guanti (0,552), dentro la finestra

# --- Strati: distanza dalla pelle (m). Contano i centimetri: sono i punti di partenza delle basi, non tolleranze ---
UNDER = 0.004         # strato sotto dei capi a pezzi rigidi (sottoguanto, calza sotto le piastre)
ARMOR_CLEAR = 0.010   # pezzi rigidi attorno a un arto (polsino, gambale): minimo dalla pelle in ogni direzione.
                      # Armature più larghe o più aderenti: si cambia qui. Oggi lo seguono gli anelli (polsino e i pezzi
                      # sopra); campana e piastre delle dita no (skill asset-outfit → «Regole»)

# --- Guida dei triangoli per slot (non un tetto: fino a ~20% in più se l'aspetto lo chiede, dicendolo) ---
TRIS = {"chest": 5000, "legs": 3000, "feet": 2500, "hands": 2500, "head": 2500}
TRIS_OVER = 0.20
TEX_COMMON, TEX_RARE = 1024, 1024   # lato delle texture del capo da gioco: 1024 per tutti (comuni a 512 fino al 2026-12-26, scelta dell'utente col cacciatore rifatto: a 512 stoffa e cuciture si impastavano)

# --- Aspetto ---
METAL_MAX = 0.6       # metallo medio della ORM: oltre, il capo riflette il cielo e in gioco esce «slavato»
SKIN_OUT = (0.003, 5)  # pelle visibile fuori dal capo: è un problema da N vertici più fuori di tanto (m)


def lines():
    arm = bpy.data.objects["Armature"]
    h = lambda n: arm.matrix_world @ arm.data.bones[n].head_local
    lerp = lambda a, b, t: a + (b - a) * t
    elbow, wrist, ankle, knee = h("B-forearm.L").x, h("B-hand.L").x, h("B-foot.L").z, h("B-shin.L").z
    return {"shoulder": h("B-upperArm.L").x, "elbow": elbow, "wrist": wrist, "ankle": ankle,
            "forearm": lerp(elbow, wrist, FOREARM), "waist": lerp(h("B-spine").z, h("B-chest").z, WAIST),
            "hem": lerp(knee, h("B-thigh.L").z, HEM), "robe_low": lerp(ankle, knee, ROBE[0]), "robe_top": lerp(ankle, knee, ROBE[1]),
            "sleeve_cut": lerp(elbow, wrist, FOREARM) + SLEEVE_CUT, "leg_cut": lerp(ankle, knee, LEG_CUT),
            "short_sleeve": lerp(elbow, wrist, FOREARM) + SLEEVE_CUT - SHORT_SLEEVE}
