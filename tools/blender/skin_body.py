"""Pelle del corpo da gioco: skin MakeHuman (CC0) ritoccata, sopracciglia, ciglia e mutande dipinte nella texture, occhi
come mesh sulla testa (docs/character.md → "Pelle, occhi"). Asset MakeHuman in art/blender/mpfb_assets/data/
(pacchetto makehuman_system_assets_cc0.zip, fuori da git).

    blender.exe --background art/blender/characters/char_body_base_male_v07.blend --python tools/blender/skin_body.py --
        <versione corpo> <versione uscita> [--skin middleage_caucasian_male] [--eyes bluegreen] [--tex 1024]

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

PROJECT = r"Z:\Zzino\Projects\My Projects\frostborn-like"
MH = os.path.join(PROJECT, "art", "blender", "mpfb_assets", "data")
CHAR = os.path.join(PROJECT, "art", "blender", "characters")
OUT = os.path.join(PROJECT, "assets", "characters", "human", "body")
BROW = "eyebrows/eyebrow001/eyebrow001.mhclo"
LASH = "eyelashes/eyelashes01/eyelashes01.mhclo"
EYES = "eyes/low-poly/low-poly.mhclo"
UNDERWEAR = (0.55, 0.5, 0.42)   # sRGB, come il vecchio materiale char_underwear
STUBBLE = (0.5, 0.75)   # forza di attaccatura e barba corta sulla pelle
BROW_COLOR = (0.16, 0.11, 0.08)  # sRGB, bruno scuro (sopracciglia e ciglia)


def parse():
    p = argparse.ArgumentParser()
    p.add_argument("body")
    p.add_argument("out")
    p.add_argument("--skin", default="middleage_caucasian_male")
    p.add_argument("--eyes", default="bluegreen")
    p.add_argument("--tex", type=int, default=1024)
    p.add_argument("--stubble", help="skin_stubble.npy di bake_hair.py: barba corta e attaccatura dipinte sotto i gusci")
    p.add_argument("--fit-only", help="solo il passo 1, salvato in questo .blend per controllo")
    return p.parse_args(sys.argv[sys.argv.index("--") + 1:])


# --- 1. proxy MakeHuman sul corpo ---------------------------------------------------------------------------------

def grezzo(version):
    path = os.path.join(CHAR, "char_body_base_male_%s_mpfb_grezzo.blend" % version)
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
    fitted = bpy.data.objects["char_body_base_male_%s" % a.body]
    raw, local = grezzo(a.body)
    raw_world = [raw.matrix_world @ c for c in local]
    m = head_transform(raw_world, fitted, arm) @ raw.matrix_world
    out = {}
    for key, rel in (("eyes", EYES), ("brow", BROW), ("lash", LASH)):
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
    c = pad.cumsum(0).cumsum(1)
    c = np.pad(c, ((1, 0), (1, 0), (0, 0)))
    k = 2 * r + 1
    h, w = px.shape[:2]
    return (c[k:k + h, k:k + w] - c[:h, k:k + w] - c[k:k + h, :w] + c[:h, :w]) / (k * k)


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
    if k > 1:
        skin = resize(skin, size)
    elif skin.shape[0] != size:
        raise ValueError("skin più piccola della texture richiesta")
    # ritocco: pori fotografici ammorbiditi (metà sfocata), meno rosa e meno saturo, un filo più caldo
    skin = 0.55 * skin + 0.45 * box_blur(skin, 2)
    lum = skin @ np.array([0.299, 0.587, 0.114], np.float32)
    skin = lum[..., None] + (skin - lum[..., None]) * 0.80
    skin *= np.array([0.98, 0.985, 0.95], np.float32)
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
    cloth = np.array(UNDERWEAR, np.float32) * (1.0 + 0.4 * (lum[..., None] - lum.mean()))
    skin = skin * (1 - under) + cloth * under
    print("SKIN mutande: %.1f%% della texture" % (100 * (under > 0.5).mean()))

    # sopracciglia e ciglia: i proxy spianati sulla UV del corpo, col loro PNG (RGBA), tinti di bruno scuro
    for key in ("brow", "lash"):
        obj, refs = prox[key]
        flat = flatten_proxy(obj, refs, body_uv, fitted)
        png = glob.glob(os.path.join(MH, os.path.dirname(BROW if key == "brow" else LASH), "*.png"))[0]
        image = bpy.data.images.load(png)
        flat.data.materials.clear()
        flat.data.materials.append(emit_material("uv_" + key, image=image))
        px = render_uv([flat], size)
        bpy.data.objects.remove(flat)
        alpha = px[:, :, 3:4]
        if key == "brow":  # il PNG di MakeHuman è sottile: più folte, da vichingo (dilatazione di 3 px a 2× poi media)
            grow = alpha.copy()
            for dy in range(-3, 4):
                for dx in range(-3, 4):
                    if dx * dx + dy * dy <= 9:
                        grow = np.maximum(grow, np.roll(np.roll(alpha, dy, 0), dx, 1))
            alpha = box_blur(grow, 1) * 0.9
        else:
            alpha = alpha * 0.6
        hair = np.array(BROW_COLOR, np.float32) * (0.6 + 0.8 * px[:, :, :3].mean(2, keepdims=True))
        skin = skin * (1 - alpha) + hair * alpha
        print("SKIN %s dipinte: %d pixel" % (key, int((alpha > 0.3).sum())))
    if a.stubble:
        skin = paint_stubble(a, fitted, body_uv, skin, size)
    return np.clip(resize(skin, a.tex), 0.0, 1.0)


def paint_stubble(a, fitted, body_uv, skin, size):
    """Barba corta e attaccatura: la maschera per vertice di bake_hair (campo capelli/barba allargato) disegnata sulle
    UV, puntinata, scurisce la pelle verso il colore dei peli. Sotto il bordo dei gusci il passaggio pelle → pelo
    resta morbido invece che netto."""
    masks = np.load(a.stubble)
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
        alpha = np.clip((m - 0.06) / 0.34, 0.0, 1.0)[..., None]
        alpha = box_blur(alpha, 2) * strength * (0.55 + 0.45 * dots)
        skin = skin * (1 - alpha) + np.array(BROW_COLOR, np.float32) * alpha
        print("SKIN %s dipinta: %d pixel" % (key, int((alpha > 0.1).sum())))
    return skin


def save_png(rgb, name):
    h, w = rgb.shape[:2]
    img = bpy.data.images.new(name, w, h, alpha=False)
    img.pixels[:] = np.concatenate([rgb, np.ones((h, w, 1), np.float32)], 2).ravel()
    return img


def resize(px, size):
    """Riduzione a media di blocchi (px quadrata, lato multiplo di size)."""
    k = px.shape[0] // size
    return px.reshape(size, k, size, k, px.shape[2]).mean((1, 3))


def finish(a, fitted, prox, rgb):
    """Materiali con la texture, occhi uniti al corpo da gioco, export diviso."""
    game_src = bpy.data.objects["char_body_base_male_%s_game" % a.body]
    game = game_src.copy()
    game.data = game_src.data.copy()
    game.name = game.data.name = "char_body_base_male_%s_game" % a.out
    bpy.context.scene.collection.objects.link(game)
    tex = save_png(rgb, "char_body_base_male_%s_skin" % a.out)
    for name in ("char_skin", "char_underwear"):  # le mutande restano un materiale solo per split_body (bacino)
        mat = bpy.data.materials.new(name + "_" + a.out)
        mat.use_nodes = True
        nt = mat.node_tree
        bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
        node = nt.nodes.new("ShaderNodeTexImage")
        node.image = tex
        nt.links.new(node.outputs["Color"], bsdf.inputs["Base Color"])
        bsdf.inputs["Roughness"].default_value = 0.7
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
    tex.filepath_raw = os.path.join(CHAR, "char_body_base_male_%s_skin.png" % a.out)
    tex.file_format = "PNG"
    tex.save()
    out = os.path.join(OUT, "char_body_base_male_model_%s.glb" % a.out)
    split_body = {"__name__": "split_body"}
    exec(open(os.path.join(PROJECT, "tools", "blender", "split_body.py"), encoding="utf-8").read(), split_body)
    split_body["export_split"](game, out)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(CHAR, "char_body_base_male_%s.blend" % a.out), copy=True)
    print("BODY %s → %s" % (a.out, out))


def main():
    a = parse()
    prox, fitted = proxies(a)
    if a.fit_only:
        bpy.ops.wm.save_as_mainfile(filepath=a.fit_only, copy=True)
        print("SKIN fit →", a.fit_only)
        return
    game = bpy.data.objects["char_body_base_male_%s_game" % a.body]
    rgb = skin_texture(a, fitted, game, prox)
    finish(a, fitted, prox, rgb)


main()
