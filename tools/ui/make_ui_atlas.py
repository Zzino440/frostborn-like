"""Atlas delle cornici del kit UI «cornice nordica» (art/style-guide.md -> "Interfaccia").

Disegna in un solo PNG i pezzi 9-slice usati da game/ui/theme/ui_theme.tres (StyleBoxTexture con region_rect).
Le posizioni delle celle sono in CELLS: se cambiano, vanno aggiornati i region_rect del tema.

    python tools/ui/make_ui_atlas.py            -> assets/ui/kit/ui_kit_atlas.png
"""
import os
from PIL import Image, ImageDraw

SS = 4                      # sovracampionamento per i bordi morbidi
INK = (7, 9, 11)
BRONZE = (201, 171, 116)
STEEL = (86, 98, 106)
CREAM = (233, 223, 198)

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
}
ATLAS = (256, 132)


def chamfer(x0, y0, x1, y1, c):
    return [(x0 + c, y0), (x1 - c, y0), (x1, y0 + c), (x1, y1 - c), (x1 - c, y1), (x0 + c, y1), (x0, y1 - c), (x0, y0 + c)]


def hexa(w, h, d):
    """Esagono con le punte ai lati, rientrato di d."""
    t = 14
    return [(t + 0.575 * d, d), (w - t - 0.575 * d, d), (w - 1.158 * d, h / 2), (w - t - 0.575 * d, h - d), (t + 0.575 * d, h - d), (1.158 * d, h / 2)]


def trapeze(w, h, d):
    t = 12
    k = 0.3 * d
    return [(1.04 * d + k, d), (w - 1.04 * d - k, d), (w - t - 1.04 * d + k, h - d), (t + 1.04 * d - k, h - d)]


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

    def line(self, pts, color, alpha, width):
        layer = Image.new('RGBA', self.img.size, (0, 0, 0, 0))
        p = [(x * SS, y * SS) for x, y in pts]
        ImageDraw.Draw(layer).line(p + [p[0]], fill=color + (round(alpha * 255),), width=round(width * SS), joint='curve')
        self.img.alpha_composite(layer)

    def done(self):
        return self.img.resize((self.w, self.h), Image.LANCZOS)


def panel():
    """Pannello grande: 6 px vuoti in alto (ci sporge la targa del titolo), angoli smussati con borchia, doppio filo."""
    c = Cell(96, 96)
    top = 6
    c.fill(chamfer(0, top, 96, 96, 16), INK)
    c.gradient(chamfer(2, top + 2, 94, 94, 15), (30, 39, 45), (14, 18, 22), 0.95, 40, 56)
    c.line(chamfer(4.5, top + 4.5, 91.5, 91.5, 14), BRONZE, 1.0, 1.4)
    n, x0, y0, y1 = 14, 19, top + 11, 96 - 11
    c.line([(x0 + n, y0), (96 - x0 - n, y0), (96 - x0 - n, y0 + n), (96 - x0, y0 + n), (96 - x0, y1 - n), (96 - x0 - n, y1 - n),
            (96 - x0 - n, y1), (x0 + n, y1), (x0 + n, y1 - n), (x0, y1 - n), (x0, y0 + n), (x0 + n, y0 + n)], BRONZE, 0.4, 1.0)
    for cx, cy in ((11.5, top + 11.5), (84.5, top + 11.5), (11.5, 84.5), (84.5, 84.5)):
        d = [(cx, cy - 7), (cx + 7, cy), (cx, cy + 7), (cx - 7, cy)]
        c.fill(d, (20, 26, 30))
        c.line(d, BRONZE, 1.0, 1.4)
    return c.done()


def panel_light():
    c = Cell(48, 48)
    c.fill(chamfer(0, 0, 48, 48, 10), INK)
    c.fill(chamfer(2, 2, 46, 46, 9), (24, 32, 38), 0.92)
    c.line(chamfer(2.6, 2.6, 45.4, 45.4, 9), BRONZE, 0.6, 1.2)
    return c.done()


def plaque():
    c = Cell(64, 40)
    c.fill(trapeze(64, 40, 0), INK)
    c.fill(trapeze(64, 40, 2), (20, 26, 30))
    c.line(trapeze(64, 40, 4.2), BRONZE, 1.0, 1.4)
    return c.done()


def danger():
    """Pulsante rosso per le azioni che non si annullano (Distruggi): stesso esagono di accent."""
    c = Cell(48, 48)
    c.fill(hexa(48, 48, 0), (30, 8, 4))
    c.fill(hexa(48, 48, 2), (255, 201, 184))
    c.gradient(hexa(48, 48, 3), (184, 74, 53), (147, 54, 31), 1.0, 3, 45)
    return c.done()


def accent(disabled):
    c = Cell(48, 48)
    if disabled:
        c.fill(hexa(48, 48, 0), INK)
        c.fill(hexa(48, 48, 2), (43, 51, 56))
        c.fill(hexa(48, 48, 3), (20, 26, 30))
    else:
        c.fill(hexa(48, 48, 0), (42, 25, 5))
        c.fill(hexa(48, 48, 2), (255, 232, 180))
        c.gradient(hexa(48, 48, 3), (239, 183, 96), (201, 133, 47), 1.0, 3, 45)
    return c.done()


def slot(outer, line, top, bottom, alpha=1.0, frame_only=False, veil=None):
    c = Cell(32, 32)
    c.fill(chamfer(0, 0, 32, 32, 9), outer)
    c.fill(chamfer(2, 2, 30, 30, 8), line)
    if frame_only:
        c.fill(chamfer(3, 3, 29, 29, 7), (0, 0, 0), 0.0)
    elif veil is not None:
        c.fill(chamfer(3, 3, 29, 29, 7), (255, 255, 255), veil)
    else:
        c.gradient(chamfer(3, 3, 29, 29, 7), top, bottom, alpha, 3, 29)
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
        'slot': slot(INK, (107, 122, 132), (54, 67, 77), (40, 50, 58)),
        'slot_empty': slot(INK, (54, 66, 74), (31, 40, 46), (26, 34, 39), 0.9),
        'slot_hover': slot(INK, (140, 152, 160), (62, 76, 86), (46, 57, 66)),
        'slot_selected': slot(CREAM, INK, (74, 88, 98), (52, 63, 72)),
        # solo cornice, per gli slot con la rarità: il filo è bianco e prende il colore dal modulate dello StyleBox
        'slot_frame': slot((10, 12, 14), (255, 255, 255), None, None, frame_only=True),
        'slot_frame_selected': slot(CREAM, INK, None, None, frame_only=True),
        'slot_drop': slot((207, 214, 217), INK, None, None, veil=0.1),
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
