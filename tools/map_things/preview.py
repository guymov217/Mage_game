"""A quick look at the drawings without the engine: the same boxes and poses in a plain WebGL page (Playwright's Chromium).
  python3 preview.py <things dir> <out dir> [name ...]     DUMP=<file> the wizards' real cells (tests/map_things.gd DUMP)"""
import json, os, struct, subprocess, sys
import numpy as np
from board import *

HERE = os.path.dirname(os.path.abspath(__file__))
_dump = None


def dump():
    global _dump
    if _dump is None:
        p = os.environ.get('DUMP', '')
        if not os.path.exists(p):
            _dump = {}
            return _dump
        raw = open(p, 'rb').read(); n = struct.unpack('<I', raw[:4])[0]
        info = json.loads(raw[4:4+n]); body = raw[4+n:]
        for it in info['items']:
            w = 9 if it['kind'] == 'cells' else 3
            it['rows'] = np.frombuffer(body, np.float32, it['n'] * w, it['at']).reshape(-1, w)
        _dump = info
    return _dump


def man_rows(d, slot):
    """A wizard's boxes and triangles as he stands in this drawing."""
    b = Boxes(3); tris = []
    robe = ['5c303e', '144449', '8d7e75', '22452c'][slot]; trim = ['a08a62', '8f8a76', 'a39d94', '8a8457'][slot]
    xf = {k: np.vstack([V(v).reshape(3, 4), [0, 0, 0, 1]]) for k, v in d['parts'].items()}
    info = dump()
    hat = d.get('hat', 'on'); hatm = xf['head'] if hat == 'on' else None
    if isinstance(hat, list):
        hatm = np.vstack([V(hat).reshape(3, 4), [0, 0, 0, 1]])
    if info:
        for it in info['items']:
            if it['slot'] != slot % 2:
                continue
            m = xf[it['part']]
            if it.get('hat'):
                if hatm is None:
                    continue
                m = hatm
            r = it['rows']
            if it['kind'] == 'cells':
                b.cells(r[:, :3], r[:, 3:6], r[:, 6:9], m=m, jitter=0)
            else:
                t = r @ m[:3, :3].T + m[:3, 3]
                tris.append(np.concatenate([t, np.broadcast_to(lin('%02x%02x%02x' % tuple(int(255 * c) for c in it['color'])), (len(t), 3))], 1))
    else:
        for k, m in xf.items():
            s = V(PARTS[k]['dims'], float) * 0.055
            b.box((0, 0, 0), s * (0.98 if k != 'torso' else 1.0), 'd8b49a' if k == 'head' else robe, m=m)
            if k == 'head':
                for sx in (-1, 1):
                    b.box((sx * 0.06, 0.02, 0.14), (0.04, 0.03, 0.01), '14100e', m=m)
                b.box((0, -0.03, 0.15), (0.035, 0.05, 0.05), 'c99d7c', m=m); b.box((0, -0.09, 0.14), (0.08, 0.02, 0.01), '6e3b38', m=m)
                b.box((0, 0.08, -0.02), (0.29, 0.17, 0.27), '3d2a1c' if slot == 0 else '14100e', m=m)
            if k.startswith('forearm'):
                b.box((0, -0.2, 0), (0.09, 0.12, 0.05), 'd8b49a', m=m)
            if k.startswith('shin'):
                b.box((0, -0.19, 0.05), (0.13, 0.07, 0.28), '2b2420', m=m); b.box((0, -0.12, 0), (0.24, 0.03, 0.24), trim, m=m)
            if k == 'torso':
                b.box((0, 0, 0.138), (0.05, 0.6, 0.01), trim, m=m)
        if hatm is not None:
            for y, r in [(0.165, 0.30), (0.2, 0.17), (0.27, 0.15), (0.34, 0.12), (0.41, 0.09), (0.48, 0.06), (0.55, 0.035)]:
                b.box((0, y, 0), (2 * r, 0.03 if r == 0.30 else 0.075, 2 * r), robe, m=hatm)
    w = d.get('wand', 'hand')
    if w != 'none':
        if isinstance(w, list):
            m = np.vstack([V(w).reshape(3, 4), [0, 0, 0, 1]])
        else:
            m = xf['forearmR'] @ (np.vstack([V(info['wand%d' % (slot % 2)]['rel']).reshape(3, 4), [0, 0, 0, 1]]) if info else T((0, -0.2, 0), rx(100)))
        b.bar((0, 0, 0), (0, 0.36, 0), 0.018, '9a7a52', m=None) if False else b.box((0, 0.17, 0), (0.018, 0.36, 0.018), '9a7a52', m=m)
    return np.concatenate(b.g['solid']), (np.concatenate(tris) if tris else np.zeros((0, 6)))


SURR = {}


def surroundings(map_, out):
    """The court's own big pieces as plain boxes, once a run has written them down (PLATES=1)."""
    b = Boxes(5)
    floor = {'courtyard': '5b5b6b', 'library': '55504c', 'lake': '8fb4cf', 'alchemy_lab': '4a4450', 'greenhouse': '7a5f4e', 'graveyard': '5a5f70'}[map_]
    for i in range(-9, 10):
        for j in range(-9, 10):
            b.box((i, -0.05, j), (1, 0.1, 1), mix(floor, '000000', 0.12 * ((i + j) % 2)))
    p = os.path.join(os.environ.get('SHOTS', ''), 'blocks_%s.json' % map_)
    if os.path.exists(p):
        for model, lo, size in json.load(open(p)):
            if map_ == 'courtyard' and abs(lo[0]) < 0.8 and lo[1] > 0.45 and abs(lo[2]) < 0.8:
                continue
            b.box(V(lo) + V(size) / 2, size, '77767f')
    elif map_ == 'courtyard':
        for a in range(8):
            b.box(ry(a * 45) @ V([0, 0.3, 1.3]), (1.16, 0.6, 0.2), '8d8a93', R=ry(a * 45))
    elif map_ == 'library':
        for a in range(8):
            b.box(ry(a * 45) @ V([0, 0.3, 1.2]), (1.05, 0.6, 0.2), '77736c', R=ry(a * 45))
    return np.concatenate(b.g['solid'])


def main():
    src, out = sys.argv[1], sys.argv[2]; names = sys.argv[3:]
    os.makedirs(out, exist_ok=True); tmp = os.path.join(out, '.job'); os.makedirs(tmp, exist_ok=True)
    jobs = []
    for f in sorted(os.listdir(src)):
        if not f.endswith('.json') or (names and not any(f.startswith(n) for n in names)):
            continue
        d = json.load(open(os.path.join(src, f))); raw = np.fromfile(os.path.join(src, f[:-5] + '.bin'), np.float32).reshape(-1, 20)
        solid = [surroundings(d['map'], out)]; clear = []; at = 0; tris = []
        for g in d['groups']:
            (clear if g['clear'] else solid).append(raw[at:at+g['n']]); at += g['n']
        for s, m in enumerate(d['wiz']):
            if m:
                r, t = man_rows(m, s); solid.append(r); tris.append(t)
        n = d['name']
        for key, rows in (('solid', solid), ('clear', clear)):
            (np.concatenate(rows) if rows else np.zeros((0, 20))).astype(np.float32).tofile(os.path.join(tmp, n + '.' + key))
        (np.concatenate(tris) if tris else np.zeros((0, 6))).astype(np.float32).tofile(os.path.join(tmp, n + '.tri'))
        jobs.append(dict(name=n, cam=d['cam'], lights=d['lights']))
    json.dump(jobs, open(os.path.join(tmp, 'jobs.json'), 'w'))
    subprocess.run(['node', os.path.join(HERE, 'preview.js'), tmp, out], check=True)


if __name__ == '__main__':
    main()
