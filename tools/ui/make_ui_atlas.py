"""Atlas delle cornici del kit UI «E: tono medio e luce» (art/style-guide.md -> "Interfaccia", dal 2026-12-19).

Disegna in un solo PNG i pezzi 9-slice usati da game/ui/theme/ui_theme.tres (StyleBoxTexture con region_rect).
Le posizioni delle celle sono in CELLS: se cambiano, vanno aggiornati i region_rect del tema.
Profondità con tono, ombre interne e luce dall'alto; il bronzo solo nelle staffe agli angoli dei pannelli grandi.

    python tools/ui/make_ui_atlas.py            -> assets/ui/kit/ui_kit_atlas.png
"""
import math
import os
from PIL import Image, ImageDraw

SS = 4                      # sovracampionamento per i bordi morbidi
BRONZE = (201, 171, 116)
ICE = (143, 214, 242)       # accento: selezione e pulsante principale

# nome -> (x, y, larghezza, altezza) nell'atlas
CELLS = {
    'panel': (0, 0, 96, 96),
    'panel_light': (98, 0, 48, 48),
    'plaque': (148, 0, 64, 40),
    'accent': (98, 50, 48, 48),
    'accent_disabled': (148, 50, 48, 48),
    'danger': (198, 50, 48, 48),
    'slot': (0, 98, 32, 32),
    'slot_empty': (34, 98, 32, 32),
    'slot_hover': (68, 98, 32, 32),
    'slot_selected': (102, 98, 32, 32),
    'slot_frame': (136, 98, 32, 32),
    'slot_frame_selected': (170, 98, 32, 32),
    'slot_drop': (204, 98, 32, 32),
    'raised': (0, 132, 32, 32),
    'raised_hover': (34, 132, 32, 32),
}
ATLAS = (256, 166)


def rounded(x0, y0, x1, y1, r):
    """Rettangolo con angoli tondi come poligono (r in px)."""
    pts = []
    for cx, cy, a0 in ((x1 - r, y0 + r, -90), (x1 - r, y1 - r, 0), (x0 + r, y1 - r, 90), (x0 + r, y0 + r, 180)):
        for k in range(9):
            a = math.radians(a0 + k * 90 / 8)
            pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    return pts


class Cell:
    def __init__(self, w, h):
        self.w, self.h = w, h
        self.img = Image.new('RGBA', (w * SS, h * SS), (0, 0, 0, 0))

    def mask(self, pts):
        m = Image.new('L', self.img.size, 0)
        ImageDraw.Draw(m).polygon([(x * SS, y * SS) for x, y in pts], fill=255)
        return m

    def fill(self, pts, color, alpha=1.0):
        """Sostituisce (non somma) il colore dentro il poligono: così il vetro resta trasparente come deciso."""
        layer = Image.new('RGBA', self.img.size, color + (round(alpha * 255),))
        self.img.paste(layer, (0, 0), self.mask(pts))

    def gradient(self, pts, top, bottom, alpha, y0, y1):
        layer = Image.new('RGBA', self.img.size)
        d = ImageDraw.Draw(layer)
        for y in range(self.img.size[1]):
            t = min(1.0, max(0.0, (y / SS - y0) / max(1e-6, y1 - y0)))
            col = tuple(round(a + (b - a) * t) for a, b in zip(top, bottom))
            d.line([(0, y), (self.img.size[0], y)], fill=col + (round(alpha * 255),))
        self.img.paste(layer, (0, 0), self.mask(pts))

    def shade(self, pts, color, a0, a1, y0, y1):
        """Velo che sfuma da a0 (in y0) a a1 (in y1), sommato sopra e tagliato dal poligono: ombra interna o luce."""
        layer = Image.new('RGBA', self.img.size, (0, 0, 0, 0))
        d = ImageDraw.Draw(layer)
        for y in range(self.img.size[1]):
            t = min(1.0, max(0.0, (y / SS - y0) / max(1e-6, y1 - y0)))
            d.line([(0, y), (self.img.size[0], y)], fill=color + (round((a0 + (a1 - a0) * t) * 255),))
        clipped = Image.new('RGBA', self.img.size, (0, 0, 0, 0))
        clipped.paste(layer, (0, 0), self.mask(pts))
        self.img.alpha_composite(clipped)

    def line(self, pts, color, alpha, width, closed=True):
        layer = Image.new('RGBA', self.img.size, (0, 0, 0, 0))
        p = [(x * SS, y * SS) for x, y in pts]
        ImageDraw.Draw(layer).line(p + ([p[0]] if closed else []), fill=color + (round(alpha * 255),), width=round(width * SS), joint='curve')
        self.img.alpha_composite(layer)

    def done(self):
        return self.img.resize((self.w, self.h), Image.LANCZOS)


def panel():
    """Pannello grande: 6 px vuoti in alto (lì sta la targa del titolo), ardesia medio con luce dall'alto,
    filo di luce sul bordo alto e staffe di bronzo agli angoli. Niente bordo scuro né doppio filo."""
    c = Cell(96, 96)
    top = 6
    body = rounded(0, top, 96, 96, 14)
    c.gradient(body, (66, 82, 94), (42, 53, 62), 0.97, top, 56)
    c.line(rounded(0.5, top + 0.5, 95.5, 95.5, 13.5), (255, 255, 255), 0.06, 1)
    c.shade(rounded(0, top, 96, top + 3, 1.5), (255, 255, 255), 0.10, 0.0, top, top + 3)
    for sx, sy in ((1, 1), (-1, 1), (1, -1), (-1, -1)):
        x0 = 6 if sx > 0 else 90
        y0 = top + 6 if sy > 0 else 90
        c.line([(x0, y0 + sy * 16), (x0, y0 + sy * 4), (x0 + sx * 4, y0), (x0 + sx * 16, y0)], BRONZE, 1.0, 2, closed=False)
    return c.done()


def panel_light():
    """Pannello piccolo (scheda dell'oggetto, notifiche): ardesia più scura, luce sottile in alto."""
    c = Cell(48, 48)
    c.fill(rounded(0, 0, 48, 48, 10), (28, 36, 43), 0.92)
    c.line(rounded(0.5, 0.5, 47.5, 47.5, 9.5), (255, 255, 255), 0.06, 1)
    return c.done()


def plaque():
    """Targa del titolo: scheda scura tonda, senza filo."""
    c = Cell(64, 40)
    c.fill(rounded(0, 0, 64, 40, 8), (24, 31, 37), 0.88)
    c.line(rounded(0.5, 0.5, 63.5, 39.5, 7.5), (255, 255, 255), 0.06, 1)
    return c.done()


def pressable(top, bottom, lip, highlight=0.10):
    """Pulsante in rilievo: corpo con gradiente e un labbro scuro di 3 px sotto."""
    c = Cell(48, 48)
    c.fill(rounded(0, 0, 48, 48, 8), lip)
    c.gradient(rounded(0, 0, 48, 45, 8), top, bottom, 1.0, 0, 45)
    c.shade(rounded(0, 0, 48, 45, 8), (255, 255, 255), highlight, 0.0, 0, 6)
    return c.done()


def accent(disabled):
    if disabled:
        c = Cell(48, 48)
        c.fill(rounded(0, 0, 48, 48, 8), (42, 52, 60))
        return c.done()
    return pressable((169, 226, 247), (108, 187, 224), (47, 111, 143), 0.25)


def danger():
    """Pulsante rosso per le azioni che non si annullano (Distruggi)."""
    return pressable((196, 84, 62), (147, 54, 31), (92, 30, 18), 0.15)


def well(base, alpha=1.0):
    """Casella incassata: più scura del pannello, ombra interna in alto, filo di luce in basso."""
    c = Cell(32, 32)
    shape = rounded(0, 0, 32, 32, 8)
    c.fill(shape, base, alpha)
    c.shade(shape, (0, 0, 0), 0.5, 0.0, 0, 6)
    c.shade(shape, (255, 255, 255), 0.0, 0.06, 30, 32)
    return c


def slot_selected():
    c = well((63, 78, 90))
    c.line(rounded(1, 1, 31, 31, 7), ICE, 1.0, 2)
    c.line(rounded(3, 3, 29, 29, 5), ICE, 0.25, 2)
    return c.done()


def frame(selected):
    """Solo cornice, per gli slot con la rarità (il fondo lo disegna rarity_slot.gdshader).
    Non selezionato: filo bianco che prende il colore dal modulate dello StyleBox."""
    c = Cell(32, 32)
    c.shade(rounded(0, 0, 32, 32, 8), (0, 0, 0), 0.4, 0.0, 0, 6)
    if selected:
        c.line(rounded(1, 1, 31, 31, 7), ICE, 1.0, 2)
        c.line(rounded(3, 3, 29, 29, 5), ICE, 0.25, 2)
    else:
        c.line(rounded(0.75, 0.75, 31.25, 31.25, 7.25), (255, 255, 255), 1.0, 1.5)
    return c.done()


def slot_drop():
    c = Cell(32, 32)
    c.fill(rounded(0, 0, 32, 32, 8), (255, 255, 255), 0.1)
    c.line(rounded(1, 1, 31, 31, 7), (207, 214, 217), 1.0, 2)
    return c.done()


def raised(top, bottom):
    """Pulsante secondario in rilievo (cella 32 px, labbro scuro sotto)."""
    c = Cell(32, 32)
    c.fill(rounded(0, 0, 32, 32, 8), (26, 34, 39))
    c.gradient(rounded(0, 0, 32, 29, 8), top, bottom, 1.0, 0, 29)
    c.shade(rounded(0, 0, 32, 29, 8), (255, 255, 255), 0.10, 0.0, 0, 5)
    return c.done()


def build():
    atlas = Image.new('RGBA', ATLAS, (0, 0, 0, 0))
    parts = {
        'panel': panel(),
        'panel_light': panel_light(),
        'plaque': plaque(),
        'accent': accent(False),
        'accent_disabled': accent(True),
        'danger': danger(),
        'slot': well((37, 48, 57)).done(),
        'slot_empty': well((24, 31, 37), 0.78).done(),
        'slot_hover': well((48, 60, 70)).done(),
        'slot_selected': slot_selected(),
        'slot_frame': frame(False),
        'slot_frame_selected': frame(True),
        'slot_drop': slot_drop(),
        'raised': raised((74, 89, 100), (56, 68, 78)),
        'raised_hover': raised((88, 104, 116), (66, 80, 91)),
    }
    for name, img in parts.items():
        x, y, w, h = CELLS[name]
        assert img.size == (w, h), name
        atlas.paste(img, (x, y))
    out = os.path.join(os.path.dirname(__file__), '..', '..', 'assets', 'ui', 'kit', 'ui_kit_atlas.png')
    os.makedirs(os.path.dirname(out), exist_ok=True)
    atlas.save(out)
    print('scritto', os.path.normpath(out), atlas.size)


if __name__ == '__main__':
    build()
