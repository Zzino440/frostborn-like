"""Volumi a distanza (SDF) per scolpire da script, senza crediti e senza Blender: ogni forma è una funzione che dice quanto un punto
dista dalla sua superficie. Dalla stessa funzione escono la mesh leggera (forma grossa) e le texture (forma fine: rilievo, ombre,
bordi consumati, colore). Assi di Blender, metri: +X la sinistra del personaggio, −Y davanti, +Z su. Uso: tools/sculpt/README.md.
"""
import numpy as np
from scipy.ndimage import map_coordinates

F = np.float32
_noise = np.random.default_rng(7).random((32, 32, 32)).astype(F)


def noise(p, size, seed=0):
    """Rumore morbido 0–1 con macchie grandi `size` metri."""
    q = (p / size + np.array([seed * 7.31, seed * 3.17, seed * 5.77], F)).T
    return map_coordinates(_noise, q % 32, order=1, mode="grid-wrap", prefilter=False)


def fbm(p, size, seed=0, octaves=4):
    out, amp, total = 0.0, 1.0, 0.0
    for i in range(octaves):
        out = out + amp * noise(p, size / 2 ** i, seed + i)
        total += amp
        amp *= 0.5
    return out / total


def cells(p, size, seed=0):
    """Distanza dalle due celle più vicine (Worley), in frazioni di `size`: f2 - f1 piccolo = crepa."""
    q = p / size + seed * 1.7
    base = np.floor(q)
    f1 = np.full(len(p), 9.0, F)
    f2 = f1.copy()
    for i in range(-1, 2):
        for j in range(-1, 2):
            for k in range(-1, 2):
                c = base + np.array([i, j, k], F)
                h = np.sin(c @ np.array([[127.1, 269.5, 113.5], [311.7, 183.3, 271.9], [74.7, 246.1, 124.6]], F).astype(np.float64)) * 43758.5453
                d = np.linalg.norm(c + (h - np.floor(h)) - q, axis=1).astype(F)
                closer = d < f1
                f2 = np.where(closer, f1, np.minimum(f2, d))
                f1 = np.where(closer, d, f1)
    return f1, f2


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def V(*a):
    return np.array(a, F)


def flip(p):
    return p * V(-1, 1, 1)


# --- forme ---------------------------------------------------------------------------------------------------------------------------

def ball(p, c, r):
    return np.linalg.norm(p - V(*c), axis=1) - r


def egg(p, c, r):
    """Ellissoide (distanza approssimata)."""
    q = (p - V(*c)) / V(*r)
    k0 = np.linalg.norm(q, axis=1)
    k1 = np.linalg.norm(q / V(*r), axis=1)
    return np.where(k1 > 1e-6, k0 * (k0 - 1.0) / np.maximum(k1, 1e-6), -min(r))


def limb(p, a, b, ra, rb):
    """Un osso con la carne: da `a` a `b`, raggio da `ra` a `rb`."""
    a, b = V(*a), V(*b)
    ab = b - a
    t = np.clip((p - a) @ ab / (ab @ ab), 0, 1)
    return np.linalg.norm(p - a - t[:, None] * ab, axis=1) - (ra + (rb - ra) * t)


def box(p, c, half, r=0.0, turn=None):
    q = p - V(*c)
    if turn is not None:
        q = q @ np.asarray(turn, F)
    q = np.abs(q) - (V(*half) - r)
    return np.linalg.norm(np.maximum(q, 0), axis=1) + np.minimum(q.max(axis=1), 0) - r


def ring(p, c, axis, big, thin):
    axis = V(*axis) / np.linalg.norm(axis)
    q = p - V(*c)
    h = q @ axis
    flat = np.linalg.norm(q - h[:, None] * axis, axis=1) - big
    return np.sqrt(flat * flat + h * h) - thin


def rod(p, a, b, r):
    """Cilindro coi capi piatti."""
    a, b = V(*a), V(*b)
    ab = b - a
    long = np.linalg.norm(ab)
    ab = ab / long
    h = (p - a) @ ab
    flat = np.linalg.norm(p - a - h[:, None] * ab, axis=1) - r
    cap = np.abs(h - long / 2) - long / 2
    return np.minimum(np.maximum(flat, cap), 0) + np.hypot(np.maximum(flat, 0), np.maximum(cap, 0))


def turn(axis, degrees):
    """Matrice di rotazione (colonne = assi della forma girata)."""
    x, y, z = np.array(axis, float) / np.linalg.norm(axis)
    c, s = np.cos(np.radians(degrees)), np.sin(np.radians(degrees))
    C = 1 - c
    return np.array([[c + x * x * C, x * y * C - z * s, x * z * C + y * s], [y * x * C + z * s, c + y * y * C, y * z * C - x * s], [z * x * C - y * s, z * y * C + x * s, c + z * z * C]])


def crystals(spots):
    """Cristalli di ghiaccio: prismi a sei facce da `a` a `b`, larghi `r` alla base. `spots` = [(a, b, r)]."""
    def f(p):
        out = np.full(len(p), 9.0, F)
        for a, b, r in spots:
            way = np.array(b) - np.array(a)
            way = way / np.linalg.norm(way)
            side = np.cross(way, (0, 0, 1.0))
            side = side / np.linalg.norm(side)
            up = np.cross(way, side)
            t = np.clip((p - V(*a)) @ V(*way) / np.linalg.norm(np.array(b) - np.array(a)), -.4, 1)
            u, v = (p - V(*a)) @ V(*side), (p - V(*a)) @ V(*up)
            r2 = r * (1 - np.clip(t, 0, 1) * .97)
            six = np.max(np.stack([np.abs(u * np.cos(k) + v * np.sin(k)) for k in (0, np.pi / 3, 2 * np.pi / 3)]), axis=0) - r2     # prisma a sei facce
            far = (p - V(*b)) @ V(*way)
            out = np.minimum(out, np.maximum(np.maximum(six * .9, far), -(p - V(*a)) @ V(*way) - .03))
        return out
    return f


def vines(lines, fine, thick=.017):
    """Radici che si assottigliano lungo ogni linea di `lines`. `fine()` = 1 per la forma da texture (il `D` della figura)."""
    def f(p):
        out = np.full(len(p), 9.0, F)
        wob = (np.stack([noise(p, .06, 3), noise(p, .06, 5), noise(p, .06, 8)], 1) - .5) * .03
        q = p + wob
        for line in lines:
            n = len(line) - 1
            for i in range(n):
                r0, r1 = thick * (1 - .6 * i / n), thick * (1 - .6 * (i + 1) / n)
                out = join(out, limb(q, line[i], line[i + 1], r0, r1), .006)
        return out - fine() * .003 * noise(p * V(1, 1, .5), .01, 4)
    return f


# --- insieme -------------------------------------------------------------------------------------------------------------------------

def join(a, b, k=0.0):
    """Unione; con `k` metri di raccordo."""
    if k <= 0:
        return np.minimum(a, b)
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b + (a - b) * h - k * h * (1 - h)


def cut(a, b, k=0.0):
    """`a` senza `b`."""
    return -join(-a, b, k)


def both(a, b, k=0.0):
    return -join(-a, -b, k)


def shell(d, thick):
    return np.abs(d) - thick * 0.5


def around(p, x=0.0, y=0.0):
    """Angolo attorno all'asse verticale: 0 davanti, + verso la sua sinistra, ±π dietro."""
    return np.arctan2(p[:, 0] - x, -(p[:, 1] - y))


def grid(f, low, high, step):
    """Valori di `f` su una griglia, a fette per non riempire la memoria."""
    low, high = np.array(low, float), np.array(high, float)
    n = np.ceil((high - low) / step).astype(int) + 1
    axes = [low[i] + np.arange(n[i]) * step for i in range(3)]
    out = np.empty(n, F)
    yz = np.stack(np.meshgrid(axes[1], axes[2], indexing="ij"), -1).reshape(-1, 2)
    slab = max(1, 400000 // len(yz))
    for i in range(0, n[0], slab):
        xs = axes[0][i:i + slab]
        p = np.empty((len(xs) * len(yz), 3), F)
        p[:, 0] = np.repeat(xs, len(yz))
        p[:, 1:] = np.tile(yz, (len(xs), 1))
        out[i:i + slab] = f(p).reshape(len(xs), n[1], n[2])
    return out, low


def solid(values, step):
    """Via i vuoti chiusi dentro (nessuno li vede) e le briciole staccate: sarebbero triangoli buttati."""
    from scipy.ndimage import label
    air, n = label(values > 0)
    if n > 1:
        size = np.bincount(air.ravel())
        size[0] = 0
        values = np.where((values > 0) & (air != size.argmax()), -step * .5, values)
    lump, n = label(values <= 0)
    if n > 1:
        size = np.bincount(lump.ravel()) * step ** 3
        values = np.where((values <= 0) & (size[lump] < 6e-6), step * .5, values)
    return values


def mesh(f, low, high, step, tris, unseen=None):
    """La superficie di `f` ridotta a circa `tris` triangoli. `unseen(punti, normali)` = le facce che nessuno vede (il rovescio di una stoffa)."""
    from skimage.measure import marching_cubes
    values, origin = grid(f, low, high, step)
    values = solid(values, step)
    v, t, _, _ = marching_cubes(values, 0.000137, spacing=(step,) * 3)
    v = (v + origin).astype(F)
    t = t[:, ::-1]
    if unseen is not None:
        n = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
        n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
        mid = v[t].mean(1).astype(F)
        if (n[:2000] * slope(f, mid[:2000])).sum() < 0:
            n = -n
        t = t[~unseen(mid, n.astype(F))]
    v, t = collapse(v, t, tris)
    a = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    t = t[np.linalg.norm(a, axis=1) > 1e-10]
    out = v[t].mean(1) - v.mean(0) if unseen is None else slope(f, v[t].mean(1).astype(F))
    if (np.einsum("ij,ij->i", a[np.linalg.norm(a, axis=1) > 1e-10], out)).sum() < 0:
        t = t[:, ::-1]
    return v.astype(F), t.astype(np.int32)


def collapse(v, t, tris):
    """Riduzione di Blender (Decimate, collasso degli spigoli). fast-simplification qui strappa le lamiere sottili e le dita."""
    import bpy                                                        # prima lui: bmesh sta dentro
    import bmesh
    me = bpy.data.meshes.new("m")
    me.from_pydata(v.tolist(), [], t.tolist())
    weld = bmesh.new()                                                # senza saldare i vertici doppi la riduzione chiude le mani a cono
    weld.from_mesh(me)
    bmesh.ops.remove_doubles(weld, verts=weld.verts, dist=2e-4)
    bmesh.ops.dissolve_degenerate(weld, edges=weld.edges, dist=1e-4)
    weld.to_mesh(me)
    ob = bpy.data.objects.new("m", me)
    bpy.context.scene.collection.objects.link(ob)
    mod = ob.modifiers.new("d", "DECIMATE")
    mod.ratio = min(1.0, tris / (len(weld.faces) or 1))
    mod.use_collapse_triangulate = True
    done = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).data
    done.calc_loop_triangles()
    a = np.empty(len(done.vertices) * 3, F)
    done.vertices.foreach_get("co", a)
    b = np.empty(len(done.loop_triangles) * 3, np.int32)
    done.loop_triangles.foreach_get("vertices", b)
    bpy.data.objects.remove(ob)
    return a.reshape(-1, 3), b.reshape(-1, 3)


def slope(f, p, e=0.0015):
    """Normale della superficie (gradiente a quattro punti)."""
    k = np.array([[1, -1, -1], [-1, -1, 1], [-1, 1, -1], [1, 1, 1]], F)
    g = sum(d * f(p + d * e)[:, None] for d in k)
    return g / np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-9)
