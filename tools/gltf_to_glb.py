# gltf+bin+png -> glb unico, texture ridotte a max 1024, uri sistemati
import sys, json, struct, os, io
from PIL import Image
src, dst = sys.argv[1], sys.argv[2]
ren = dict(a.split('=') for a in sys.argv[3:])  # uri da sostituire: vecchio=percorso
d = os.path.dirname(src)
g = json.load(open(src, encoding='utf-8'))
blob = bytearray(open(os.path.join(d, g['buffers'][0]['uri']), 'rb').read())
def pad(): 
    while len(blob) % 4: blob.append(0)
for img in g.get('images', []):
    p = ren.get(img['uri'], os.path.join(d, img['uri']))
    im = Image.open(p)
    if max(im.size) > 1024: im = im.resize((1024, 1024), Image.LANCZOS)
    buf = io.BytesIO(); im.save(buf, 'PNG', optimize=True); data = buf.getvalue()
    pad(); off = len(blob); blob.extend(data)
    g.setdefault('bufferViews', []).append({'buffer': 0, 'byteOffset': off, 'byteLength': len(data)})
    img.pop('uri'); img['bufferView'] = len(g['bufferViews']) - 1; img['mimeType'] = 'image/png'
pad(); g['buffers'] = [{'byteLength': len(blob)}]
js = json.dumps(g, separators=(',', ':')).encode()
while len(js) % 4: js += b' '
out = struct.pack('<III', 0x46546C67, 2, 12 + 8 + len(js) + 8 + len(blob))
out += struct.pack('<II', len(js), 0x4E4F534A) + js + struct.pack('<II', len(blob), 0x004E4942) + bytes(blob)
os.makedirs(os.path.dirname(dst), exist_ok=True); open(dst, 'wb').write(out)
print(dst, round(len(out)/1e6, 2), 'MB')
