#!/usr/bin/env python3
"""Compile canonical material coordinates for the Academy Foldling's four poses.

Run with Python 3 after regenerating the VOX assets. A cell is named by its
position on the uncut sheet, independently of the exporter's record order.
"""
from pathlib import Path
import json
import struct
import sys
from collections import Counter, defaultdict

ROOT = Path(__file__).resolve().parents[1]
ART = ROOT / 'art/creatures'
DATA = ROOT / 'data/creatures'
sys.path.insert(0, str(ART / 'source'))
import chapter

SPEC = json.loads((DATA / 'folding.json').read_text())
W, H = SPEC['look']['sheet_cells']['value']
COUNT = W * H


def pleat(i, span):
    """Mountain and valley folds alternate the direction of adjacent strips."""
    strip, u = divmod(i, span)
    return span-1-u if strip%2 else u


def box(x, y):
    # Three strips. The four 10-wide pleats start and end with half flaps,
    # keeping the 6x6 seal intact on a central ply. The two half flaps
    # share the outer ply without ever sharing a cell.
    row = y//10
    layer = ((x+5)//10) % 4
    return pleat(x+5,10), row*4+(3-layer if row%2 else layer), pleat(y,10)


def assign(flat, solid, out):
    """Map a folded rectangle to a sculpted cross-section spatially.

    Split by the longer material axis and bend both halves to their
    corresponding halves of the target. Equal counts guarantee a bijection
    even on the tips of the bill, toes and wings. No VOX indices enter here.
    """
    assert len(flat) == len(solid)
    if len(flat) == 1:
        out[flat[0][2]] = solid[0][2]
        return
    axis = max(range(2), key=lambda i: max(p[i] for p in flat)-min(p[i] for p in flat))
    flat.sort(key=lambda p:(p[axis],p[1-axis],p[2]))
    solid.sort(key=lambda p:(p[axis],p[1-axis],p[2]))
    half = len(flat)//2
    assign(flat[:half],solid[:half],out)
    assign(flat[half:],solid[half:],out)


def fold(model):
    frog = model.name == 'foldling_frog'
    surfaces = defaultdict(list)
    # Each wing/leg draws from its side of the page. Its matching opposite
    # is the reflected strip so mirrored cuts reach homologous cells.
    for y in range(H):
        for x in range(W):
            side = '_l' if x < W//2 else '_r'
            u = min(x,W-1-x)
            if u < 10:
                if not frog:
                    item = 'wing'+side, y//15, 9-u, pleat(y,15)
                elif y < 21:
                    item = 'hind'+side, y//7, 9-u, pleat(y,7)
                else:
                    item = 'fore'+side, (y-21)//3, 9-u, pleat(y-21,3)
            elif y >= 24:
                if frog:
                    item = 'head', (x-10)//5, pleat(x-10,5), y-24
                else:
                    item = 'neck_head', (y-24)//2, pleat(y-24,2), x-10
            elif not frog and y<6:
                item = 'tail', y//2, x-10, pleat(y,2)
            else:
                v = y if frog else y-6
                h = 12 if frog else 9
                # Shift the crease half a panel to place the seal at the keel.
                phase = v + (3 if frog else 4)
                k = ((x-5)//10)%2 + 2*((phase//h)%2)
                item = 'body', k, pleat(x-5,10), pleat(phase,h)
            name,k,i,j = item
            surfaces[name,k].append((i,j,x+W*y))

    piles = defaultdict(list)
    for p,(_,name) in model.cells.items():
        x,y,z = p
        if name.startswith(('fore_','hind_')):
            piles[name,y,z].append((abs(x),p))
        elif name == 'neck_head':
            piles[name,z,y].append((x,p))
        else:
            piles[name,x,z].append((y,p))
    cross_sections = defaultdict(list)
    neck = []
    for (name,u,v), pile in sorted(piles.items()):
        for k,(_,p) in enumerate(sorted(pile)):
            if name == 'neck_head':
                neck.append((p[2],p[1],p[0],p))
                continue
            i = abs(u) if name.startswith('wing_') else u
            cross_sections[name,k].append((i,v,p))
    # The beak tapers to one cell. Carry spare plies into the next section.
    for i,(_,y,_,p) in enumerate(sorted(neck)):
        cross_sections['neck_head',i%3].append((y,p[2],p))
    out = {}
    assert surfaces.keys()==cross_sections.keys()
    for key, flat in surfaces.items():
        if key[0] == 'body':
            # Keep the six-by-six rune intact in the central layer. Repeat
            # the same layout in each ply for symmetric through-cuts.
            v0 = 3 if frog else 2
            stamp = {(x-2,y-v0):i for x,y,i in flat if 2<=x<8 and v0<=y<v0+6}
            plane = {(x+3,y+3):p for x,y,p in cross_sections[key] if -3<=x<3 and -3<=y<3}
            assert len(stamp)==len(plane)==36
            for xy,i in stamp.items():
                out[i]=plane[xy]
            assign([c for c in flat if c[2] not in stamp.values()],
                   [c for c in cross_sections[key] if c[2] not in plane.values()],out)
        else:
            assign(flat,cross_sections[key],out)
    return out


def compile_pose(m):
    pose = m.name.removeprefix('foldling_')
    if pose == 'sheet':
        positions = {i:(i%W,i//W,0) for i in range(COUNT)}
    elif pose == 'box':
        positions = {i:box(i%W,i//W) for i in range(COUNT)}
    else:
        positions = fold(m)
    assert set(positions) == set(range(COUNT))
    assert set(positions.values()) == set(m.cells) and len(m.cells)==COUNT
    parts = {p['part']:p['cells'] for p in SPEC['forms'][pose]['parts']['value']}
    assert Counter(part for _,part in m.cells.values()) == parts
    lo = tuple(map(min,zip(*m.cells)))
    def grid(p):
        return tuple(p[i]-lo[i] for i in range(3))
    vox = (ART / 'voxels' / (m.name+'.vox')).read_bytes()
    w,d,h = struct.unpack_from('<III',vox,32)
    n = struct.unpack_from('<I',vox,56)[0]
    actual = {(x,y,d-1-z) for x,z,y,_ in struct.iter_unpack('BBBB',vox[60:60+n*4])}
    assert n==COUNT and actual == set(map(grid,m.cells))
    flat = []
    names = sorted(parts)
    for i in range(COUNT):
        p = positions[i]
        x,y,z = grid(p)
        flat.append([x+w*(y+h*z),names.index(m.cells[p][1])])
    return dict(parts=names,dimensions=[w,h,d],cells=flat)


def main():
    content = {'_about':'Generated by tools/build_fold_map.py. Sheet ID = x + 40*y. Each row stores [x + width*(y + height*z), part index] in upright Godot grid coordinates.'}
    for m in [chapter._sheet(),chapter._box(),chapter._crane(),chapter._frog()]:
        content[m.name] = dict(value=compile_pose(m),doc='הבסטיארי הקסום / קיפולית / הצורות',impl=True)
    (DATA/'fold_map.json').write_text(json.dumps(content,ensure_ascii=False,separators=(',',':'))+'\n')


if __name__ == '__main__':
    main()
