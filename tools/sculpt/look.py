"""Foto veloci di una figura scolpita, senza Blender e senza Godot (un secondo a posa): dalla cartella di lavoro di build.py, coi pesi della
figura e le pose del suo file di clip. Per guardarla mentre la si fa; come viene nel gioco lo dice `tools/godot/clip_sheet.gd`.
  python tools/sculpt/look.py <figura> <cartella> <out.png> [--clip=walk,rake@0/.2/.5] [--views=0/10,90/10,180/10,35/40] [--show=IceBody]
      [--hide=Hair] [--glow=veins] [--skin=burnt] [--tint=1,.1,.05] [--size=360] [--wide=2.2] [--aim=0,0,.9] [--cols=6]
Una vista è azimut/altezza in gradi (0 = di fronte, 90 = il suo fianco sinistro). Senza `--clip` è in posa a T."""
import importlib
import sys

import numpy as np
from PIL import Image, ImageDraw

from build import raster_view, tangents
from motion import Body, bake

LIGHTS = [((-.45, -.55, .75), (1.0, .95, .86), 1.55), ((.7, .5, .35), (.45, .6, .85), .75)]     # la torcia e il freddo di taglio
AMBIENT = np.array((.30, .33, .38))


def load(g, work, hidden):
    """I pezzi in campo: (vertici, normali, tangenti, uv, triangoli, pesi, atlante), già messi al loro posto e specchiati."""
    data = np.load(work + "/mesh.npz", allow_pickle=True)
    out = []
    for name, parts in g.OBJECTS.items():
        if name in hidden:
            continue
        for part in parts:
            v0, n0, uv, t = (data[f"{part}/{k}"] for k in ("v", "n", "uv", "t"))
            tan, sign = tangents(v0, n0, uv, t)
            v, n = v0, n0
            if part in g.HELD:
                at, turn, _ = g.PROPS[g.HELD[part]]
                v, n, tan = v0 @ turn.T + np.array(at), n0 @ turn.T, tan @ turn.T
            w = g.WEIGHTS[part](v0)
            for other in (False, True) if part in g.MIRRORED else (False,):
                m = np.array([-1.0 if other else 1.0, 1, 1])
                out.append((v * m, n * m, tan * m, -sign if other else sign, uv, t[:, ::-1] if other else t, {k.replace(".L", ".R") if other else k: x for k, x in w.items()}, str(data[part + "/atlas"])))
    return out


def posed(part, body, bones, i):
    """Il pezzo mosso dalle ossa al fotogramma `i`."""
    v, n, tan, sign, uv, t, w, atlas = part
    if bones is None:
        return v, n, tan
    names = [b for b in w if np.any(w[b] > .004)]
    k = np.stack([w[b] for b in names], 1)
    top = np.sort(k, 1)[:, -4:-3] if k.shape[1] > 4 else 0
    k = np.where(k >= top, k, 0)
    k = k / np.maximum(k.sum(1, keepdims=True), 1e-9)
    q = np.stack([bones[b][0][i] for b in names])
    p = np.stack([bones[b][1][i] - bones[b][0][i] @ body.rest[b] for b in names])
    m = np.einsum("vb,bij->vij", k, q)
    return np.einsum("vij,vj->vi", m, v) + k @ p, np.einsum("vij,vj->vi", m, n), np.einsum("vij,vj->vi", m, tan)


def photo(parts, maps, body, bones, i, view, size, wide, aim, tint):
    a, e = np.radians(view[0]), np.radians(view[1])
    back = np.array([np.sin(a) * np.cos(e), -np.cos(a) * np.cos(e), np.sin(e)])
    right = np.array([np.cos(a), np.sin(a), 0.0])
    up = np.cross(back, right)
    color, depth = np.tile(np.array((.17, .19, .22)), (size, size, 1)), np.full((size, size), -9.0)
    for part in [None, *parts]:
        if part is None:                                                                                     # il pavimento
            s = 4.0
            v, uv, t = np.array([(-s, -s, 0), (s, -s, 0), (s, s, 0), (-s, s, 0)]), np.zeros((4, 2)), np.array([(0, 1, 2), (0, 2, 3)])
            n, tan = np.tile((0, 0, 1.0), (4, 1)), np.tile((1.0, 0, 0), (4, 1))
        else:
            v, n, tan = posed(part, body, bones, i)
            uv, t = part[4], part[5]
        q = v - aim
        px = np.stack([(q @ right / wide + .5) * size, (.5 - q @ up / wide) * size], 1)
        face, bary = raster_view(px, q @ back, t, depth)
        y, x = np.nonzero(face >= 0)
        if not len(y):
            continue
        tri, b = t[face[y, x]], bary[y, x][:, :, None]
        nn = (n[tri] * b).sum(1)
        nn /= np.maximum(np.linalg.norm(nn, axis=1, keepdims=True), 1e-9)
        if part is None:
            spot = (v[tri] * b).sum(1)
            check = (np.floor(spot[:, 0] * 2) + np.floor(spot[:, 1] * 2)) % 2
            base, ao, rough, lit = np.where(check > 0, .13, .115)[:, None] * np.ones(3), np.ones(len(y)), np.ones(len(y)), np.zeros(len(y))
        else:
            c, nor, orm, glow = maps[part[7]]
            side = len(c)
            at = (uv[tri] * b).sum(1)
            r, k = np.clip((at[:, 1] * side).astype(int), 0, side - 1), np.clip((at[:, 0] * side).astype(int), 0, side - 1)
            base, ao, rough, lit = c[r, k] ** 2.2, orm[r, k, 0], orm[r, k, 1], glow[r, k]
            tt = (tan[tri] * b).sum(1)
            tt -= nn * (tt * nn).sum(1, keepdims=True)
            tt /= np.maximum(np.linalg.norm(tt, axis=1, keepdims=True), 1e-9)
            bit = np.cross(nn, tt) * part[3][tri[:, 0]][:, None]
            m = nor[r, k] * 2 - 1
            nn = tt * m[:, :1] - bit * m[:, 1:2] + nn * m[:, 2:]
            nn /= np.maximum(np.linalg.norm(nn, axis=1, keepdims=True), 1e-9)
        light = AMBIENT * (.6 + .4 * nn[:, 2:]) * ao[:, None]
        shine = np.zeros((len(y), 3))
        for way, shade, much in LIGHTS:
            way = np.array(way) / np.linalg.norm(way)
            light = light + np.maximum(nn @ way, 0)[:, None] * np.array(shade) * much * (.35 + .65 * ao[:, None])
            half = (way + back) / np.linalg.norm(way + back)
            shine += (np.maximum(nn @ half, 0) ** 24 * (1 - rough) * .5 * ao)[:, None] * np.array(shade) * much
        color[y, x] = np.clip(base * light + shine + lit[:, None] * tint * 1.6, 0, 1) ** (1 / 2.2)
    return (color * 255).astype(np.uint8)


def main():
    figure, work, out = sys.argv[1:4]
    ask = {a.split("=")[0][2:]: a.split("=", 1)[1] for a in sys.argv[4:]}
    g = importlib.import_module(figure)
    hidden = [n for n in ask.get("hide", ",".join(n for n in g.OBJECTS if n.startswith(("Ice", "Roots")))).split(",") if n not in ask.get("show", "").split(",")]
    parts = load(g, work, hidden)
    maps = {a: tuple(np.asarray(Image.open(f"{work}/{a}_{k}.png")).astype(np.float32) / 255 for k in (ask.get("skin", "color"), "normal", "orm", ask.get("glow", "glow"))) for a in {p[7] for p in parts} if a not in g.UNLIT}
    maps |= {a: tuple(np.asarray(Image.open(f"{work}/{a}_{k}.png")).astype(np.float32) / 255 for k in ("color", "normal", "orm", "glow")) for a in {p[7] for p in parts} if a in g.UNLIT}
    tint = np.array([float(x) for x in ask.get("tint", ".55,1,.62").split(",")])
    views = [tuple(float(x) for x in v.split("/")) for v in ask.get("views", "0/10,90/10,180/10,35/40").split(",")]
    size, wide, aim = int(ask.get("size", 360)), float(ask.get("wide", 2.2)), np.array([float(x) for x in ask.get("aim", "0,0,.9").split(",")])
    body = Body(g)
    shots = []
    if "clip" in ask:
        clips = importlib.import_module(figure + "_clips").clips(ask["clip"])
        for spec in ask["clip"].split(","):
            name, _, ats = spec.partition("@")
            times, bones = bake(body, clips[name])
            for at in [float(x) for x in ats.split("/")] if ats else [0.0]:
                i = int(np.argmin(np.abs(times - at)))
                shots += [(f"{name} {at:g}", photo(parts, maps, body, bones, i, v, size, wide, aim, tint)) for v in views]
    else:
        shots = [("%g/%g" % v, photo(parts, maps, body, None, 0, v, size, wide, aim, tint)) for v in views]
    cols = min(int(ask.get("cols", 6)), len(shots))
    rows = -(-len(shots) // cols)
    sheet = Image.new("RGB", (cols * size, rows * size))
    for k, (text, img) in enumerate(shots):
        img = Image.fromarray(img)
        ImageDraw.Draw(img).text((6, 4), text, fill=(230, 220, 190))
        sheet.paste(img, (k % cols * size, k // cols * size))
    sheet.save(out)
    print("FOTO", out, sheet.size)


if __name__ == "__main__":
    main()
