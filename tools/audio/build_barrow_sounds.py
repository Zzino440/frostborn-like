"""Suoni dei tumuli: l'aria della cripta e tutto quello che si muove dentro (docs/dungeon.md).

Uso: AUDIO_SRC=<cartella delle sorgenti> python tools/audio/build_barrow_sounds.py [bed|events|places|props|traps]
Uscita: assets/third_party/freesound/barrow/ e randomizer in game/world/barrow/sounds/.
La coda della cripta è già dentro (il bus SFX non ha riverbero): pietra che pesa, polvere che ricade dopo.
Tempi dei meccanismi: piastra che scatta 0 s, dardi subito dopo il clic; anello 0,9 s di giro, poi l'incastro;
porta ad anelli 4 s di corsa e fermo a 4,05 s; grata 1,1 s; coperchio: il suono parte quando tocca terra.
"""
import sys

from sound_kit import *

OUT = FS / "barrow"
RES = "game/world/barrow/sounds"
ONLY = sys.argv[1:]
names: dict[str, list[str]] = {}
DRAG = 738784        # pietra pesante trascinata
STONES = 567701      # impatti di sassi


def out(group, i, x, lufs, note, **kw):
    f = OUT / (f"{group}_{i:02d}.ogg" if i else f"{group}.ogg")
    save(x, f, lufs, note, **kw)
    names.setdefault(group, []).append(f.relative_to(ROOT).as_posix())


L = lambda x, db=-20.0: level(x, db)
crypt = lambda x, wet=-10.0: room(x, "cripta", wet)
drag = lambda a, d, st=-3.0, i=0.08, o=0.25: fade(rec(DRAG, a, d, st, af="highpass=f=50"), i, o)
clunk = lambda k=0, st=-5.0: fade(rec(554148, (0.0, 4.0, 7.98)[k % 3], 0.9, st, af="lowpass=f=5000"), 0.002, 0.5)
stone = lambda a, d=0.5, st=0.0: fade(rec(STONES, a, d, st), 0.002, 0.2)
crumbs = lambda d=2.4, st=0.0: fade(rec(668606, 1.5, d, st, af="lowpass=f=7000"), 0.3, 1.2)
sub = lambda d=1.2: fade(rec(856174, 0.5, d), 0.01, d * 0.7)
rumble = lambda st=0.0: fade(rec(719865, 0.2, 4.4, st), 0.6, 1.6)


def bed():
    """Aria che si muove in profondità, stanza di pietra vera, un fondo grave che respira: si sente anche dal telefono (500-1000 Hz)."""
    n = 80.0
    air = rec(852822, 6.0, n * 0.8, -4, ch=2, af="lowpass=f=1500,highpass=f=120")
    hall = np.concatenate([loop(rec(131107, 0.5, 44.5, -1, ch=2, af="highpass=f=70,lowpass=f=2500"), 4.0)] * 2)   # dopo i 47 s ci sono porte e passi
    d = rec(632682, 2.0, 27.0, 0, ch=2, af="highpass=f=45,lowpass=f=320")
    low = np.concatenate([loop(d, 4.0)] * 4)
    m = min(len(air), len(hall), len(low), int(n * SR))
    t = np.arange(m)[:, None] / SR
    k = 2 * np.pi / (m / SR - 8.0)                       # respiri che tornano uguali al giro
    rms = lambda x: x / np.sqrt(np.mean(x ** 2))
    x = rms(air[:m]) * (0.75 + 0.35 * np.sin(k * 3 * t)) + rms(hall[:m]) * 0.55 + rms(low[:m]) * 0.62 * (0.8 + 0.4 * np.sin(k * 4 * t + 2))
    save_loop(loop(x.astype(np.float32), 8.0), OUT / "barrow_bed.ogg", -26, "aria di galleria a -4 semitoni, stanza della cripta di Magonza, fondo grave: cerchio senza giunta")


def events():
    far = lambda x: room(fx(x, "lowpass=f=2600"), "sala", -4)
    # lontani: stereo, li suona AmbiencePlayer come raffiche
    wide = lambda x: np.stack([x, np.roll(x, int(0.011 * SR)) * 0.92], 1)
    out("barrow_far", 1, wide(far(place([(L(warm(rumble(-2), 1.2)), 0.0, 2), (L(stone(4.05, 0.5, -4)), 1.6, -6), (L(crumbs(2.6, -3)), 1.8, -10)], 7.0))), -23, "crollo lontano: rombo, sassi, polvere", tail=40)
    out("barrow_far", 3, wide(far(place([(L(drag(16.2, 1.2, -5, 0.3, 0.4)), 0.0, 0), (L(clunk(1, -8)), 1.5, -2)], 5.0))), -24, "una lastra che si sposta in un'altra stanza", tail=40)
    # barrow_far_02, un lamento: tolto il 2026-12-27, da lontano sembrava un lupo. barrow_far_04, il re che dorme: build_voice_sounds.py
    # (solo dietro la sua porta: a caso sembrava vento)
    # vicini: mono, li suona AmbiencePlayer in un punto a caso attorno alla camera
    drip = lambda a, d, st=0.0: fade(rec(177958, a, d, st, af="highpass=f=350"), 0.01, 0.6)
    out("barrow_near", 1, crypt(drip(1.0, 3.0), -14), -23, "goccia nella grotta")
    out("barrow_near", 2, crypt(drip(25.1, 3.4, -1), -14), -23, "gocce nella grotta")
    out("barrow_near", 3, crypt(place([(L(stone(5.33, 0.25, 2)), 0, 0), (L(stone(9.38, 0.4, 3)), 0.32, -7), (L(stone(12.37, 0.5, 4)), 0.6, -12)], 1.3)), -23, "sassolino che rotola giù")
    out("barrow_near", 4, crypt(fade(rec(637356, 5.45, 0.65, -4, af="lowpass=f=7000"), 0.02, 0.25)), -25, "catena che si muove appena")
    out("barrow_near", 5, crypt(L(crumbs(1.8, -1))), -25, "terra che scende da una fessura")
    out("barrow_near", 6, crypt(fade(rec(637746, 2.02, 0.4, -10, af="lowpass=f=3500"), 0.002, 0.15), -8), -24, "osso che si assesta")


def places():
    """I rumori propri di ogni tumulo (BarrowData → «Suoni»): niente versi, niente vento, solo quello che c'è lì. Montati senza ascolto
    (2026-12-27): da ascoltare."""
    far = lambda x: room(fx(x, "lowpass=f=2600"), "sala", -4)
    wide = lambda x: np.stack([x, np.roll(x, int(0.011 * SR)) * 0.92], 1)
    # il Cacciatore: radici che tirano, terra
    for i, (a, d, st) in enumerate(((3.70, 1.9, -6), (8.20, 2.1, -8), (13.0, 1.8, -7))):
        out("root", i + 1, crypt(fade(rec(218163, a, d, st, af="lowpass=f=5200"), 0.05, 0.5), -13), -25, "una radice che tira la pietra", tail=40)
    out("root_far", 1, wide(far(place([(L(warm(fade(rec(620759, 13.0, 1.6, -7), 0.2, 0.6), 0.6)), 0.0, 0), (L(crumbs(2.6, -2)), 0.7, -7), (L(stone(4.05, 0.5, -4)), 1.1, -10)], 5.0))), -24, "un tronco che cede lontano, e la terra dietro", tail=40)
    # il Fabbro: metallo che si raffredda a scatti, catene, ferro posato
    for i, (a, d, st) in enumerate(((5.62, 1.7, -8), (11.10, 1.6, -6), (18.20, 1.8, -9))):
        out("iron_tick", i + 1, crypt(fade(rec(539514, a, d, st, af="highpass=f=180,lowpass=f=7000"), 0.01, 0.5), -13), -25, "metallo che si raffredda e si ritira", tail=40)
    out("iron_far", 1, wide(far(place([(L(chain(18.3, 1.1, -5)), 0.0, -4), (L(plate_iron(6.05, 1.0, -7)), 1.3, 0), (L(sub(1.0)), 1.3, -8)], 4.5))), -24, "una catena che scorre e un peso di ferro che si posa, lontano", tail=40)
    # il Gelo: brina che scricchiola, una parete di ghiaccio che si spacca
    for i, (a, d, st) in enumerate(((6.30, 1.5, 3), (27.15, 1.6, 1), (37.65, 1.4, 4))):
        out("frost", i + 1, crypt(fade(rec(735401, a, d, st, af="highpass=f=500"), 0.02, 0.45), -13), -26, "brina che scricchiola", tail=40)
    for i, (a, d, st) in enumerate(((30.5, 2.0, -9), (45.0, 1.5, -11))):
        out("frost_far", i + 1, wide(far(place([(L(warm(fade(rec(735401, a, d, st), 0.05, 0.6), 0.4)), 0.0, 0), (L(clunk(i, -7)), 0.35, -3), (L(rumble(-2)), 0.2, -5)], 5.0))), -24, "ghiaccio spesso che si spacca lontano", tail=40)
    # il Senza Nome: acqua ferma, e quello che ci cade dentro
    for i, (a, d, st) in enumerate(((5.70, 3.2, -3), (10.95, 3.0, -4))):
        out("water", i + 1, crypt(fade(rec(177958, a, d, st, af="highpass=f=300"), 0.01, 0.8), -12), -24, "una goccia nell'acqua ferma", tail=40)
    for i, (src, a, st) in enumerate(((178736, 2.36, -6), (178735, 0.52, -8))):
        out("water_far", i + 1, wide(far(place([(L(stone((4.05, 6.39)[i], 0.4, -4)), 0.0, -9), (L(fade(rec(src, a, 1.4, st, af="highpass=f=80"), 0.002, 0.7)), 0.55, 0), (L(sub(0.9)), 0.56, -12)], 4.0))), -24, "un sasso si stacca e cade nell'acqua, lontano", tail=40)
    # vicino a una porta da cui si vede il giorno, e solo lì (Barrow._breathe): così si capisce da dove viene
    save_loop(loop(own("third_party/freesound/ambience/amb_wind_pine_loop.ogg", 20.0, 34.0, af="highpass=f=90,lowpass=f=3200"), 5.0), OUT / "outside_air.ogg", -26, "l'aria di fuori, dalla porta")
    # le cripte: ossa
    for i, (a, d, st) in enumerate(((0.86, 0.75, -2), (2.52, 0.6, -4), (4.08, 0.7, -3))):
        out("bones", i + 1, crypt(fade(rec(202102, a, d, st, af="highpass=f=220,lowpass=f=6500"), 0.004, 0.3), -12), -25, "ossa che si assestano in una nicchia", tail=40)


def props():
    for i, (a, d) in enumerate(((1.95, 1.15), (8.04, 0.98), (4.12, 1.12))):
        p = [(L(drag(a, d * 0.95, -2)), 0.0, 0), (L(rumble()[:int(1.3 * SR)]), 0.0, -9), (L(clunk(i)), 0.9, 1), (L(stone((10.84, 15.83, 1.54)[i], 0.6, -2)), 0.92, -8)]
        out("ring_turn", i + 1, crypt(place(p, 1.9)), -17, "un anello che gira: pietra su pietra, incastro a 0,9 s", tail=40)
    p = [(L(clunk(0, -7)), 0.0, 4), (L(plate_iron(0.05, 0.6)), 0.03, -6), (L(sub(1.5)), 0.02, -2),
         (L(curve(fade(rec(833925, 0.25, 5.2, -4), 0.35, 0.3), [(0, -8), (1.0, -2), (3.4, 0), (3.6, -30)])), 0.45, 0),
         (L(curve(fade(rec(844329, 5.0, 4.4, -3), 0.4, 0.4), [(0, -5), (1.5, 0), (3.5, 0), (3.7, -30)])), 0.5, 1),
         (L(curve(fade(rec(243699, 0.3, 2.8, -5), 0.4, 0.4), [(0, -4), (3, 0)])), 0.9, 0), (L(rumble(-3)), 0.4, 2),
         (L(clunk(2, -8)), 4.05, 13), (L(fade(rec(711657, 0.0, 1.2, -6), 0.002, 0.7)), 4.05, 6), (L(sub(1.6)), 4.05, 3), (L(fade(rec(703247, 0.02, 2.2, -2), 0.005, 1.4)), 4.07, -3), (L(crumbs(2.6)), 1.6, -9), (L(crumbs(2.8, -1)), 4.2, -5)]
    out("ring_door_open", 0, crypt(place(p, 7.0), -11), -16.5, "la porta ad anelli: sblocco, 4 s di macina, fermo a 4,05 s, polvere che ricade", tail=38, end=1.3)
    # il cardine vero fischia fisso a 1548 Hz e armoniche, 15 dB sopra il resto: tenuto basso, se no copre catena e sbarre
    hush = "".join(f",equalizer=f={f}:t=h:w={w}:g={g}" for f, w, g in ((1548 / 2 ** (1 / 12), 90, -24), (3098 / 2 ** (1 / 12), 120, -16), (4643 / 2 ** (1 / 12), 160, -14), (6195 / 2 ** (1 / 12), 200, -10)))
    gate = lambda a, d, st=-1.0: fade(rec(336888, a, d, st, af="highpass=f=60" + hush), 0.01, 0.35)
    out("grate_open", 0, crypt(place([(L(chain(18.3, 1.1)), 0.0, -4), (L(gate(0.08, 1.5)), 0.0, 0), (L(plate_iron(6.05, 1.0, -2)), 1.08, 0)], 2.6)), -17, "grata che scende: catena, sbarre, fermo a 1,5 s", tail=40)
    out("grate_close", 0, crypt(place([(L(chain(17.3, 0.5)), 0.0, -7), (L(plate_iron(6.05, 1.0, -3)), 0.38, 2), (L(clunk(1, -4)), 0.38, 0), (L(sub(0.8)), 0.38, -8)], 1.8)), -16.5, "grata che ti chiude dentro: colpo a 0,4 s", tail=40)
    slide = lambda x: fade(x[:int(1.38 * SR)], 0.12, 0.05)
    p = [(L(clunk(1, -3)), 0.0, -3), (L(curve(slide(rec(833925, 1.0, 1.9, -1)), [(0, -8), (0.5, -3), (1.2, 2)])), 0.0, 0), (L(slide(drag(4.12, 1.6, -3))), 0.0, -2),
         (L(slide(rumble())), 0.0, -7), (L(crumbs(1.5)), 0.7, -7)]
    out("lid_slide", 0, crypt(place(p, 2.4)), -17, "il coperchio del sarcofago che scivola: 1,38 s, poi cade (lid_fall)", tail=38)
    out("lid_fall", 0, crypt(place([(curve(L(fade(rec(711657, 0.0, 1.6, -5), 0.002, 0.9)), [(0, 9), (0.14, 7), (0.32, -3), (2.0, -6)]), 0.0, 0), (L(clunk(0, -8)), 0.0, 8), (L(sub(1.6)), 0.0, 2), (L(clunk(1, -5)), 0.36, 2),
        (L(fade(rec(703247, 0.02, 2.4, -3), 0.01, 1.5)), 0.05, -4), (L(crumbs(2.6)), 0.7, -7)], 4.0), -13), -18, "il coperchio del sarcofago tocca terra a 0 s, rimbalza, polvere", tail=38, end=1.0)
    for i, (a, d) in enumerate(((0.47, 0.8), (2.85, 0.95), (5.79, 1.1), (8.79, 0.9))):
        out("urn_break", i + 1, crypt(place([(L(fade(rec(399080, a, d, (0, 1, -1, 2)[i]), 0.002, 0.35)), 0, 0), (L(stone((2.88, 5.33, 6.39, 8.0)[i], 0.25, -2)), 0, -7)], 1.4), -13), -18, "urna di coccio che va in pezzi", tail=40)
    out("lever", 0, crypt(place([(L(fade(rec(843093, 2.98, 0.8, -3), 0.005, 0.25)), 0.0, 0), (L(fade(rec(322434, 0.72, 0.6, -4), 0.002, 0.3)), 0.5, 2), (L(chain(16.44, 0.4)), 0.55, -10), (L(clunk(2, -4)), 0.52, -4)], 1.4), -13), -17, "leva di ferro: corsa e scatto a 0,5 s", tail=40)
    p = [(L(clunk(1, -4)), 0.0, 0), (L(curve(fade(rec(833925, 1.0, 2.6, -1), 0.25, 0.5), [(0, -4), (1.4, 0)])), 0.15, 0), (L(fade(rec(321488, 0.0, 2.2, -3), 0.2, 0.4)), 0.2, 0),
         (L(rumble()), 0.0, -4), (L(clunk(0, -6)), 2.5, 2), (L(crumbs(2.4)), 1.0, -7)]
    out("secret_wall", 0, crypt(place(p, 4.0), -11), -17, "il muro segreto che rientra: 2,5 s e fermo", tail=38)
    p = [(L(fade(own(f"third_party/freesound/footstep_rock_{n:02d}.ogg", st=-1), 0.002, 0.15)), 0.52 * k, -2.5 * k) for k, n in enumerate((2, 7, 4, 11, 5))]
    out("stairs", 0, room(place(p + [(L(fade(rec(852822, 20.0, 3.4, -4, af="lowpass=f=1200"), 1.2, 1.4)), 0.0, -8)], 3.4), "sala", -8), -20, "cinque passi che scendono e l'aria che cambia", tail=36)
    for i in range(2):
        p = [(L(drag((22.1, 11.2)[i], 0.9, -2, 0.15, 0.3)), 0.0, -3), (L(fade(rec(637746, (2.05, 4.2)[i], 0.4, -8), 0.001, 0.15)), 0.35, -1), (L(fade(rec(637746, 0.25, 0.3, -11), 0.001, 0.15)), 0.75, -4),
             (L(crumbs(2.2)), 0.3, -6), (L(fade(rec(445995, 0.0, 1.35, -5), 0.4, 0.5)), 0.55, -3)]
        out("niche_wake", i + 1, crypt(place(p, 2.6), -12), -18, "un morto si alza dalla nicchia: pietra, ossa, terra che cade, fiato", tail=40)


def traps():
    """Quello che si ripete finché si sta nella stanza (2026-12-22, segnalato dall'utente: «troppo forti»): più basso e più scuro dei
    suoni unici. Niente getto di lanciafiamme né sibili sopra i 4 kHz: vampate, aria smossa, pietra e legno."""
    soft = lambda x, f=4200: fx(x, f"lowpass=f={f}")
    flare = lambda st, d=1.3: fade(rec(675772, 0.12, d, st), 0.09, 0.6)
    gust = lambda st, d=1.7: fade(rec(412558, 0.3, d, st), 0.1, 0.8)
    crackle = lambda a, d: fade(own("../art/sounds/hearth_fire_v01.ogg", a, d), 0.25, 0.8)
    for i, (st, a) in enumerate(((3, 2.0), (1, 9.0), (5, 16.0))):
        out("trap_fire", i + 1, crypt(soft(place([(L(warm(flare(st))), 0.0, 0), (L(warm(gust(st + 1))), 0.05, -1), (L(crackle(a, 1.6)), 0.15, -7)], 2.0), 3600), -15), -21, "vampata dal pavimento: si alza piano, 1,2 s, si spegne", tail=36, end=0.4)
    for i, (st, a) in enumerate(((0, 2.0), (-2, 12.0))):
        out("brazier_light", i + 1, crypt(soft(place([(L(warm(gust(st + 2, 1.4))), 0.0, 0), (L(crackle(a, 2.0)), 0.3, -5)], 2.4), 4000), -15), -21, "un fuoco che prende: vampata corta, poi scoppietta", tail=36, end=0.5)
    out("trap_click", 0, crypt(place([(L(fade(rec(466272, 0.0, 0.5, 1), 0.002, 0.2)), 0.0, 0), (L(fade(rec(422870, 0.05, 0.6, -3, af="lowpass=f=4500"), 0.01, 0.25)), 0.0, -3), (L(soft(fade(rec(322434, 0.72, 0.4, -3), 0.002, 0.2))), 0.09, -9)], 0.7), -15), -20, "la lastra di pietra cede sotto il piede", tail=38, passes=3)
    for i in range(2):
        p = [(L(soft(fade(rec(334168, 0.0, 0.4, st + i), 0.004, 0.2), 5000)), t, g) for st, t, g in ((2, 0.0, 0), (4, 0.09, -2), (0, 0.17, -3))]
        p += [(L(fade(rec(384908, 0.0, 0.35, 1 + k), 0.01, 0.2)), 0.03 + 0.08 * k, -5) for k in range(3)]
        p += [(L(stone((13.6, 5.33, 6.39)[(k + i) % 3], 0.2, 2)), 0.28 + 0.07 * k, -10) for k in range(3)]
        out("trap_darts", i + 1, crypt(place(p, 1.0), -15), -20, "tre soffi dal muro e le punte sulla pietra", tail=38)
    for i, (st, src, a) in enumerate(((-3, 590150, 0.0), (-4, 590148, 0.45), (-2, 590158, 0.3))):
        swing = fade(rec(855719, 0.05, 0.7, st), 0.12, 0.25)
        air = fade(rec(427823, 0.05, 0.5, st - 5), 0.1, 0.25)
        creak = soft(fade(rec(src, a, 0.7, -5), 0.15, 0.35), 2500)
        out("trap_axe", i + 1, crypt(place([(L(swing), 0.0, 0), (L(air), 0.0, -4), (L(creak), 0.3, -14)], 1.1), -16), -22, "la lama a pendolo che passa: aria smossa e il legno che geme", tail=36)


def plate_iron(a, d, st=-1.0):
    return fade(rec(734930, a, d, st), 0.003, 0.4)


def chain(a, d, st=-3.0):
    return fade(rec(637356, a, d, st, af="lowpass=f=9000"), 0.01, 0.2)


for part in (events, places, props, traps, bed):
    if not ONLY or part.__name__ in ONLY:
        part()
licence(OUT, "tools/audio/build_barrow_sounds.py e build_voice_sounds.py")
for g in ("ring_turn", "trap_darts", "trap_axe", "trap_fire", "brazier_light", "urn_break", "niche_wake"):
    if g in names:
        bank(f"{RES}/{g}.tres", names[g], 1.06, 1.5)
