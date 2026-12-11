"""Passata finale sui colori di un outfit intero: tinte comuni + ombre di contatto + sporcizia in basso.

I capi sono cotti uno alla volta da `bake_wear.py` e sembrano appoggiati l'uno sull'altro, con tinte che non si
parlano (docs/character.md → Piano → "Outfit: rifinitura"). Qui, partendo dalle versioni alte già cotte (mai
sovrascritte):
1. tutti i capi sul corpo insieme, si cuoce per ognuno l'occlusione (AO, distanza corta) due volte: col capo e la pelle
   scoperta soli (`aoself`) e con anche gli altri capi (`ao`); il rapporto è l'ombra che arriva dagli altri capi,
   tenuta leggera (`CROSS_FLOOR`). Più la quota di ogni texel;
2. la texture colore si ricolora per materiale (stoffa e cuoio separati da maschere): ogni materiale va sulla tinta
   comune dell'outfit (`PALETTES`), conservando la variazione dei pixel;
3. sporcizia che cresce verso terra nel colore; l'AO (sfocata, con un minimo: i capi si indossano anche da soli) va
   nel canale R di una texture ORM (G = ruvidità), che Godot applica solo alla luce ambiente (ao_light_affect 0): in
   pieno sole le ombre di contatto non sembrano dipinte, all'ombra e di notte si vedono di più. `--ao-in color` la
   moltiplica invece nel colore (provato e scartato: di giorno uguale, al buio sbagliato);
4. per ogni capo: `<out>/wear_<capo>_<outfit>_male_model_<ver>_hires.glb` (stessa mesh, UV, normali e pesi, solo il
   colore cambia) e `<out>/wear_<capo>_<outfit>_color.png`.

    blender.exe --background art/blender/characters/char_body_base_male_v07.blend --python tools/blender/shade_outfit.py --
        <cartella delle _v01_hires.glb> <cartella di uscita> [--outfit base] [--ver v02] [--compose-only]
--compose-only riusa AO e quote della volta prima (`<out>/_work/`): per ritoccare tinte e intensità in pochi secondi.
"""
import argparse
import os
import sys

import bpy
import numpy as np

PROJECT = r"Z:\Zzino\Projects\My Projects\frostborn-like"
ITEMS = ("tunic", "trousers", "boots", "gloves", "cap")
HIDES = {"tunic": {"torso", "upperarm"}, "trousers": {"pelvis", "thigh", "shin"}, "boots": {"feet"}}

# tinte di albedo sRGB (tono in gradi, saturazione, valore) per materiale; il materiale di ogni pixel lo decide `masks`
PALETTES = {
    "base": {
        "wool": (82, 0.22, 0.30),    # tunica, lana verde
        "linen": (36, 0.22, 0.52),   # braghe, lana grezza beige
        "felt": (32, 0.14, 0.38),    # cuffia, feltro
        "leather": (20, 0.52, 0.34),  # cintura, stivali, fasce, fascia della cuffia: un solo bruno
    },
}
AO_DIST = 0.05      # m: in T le gambe sono vicine, più lungo scurisce tutto l'interno coscia
AO_FLOOR = 0.55     # ombra più scura del capo su sé stesso (pieghe, interno coscia, sotto le braccia)
CROSS_FLOOR = 0.80  # ombra più scura che arriva dagli altri capi: i capi si indossano anche da soli o con altri
                    # outfit, e lì l'ombra di un capo assente resta (braghe da sole: cima e fondo più scuri)
AO_BLUR = 3         # passate di sfocatura (il gioco usa 512)
AO_GAMMA = 1.5      # contrasto: a 1 l'ombra sotto orli e polsini non si vedeva dalla camera di gioco
DIRT = {"boots": 0.30, "trousers": 0.18, "tunic": 0.08}   # sporcizia a terra, cala fino a DIRT_TOP
DIRT_TOP = 0.55     # m
DIRT_COLOR = (0.20, 0.15, 0.11)  # sRGB, terra
ROUGH = {"wool": 0.95, "linen": 0.90, "felt": 0.95, "leather": 0.62}  # ruvidità (canale G della ORM) per materiale
ROUGH_OTHER = 0.80  # pixel senza materiale (fibbia, suola, lacci)
LEATHER_WORN = 0.12  # il cuoio più chiaro della mediana (consumato, bordi) è fino a tanto più lucido


def parse():
    p = argparse.ArgumentParser()
    p.add_argument("src")
    p.add_argument("out")
    p.add_argument("--outfit", default="base")
    p.add_argument("--ver", default="v02")
    p.add_argument("--src-ver", default="v01")
    p.add_argument("--samples", type=int, default=64)
    p.add_argument("--compose-only", action="store_true")
    p.add_argument("--rough-only", action="store_true", help="solo la ruvidità (G della ORM) delle <src-ver>_hires")
    p.add_argument("--mask-ver", default="v01", help="con --rough-only: hires col colore prima del ricolore")
    p.add_argument("--work", help="cartella di AO e quote (default <out>/_work)")
    p.add_argument("--ao-in", default="orm", choices=("color", "orm"),
                   help="orm (scelto 2026-12-11): AO non nel colore ma nel canale R di una texture ORM (glTF occlusion; in Godot scurisce "
                        "solo la luce ambiente, ao_light_affect 0), ruvidità in G")
    return p.parse_args(sys.argv[sys.argv.index("--") + 1:])


def _load(name):
    ns = {"__name__": name}
    exec(open(os.path.join(PROJECT, "tools", "blender", name + ".py"), encoding="utf-8").read(), ns)
    return ns


def _glb(a, item, ver):
    return os.path.join(a.src if ver == a.src_ver else a.out,
                        "wear_%s_%s_male_model_%s_hires.glb" % (item, a.outfit, ver))


def _import(path):
    """Mesh del capo (senza scheletro, in posa di riposo) e la sua immagine del colore."""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    new = [o for o in bpy.data.objects if o not in before]
    mesh = next(o for o in new if o.type == "MESH" and o.name.startswith("wear_"))
    mw = mesh.matrix_world.copy()
    mesh.parent = None
    mesh.matrix_world = mw
    mesh.modifiers.clear()
    for o in new:
        if o is not mesh:
            bpy.data.objects.remove(o)
    bsdf = next(n for n in mesh.data.materials[0].node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    return mesh, bsdf.inputs["Base Color"].links[0].from_node.image


def _pixels(img):
    return np.array(img.pixels[:], dtype=np.float32).reshape(img.size[1], img.size[0], 4)


def _bake_emit(obj, img, setup):
    """Cuoce sull'immagine `img` l'emissione di un materiale temporaneo costruito da `setup(nodes, links) -> socket`."""
    mat = bpy.data.materials.new("_bake")
    mat.use_nodes = True
    nt = mat.node_tree
    for n in list(nt.nodes):
        nt.nodes.remove(n)
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    emit = nt.nodes.new("ShaderNodeEmission")
    nt.links.new(setup(nt.nodes, nt.links), emit.inputs["Color"])
    nt.links.new(emit.outputs["Emission"], out.inputs["Surface"])
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = img
    nt.nodes.active = tex
    old = list(obj.data.materials)
    obj.data.materials.clear()
    obj.data.materials.append(mat)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.bake(type="EMIT")
    obj.data.materials.clear()
    for m in old:
        obj.data.materials.append(m)
    bpy.data.materials.remove(mat)


def bake_maps(a, work):
    """AO e quota di ogni capo, con tutti i capi e la pelle scoperta presenti nella scena."""
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = a.samples
    scene.render.bake.margin = 8
    scene.render.bake.use_selected_to_active = False
    body = bpy.data.objects[_load("fit_wear")["BODY"]]
    regions = _load("split_body")["face_regions"](body)
    hidden = set().union(*HIDES.values())
    skin = bpy.data.objects.new("_skin", body.data.copy())
    bpy.context.scene.collection.objects.link(skin)
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(skin.data)
    bm.faces.ensure_lookup_table()
    bmesh.ops.delete(bm, geom=[bm.faces[i] for i, r in enumerate(regions) if r in hidden], context="FACES")
    bm.to_mesh(skin.data)
    bm.free()
    skin.matrix_world = body.matrix_world
    for o in bpy.context.scene.objects:  # nella scena del corpo restano solo la pelle scoperta e i capi
        if o is not skin and o.type == "MESH":
            o.hide_render = True
    meshes = {}
    for item in ITEMS:
        meshes[item], _ = _import(_glb(a, item, a.src_ver))
    for o in (skin, *meshes.values()):
        o.hide_render = False
    print("SHADE scena:", [(o.name, [round(c, 3) for c in o.matrix_world.translation]) for o in (skin, *meshes.values())])
    for item, obj in meshes.items():
        img_src = _import_image_size(obj)
        for kind in ("ao", "aoself", "z"):
            for other in meshes.values():  # aoself: gli altri capi non fanno ombra
                other.hide_render = kind == "aoself" and other is not obj
            img = bpy.data.images.new("_%s_%s" % (item, kind), *img_src, float_buffer=True)
            img.colorspace_settings.name = "Non-Color"
            if kind in ("ao", "aoself"):
                def setup(nodes, links):
                    ao = nodes.new("ShaderNodeAmbientOcclusion")
                    ao.inputs["Distance"].default_value = AO_DIST
                    ao.samples = 16
                    return ao.outputs["AO"]
            else:
                def setup(nodes, links):
                    geo = nodes.new("ShaderNodeNewGeometry")
                    sep = nodes.new("ShaderNodeSeparateXYZ")
                    links.new(geo.outputs["Position"], sep.inputs["Vector"])
                    return sep.outputs["Z"]
            _bake_emit(obj, img, setup)
            np.save(os.path.join(work, "%s_%s.npy" % (item, kind)), _pixels(img)[:, :, 0])
            print("SHADE", item, kind, "cotto")


def _import_image_size(obj):
    bsdf = next(n for n in obj.data.materials[0].node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    return tuple(bsdf.inputs["Base Color"].links[0].from_node.image.size)


def rgb_to_hsv(c):
    mx, mn = c.max(-1), c.min(-1)
    d = mx - mn
    r, g, b = c[..., 0], c[..., 1], c[..., 2]
    safe = np.where(d > 1e-6, d, 1.0)
    h = np.where(mx == r, ((g - b) / safe) % 6, np.where(mx == g, (b - r) / safe + 2, (r - g) / safe + 4)) / 6
    h = np.where(d > 1e-6, h, 0.0)
    s = np.where(mx > 1e-6, d / np.where(mx > 1e-6, mx, 1.0), 0.0)
    return np.stack([h, s, mx], -1)


def hsv_to_rgb(hsv):
    h, s, v = hsv[..., 0] * 6, hsv[..., 1], hsv[..., 2]
    i = np.floor(h).astype(int) % 6
    f = h - np.floor(h)
    p, q, t = v * (1 - s), v * (1 - s * f), v * (1 - s * (1 - f))
    table = [(v, t, p), (q, v, p), (p, v, t), (p, q, v), (t, p, v), (v, p, q)]
    out = np.zeros(h.shape + (3,), np.float32)
    for k, (r, g, b) in enumerate(table):
        m = i == k
        out[m] = np.stack([r[m], g[m], b[m]], -1)
    return out


def masks(item, rgb, hsv):
    """Materiale di ogni pixel (sRGB): {nome: maschera}; i pixel senza materiale (fibbia, suola, lacci) restano come sono."""
    used = rgb.sum(-1) > 0.05
    s, v = hsv[..., 1], hsv[..., 2]
    if item == "tunic":
        green = (rgb[..., 1] >= rgb[..., 0]) & (rgb[..., 1] >= rgb[..., 2])
        return {"wool": used & green, "leather": used & ~green & (s > 0.3)}
    if item == "trousers":
        return {"linen": used}
    if item == "boots":
        return {"leather": used & (s > 0.3) & (v > 0.15)}
    if item == "gloves":
        return {"leather": used & (s > 0.25)}
    return {"felt": used & (s <= 0.35), "leather": used & (s > 0.35)}  # cuffia


def blur(x, passes):
    for _ in range(passes):
        x = (x + np.roll(x, 1, 0) + np.roll(x, -1, 0) + np.roll(x, 1, 1) + np.roll(x, -1, 1)) / 5
    return x


def recolor(item, rgb, palette):
    hsv = rgb_to_hsv(rgb)
    out = rgb.copy()
    report = []
    for name, m in masks(item, rgb, hsv).items():
        if m.sum() < 50:
            continue
        th, ts, tv = palette[name]
        h0 = np.median(hsv[m][:, 0])
        s0, v0 = np.median(hsv[m][:, 1]), np.median(hsv[m][:, 2])
        new = hsv.copy()
        new[..., 0] = (hsv[..., 0] + (th / 360 - h0)) % 1
        new[..., 1] = np.clip(hsv[..., 1] * ts / max(s0, 1e-3), 0, 1)
        new[..., 2] = np.clip(hsv[..., 2] * tv / max(v0, 1e-3), 0, 1)
        soft = blur(m.astype(np.float32), 1)[..., None]  # bordi del materiale morbidi
        out = out * (1 - soft) + hsv_to_rgb(new) * soft
        report.append("%s %.0f%% h%.0f→%d s%.2f→%.2f v%.2f→%.2f" % (name, 100 * m.mean() / max((rgb.sum(-1) > 0.05).mean(), 1e-6),
                                                             h0 * 360, th, s0, ts, v0, tv))
    print("SHADE", item, "tinte:", "; ".join(report))
    return out


def roughness(item, rgb):
    """Ruvidità per pixel dal colore cotto da bake_wear (prima del ricolore: le maschere sono tarate lì)."""
    hsv = rgb_to_hsv(rgb)
    out = np.full(rgb.shape[:2], ROUGH_OTHER, np.float32)
    report = []
    for name, m in masks(item, rgb, hsv).items():
        out[m] = ROUGH[name]
        if name == "leather" and m.sum() >= 50:
            v0 = np.median(hsv[m][:, 2])
            worn = np.clip((hsv[..., 2] - v0) / max(v0, 1e-3), 0, 1)
            out[m] -= LEATHER_WORN * worn[m]
        report.append("%s %.0f%%" % (name, 100 * m.mean() / max((rgb.sum(-1) > 0.05).mean(), 1e-6)))
    out = blur(out, 2)
    print("SHADE", item, "ruvidità:", "; ".join(report), "→ %.2f-%.2f" % (out.min(), out.max()))
    return out


def rough_only(a):
    """Riscrive solo il canale G (ruvidità) della ORM delle `<src-ver>_hires`; le maschere dal colore `--mask-ver`
    (stesse UV). Mesh, pesi, colore e occlusione non cambiano: vale anche per capi già portati su un altro corpo."""
    for item in ITEMS:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        _, img = _import(os.path.join(a.src, "wear_%s_%s_male_model_%s_hires.glb" % (item, a.outfit, a.mask_ver)))
        rough = roughness(item, _pixels(img)[..., :3])
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.ops.import_scene.gltf(filepath=_glb(a, item, a.src_ver))
        mesh = next(o for o in bpy.data.objects if o.type == "MESH" and o.name.startswith("wear_"))
        sep = next(n for n in mesh.data.materials[0].node_tree.nodes if n.type == "SEPARATE_COLOR")
        orm = sep.inputs["Color"].links[0].from_node.image
        px = _pixels(orm)
        assert px.shape[:2] == rough.shape, "ORM e colore di dimensioni diverse"
        px[..., 1] = rough
        orm.pixels[:] = px.ravel()
        orm.filepath_raw = os.path.join(a.out, "wear_%s_%s_orm.png" % (item, a.outfit))
        orm.file_format = "PNG"
        orm.save()
        # l'export userebbe ancora i byte impacchettati dal glb d'origine: immagine nuova dal file salvato
        new = bpy.data.images.load(orm.filepath_raw)
        new.colorspace_settings.name = "Non-Color"
        new.pack()
        orm.user_remap(new)
        for o in bpy.data.objects:
            o.select_set(o.type in ("MESH", "ARMATURE") and (o.type == "ARMATURE" or o.name.startswith("wear_")))
        bpy.ops.export_scene.gltf(filepath=_glb(a, item, a.ver), export_format="GLB", use_selection=True,
                                  export_animations=False, export_skins=True, export_yup=True)
        print("SHADE →", _glb(a, item, a.ver))


def compose(a, work):
    palette = PALETTES[a.outfit]
    for item in ITEMS:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        obj, img = _import(_glb(a, item, a.src_ver))
        px = _pixels(img)
        rgb = px[..., :3] ** (1 / 2.2) if img.is_float else px[..., :3]  # img.pixels è già sRGB per le 8 bit
        rough = roughness(item, rgb)
        rgb = recolor(item, rgb, palette)
        lin = rgb ** 2.2
        own = np.clip(blur(np.load(os.path.join(work, "%s_aoself.npy" % item)), AO_BLUR), 0, 1)
        cross = np.clip(blur(np.load(os.path.join(work, "%s_ao.npy" % item)), AO_BLUR) / np.maximum(own, 0.05), 0, 1)
        shade = (AO_FLOOR + (1 - AO_FLOOR) * own ** AO_GAMMA) * (CROSS_FLOOR + (1 - CROSS_FLOOR) * cross ** AO_GAMMA)
        if a.ao_in == "color":
            lin *= shade[..., None]
        ao = own * cross
        z = np.load(os.path.join(work, "%s_z.npy" % item))
        d = DIRT.get(item, 0.0) * np.clip(1 - z / DIRT_TOP, 0, 1) ** 1.5
        lin = lin * (1 - d[..., None]) + np.array(DIRT_COLOR, np.float32) ** 2.2 * d[..., None]
        px[..., :3] = np.clip(lin, 0, 1) ** (1 / 2.2)
        img.pixels[:] = px.ravel()
        img.filepath_raw = os.path.join(a.out, "wear_%s_%s_color.png" % (item, a.outfit))
        img.file_format = "PNG"
        img.save()
        img.pack()
        print("SHADE", item, "AO media %.2f, minima %.2f" % (ao[rgb.sum(-1) > 0.05].mean(), ao[rgb.sum(-1) > 0.05].min()))
        # export: si rifà dal glb originale (scheletro e pesi intatti), cambia solo l'immagine
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.ops.import_scene.gltf(filepath=_glb(a, item, a.src_ver))
        mesh = next(o for o in bpy.data.objects if o.type == "MESH" and o.name.startswith("wear_"))
        bsdf = next(n for n in mesh.data.materials[0].node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        tex = bsdf.inputs["Base Color"].links[0].from_node
        new = bpy.data.images.load(os.path.join(a.out, "wear_%s_%s_color.png" % (item, a.outfit)))
        # il nome nel glb viene dal file (wear_<capo>_<outfit>_color, come nei v01): Godot ne ricava la texture estratta
        tex.image = new
        new.pack()
        if a.ao_in == "orm":
            _orm(mesh.data.materials[0], bsdf, shade, rough, item, a)
        for o in bpy.data.objects:  # forme delle ossa (Cube/Icosphere) fuori dall'export, come nei glb originali
            o.select_set(o.type in ("MESH", "ARMATURE") and (o.type == "ARMATURE" or o.name.startswith("wear_")))
        bpy.ops.export_scene.gltf(filepath=_glb(a, item, a.ver), export_format="GLB", use_selection=True,
                                  export_animations=False, export_skins=True, export_yup=True)
        print("SHADE →", _glb(a, item, a.ver))


def _orm(mat, bsdf, shade, rough, item, a):
    """Texture ORM (R occlusione, G ruvidità, B metallo) collegata come la legge l'export glTF: R al gruppo
    "glTF Material Output" (Occlusion), G e B al BSDF. Godot la importa come AO con ao_light_affect 0."""
    h, w = shade.shape
    img = bpy.data.images.new("wear_%s_%s_orm" % (item, a.outfit), w, h)
    img.colorspace_settings.name = "Non-Color"
    px = np.ones((h, w, 4), np.float32)
    px[..., 0] = shade
    px[..., 1] = rough
    px[..., 2] = 0.0
    img.pixels[:] = px.ravel()
    img.filepath_raw = os.path.join(a.out, img.name + ".png")
    img.file_format = "PNG"
    img.save()
    img.pack()
    nt = mat.node_tree
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = img
    sep = nt.nodes.new("ShaderNodeSeparateColor")
    nt.links.new(tex.outputs["Color"], sep.inputs["Color"])
    nt.links.new(sep.outputs["Green"], bsdf.inputs["Roughness"])
    nt.links.new(sep.outputs["Blue"], bsdf.inputs["Metallic"])
    group = bpy.data.node_groups.get("glTF Material Output")
    if group is None:
        group = bpy.data.node_groups.new("glTF Material Output", "ShaderNodeTree")
        group.interface.new_socket("Occlusion", in_out="INPUT", socket_type="NodeSocketFloat")
    node = nt.nodes.new("ShaderNodeGroup")
    node.node_tree = group
    nt.links.new(sep.outputs["Red"], node.inputs["Occlusion"])


def main():
    a = parse()
    if a.rough_only:
        return rough_only(a)
    work = a.work or os.path.join(a.out, "_work")
    os.makedirs(work, exist_ok=True)
    if not a.compose_only:
        bake_maps(a, work)
    compose(a, work)


main()
