"""Academy trial 1, static visual poses from beasts/chapter1, data/creatures.

World cells are 4 cm. The creases, ink strokes and rune seals are colours in
the surfaces. The Foldling's four poses preserve every part's paper allotment.
No joints, per-cell sheet correspondence or damage state is implied.
"""
from math import sin, cos, pi
from collections import Counter
from vox import Model

INK, SHEEN, HEART, STAIN = '141936*', '2c3a78*', '070914', '1b2140*'
PAPER, SHADE, PRINT, CREASE = 'ddd3bb', 'b9ae94', '7d7262', '9d927a'
EDGE, KNOT, GOLD = 'efe8d6', '1a1d33', 'ead9a0!'


def _check(m, **parts):
    counts = Counter(part for _, part in m.cells.values())
    if counts != parts:
        raise ValueError(f'{m.name}: expected {parts} cells, got {counts}')
    return m


def _small():
    m = Model('ink_drop', .04)
    # 32, 24, 16 and 12 cells. The bottom-centre eight form the heart.
    for y, rows in enumerate(((4,6,6,6,6,4), (2,4,6,6,4,2),
                              (0,4,4,4,4,0), (0,2,4,4,2,0))):
        for z, width in enumerate(rows):
            for x in range(3-width//2, 3+width//2):
                dark = y < 2 and 2 <= x <= 3 and 2 <= z <= 3
                m.put(x, y, z, HEART if dark else INK)
    for x,y,z in ((4,3,3),(4,3,2),(3,3,1),(3,2,4),(1,2,2),(1,2,3),(4,1,4)):
        m.put(x,y,z,SHEEN)
    # One gilded curve following the stepped upper surface.
    for x,y,z in ((2,3,2),(3,3,2),(3,3,3),(2,3,4),(2,2,4),(2,1,5)):
        m.put(x,y,z,GOLD)
    return _check(m,body=84)


def _great():
    m = Model('great_ink_drop', .04)
    rings = [29,29,26,25,20,13,8]
    for y,rr in enumerate(rings):
        for x in range(-5,6):
            for z in range(-5,6):
                if x*x+z*z > rr and not (y == 6 and (x,z) == (-3,0)):
                    continue
                heart = y < 3 and -2 <= x <= 1 and -2 <= z <= 1
                light = ((x+z > 0 and (x-z in (-3,-2,3,4) or y==6)
                         or (x<0 and x-z in (-5,-6))) and y>=2)
                m.put(x,y,z,HEART if heart else SHEEN if light else INK)
    # Six distinct pen strokes, one per constituent drop. Trace the last
    # occupied cell in each radial direction at each height.
    for i in range(6):
        for y,offset in enumerate((-.03,-.13,-.06,.10,.21,.15,-.04)):
            if y == 0:
                continue
            a = i*pi/3 + offset + .13
            for t in range(65,0,-1):
                q = (round(sin(a)*t*.1), y, round(cos(a)*t*.1))
                if q in m.cells:
                    m.put(*q,GOLD)
                    break
    return _check(m,body=504)


def _swarm(small,great):
    m = Model('ink_drops',.04)
    m.part('trail')
    for x,z,a,b in ((0,0,6,5),(-6,2,4,2),(-8,5,3,3),(8,1,4,3),
                    (9,-5,3,3),(-11,-3,3,2),(-4,-6,3,2),(3,7,3,2)):
        m.ell((x,-1,z),(a,.1,b),STAIN)
    for x,z in ((-2,7),(-9,0),(0,-7),(-6,-2),(-12,5),(5,4),(11,4),
                (-8,10),(9,6),(6,9),(0,8),(-12,-7),(-5,8),(12,-2)):
        m.put(x,-1,z,SHEEN if x%2 else INK)
    m.part('merged')
    for p,(color,_) in great.cells.items():
        m.put(*p,color)
    for i,(x,z) in enumerate(((-9,5),(-11,-4),(-3,-8),(8,-6),(10,1),(3,8))):
        m.part(f'droplet_{i+1}')
        for (a,y,b),(color,_) in small.cells.items():
            u,v = a-3,b-3
            if i in (0,3):
                u,v = v,-u
            if i in (1,5):
                u = -u
            m.put(x+u, y, z+v, color)
    return m


# The rune: one gold line on black ink, a hooked turn that folds back into itself (original;
# asymmetric and thin so it never reads as a checkerboard, a code or a face). Shared with
# scripts/creatures/foldling_surface.gd RUNE, the 3D knot.
RUNE = ('......','.####.','.#..#.','.#.##.','.#....','......')


def _seal(u,v):
    """The rune's gold line on an ink ground."""
    glyph = RUNE
    return GOLD if glyph[v][u]=='#' else KNOT


def _print(u,v):
    return v%3 == 0 and (u+v//3*5)%11 not in (2,6,7)


def _sheet():
    m = Model('foldling_sheet',.04)
    for y in range(30):
        for x in range(40):
            m.part('panel_' + 'abcd'[(y//15)*2+x//20])
            u,v = min(x,39-x), min(y,29-y)
            c = PAPER
            if u==0 or v==0:
                c = EDGE
            elif u==1 or v==1:
                c = CREASE if (u+v)%4 != 0 else SHADE
            elif u==19 or v==14:
                c = SHADE
            elif u==v or u+v==19:
                c = SHADE
            if u>=4 and v>=3 and u<=17 and _print(x,y):
                c = PRINT
            if (u,v) in ((2,2),(2,3),(3,2),(3,3),(2,4),(4,2)):
                c = GOLD if (u,v)==(3,3) else KNOT
            r = abs(x-19.5)+abs(y-14.5)
            if r<9:
                c = PAPER
            if r==8:
                c = CREASE
            if r==6:
                c = GOLD
            if 17<=x<23 and 12<=y<18:
                c = _seal(x-17,y-12)
            m.put(x,y,0,c)
    return _check(m,panel_a=300,panel_b=300,panel_c=300,panel_d=300)


def _box():
    """A closed book of twelve plies: the sides are stacked page edges (bright edges, shaded
    gaps, ragged where the margins are torn), the top page carries print and the rune, and
    the fold lines down the corners carry the gold that lights before a fold."""
    m = Model('foldling_box',.04)
    m.part('block')
    for x in range(10):
        for z in range(10):
            for y in range(12):
                u,v = min(x,9-x), min(z,9-z)
                c = PAPER if y%2 else SHADE
                if min(u,v)==0:
                    along = z if u==0 else x
                    # Page edges: each ply a bright edge with a shaded gap under it; a few
                    # torn margins break the line, so it reads as paper, not planks.
                    c = EDGE if y%2 else SHADE
                    if (along*7 + y*5) % 11 == 0:
                        c = CREASE
                    if (along*3 + y*13) % 17 == 0:
                        c = PAPER
                    if min(u,v)==max(u,v)==0:
                        c = CREASE
                if 2<=x<8 and 2<=z<8 and 3<=y<9:
                    c = KNOT
                if y in (0,11):
                    c = EDGE if min(u,v)==0 else PAPER
                    if y==11 and 1<=min(u,v) and _print(x,z) and not (2<=x<8 and 2<=z<8):
                        c = PRINT
                    if y==11 and 2<=x<8 and 2<=z<8:
                        c = _seal(x-2,z-2)
                if max(u,v)==1 and min(u,v)==0 and 0<y<11:
                    c = GOLD if y in (1,4,7,10) else CREASE
                m.put(x,y,z,c)
    return _check(m,block=1200)


def _crane():
    m = Model('foldling_crane',.04)
    # Fold the spine into a keel. The lower triangular flaps meet underneath.
    m.part('body')
    for z in range(-7,7):
        radius = 1 if z==-7 else 2 if abs(z)==6 else 3
        for x in range(-radius,radius+1):
            lift = max(0,abs(x)-1)
            for k in range(4):
                c = EDGE if k==3 else SHADE if k==0 else PAPER
                if abs(x)<=1 and -3<=z<=2:
                    c = KNOT
                if abs(x)==3 and -3<=z<=2:
                    c = _seal(z+3,k+1)
                if z==6:
                    c = _seal(x+2,k+1)
                elif abs(z)==5 and k==2:
                    c = PRINT
                m.put(x,k+lift,z,c)
    # 150 folded strips x two plies per wing; swept tips, diagonal creases.
    widths = [9,11,12,13,14,15,16,15,13,11,9,7,4,1]
    fronts = [4,5,5,4,3,3,2,1,0,-1,-2,-3,-4,-5]
    for side,name in ((-1,'wing_l'),(1,'wing_r')):
        m.part(name)
        for i,(width,front) in enumerate(zip(widths,fronts)):
            for v in range(width):
                z = front - v
                fold = z + (i+1)//2
                base = 3 + (i//3 if side > 0 else -i//2) - (z+1)//3
                for k in range(2):
                    c = PAPER if k else SHADE
                    if fold<0:
                        c = SHADE if k else CREASE
                    if fold==0:
                        c = EDGE
                    if 0<v<width-1 and _print(i,z+1):
                        c = PRINT
                    if (v==0 and i%3!=1) or i==13:
                        c = EDGE
                    if v==width-1 and i!=13:
                        c = CREASE
                    m.put(side*(4+i),base+k,z,c)
    m.part('neck_head')
    # A long folded wedge and a tight reverse fold into a tapering bill.
    depth = [12,12,12,12,9,9,9,9,9,9,6,5,4,2,1]
    tops = [7,8,9,10,11,12,13,14,15,15,14,13,12,11,11]
    for i,(n,h) in enumerate(zip(depth,tops)):
        dx = -min(10,max(0,i-3))
        z = i+2
        for j in range(n):
            u = (0,1,-1)[j%3]
            c = EDGE if j<3 else PAPER
            if j>=n-3:
                c = SHADE
            if i in (1,3,6) and 3<=j<6:
                c = PRINT
            if i>=10:
                c = CREASE if j>=3 else SHADE
            m.put(dx+u,h-j//3,z,c)
    m.part('tail')
    for i,width in enumerate((7,7,7,5,5,4,3,2)):
        for u in range(width):
            for k in range(3):
                c = SHADE if k<2 else EDGE if u==width//2 else PAPER
                if i in (1,4) and 0<u<width-1:
                    c = PRINT
                x = i//2+u-width//2
                m.put(x,4+max(i//2,abs(x)-1)+k,-3-i,c)
    return _check(m,body=360,wing_l=300,wing_r=300,tail=120,neck_head=120)


def _frog():
    m = Model('foldling_frog',.04)
    # Splayed jumping pose. Front and rear feet unfold beyond the tucked body.
    m.part('body')
    for z,w in enumerate((7,8,9,9,10,10,10,11,11,11,9,8,7),-6):
        for x in range(w):
            u = x-w//2
            for k in range(4):
                c = PAPER if k>0 else SHADE
                if x in (0,w-1):
                    c = CREASE
                if k==3 and u in (z,-z):
                    c = EDGE
                if k==3 and _print(u,z):
                    c = PRINT
                if -3<=u<=2 and -3<=z<=2:
                    c = _seal(u+3,z+3) if k==3 else KNOT
                if z==6:
                    c = _seal(u+3,k+1) if -3<=u<=2 else PAPER
                m.put(u,k+3,z,c)
    m.part('head')
    for i,w in enumerate((11,9,7,3)):
        for x in range(w):
            for k in range(4):
                c = EDGE if k==3 else SHADE if k==0 else PAPER
                if x in (0,w-1) and k==1:
                    c = CREASE
                if x==w//2 and k==3:
                    c = SHADE
                if k==1 and i==2:
                    c=PRINT
                m.put(x-w//2,7+int(abs(x-w//2)>=4)+k,i+3,c)
    for side,letter in ((-1,'l'),(1,'r')):
        m.part('hind_'+letter)
        # Folded thigh on top / shank beneath / toe on the floor.
        for i,h in enumerate((4,5,6,7,8,9,9,8,7,5,2)):
            for y in range(h):
                for p in range(3):
                    c = PAPER if y>=2 else SHADE
                    if y==h-1:
                        c = EDGE
                    if i==y+2 or i==8-y:
                        c = CREASE
                    elif p==2 and i>1 and _print(y,i):
                        c = PRINT
                    m.put(side*(6+int(4<=y<=6)+p),y,i-8,c)
        m.part('fore_'+letter)
        for i,(lo,n) in enumerate(((3,4),(2,5),(1,6),(0,6),(0,4),(0,3),(0,2))):
            for k in range(n):
                for p in range(3):
                    c = EDGE if k==n-1 else PAPER
                    if k==0:
                        c = SHADE
                    if i in (1,4) and k>0:
                        c = PRINT
                    m.put(side*(6+p-int(i>=4)-int(i==6)),lo+k,i+3,c)
    return _check(m,body=480,head=120,hind_l=210,hind_r=210,fore_l=90,fore_r=90)


def build():
    small,great = _small(),_great()
    return [small,great,_swarm(small,great),_crane(),_frog(),_box(),_sheet()]
