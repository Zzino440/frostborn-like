"""Divide un modello finito in nodi con un nome, usando i pezzi già staccati della mesh (nessun taglio).

I modelli generati arrivano come un oggetto solo, ma dentro i pezzi sono staccati (pietre, pali, paiolo): qui si
raccolgono per scatola e diventano nodi separati, così il gioco può nasconderli, muoverli o farli crescere per livello.

Uso (Blender headless), dopo finish_model.py e prima di slim_model.py:
  blender --background --factory-startup --python tools/blender/split_parts.py -- <in.glb> <out.glb>
    [--list]                                      stampa i pezzi staccati con la loro scatola (metri) e finisce
    [--rest <Nome>]                               nome del nodo con tutto quello che non rientra nelle scatole (default Body)
    [--part <Nome>:x0,y0,z0,x1,y1,z1]...          i pezzi tutti dentro la scatola vanno nel nodo <Nome> (vince la prima)
    [--drop x0,y0,z0,x1,y1,z1]...                 i pezzi tutti dentro la scatola si tolgono
    [--shift x0,y0,z0,x1,y1,z1:dx,dy,dz]...       i pezzi tutti dentro la scatola si spostano (metri)
    [--fit x0,y0,z0,x1,y1,z1:X0,Y0,Z0,X1,Y1,Z1]...  i pezzi tutti dentro la prima scatola si deformano fino a riempire la seconda
    [--turn x0,y0,z0,x1,y1,z1:rx,ry,rz]...        il pezzo che riempie la scatola si inclina attorno al centro della sua
                                                  base (gradi, prima degli spostamenti)
    [--tint x0,y0,z0,x1,y1,z1:r,g,b]...           colore del pezzo che riempie la scatola (non di quelli più piccoli che
                                                  ci stanno dentro) moltiplicato per (r, g, b)
    [--bed <Nome>:x,y,z,raggio,alto,u,v,raggio_uv]...  letto tondo e basso (cenere) aggiunto al nodo, con la texture presa
                                                  da un cerchio dell'atlante che c'è già (u, v da in basso a sinistra)
    [--smooth <Nome>:gradi]...                    facce lisce nel nodo, spigolo vivo solo oltre quell'angolo (i modelli
                                                  generati arrivano sfaccettati: utile su paioli e colline, non sulle pietre)
    [--pivot <Nome>:x,y,z]...                     origine del nodo (default 0,0,0 come il modello intero)
    [--empty <Nome>:x,y,z]...                     punto vuoto (es. FireTop)
Misure in metri, assi di Blender (X destra, Y in fondo, Z su): il punto (x, y, z) in Godot è (x, z, -y).
Stampa una riga "PART" per nodo e "STATS".
"""
import math
import os
import sys

import bpy
import bmesh
import numpy as np
from mathutils import Euler, Matrix, Vector

TOLERANCE = 0.002

args = sys.argv[sys.argv.index("--") + 1:]
src, out = args[:2]


def every(flag: str) -> list:
    return [args[i + 1] for i, a in enumerate(args) if a == flag]


def numbers(text: str) -> tuple:
    return tuple(float(v) for v in text.split(","))


def named(text: str) -> tuple:
    name, values = text.split(":")
    return name, numbers(values)


rest = every("--rest")[0] if every("--rest") else "Body"
boxes = [named(t) for t in every("--part")]
drops = [numbers(t) for t in every("--drop")]
shifts = [tuple(numbers(v) for v in t.split(":")) for t in every("--shift")]
fits = [tuple(numbers(v) for v in t.split(":")) for t in every("--fit")]
smooths = {n: v[0] for n, v in (named(t) for t in every("--smooth"))}
turns = [tuple(numbers(v) for v in t.split(":")) for t in every("--turn")]
tints = [tuple(numbers(v) for v in t.split(":")) for t in every("--tint")]
beds = [named(t) for t in every("--bed")]
pivots = dict(named(t) for t in every("--pivot"))

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
source = next(o for o in bpy.context.scene.objects if o.type == "MESH")
source.data.transform(source.matrix_world)
source.matrix_world = Matrix.Identity(4)
mesh = source.data

# Pezzi staccati: i vertici doppi sulle cuciture UV hanno la stessa posizione e contano come uno
co = np.empty(len(mesh.vertices) * 3, dtype=np.float32)
mesh.vertices.foreach_get("co", co)
co = co.reshape(-1, 3)
_, same = np.unique(np.round(co, 5), axis=0, return_inverse=True)
same = same.ravel()
parent = np.arange(same.max() + 1)


def root(i: int) -> int:
    while parent[i] != i:
        parent[i] = parent[parent[i]]
        i = parent[i]
    return i


for poly in mesh.polygons:
    first = root(same[poly.vertices[0]])
    for v in poly.vertices[1:]:
        other = root(same[v])
        if other != first:
            parent[other] = first
piece_of_vertex = np.array([root(i) for i in same])
pieces = {}
for piece in np.unique(piece_of_vertex):
    points = co[piece_of_vertex == piece]
    pieces[piece] = (points.min(0), points.max(0))
face_piece = np.array([piece_of_vertex[p.vertices[0]] for p in mesh.polygons])


def inside(piece: int, box: tuple) -> bool:
    lo, hi = pieces[piece]
    return bool((lo >= np.array(box[:3]) - TOLERANCE).all() and (hi <= np.array(box[3:]) + TOLERANCE).all())


def fills(piece: int, box: tuple) -> bool:
    lo, hi = pieces[piece]
    return inside(piece, box) and bool((hi - lo >= 0.8 * (np.array(box[3:]) - np.array(box[:3]))).all())


if "--list" in args:
    for piece in sorted(pieces, key=lambda p: tuple(pieces[p][0])):
        lo, hi = pieces[piece]
        print("PIECE facce=%d lo=%s hi=%s" % ((face_piece == piece).sum(), np.round(lo, 3), np.round(hi, 3)))
    sys.exit(0)

def uv_mask(faces: np.ndarray, width: int, height: int) -> np.ndarray:
    """Punti della texture coperti dalle facce date, con 3 px di margine contro le giunture."""
    mesh.calc_loop_triangles()
    uv = np.empty(len(mesh.loops) * 2, dtype=np.float32)
    mesh.uv_layers.active.data.foreach_get("uv", uv)
    uv = uv.reshape(-1, 2) * (width, height) - 0.5
    mask = np.zeros((height, width), dtype=bool)
    for tri in mesh.loop_triangles:
        if not faces[tri.polygon_index]:
            continue
        a, b, c = uv[list(tri.loops)]
        area = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
        if abs(area) < 1e-9:
            continue
        lo = np.maximum(np.floor(np.minimum(np.minimum(a, b), c)).astype(int) - 1, 0)
        hi = np.minimum(np.ceil(np.maximum(np.maximum(a, b), c)).astype(int) + 2, (width, height))
        ys, xs = np.mgrid[lo[1]:hi[1], lo[0]:hi[0]]
        w0 = ((b[0] - xs) * (c[1] - ys) - (b[1] - ys) * (c[0] - xs)) / area
        w1 = ((c[0] - xs) * (a[1] - ys) - (c[1] - ys) * (a[0] - xs)) / area
        mask[lo[1]:hi[1], lo[0]:hi[0]] |= (w0 >= -0.01) & (w1 >= -0.01) & (w0 + w1 <= 1.01)
    for _ in range(3):
        mask |= np.roll(mask, 1, 0) | np.roll(mask, -1, 0) | np.roll(mask, 1, 1) | np.roll(mask, -1, 1)
    return mask


def color_image() -> bpy.types.Image:
    shader = next(n for n in mesh.materials[0].node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    return shader.inputs["Base Color"].links[0].from_node.image


for box, factor in tints:
    image = color_image()
    width, height = image.size
    pixels = np.empty(width * height * 4, dtype=np.float32)
    image.pixels.foreach_get(pixels)
    pixels = pixels.reshape(height, width, 4)
    chosen = np.isin(face_piece, [p for p in pieces if fills(p, box)])
    mask = uv_mask(chosen, width, height)
    before = pixels[mask, :3].mean(0)
    pixels[mask, :3] = np.clip(pixels[mask, :3] * np.array(factor, dtype=np.float32), 0, 1)
    print(f"TINT {int(chosen.sum())} facce, colore medio {np.round(before * 255)} -> {np.round(pixels[mask, :3].mean(0) * 255)}")
    image.pixels.foreach_set(pixels.ravel())
    image.update()
    image.pack()  # senza update + pack l'export riscrive i byte originali

for old, new in fits:
    moved = [p for p in pieces if inside(p, old)]
    mask = np.isin(piece_of_vertex, moved)
    a0, a1, b0, b1 = (np.array(v, dtype=np.float32) for v in (old[:3], old[3:], new[:3], new[3:]))
    co[mask] = b0 + (co[mask] - a0) / (a1 - a0) * (b1 - b0)
    print(f"FIT {len(moved)} pezzi in {new}")

for box, degrees in turns:
    chosen = [p for p in pieces if fills(p, box)]
    mask = np.isin(piece_of_vertex, chosen)
    lo, hi = co[mask].min(0), co[mask].max(0)
    base = np.array(((lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2, lo[2]), dtype=np.float32)
    matrix = np.array(Euler([math.radians(d) for d in degrees]).to_matrix(), dtype=np.float32)
    co[mask] = (co[mask] - base) @ matrix.T + base
    print(f"TURN {len(chosen)} pezzi di {degrees} gradi")

for box, delta in shifts:
    moved = [p for p in pieces if inside(p, box)]
    mask = np.isin(piece_of_vertex, moved)
    co[mask] += np.array(delta, dtype=np.float32)
    print(f"SHIFT {len(moved)} pezzi di {delta}")
if shifts or turns or fits:
    mesh.vertices.foreach_set("co", co.ravel())
    mesh.update()

owner = {}
for piece in pieces:
    if any(inside(piece, box) for box in drops):
        owner[piece] = None
        continue
    owner[piece] = next((name for name, box in boxes if inside(piece, box)), rest)
face_owner = np.array([owner[p] or "" for p in face_piece])



def add_bed(bm: bmesh.types.BMesh, x, y, z, radius, height, u, v, uv_radius) -> None:
    """Cupola bassa di 42 triangoli: il bordo va sotto le pietre, il centro sta appena più alto."""
    sides = 14
    uv = bm.loops.layers.uv.active
    rings = [[bm.verts.new((x, y, z + height))]]
    for reach, rise in ((0.55, 0.75), (1.0, 0.0)):
        rings.append([bm.verts.new((x + math.cos(a) * radius * reach, y + math.sin(a) * radius * reach,
                                    z + height * rise * (1.0 + 0.25 * math.sin(a * 3.0))))
                      for a in (i * math.tau / sides for i in range(sides))])
    faces = []
    for i in range(sides):
        j = (i + 1) % sides
        faces.append(bm.faces.new((rings[0][0], rings[1][i], rings[1][j])))
        faces.append(bm.faces.new((rings[1][i], rings[2][i], rings[2][j], rings[1][j])))
    for face in faces:
        face.smooth = True
        for loop in face.loops:
            at = (loop.vert.co - Vector((x, y, 0))).to_2d() / radius
            loop[uv].uv = (u + at.x * uv_radius, v + at.y * uv_radius)


total = 0
for name in [rest] + list(dict.fromkeys(n for n, _ in boxes)):
    keep = face_owner == name
    if not keep.any():
        print(f"ATTENZIONE: nessun pezzo per il nodo {name}")
        continue
    part = bpy.data.objects.new(name, mesh.copy())
    part.data.name = name
    bpy.context.scene.collection.objects.link(part)
    bm = bmesh.new()
    bm.from_mesh(part.data)
    bm.faces.ensure_lookup_table()
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if not keep[f.index]], context="FACES")
    for bed_name, values in beds:
        if bed_name == name:
            add_bed(bm, *values)
    if name in smooths:
        bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-5)
        for face in bm.faces:
            face.smooth = True
    bm.to_mesh(part.data)
    bm.free()
    if name in smooths:
        if "custom_normal" in part.data.attributes:
            part.data.attributes.remove(part.data.attributes["custom_normal"])
        part.data.set_sharp_from_angle(angle=math.radians(smooths[name]))
    pivot = Vector(pivots.get(name, (0, 0, 0)))
    part.data.transform(Matrix.Translation(-pivot))
    part.location = pivot
    part.data.calc_loop_triangles()
    count = len(part.data.loop_triangles)
    total += count
    size = part.dimensions
    print(f"PART {name}: tris={count} pezzi={len({p for p, n in owner.items() if n == name})} "
          f"misure={size.x:.2f}x{size.y:.2f}x{size.z:.2f}")
bpy.data.objects.remove(source, do_unlink=True)

for text in every("--empty"):
    name, at = named(text)
    empty = bpy.data.objects.new(name, None)
    empty.location = at
    bpy.context.scene.collection.objects.link(empty)

bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=False, export_yup=True,
                          export_apply=True, export_extras=True, export_image_format="AUTO")
print(f"STATS tris={total} nodi={[o.name for o in bpy.context.scene.objects]} "
      f"file_mb={os.path.getsize(out) / 1048576:.2f}")
