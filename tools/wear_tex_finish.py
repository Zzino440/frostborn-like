# Rifinitura della texture di un capo: occlusione nelle fessure, spigoli schiariti, un po' più di contrasto e saturazione,
# ruvidità e metallo di Tripo. Ingressi: le mappe di tripo_atlas_split.py --maps (stesse UV).
# uso: python -I tools/wear_tex_finish.py <cartella_mappe> <capo> <prefisso_uscita> [--albedo <png>] [--uniform K]
#   --uniform K: capo di un materiale solo (guanti raider: dorso ruggine e dita grigio chiaro di Tripo): tinta e luce verso
#   quelle medie del capo per K (0..1), il dettaglio (borchie, pieghe) resta
#   --clean: colore di Tripo intatto (niente occlusione, spigoli, contrasto), bordi delle isole rifatti, ruvidità ≥ 0,62
#   esce <prefisso>_color.jpg, _roughness.png, _metallic.png, _normal.png per ultratex_apply_color.py --orm … --normal …
import sys, shutil, numpy as np
from PIL import Image
d, part, out = sys.argv[1:4]
alb_path = sys.argv[sys.argv.index('--albedo') + 1] if '--albedo' in sys.argv else f'{d}/{part}_albedo.png'
def load(p): return np.array(Image.open(p).convert('RGB')).astype(np.float32) / 255
alb, nrm, rm, ao = load(alb_path), load(f'{d}/{part}_normal.png'), load(f'{d}/{part}_rm.png'), load(f'{d}/{part}_ao.png')[..., 0]
def blur(a, n):                                                # n passate di media a croce (Pillow non sfoca le immagini float)
    for _ in range(n): a = (a + np.roll(a, 1, 0) + np.roll(a, -1, 0) + np.roll(a, 1, 1) + np.roll(a, -1, 1)) / 5
    return a
# curvatura dalla normal map: divergenza della normale (spigolo convesso > 0, fessura < 0), solo dentro le isole
nx, ny = blur(nrm[..., 0] * 2 - 1, 2), blur(nrm[..., 1] * 2 - 1, 2)
fg = alb.sum(2) > 0.02
inner = fg & np.roll(fg, 2, 0) & np.roll(fg, -2, 0) & np.roll(fg, 2, 1) & np.roll(fg, -2, 1)
curv = (np.gradient(nx, axis=1) - np.gradient(ny, axis=0)) * inner   # righe dell'immagine dall'alto: v cresce verso l'alto
curv = np.clip(curv / (np.percentile(np.abs(curv[inner]), 97) + 1e-6), -1, 1)
edge, cav = np.clip(curv, 0, 1), np.clip(-curv, 0, 1)
col = alb.copy()
if '--uniform' in sys.argv:
    k = float(sys.argv[sys.argv.index('--uniform') + 1])
    w3 = np.array([0.3, 0.59, 0.11], np.float32)
    lum0 = col @ w3; med = np.median(col[fg], axis=0); mlum = med @ w3
    chroma = col - lum0[..., None]
    chroma = chroma * (1 - k) + (med - mlum) * k
    lum1 = mlum + (lum0 - mlum) * (1 - 0.5 * k)
    col = np.clip(lum1[..., None] + chroma, 0, 1)
col *= (0.30 + 0.70 * ao)[..., None]                           # occlusione: pieghe, sotto colletto, cintura, tra i capi
col *= (1 - 0.30 * cav)[..., None]                             # fessure più scure
col += (1 - col) * (0.14 * edge)[..., None]                    # spigoli schiariti (stile dipinto)
lum = col @ np.array([0.3, 0.59, 0.11], np.float32)
col = lum[..., None] + (col - lum[..., None]) * 1.15           # saturazione +15%
lo, hi = np.percentile(lum[fg], [2, 99])                       # contrasto: allarga i toni del capo
col = np.clip((col - lo) / (hi - lo) * (0.48 - 0.02) + 0.02, 0, 1) ** 0.95
metal = np.clip((rm[..., 2] - 0.30) / 0.25, 0, 1)              # metallo di Tripo solo dov'è molto deciso
lum = col @ np.array([0.3, 0.59, 0.11], np.float32)
iron = np.clip(lum * 2.2, 0.35, 0.65)[..., None] * np.array([0.92, 0.93, 0.95], np.float32)
col = col * (1 - metal[..., None]) + iron * metal[..., None]   # il ferro scuro come metallo sparisce: più chiaro e neutro
rough = np.clip(np.maximum(rm[..., 1], 0.62) + 0.10 * cav + 0.08 * (1 - ao), 0.05, 1)  # stoffa e cuoio opachi (Tripo li dà lucidi)
rough = rough * (1 - metal) + np.minimum(rough, 0.38) * metal
if '--clean' in sys.argv:  # outfit pulito (runekeeper): il colore di Tripo resta com'è, la rifinitura lo sporcava
    def sh(m): return [np.roll(m, 1, 0), np.roll(m, -1, 0), np.roll(m, 1, 1), np.roll(m, -1, 1)]
    known = fg.copy()
    for _ in range(4): s = sh(known); known = known & s[0] & s[1] & s[2] & s[3]
    col = alb * known[..., None]  # bordo delle isole (4 px) rifatto dall'interno: sfumava nel nero, strisce nere sulle cuciture
    for _ in range(40):  # e oltre il bordo, come margine per le mipmap
        acc = np.zeros_like(col); cnt = np.zeros(fg.shape, np.float32)
        for x, k in zip(sh(col), sh(known)): acc += x * k[..., None]; cnt += k
        new = (~known) & (cnt > 0); col[new] = acc[new] / cnt[new][..., None]; known |= new
    rough = np.maximum(rm[..., 1], 0.62)
else:
    col[~fg] = 0
Image.fromarray((col * 255).astype(np.uint8)).save(out + '_color.jpg', quality=93)
Image.fromarray((rough * 255).astype(np.uint8)).save(out + '_roughness.png')
Image.fromarray((metal * 255).astype(np.uint8)).save(out + '_metallic.png')
shutil.copy(f'{d}/{part}_normal.png', out + '_normal.png')
print(part, 'AO media %.2f, spigoli %.3f, fessure %.3f, metallo %.3f, ruvidità %.2f' % (
    ao[fg].mean(), (edge > 0.3)[fg].mean(), (cav > 0.3)[fg].mean(), metal[fg].mean(), rough[fg].mean()))
