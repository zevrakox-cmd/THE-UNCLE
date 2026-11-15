"""Shrink the embedded textures of a .glb (PSX look + phone memory): every image is resized so its longest side is at most
--max px (default 256) and re-encoded (PNG keeps alpha, JPEG otherwise). The JSON and all other buffer views are kept;
the binary chunk is repacked with 4-byte alignment. Usage:
    python tools/build/shrink_glb.py in.glb out.glb [--max 256]
"""
import argparse
import io
import json
import struct

from PIL import Image


def read_glb(path):
    data = open(path, 'rb').read()
    magic, version, length = struct.unpack_from('<III', data, 0)
    assert magic == 0x46546C67, 'not a glb'
    off = 12
    js = None
    binc = b''
    while off < length:
        clen, ctype = struct.unpack_from('<II', data, off)
        chunk = data[off + 8:off + 8 + clen]
        if ctype == 0x4E4F534A:
            js = json.loads(chunk.decode('utf8'))
        elif ctype == 0x004E4942:
            binc = chunk
        off += 8 + clen
    return js, binc


def write_glb(path, js, binc):
    jb = json.dumps(js, separators=(',', ':')).encode('utf8')
    jb += b' ' * ((4 - len(jb) % 4) % 4)
    binc += b'\0' * ((4 - len(binc) % 4) % 4)
    total = 12 + 8 + len(jb) + 8 + len(binc)
    with open(path, 'wb') as f:
        f.write(struct.pack('<III', 0x46546C67, 2, total))
        f.write(struct.pack('<II', len(jb), 0x4E4F534A))
        f.write(jb)
        f.write(struct.pack('<II', len(binc), 0x004E4942))
        f.write(binc)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('src')
    ap.add_argument('dst')
    ap.add_argument('--max', type=int, default=256)
    a = ap.parse_args()
    js, binc = read_glb(a.src)
    views = js.get('bufferViews', [])
    replaced = {}
    for img in js.get('images', []):
        bv = img.get('bufferView')
        if bv is None:
            continue
        v = views[bv]
        raw = binc[v.get('byteOffset', 0):v.get('byteOffset', 0) + v['byteLength']]
        im = Image.open(io.BytesIO(raw))
        im.load()
        scale = min(1.0, a.max / max(im.size))
        if scale < 1.0:
            im = im.resize((max(1, int(im.size[0] * scale)), max(1, int(im.size[1] * scale))), Image.LANCZOS)
        out = io.BytesIO()
        if im.mode in ('RGBA', 'LA') or 'transparency' in im.info:
            im.save(out, 'PNG', optimize=True)
            img['mimeType'] = 'image/png'
        else:
            im.convert('RGB').save(out, 'JPEG', quality=88)
            img['mimeType'] = 'image/jpeg'
        replaced[bv] = out.getvalue()
    # repack every buffer view in order
    newbin = bytearray()
    for i, v in enumerate(views):
        if v.get('buffer', 0) != 0:
            continue
        chunk = replaced.get(i)
        if chunk is None:
            chunk = binc[v.get('byteOffset', 0):v.get('byteOffset', 0) + v['byteLength']]
        while len(newbin) % 4:
            newbin.append(0)
        v['byteOffset'] = len(newbin)
        v['byteLength'] = len(chunk)
        newbin += chunk
    js['buffers'][0]['byteLength'] = len(newbin)
    write_glb(a.dst, js, bytes(newbin))
    print('%s -> %s (%d images resized, %d KB)' % (a.src, a.dst, len(replaced), len(newbin) // 1024))


if __name__ == '__main__':
    main()
