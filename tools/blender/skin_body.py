"""Pelle del corpo da gioco: skin MakeHuman (CC0) ritoccata, sopracciglia, ciglia e mutande dipinte nella texture, occhi
come mesh sulla testa (docs/character.md → "Pelle, occhi"). Asset MakeHuman in art/blender/mpfb_assets/data/
(pacchetto makehuman_system_assets_cc0.zip, fuori da git).

    blender.exe --background art/blender/characters/char_body_base_male_v09.blend --python tools/blender/skin_body.py --
        <versione corpo> <versione uscita> [--skin middleage_caucasian_male] [--eyes bluegreen] [--tex 1024]
        [--prefix char_body_folk_yrsa --brow eyebrow001 --hair .3,.16,.09]      un altro viso (face_variant.py)

Passi:
1. occhi, sopracciglia e ciglia (.mhclo) adattati al corpo MPFB grezzo della versione (con gli helper), poi portati sul
   corpo adattato allo scheletro con la similitudine che porta la testa grezza su quella adattata;
2. texture: skin ritoccata (meno rosa, pori ammorbiditi), sopracciglia e ciglia dipinte sulle UV del corpo (niente
   trasparenze nel gioco), mutande dipinte con un bordo levigato al posto delle facce a scalini;
3. occhi uniti al corpo da gioco (tutto il peso su B-head, finiscono in body_head), export diviso come split_body.
Righe: SKIN …; finale BODY … → <glb>.
"""
import argparse
import glob
import os
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

PROJECT = os.environ.get("FROSTBORN_ROOT", r"Z:\Zzino\Projects\My Projects\frostborn-like")   # un worktree si indica qui
MH = os.path.join(PROJECT, "art", "blender", "mpfb_assets", "data")
CHAR = os.path.join(PROJECT, "art", "blender", "characters")
OUT = os.path.join(PROJECT, "assets", "characters", "human", "body")
LASH = "eyelashes/eyelashes01/eyelashes01.mhclo"
EYES = "eyes/low-poly/low-poly.mhclo"
UNDERWEAR = (0.55, 0.5, 0.42)   # sRGB, come il vecchio materiale char_underwear
STUBBLE = (0.62, 0.66)   # forza di attaccatura e barba corta sulla pelle
# pelle dipinta con --maps: forza di ogni passata (paint_surface)
PAINT = {"photo": 1.0, "tone": np.array([1.02, 0.985, 0.98], np.float32), "ao": 0.25, "cavity": 0.05, "crest": 0.03, "broad": 0.0,
         "warm": 0.06, "red": 0.22, "sun": 0.8, "vein": 0.15, "grime": 0.12, "normal": 1.3}
IRIS = 0.113   # raggio dell'iride nella texture degli occhi
BROW_LIFT = (0.0078, 0.0028)   # sopracciglia più su del proxy, sull'arcata: capo interno, esterno (UV del viso: su = -u; 1 mm = 0,0012)
BROW_COLOR = (0.16, 0.11, 0.08)  # sRGB, bruno scuro (sopracciglia e ciglia)


def parse():
    p = argparse.ArgumentParser()
    p.add_argument("body")
    p.add_argument("out")
    p.add_argument("--skin", default="middleage_caucasian_male")
    p.add_argument("--eyes", default="bluegreen")
    p.add_argument("--tex", type=int, default=1024)
    p.add_argument("--prefix", default="char_body_base_male", help="nome del corpo, senza versione")
    p.add_argument("--brow", default="eyebrow004")
    p.add_argument("--hair", type=lambda t: np.array([float(v) for v in t.split(",")], np.float32), default=BROW_COLOR,
                   help="colore sRGB di sopracciglia, ciglia e ombra dei peli")
    p.add_argument("--lips", type=float, default=0.6, help="quanto le labbra della foto si avvicinano al tono del viso")
    p.add_argument("--stubble", help="maschera .npy di hair_styles.py --stubble: attaccatura e barba corta dipinte sotto i peli")
    p.add_argument("--maps", help="mappe di body_v10.py (.npz): ombre, rossori e vene dipinti nella pelle, normale e ruvidità")
    p.add_argument("--fit-only", help="solo il passo 1, salvato in questo .blend per controllo")
    p.add_argument("--texture-only", help="solo la pelle, in questo .png: per provarla senza rifare il corpo")
    return p.parse_args(sys.argv[sys.argv.index("--") + 1:])


# --- 1. proxy MakeHuman sul corpo ---------------------------------------------------------------------------------

def grezzo(name):
    path = os.path.join(CHAR, name + "_mpfb_grezzo.blend")
    with bpy.data.libraries.load(path, link=False) as (_, dst):
        dst.objects = ["char_body_mpfb"]
    obj = dst.objects[0]
    bpy.context.scene.collection.objects.link(obj)
    obj.modifiers.clear()
    obj.parent = None
    deps = bpy.context.evaluated_depsgraph_get()
    ev = obj.evaluated_get(deps)
    me = ev.to_mesh()
    local = [v.co.copy() for v in me.vertices]  # forma finale (shape key mescolate), spazio della mesh
    ev.to_mesh_clear()
    return obj, local


def fit_proxy(rel, local, world):
    """Proxy .mhclo sul corpo grezzo: come ClothesService.fit_clothes_to_human, ma su coordinate date."""
    from bl_ext.user_default.mpfb.entities.clothes.mhclo import Mhclo
    mhclo = Mhclo()
    mhclo.load(os.path.join(MH, rel))
    obj = mhclo.load_mesh(bpy.context)
    obj.parent = None
    obj.matrix_world = Matrix.Identity(4)
    x = abs(local[mhclo.x_scale[0]][0] - local[mhclo.x_scale[1]][0]) / mhclo.x_scale[2]
    y = abs(local[mhclo.y_scale[0]][2] - local[mhclo.y_scale[1]][2]) / mhclo.y_scale[2]
    z = abs(local[mhclo.z_scale[0]][1] - local[mhclo.z_scale[1]][1]) / mhclo.z_scale[2]
    refs = []
    for i, v in enumerate(obj.data.vertices):
        m = mhclo.verts[i]
        a, b, c = m["verts"]
        wa, wb, wc = m["weights"]
        d = m["offsets"]
        co = wa * local[a] + wb * local[b] + wc * local[c] + Vector((d[0] * x, d[1] * z, d[2] * y))
        v.co = world @ co
        refs.append((m["verts"], m["weights"]))
    return obj, refs


def similarity(src, dst):
    """Rotazione, scala uniforme e traslazione che portano i punti src sui dst (Umeyama)."""
    a, b = np.array(src), np.array(dst)
    ca, cb = a.mean(0), b.mean(0)
    a0, b0 = a - ca, b - cb
    u, s, vt = np.linalg.svd(b0.T @ a0)
    d = np.sign(np.linalg.det(u @ vt))
    D = np.diag([1, 1, d])
    r = u @ D @ vt
    scale = (s * np.diag(D)).sum() / (a0 ** 2).sum()
    m = Matrix.Identity(4)
    for i in range(3):
        for j in range(3):
            m[i][j] = r[i, j] * scale
        m[i][3] = (cb - scale * r @ ca)[i]
    return m


def head_transform(raw_world, fitted, arm):
    """Testa grezza → testa del corpo adattato (stessi indici di vertice: i primi 13.380 sono il corpo)."""
    g = fitted.vertex_groups["B-head"].index
    head = [v.index for v in fitted.data.vertices
            if any(e.group == g and e.weight > 0.95 for e in v.groups)]
    fw = fitted.matrix_world
    m = similarity([raw_world[i] for i in head], [fw @ fitted.data.vertices[i].co for i in head])
    err = max((m @ raw_world[i] - fw @ fitted.data.vertices[i].co).length for i in head)
    print("SKIN testa grezza → adattata: %d vertici, scarto massimo %.4f m" % (len(head), err))
    return m


def proxies(a):
    arm = bpy.data.objects["Armature"]
    fitted = bpy.data.objects["%s_%s" % (a.prefix, a.body)]
    raw, local = grezzo(fitted.name)
    raw_world = [raw.matrix_world @ c for c in local]
    m = head_transform(raw_world, fitted, arm) @ raw.matrix_world
    out = {}
    for key, rel in (("eyes", EYES), ("brow", "eyebrows/{0}/{0}.mhclo".format(a.brow)), ("lash", LASH)):
        obj, refs = fit_proxy(rel, local, m)
        obj.name = obj.data.name = "char_" + key
        out[key] = (obj, refs)
        zs = [v.co.z for v in obj.data.vertices]
        print("SKIN %s: %d vertici, z %.3f-%.3f" % (key, len(obj.data.vertices), min(zs), max(zs)))
    bpy.data.objects.remove(raw)
    return out, fitted


# --- 2. texture ---------------------------------------------------------------------------------------------------

def vertex_uvs(mesh):
    """UV media per vertice (la faccia del corpo MakeHuman è un'isola unica)."""
    uv = np.zeros((len(mesh.vertices), 2))
    n = np.zeros(len(mesh.vertices))
    layer = mesh.uv_layers.active.data
    for loop in mesh.loops:
        uv[loop.vertex_index] += layer[loop.index].uv
        n[loop.vertex_index] += 1
    return uv / np.maximum(n, 1)[:, None]


def render_uv(objects, size):
    """Disegna le mesh (già spianate nello spazio UV, 0..1 in x,y) dall'alto: RGBA float, origine in basso."""
    sc = bpy.context.scene
    for e in ("BLENDER_EEVEE_NEXT", "BLENDER_EEVEE"):
        try:
            sc.render.engine = e
            break
        except TypeError:
            pass
    sc.render.resolution_x = sc.render.resolution_y = size
    sc.render.film_transparent = True
    sc.view_settings.view_transform = "Standard"
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGBA"
    keep = set(objects)
    hidden = [o for o in sc.objects if o not in keep and not o.hide_render]
    for o in hidden:
        o.hide_render = True
    cam = bpy.data.objects.new("uvcam", bpy.data.cameras.new("uvcam"))
    sc.collection.objects.link(cam)
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = 1.0
    cam.location = (0.5, 0.5, 1.0)
    sc.camera = cam
    path = os.path.join(bpy.app.tempdir, "uv_render.png")
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)
    img = bpy.data.images.load(path)
    px = np.array(img.pixels[:], dtype=np.float32).reshape(size, size, 4)
    bpy.data.images.remove(img)
    for o in hidden:
        o.hide_render = False
    bpy.data.objects.remove(cam)
    return px


def emit_material(name, image=None, color=None, alpha_from_image=True):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    emit = nt.nodes.new("ShaderNodeEmission")
    mix = nt.nodes.new("ShaderNodeMixShader")
    transp = nt.nodes.new("ShaderNodeBsdfTransparent")
    nt.links.new(emit.outputs[0], mix.inputs[2])
    nt.links.new(transp.outputs[0], mix.inputs[1])
    nt.links.new(mix.outputs[0], out.inputs[0])
    if image is not None:
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = image
        nt.links.new(tex.outputs["Color"], emit.inputs["Color"])
        nt.links.new(tex.outputs["Alpha"], mix.inputs[0])
    else:
        attr = nt.nodes.new("ShaderNodeVertexColor")
        attr.layer_name = "mask"
        nt.links.new(attr.outputs["Color"], emit.inputs["Color"])
        mix.inputs[0].default_value = 1.0
    if color is not None:
        emit.inputs["Color"].default_value = color
    if hasattr(mat, "surface_render_method"):
        mat.surface_render_method = "BLENDED"
    return mat


def flatten_proxy(obj, refs, body_uv, fitted):
    """Copia del proxy con i vertici sulla UV del corpo (z = 0): il suo materiale RGBA si disegna nella texture.
    Le ciglia si appoggiano agli helper degli occhi (fuori dal corpo): lì vale la UV del vertice del corpo più vicino."""
    from mathutils.kdtree import KDTree
    fw = fitted.matrix_world
    kd = KDTree(len(fitted.data.vertices))
    for v in fitted.data.vertices:
        kd.insert(fw @ v.co, v.index)
    kd.balance()
    flat = obj.copy()
    flat.data = obj.data.copy()
    bpy.context.scene.collection.objects.link(flat)
    near = 0
    for v, (vs, ws) in zip(flat.data.vertices, refs):
        if max(vs) < len(body_uv):
            u = sum(w * body_uv[i] for i, w in zip(vs, ws))
        else:
            u = body_uv[kd.find(obj.matrix_world @ v.co)[1]]
            near += 1
        v.co = Vector((u[0], u[1], 0.0))
    # triangoli stirati (vertici finiti su isole UV diverse): righe attraverso la texture, via
    bm = bmesh.new()
    bm.from_mesh(flat.data)
    long = [f for f in bm.faces if max(e.calc_length() for e in f.edges) > 0.02]
    bmesh.ops.delete(bm, geom=long, context="FACES")
    bm.to_mesh(flat.data)
    bm.free()
    if near or long:
        print("SKIN %s: %d vertici col vertice del corpo più vicino, %d facce stirate tolte" % (obj.name, near, len(long)))
    return flat


def level_seams(fitted, skin, size):
    """Toglie i salti di tono sulle cuciture UV (caviglie, polsi, fianchi delle braccia…): la foto ha un'esposizione diversa per
    ogni pezzo. Una correzione liscia lungo la pelle fa combaciare i due lati di ogni cucitura (minimi quadrati, gradienti
    coniugati), poi si disegna sulle UV e moltiplica la texture."""
    me = fitted.data
    uvs = np.array([l.uv[:] for l in me.uv_layers.active.data])
    verts = np.array([l.vertex_index for l in me.loops])
    nodes, node = np.unique(np.column_stack([verts, np.round(uvs * 4096).astype(int)]), axis=0, return_inverse=True)
    node = node.ravel()
    centre = np.empty_like(uvs)
    edges = []
    for p in me.polygons:
        ids = np.arange(p.loop_start, p.loop_start + p.loop_total)
        centre[ids] = uvs[ids].mean(0)
        edges.append(np.column_stack([node[ids], node[np.roll(ids, -1)]]))
    edges = np.concatenate(edges)
    at = np.clip((uvs * .6 + centre * .4) * size, 0, size - 1).astype(int)      # un po' dentro il pezzo, non sul bordo
    tone = np.log(np.maximum(box_blur(skin, 3)[at[:, 1], at[:, 0]], .02))
    count = np.bincount(node)
    colour = np.stack([np.bincount(node, tone[:, k]) / count for k in range(3)], 1)
    same = np.nonzero(nodes[1:, 0] == nodes[:-1, 0])[0]
    same = same[np.abs(colour[same] - colour[same + 1]).max(1) < .5]            # bocca e occhi hanno un colore loro
    seams = np.column_stack([same, same + 1])

    def spread(pairs, weight, g):
        d = (g[pairs[:, 0]] - g[pairs[:, 1]]) * weight
        return np.stack([np.bincount(pairs[:, 0], d[:, k], len(g)) - np.bincount(pairs[:, 1], d[:, k], len(g)) for k in range(3)], 1)

    apply = lambda g: spread(edges, 1.0, g) + spread(seams, 20.0, g) + .003 * g
    g = np.zeros_like(colour)
    res = -spread(seams, 20.0, colour)
    d, rr = res.copy(), (res ** 2).sum(0)
    for _ in range(600):
        q = apply(d)
        step = rr / np.maximum((d * q).sum(0), 1e-20)
        g += step * d
        res -= step * q
        new = (res ** 2).sum(0)
        d = res + new / np.maximum(rr, 1e-20) * d
        rr = new
    jump = lambda c: float(np.abs(c[seams[:, 0]] - c[seams[:, 1]]).mean())
    print("SKIN cuciture: salto medio di tono %.3f → %.3f" % (jump(colour), jump(colour + g)))
    flat = flat_body(fitted, None, np.zeros(len(me.vertices)))
    layer = flat.data.color_attributes["mask"]
    value = np.clip(.5 + g[node], 0, 1)                                         # flat_body tiene l'ordine degli angoli
    layer.data.foreach_set("color", np.column_stack([value, np.ones(len(value))]).astype(np.float32).ravel())
    flat.data.materials.clear()
    flat.data.materials.append(emit_material("uv_level"))
    px = render_uv([flat], size)
    bpy.data.objects.remove(flat)
    inside = px[:, :, 3:4]
    field = srgb_to_lin(px[:, :, :3]) - .5
    grown, weight = field * inside, inside.copy()
    for radius in (2, 6):                                                       # oltre il bordo dei pezzi, o la cucitura resta visibile
        near, w = box_blur(grown, radius), box_blur(weight, radius)
        fill = (inside < .99) & (w > 1e-3) & (weight < .99)
        grown = np.where(fill, near / np.maximum(w, 1e-3), grown)
        weight = np.where(fill, 1.0, weight)
    return skin * np.exp(grown)


def underwear_mask(fitted, game):
    """1 sui vertici del corpo pieno che stanno sotto le mutande del corpo da gioco, levigato lungo la mesh."""
    from mathutils.bvhtree import BVHTree
    under = next(i for i, m in enumerate(game.data.materials) if m.name.startswith("char_underwear"))
    gw = game.matrix_world
    tree = BVHTree.FromPolygons([gw @ v.co for v in game.data.vertices], [p.vertices[:] for p in game.data.polygons])
    fw = fitted.matrix_world
    mask = np.array([1.0 if game.data.polygons[tree.find_nearest(fw @ v.co)[2]].material_index == under else 0.0
                     for v in fitted.data.vertices])
    edges = np.array([e.vertices[:] for e in fitted.data.edges])
    for _ in range(12):  # levigatura: il bordo a scalini delle facce da gioco diventa una curva
        acc = np.zeros_like(mask)
        cnt = np.zeros_like(mask)
        np.add.at(acc, edges[:, 0], mask[edges[:, 1]])
        np.add.at(acc, edges[:, 1], mask[edges[:, 0]])
        np.add.at(cnt, edges[:, 0], 1)
        np.add.at(cnt, edges[:, 1], 1)
        mask = 0.5 * mask + 0.5 * acc / np.maximum(cnt, 1)
    return mask


def flat_body(fitted, body_uv, mask):
    """Corpo pieno spianato sulle UV, con la maschera delle mutande nei colori dei vertici."""
    me = fitted.data.copy()
    flat = bpy.data.objects.new("flat_body", me)
    bpy.context.scene.collection.objects.link(flat)
    flat.modifiers.clear()
    # le cuciture UV: ogni angolo di faccia ha la sua UV, quindi si spiana per angolo (vertici divisi)
    bm = bmesh.new()
    bm.from_mesh(me)
    uvl = bm.loops.layers.uv.active
    out = bmesh.new()
    col = out.loops.layers.color.new("mask")
    for f in bm.faces:
        vs = [out.verts.new((l[uvl].uv.x, l[uvl].uv.y, 0.0)) for l in f.loops]
        nf = out.faces.new(vs)
        for nl, l in zip(nf.loops, f.loops):
            m = float(mask[l.vert.index])
            nl[col] = (m, m, m, 1.0)
    out.to_mesh(me)
    bm.free()
    out.free()
    return flat


def srgb_to_lin(c):
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def box_blur(px, r):
    """Media su (2r+1)² pixel, bordi ripetuti."""
    pad = np.pad(px, ((r, r), (r, r), (0, 0)), mode="edge")
    c = pad.cumsum(0, np.float64).cumsum(1)   # a 32 bit la somma perdeva precisione: colore spostato sulle texture grandi
    c = np.pad(c, ((1, 0), (1, 0), (0, 0)))
    k = 2 * r + 1
    h, w = px.shape[:2]
    return (c[k:k + h, k:k + w] - c[:h, k:k + w] - c[k:k + h, :w] + c[:h, :w]).astype(np.float32) / (k * k)


def load_rgba(path):
    img = bpy.data.images.load(path)
    w, h = img.size
    px = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, img.channels)
    bpy.data.images.remove(img)
    if px.shape[2] == 3:
        px = np.concatenate([px, np.ones((h, w, 1), np.float32)], 2)
    return px


def skin_texture(a, fitted, game, prox):
    """Texture della pelle (sRGB, a.tex lato): skin ritoccata + mutande + sopracciglia + ciglia."""
    size = a.tex * 2  # si disegna al doppio e si riduce: bordi puliti
    src = glob.glob(os.path.join(MH, "skins", a.skin, "*.png"))[0]
    skin = load_rgba(src)[:, :, :3]
    k = skin.shape[0] // size
    if k == 0:   # texture a 2048: si dipinge al doppio della foto
        skin = box_blur(skin.repeat(size // skin.shape[0], 0).repeat(size // skin.shape[0], 1), 1)
    elif k > 1:
        skin = resize(skin, size)
    elif skin.shape[0] != size:
        raise ValueError("skin più piccola della texture richiesta")
    # ritocco: pori fotografici ammorbiditi (metà sfocata), meno rosa e meno saturo, un filo più caldo
    skin = 0.55 * skin + 0.45 * box_blur(skin, 2)
    lum = skin @ np.array([0.299, 0.587, 0.114], np.float32)
    skin = lum[..., None] + (skin - lum[..., None]) * 0.80
    skin *= np.array([0.98, 0.985, 0.95], np.float32)
    shade = np.ones((1, 1, 1), np.float32)
    if a.maps:
        skin, shade = paint_surface(a, skin, size)
        skin = level_seams(fitted, skin, size)
    print("SKIN %s: ritoccata (%s)" % (a.skin, os.path.basename(src)))

    body_uv = vertex_uvs(fitted.data)
    # mutande: maschera levigata disegnata sulle UV (nei colori dei vertici, lineari → sRGB nel render)
    mask = underwear_mask(fitted, game)
    flat = flat_body(fitted, body_uv, mask)
    flat.data.materials.clear()
    flat.data.materials.append(emit_material("uv_mask"))
    m = render_uv([flat], size)
    bpy.data.objects.remove(flat)
    m = srgb_to_lin(m[:, :, 0]) * m[:, :, 3]
    under = np.clip((m - 0.42) / 0.16, 0.0, 1.0)[..., None]  # bordo morbido di ~2 px
    cloth = np.array(UNDERWEAR, np.float32) * (1.0 + 0.4 * (lum[..., None] - lum.mean())) * shade
    skin = skin * (1 - under) + cloth * under
    print("SKIN mutande: %.1f%% della texture" % (100 * (under > 0.5).mean()))

    # sopracciglia e ciglia: i proxy spianati sulla UV del corpo, col loro PNG (RGBA), tinti di bruno scuro
    for key in ("brow", "lash"):
        obj, refs = prox[key]
        flat = flatten_proxy(obj, refs, body_uv, fitted)
        if key == "brow":
            vs = flat.data.vertices
            middle = (min(v.co.y for v in vs) + max(v.co.y for v in vs)) / 2
            far = [abs(v.co.y - middle) for v in vs]
            for v, d in zip(vs, far):
                t = (d - min(far)) / (max(far) - min(far))
                v.co.x -= BROW_LIFT[0] * (1 - t) + BROW_LIFT[1] * t
        png = glob.glob(os.path.join(MH, "eyebrows/" + a.brow if key == "brow" else os.path.dirname(LASH), "*.png"))[0]
        image = bpy.data.images.load(png)
        flat.data.materials.clear()
        flat.data.materials.append(emit_material("uv_" + key, image=image))
        px = render_uv([flat], size)
        bpy.data.objects.remove(flat)
        alpha = px[:, :, 3:4]
        if key == "brow":  # il PNG di MakeHuman è sottile: un po' più folte (dilatazione di 1 px a 2× poi media)
            grow = alpha.copy()
            for dy in range(-1, 2):
                for dx in range(-1, 2):
                    if dx * dx + dy * dy <= 1:
                        grow = np.maximum(grow, np.roll(np.roll(alpha, dy, 0), dx, 1))
            alpha = np.clip(box_blur(grow, 1) * 1.25, 0, .92)
            row = np.abs((np.arange(size, dtype=np.float32) + 0.5) / size - middle) - min(far)
            alpha = alpha * np.clip(0.35 + row / 0.022 * 0.65, 0, 1)[:, None, None]   # il capo interno nasce sfumato
        else:
            alpha = alpha * 0.4
        hair = np.array(a.hair, np.float32) * (0.6 + 0.8 * px[:, :, :3].mean(2, keepdims=True))
        skin = skin * (1 - alpha) + hair * alpha
        print("SKIN %s dipinte: %d pixel" % (key, int((alpha > 0.3).sum())))
    if a.stubble:
        skin = paint_stubble(a, fitted, body_uv, skin, size)
    skin = calm_lips(skin, a.lips)
    return np.clip(resize(skin, a.tex), 0.0, 1.0)


def fit_size(px, size):
    """Mappa quadrata portata al lato `size` (multiplo o divisore)."""
    if px.shape[0] >= size:
        return resize(px, size)
    k = size // px.shape[0]
    return box_blur(px.repeat(k, 0).repeat(k, 1), k // 2)


def paint_surface(a, skin, size):
    """Pelle (v10): il colore è quello della foto, la forma la danno mesh, normale e luce (coi solchi dipinti i muscoli
    sembravano disegnati). Solo un filo d'ombra nelle pieghe, viso, avambracci e mani presi dal sole, rossori leggeri su
    nocche, gomiti e ginocchia, un po' di sporco su mani e piedi.
    Restituisce la pelle e l'ombra (per le mutande)."""
    maps = np.load(a.maps)
    get = lambda k: fit_size(maps[k].astype(np.float32), size)
    ao, ma, mb = get("ao")[:, :, :1], get("mask_a"), get("mask_b")
    empty = (ao < 0.02) & (ma[:, :, :1] < 0.02)
    ao = np.where(empty, 1.0, ao)
    fine = np.where(empty, 0.0, np.tanh((ma[:, :, :1] - 0.5) * 1.5))
    broad = np.where(empty, 0.0, (ma[:, :, 1:2] - 0.5) * 2)    # -1..1 = ±30 mm
    knee, leg = get("mask_c")[:, :, 1:2], get("mask_c")[:, :, 2:3]      # ginocchia: nella foto sono rosse, tono del resto della gamba
    tone = lambda w: (skin * w).sum((0, 1)) / w.sum()
    skin = skin * (1 + knee * leg * (tone(leg * (knee < .01)) / tone(leg * (knee > .7)) - 1))
    red, vein, grime = ma[:, :, 2:3], mb[:, :, :1], mb[:, :, 1:2]
    c = lambda *v: np.array(v, np.float32)
    mean = skin.mean((0, 1), np.float64).astype(np.float32)
    skin = mean + (skin - mean) * PAINT["photo"]                    # meno macchie della foto: le forme le danno le mappe
    skin *= PAINT["tone"]
    hollow = np.clip(-fine, 0, 1)
    crest = np.clip(fine, 0, 1)
    ink = 0.25 + 0.75 * box_blur(mb[:, :, 2:3], size // 128)        # ombre dipinte quasi solo su viso, mani e piedi: sul busto le fa la luce
    shade = 1 - ink * PAINT["ao"] * (1 - ao) - ink * PAINT["cavity"] * hollow + PAINT["crest"] * crest
    shade *= 1 + PAINT["broad"] * np.clip(broad * 2.5, -1, 0.5)
    skin = skin * shade
    skin = skin * (1 - ink * hollow * PAINT["warm"] * (1 - c(1.0, 0.72, 0.62)))
    skin = skin * (1 - np.clip(-broad * 2.5, 0, 1) * 0.15 * (1 - c(0.93, 0.97, 1.03)))
    skin = skin * (1 - red * PAINT["red"] * (1 - c(1.03, 0.74, 0.68)))
    sun = get("mask_c")[:, :, :1]
    skin = skin * (1 - sun * PAINT["sun"] * (1 - c(0.97, 0.90, 0.85)))
    skin = skin * (1 - vein * PAINT["vein"] * (1 - c(0.80, 0.92, 0.97)))
    rng = np.random.default_rng(7)
    cloud = sum(box_blur(rng.random((size // 64 * 64, size // 64 * 64, 1), dtype=np.float32), r) * r for r in (size // 256, size // 90))
    cloud = np.clip((cloud - cloud.mean()) / (cloud.std() * 3) + 0.5, 0, 1)
    dirt = grime * PAINT["grime"] * (0.35 + 0.65 * cloud) * (1 + hollow)
    skin = skin * (1 - np.clip(dirt, 0, 1) * (1 - c(0.52, 0.44, 0.38)))
    skin = skin * (1 + 0.05 * (cloud - 0.5))
    print("SKIN superficie dipinta: ombra media %.2f, minima %.2f" % (float(shade[~empty].mean()), float(np.percentile(shade[~empty], 1))))
    return skin, shade


def calm_lips(skin, k):
    """Labbra non truccate: nella foto sono molto più rosse del viso, qui si avvicinano al tono della pelle attorno."""
    size = skin.shape[0]
    v, u = (np.mgrid[:size, :size].astype(np.float32) + 0.5) / size
    near = np.clip(1.6 - np.hypot((u - 0.908) / 0.022, (v - 0.484) / 0.036), 0, 1)[..., None]
    light = skin.mean(2, keepdims=True)
    return skin * (1 - k * near) + light * np.array([1.30, 0.93, 0.77], np.float32) * k * near


def surface_images(a):
    """Normale tangente (1024) e ruvidità (512, canale G) dalle mappe."""
    maps = np.load(a.maps)
    n = maps["normal"].astype(np.float32) * 2 - 1
    n = np.where(np.abs(n).sum(2, keepdims=True) < 0.05, np.array([0, 0, 1], np.float32), n)
    n = resize(n, 1024)
    n[:, :, :2] *= PAINT["normal"]
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    ma, mb, ao = (resize(maps[k].astype(np.float32), 512) for k in ("mask_a", "mask_b", "ao"))
    fine = np.clip((ma[:, :, :1] - 0.5) * 2, -1, 1)
    rough = np.clip(0.60 - 0.07 * fine - 0.05 * ma[:, :, 2:3] + 0.12 * mb[:, :, 1:2], 0.45, 0.8)
    rough = np.where(ao[:, :, :1] < 0.02, 0.6, rough)
    normal = save_png(n * 0.5 + 0.5, "%s_%s_normal" % (a.prefix, a.out), data=True)
    orm = save_png(np.concatenate([np.ones_like(rough), rough, np.zeros_like(rough)], 2), "%s_%s_orm" % (a.prefix, a.out), data=True)
    return normal, orm


def paint_stubble(a, fitted, body_uv, skin, size):
    """Barba corta e attaccatura: la maschera per vertice di bake_hair (campo capelli/barba allargato) disegnata sulle
    UV, puntinata, scurisce la pelle verso il colore dei peli. Sotto il bordo dei gusci il passaggio pelle → pelo
    resta morbido invece che netto."""
    masks = np.load(a.stubble)[:, :len(fitted.data.vertices)].copy()
    p = np.array([fitted.matrix_world @ v.co for v in fitted.data.vertices])
    masks[1][(np.abs(p[:, 0]) < .045) & (p[:, 1] < -.08) & (p[:, 2] > 1.677)] = 0   # la barba prendeva anche naso e angolo dell'occhio: occhiaie
    rng = np.random.default_rng(3)
    dots = box_blur(rng.random((size, size, 1), dtype=np.float32), 1)
    dots = np.clip((dots - 0.35) / 0.3, 0.0, 1.0)
    for key, mask, strength in (("attaccatura", masks[0], STUBBLE[0]), ("barba corta", masks[1], STUBBLE[1])):
        flat = flat_body(fitted, body_uv, mask[:len(fitted.data.vertices)])
        flat.data.materials.clear()
        flat.data.materials.append(emit_material("uv_stubble"))
        m = render_uv([flat], size)
        bpy.data.objects.remove(flat)
        m = srgb_to_lin(m[:, :, 0]) * m[:, :, 3]
        alpha = np.clip(m, 0.0, 1.0)[..., None]
        alpha = box_blur(alpha, 2) * strength * (0.55 + 0.45 * dots)
        skin = skin * (1 - alpha) + np.array(a.hair, np.float32) * alpha
        print("SKIN %s dipinta: %d pixel" % (key, int((alpha > 0.1).sum())))
    return skin


def paint_gaze(iris):
    """Occhio vivo anche con le palpebre semplici della mesh: ombra della palpebra in alto, bordo dell'iride scuro, bianco caldo e
    un riflesso piccolo in alto dallo stesso lato nei due occhi (la UV dell'occhio destro è specchiata)."""
    size = iris.shape[0]
    v, u = (np.mgrid[:size, :size].astype(np.float32) + 0.5) / size
    for cu, cv, side in ((0.7065, 0.7045, 1), (0.2930, 0.3000, -1)):       # sinistro, destro
        x, y = (u - cu) / IRIS * side, (v - cv) / IRIS
        r = np.hypot(x, y)
        here = (r < 2.4)[..., None]
        soft = lambda a, b, t: np.clip((t - a) / (b - a), 0, 1) ** 2 * (3 - 2 * np.clip((t - a) / (b - a), 0, 1))
        white = soft(0.95, 1.1, r)[..., None]
        eye = iris * (0.78 + 0.22 * white) * (1 + white * np.array([0.22, 0.12, 0.04], np.float32))
        eye = eye * (1 - 0.45 * np.exp(-((r - 1.0) / 0.12) ** 2))[..., None]                    # bordo dell'iride
        eye = eye * (1 - 0.6 * soft(0.2, 1.05, y))[..., None]                                    # ombra della palpebra
        glint = (1 - soft(0.10, 0.17, np.hypot(x - 0.30, y - 0.34)))[..., None]
        iris = np.where(here, eye * (1 - glint) + 0.95 * glint, iris)
    return iris


def save_png(rgb, name, data=False):
    h, w = rgb.shape[:2]
    img = bpy.data.images.new(name, w, h, alpha=False, is_data=data)
    img.pixels[:] = np.concatenate([rgb, np.ones((h, w, 1), np.float32)], 2).ravel()
    return img


def resize(px, size):
    """Riduzione a media di blocchi (px quadrata, lato multiplo di size)."""
    k = px.shape[0] // size
    return px.reshape(size, k, size, k, px.shape[2]).mean((1, 3))


def finish(a, fitted, prox, rgb):
    """Materiali con la texture, occhi uniti al corpo da gioco, export diviso."""
    game_src = bpy.data.objects["%s_%s_game" % (a.prefix, a.body)]
    game = game_src.copy()
    game.data = game_src.data.copy()
    name = "%s_%s_%sgame" % (a.prefix, a.out, "skin_" if a.out == a.body else "")   # accanto al corpo senza pelle
    if name in bpy.data.objects:
        bpy.data.objects.remove(bpy.data.objects[name])
    game.name = game.data.name = name
    bpy.context.scene.collection.objects.link(game)
    tex = save_png(rgb, "%s_%s_skin" % (a.prefix, a.out))
    surface = surface_images(a) if a.maps else None
    for name in ("char_skin", "char_underwear"):  # le mutande restano un materiale solo per split_body (bacino)
        mat = bpy.data.materials.new(name + "_" + a.out)
        mat.use_nodes = True
        nt = mat.node_tree
        bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
        node = nt.nodes.new("ShaderNodeTexImage")
        node.image = tex
        nt.links.new(node.outputs["Color"], bsdf.inputs["Base Color"])
        bsdf.inputs["Roughness"].default_value = 0.7
        if surface:
            normal, orm, nmap, sep = (nt.nodes.new("ShaderNode" + k) for k in ("TexImage", "TexImage", "NormalMap", "SeparateColor"))
            normal.image, orm.image = surface
            nt.links.new(normal.outputs["Color"], nmap.inputs["Color"])
            nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])
            nt.links.new(orm.outputs["Color"], sep.inputs["Color"])
            nt.links.new(sep.outputs["Green"], bsdf.inputs["Roughness"])
            nt.links.new(sep.outputs["Blue"], bsdf.inputs["Metallic"])
        i = next(i for i, m in enumerate(game.data.materials) if m.name.startswith(name))
        game.data.materials[i] = mat
    # occhi: tutto il peso su B-head, UV col nome del corpo, materiale con l'iride scelta
    eyes = prox["eyes"][0]
    eyes.vertex_groups.clear()
    g = eyes.vertex_groups.new(name="B-head")
    g.add(range(len(eyes.data.vertices)), 1.0, "REPLACE")
    if eyes.data.uv_layers:
        eyes.data.uv_layers[0].name = game.data.uv_layers[0].name
    mat = bpy.data.materials.new("char_eyes_" + a.out)
    mat.use_nodes = True
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    node = mat.node_tree.nodes.new("ShaderNodeTexImage")
    iris = load_rgba(os.path.join(MH, "eyes", "materials", a.eyes + "_eye.png"))[:, :, :3]
    lum = iris @ np.array([0.299, 0.587, 0.114], np.float32)
    iris = lum[..., None] + (iris - lum[..., None]) * 0.45  # colori smorzati: il saturo è per i materiali speciali
    # sguardo meno vitreo: sclera non bianca, iride più scura e spenta
    lum = iris @ np.array([0.299, 0.587, 0.114], np.float32)
    iris = paint_gaze((lum[..., None] + (iris - lum[..., None]) * 0.4) * np.array([0.72, 0.70, 0.68], np.float32))
    node.image = save_png(iris, "char_eyes_%s" % a.out)
    mat.node_tree.links.new(node.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.25
    eyes.data.materials.clear()
    eyes.data.materials.append(mat)
    for p in eyes.data.polygons:
        p.use_smooth = True
    bpy.ops.object.select_all(action="DESELECT")
    eyes.select_set(True)
    game.select_set(True)
    bpy.context.view_layer.objects.active = game
    bpy.ops.object.join()
    for key in ("brow", "lash"):
        bpy.data.objects.remove(prox[key][0])
    print("SKIN %s: %d triangoli con gli occhi" % (game.name, sum(len(p.vertices) - 2 for p in game.data.polygons)))
    tex.filepath_raw = os.path.join(CHAR, "%s_%s_skin.png" % (a.prefix, a.out))
    tex.file_format = "PNG"
    tex.save()
    out = os.path.join(OUT, "%s_model_%s.glb" % (a.prefix, a.out))
    split_body = {"__name__": "split_body"}
    exec(open(os.path.join(PROJECT, "tools", "blender", "split_body.py"), encoding="utf-8").read(), split_body)
    split_body["export_split"](game, out)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(CHAR, "%s_%s.blend" % (a.prefix, a.out)), copy=True)
    print("BODY %s → %s" % (a.out, out))


def main():
    a = parse()
    prox, fitted = proxies(a)
    if a.fit_only:
        bpy.ops.wm.save_as_mainfile(filepath=a.fit_only, copy=True)
        print("SKIN fit →", a.fit_only)
        return
    game = bpy.data.objects["%s_%s_game" % (a.prefix, a.body)]
    rgb = skin_texture(a, fitted, game, prox)
    if a.texture_only:
        img = save_png(rgb, "pelle")
        img.filepath_raw, img.file_format = a.texture_only, "PNG"
        img.save()
        return
    finish(a, fitted, prox, rgb)


main()
