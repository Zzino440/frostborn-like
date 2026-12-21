"""Materiali del kit dei muri come in Godot, per l'icona (render_icon.py --prop --kit).

I glb del kit (assets/environment/buildings/wall/) hanno solo UV e vertex color: in Godot i materiali sono .tres
esterni agganciati per nome (wood_log → build_wood_log.tres…). Qui si rifà lo stesso materiale in Blender:
albedo × albedo_color × vertex color, normal e roughness.
"""
import os
import re

import bpy



def read_tres(WALL, name):
    path = os.path.join(WALL, f"build_{name}.tres")
    text = open(path, encoding="utf-8").read()
    res = dict(re.findall(r'path="res://assets/environment/buildings/wall/([^"]+)" id="(\w+)"', text))
    ids = {v: os.path.join(WALL, k) for k, v in res.items()}
    out = {}
    for key in ("albedo_texture", "roughness_texture", "normal_texture"):
        m = re.search(rf'^{key} = ExtResource\("(\w+)"\)', text, re.M)
        if m:
            out[key] = ids[m.group(1)]
    m = re.search(r"albedo_color = Color\(([^)]+)\)", text)
    out["color"] = [float(x) for x in m.group(1).split(",")] if m else [1, 1, 1, 1]
    m = re.search(r"^metallic = ([\d.]+)", text, re.M)
    out["metallic"] = float(m.group(1)) if m else 0.0
    m = re.search(r"^roughness = ([\d.]+)", text, re.M)
    out["roughness"] = float(m.group(1)) if m else 1.0
    return out


def image(path, data):
    img = bpy.data.images.load(path, check_existing=True)
    if data:
        img.colorspace_settings.name = "Non-Color"
    img.pack()
    return img


def apply(src):
    WALL = os.path.dirname(os.path.abspath(src))
    for mat in bpy.data.materials:
        base = mat.name.split(".")[0]
        if not os.path.exists(os.path.join(WALL, f"build_{base}.tres")):
            print("SKIP", mat.name)
            continue
        t = read_tres(WALL, base)
        mat.use_nodes = True
        nt = mat.node_tree
        nt.nodes.clear()
        out = nt.nodes.new("ShaderNodeOutputMaterial")
        bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
        nt.links.new(bsdf.outputs[0], out.inputs[0])
        bsdf.inputs["Metallic"].default_value = t["metallic"]
        bsdf.inputs["Roughness"].default_value = t["roughness"]
        tint = nt.nodes.new("ShaderNodeMix")
        tint.data_type = "RGBA"
        tint.blend_type = "MULTIPLY"
        tint.inputs[0].default_value = 1.0
        tint.inputs[7].default_value = t["color"]
        vc = nt.nodes.new("ShaderNodeVertexColor")
        vmul = nt.nodes.new("ShaderNodeMix")
        vmul.data_type = "RGBA"
        vmul.blend_type = "MULTIPLY"
        vmul.inputs[0].default_value = 1.0
        if "albedo_texture" in t:
            tex = nt.nodes.new("ShaderNodeTexImage")
            tex.image = image(t["albedo_texture"], False)
            nt.links.new(tex.outputs[0], tint.inputs[6])
        else:
            tint.inputs[6].default_value = (1, 1, 1, 1)
        nt.links.new(tint.outputs[2], vmul.inputs[6])
        nt.links.new(vc.outputs[0], vmul.inputs[7])
        nt.links.new(vmul.outputs[2], bsdf.inputs["Base Color"])
        if "roughness_texture" in t:
            r = nt.nodes.new("ShaderNodeTexImage")
            r.image = image(t["roughness_texture"], True)
            nt.links.new(r.outputs[0], bsdf.inputs["Roughness"])
        if "normal_texture" in t:
            n = nt.nodes.new("ShaderNodeTexImage")
            n.image = image(t["normal_texture"], True)
            nm = nt.nodes.new("ShaderNodeNormalMap")
            nt.links.new(n.outputs[0], nm.inputs["Color"])
            nt.links.new(nm.outputs[0], bsdf.inputs["Normal"])
        print("MAT", mat.name, os.path.basename(t.get("albedo_texture", "-")))
