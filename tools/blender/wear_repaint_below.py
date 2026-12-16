"""Capo già colorato: sotto una quota (z sul corpo in riposo) colore, normal e ruvidità presi dal capo visto più su, bordo
sfumato e margini delle isole compresi. Per la parte coperta che Tripo ha dipinto col capo che la copre (braghe warden
v02: sotto il ginocchio motivo del gambale e anello grigio dello stivale; tripo_set_fix_covered non bastava).

  blender.exe --background --factory-startup --python tools/blender/wear_repaint_below.py -- <in.glb> <out.glb> \
      [--below 0.49] [--ref 0.55 0.85]
Le texture escono PNG (nel gioco non cambia: Godot le comprime).
"""
import bpy, sys, numpy as np
a = sys.argv[sys.argv.index("--") + 1:]; src, dst = a[:2]
ZL = float(a[a.index("--below") + 1]) if "--below" in a else 0.49
R0, R1 = (float(a[a.index("--ref") + 1]), float(a[a.index("--ref") + 2])) if "--ref" in a else (0.55, 0.85)
FE = 0.03  # sotto ZL tutto ridipinto, sfumato nei 3 cm sopra
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
M = max((o for o in bpy.data.objects if o.type == "MESH"), key=lambda o: len(o.data.vertices))
me = M.data; me.calc_loop_triangles(); uv = me.uv_layers.active.data
Z = np.array([(M.matrix_world @ v.co).z for v in me.vertices])
def by_link(kind):
    return next(n.image for m in me.materials for n in m.node_tree.nodes if n.type == "TEX_IMAGE"
                and any(l.to_node.type == kind for l in n.outputs[0].links))
col, nrm, orm = by_link("BSDF_PRINCIPLED"), by_link("NORMAL_MAP"), by_link("SEPARATE_COLOR")
W, H = col.size
wgt = np.full((H, W), -1.0, np.float32)  # peso del ridipinto per texel; -1 = fuori dalle isole
ref = np.zeros((H, W), bool)
def raster(t):
    p = np.array([uv[l].uv for l in t.loops]) * [W, H]; z = Z[list(t.vertices)]
    x0, y0 = np.floor(p.min(0)).astype(int); x1, y1 = np.ceil(p.max(0)).astype(int)
    xs, ys = np.meshgrid(np.arange(max(x0, 0), min(x1 + 1, W)), np.arange(max(y0, 0), min(y1 + 1, H)))
    q = np.stack([xs + .5, ys + .5], -1)
    a, b, c = p; den = (b[1]-c[1])*(a[0]-c[0]) + (c[0]-b[0])*(a[1]-c[1])
    if abs(den) < 1e-9: return
    l1 = ((b[1]-c[1])*(q[...,0]-c[0]) + (c[0]-b[0])*(q[...,1]-c[1])) / den
    l2 = ((c[1]-a[1])*(q[...,0]-c[0]) + (a[0]-c[0])*(q[...,1]-c[1])) / den
    l3 = 1 - l1 - l2; ins = (l1 >= -.02) & (l2 >= -.02) & (l3 >= -.02)
    zz = l1*z[0] + l2*z[1] + l3*z[2]
    w = np.clip((ZL + FE - zz) / FE, 0, 1)
    yy, xx = ys[ins], xs[ins]
    wgt[yy, xx] = np.maximum(wgt[yy, xx], w[ins])
    if R0 < z.mean() < R1: ref[yy, xx] = True
for t in me.loop_triangles: raster(t)
def px(i): a = np.empty(W*H*4, np.float32); i.pixels.foreach_get(a); return a.reshape(H, W, 4)
def put(i, a, fmt): i.pixels.foreach_set(a.ravel()); i.file_format = fmt; i.pack()
low = wgt > 0.5
for _ in range(8): low = low | np.roll(low, 1, 0) | np.roll(low, -1, 0) | np.roll(low, 1, 1) | np.roll(low, -1, 1)
wgt[(wgt < 0) & low] = 1.0  # anche il margine fuori dalle isole (isolette di un quadrato: bordo nero = griglia nel gioco)
w = np.clip(wgt, 0, 1)[..., None]
C = px(col); mc = np.median(C[ref][:, :3], 0)
# poca variazione: la luminosità larga delle braghe viste, non il motivo dello stivale
C[..., :3] = C[..., :3] * (1 - w) + mc * w; put(col, C, "JPEG")
Nn = px(nrm); Nn[..., :3] = Nn[..., :3] * (1 - w) + np.array([.5, .5, 1.]) * w; put(nrm, Nn, "PNG")
O = px(orm); mo = np.median(O[ref][:, :3], 0); O[..., :3] = O[..., :3] * (1 - w) + mo * w; put(orm, O, "JPEG")
print("REPAINT texel ridipinti %d, riferimento %d, colore %s, orm %s" % ((wgt > .5).sum(), ref.sum(), np.round(mc, 3), np.round(mo, 3)))
bpy.ops.export_scene.gltf(filepath=dst, export_format="GLB", export_image_format="AUTO")
