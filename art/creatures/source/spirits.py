"""Voxel designs of four of Ordan's incorporeal creatures."""
from math import ceil, floor, sin, cos, pi, sqrt
from random import Random

from vox import Model


def _orient(x, y, z):
    """A slight turn to expose the return of the curls and the inset faces."""
    return (x * 0.96 + z * 0.28, y, z * 0.96 - x * 0.28)


def _curve(knots, samples=14):
    """Smooth the positions and widths of a tapered stroke together."""
    pts = [knots[0], *knots, knots[-1]]
    for a, b, c, d in zip(pts, pts[1:], pts[2:], pts[3:]):
        for i in range(samples):
            t = i / samples
            yield tuple(y + t * 0.5 * (z - x + t * (2*x - 5*y + 4*z - w +
                                                    t * (3*(y - z) + w - x)))
                        for x, y, z, w in zip(a, b, c, d))
    yield knots[-1]


def _wisp(m, name, knots, palette):
    """Sweep a solid tapered volume and pick the bands from its normal."""
    m.part(name)
    samples = {}
    for x, y, z, rad in _curve(knots):
        x, y, z = _orient(x, y, z)
        rad = max(rad, 0.85)
        for i in range(ceil(x-rad), floor(x+rad)+1):
            for j in range(ceil(y-rad), floor(y+rad)+1):
                for k in range(ceil(z-rad), floor(z+rad)+1):
                    dx, dy, dz = (i-x)/rad, (j-y)/rad, (k-z)/rad
                    dd = dx*dx + dy*dy + dz*dz
                    if dd <= 1 and dd < samples.get((i,j,k), (2,))[0]:
                        light = -0.29*dx + 0.76*dy + 0.54*dz
                        index = sum(light >= bias for bias in (-.52, -.13, .32, .68, .9))
                        samples[i,j,k] = (dd, palette[index])
    for p, (_, color) in samples.items():
        m.put(*p, color)


def _echo():
    m = Model('wandering_echo', 0.026)
    deepest = ['112249', '183157', '1b4170', '245888', '327ca4', '529fc2']
    distant = ['153358', '194574', '166492', '1d839e', '2cabb8', '61dfe2']
    middle = ['154162', '11607b', '107891', '1799b5', '34c0cb', '88f4ed']
    crest = ['116081', '138196', '119dae', '29c5cb', '56e9df', '9ffff0!']
    gleam = ['14869d', '1ca4b4', '58fff0', '7dfff0!', 'a9fff5!', 'e6ffff!']

    # Each successively more distant spiral loses both depth and brightness.
    _wisp(m, 'afterimage', [
        (10,-10,-14,.6),(24,-5,-16,1.3),(29,3,-15,2.1),(26,10,-14,2.3),
        (20,12,-13,2.3),(14,8,-12,1.7),(14,3,-13,1.5),(19,1,-14,1.1),
        (21,4,-14,.9),(19,5,-14,.6)], deepest)
    _wisp(m, 'rebound', [
        (2,-12,-5,1),(14,-8,-4,2.1),(21,-4,-4,2.6),(26,-5,-3,1.8),
        (27,-10,-2,1.6),(24,-13,-3,.7),(22,-12,-4,.6)], distant)
    _wisp(m, 'undertow', [
        (-12,-21,-5,.6),(2,-17,-5,2.4),(11,-9,-6,3.2),(12,1,-8,3.9),
        (5,10,-7,3.7),(-4,13,-5,2),(-11,12,-4,.7)], middle)
    _wisp(m, 'arc', [
        (-18,-21,0,.6),(-12,-19,-1,1.9),(-2,-16,-1,3.8),(7,-8,1,5.3),
        (8,4,1,5),(-1,14,3,5.8),(-11,15,4,4.9),(-19,8,4,3.5),
        (-19,0,4,3.1),(-13,-5,5,2.7),(-6,-4,7,2.2),(-5,1,9,2),
        (-9,4,9,1.6),(-12,2,9,.95),(-11,0,9,.6)], crest)
    _wisp(m, 'edge', [
        (-24,5,1,.55),(-23,15,1,1.5),(-16,21,1,2.1),(-6,22,1,1.7),
        (2,17,0,.8)], middle)
    _wisp(m, 'spell_line', [
        (-22,-23,7,.6),(-18,-19,7,1.7),(-5,-16,6,2.3),(3,-10,6,2),
        (6,1,6,2.2),(-1,11,8,1.9),(-10,13,9,1.6),(-16,10,8,.6)], gleam)
    _wisp(m, 'curl', [
        (-19,5,7,.55),(-17,-1,7,1.4),(-12,-4,8,1.35),(-7,-2,9,.95),
        (-7,1,11,.65)], gleam)
    m.part('suspended_light')
    rng = Random(22)
    for i in range(62):
        a = rng.random()*2*pi
        r = rng.uniform(20,27)
        x,y,z = -5+r*cos(a), r*.9*sin(a), rng.uniform(-5,11)
        color = rng.choice(['2ccad4','a3ffec!', '62ecf7!', '50e5d9','2896b7'])
        pos = tuple(round(v) for v in _orient(x,y,z))
        if i % 8 == 0:
            m.box(pos, tuple(v+1 for v in pos), color)
        else:
            m.put(*pos, color)
    return m


def _crystal(m, name, center, width, height, thick, roll, yaw, pitch, sunset=False):
    """Sample an asymmetric diamond cut with a bevel and painted sky reflection."""
    m.part(name)
    if sunset:
        sky = ['212457*','3e3979*','6459b0*','9c70ce*','de9fee*','ffcdff*']
    else:
        sky = ['143564*','1b5487*','3279a5*','5aaeda*','89ddfa*','cbfcff*']
    # Unit vectors along the face, tip and table normal.
    c, s = cos(yaw), sin(yaw)
    p, q = cos(pitch), sin(pitch)
    a, b = cos(roll), sin(roll)
    u = (a*c + b*s*q, -b*p, -a*s + b*c*q)
    v = (b*c - a*s*q, a*p, -b*s - a*c*q)
    n = (s*p, q, c*p)
    ox, oy, oz = _orient(*center)
    ext = [ceil(abs(i)*width + abs(j)*height + abs(k)*thick)
           for i,j,k in zip(u,v,n)]
    for x in range(round(ox)-ext[0],round(ox)+ext[0]+1):
        for y in range(round(oy)-ext[1],round(oy)+ext[1]+1):
            for z in range(round(oz)-ext[2],round(oz)+ext[2]+1):
                dx, dy, dz = x-ox, y-oy, z-oz
                along = (dx*v[0]+dy*v[1]+dz*v[2])/height
                if abs(along) > 1: continue
                across = (dx*u[0]+dy*u[1]+dz*u[2])/width
                # A small shear helps the silhouette read as a broken mirror.
                t = across + .15*along
                edge = abs(t) + .91*abs(along) + .09*along*along
                if edge > 1: continue
                depth = (dx*n[0]+dy*n[1]+dz*n[2])/thick
                if abs(depth) > min(1, .50 + 1.8*(1-edge)): continue
                slope = along + .46*t
                band = 2.8 + 3.0*slope - 1.25*t
                # The light and dark diagonals are a broken reflection in the glass.
                if -.20 < slope < -.02: band += 1.7
                if .04 < slope < .21: band -= 1.5
                color = sky[max(0, min(5, floor(band)))]
                if -.37 < slope < -.32 or .44 < slope < .51:
                    color = 'effdff*'
                if edge > .72:
                    color = sky[1 if t>0 else 4]
                    if along>0 and t<0: color = 'e5fbff*'
                    if along<0 and t>0: color = 'af9bed*'
                if edge > .86 and abs(depth) < .36:
                    color = 'c58b53~' if along < 0 else 'ffe1a0~'
                if abs(along)>.85:
                    color = 'ffe6b6~' if along < 0 else 'f1ffff!'
                m.put(x,y,z,color)


def _mirror():
    m = Model('mirror_shard', .024)
    _crystal(m, 'rear_spike', (-1,1,-10), 5, 12, 3, .65, -.28, .15, True)
    _crystal(m, 'west', (-21,4,-4), 4.8, 10, 2.5,-.62, .98, .13, True)
    _crystal(m, 'east', (22,-4,-6), 4.4, 9, 2.5,1.04, -.12,-.12)
    _crystal(m, 'violet', (9,-3,-1), 9.8, 19.5, 4.8,.56, .77, .08, True)
    _crystal(m, 'blue', (-7,8,5), 9.6, 21.5, 5.1,.39, .24, .46)
    _crystal(m, 'lower', (7,-20,7), 4.5, 9.5, 2.4,.70, .14, -.15)
    _crystal(m, 'crown', (16,19,-1), 3.3, 6.9, 2.2,.87, .90, .64)
    _crystal(m, 'splinter_a', (-21,-17,3), 3, 6.7, 2,-.71, .77, .47,True)
    _crystal(m, 'splinter_b', (-11,-15,-1), 2.3, 5, 1.8,-.33, .17, .36)
    _crystal(m, 'splinter_c', (22,-16,1), 2.7, 5.2, 2,-.40, .75,-.56,True)
    _crystal(m, 'splinter_d', (-19,20,-1), 2, 4.2, 1.5,-.1, .40, .46)
    m.part('glints')
    for x,y,z in [(-25,-6,0),(-16,14,5),(-10,25,-2),(-14,-22,3),
                  (-5,-25,3),(23,11,3),(24,19,6),(25,-11,-1),(4,16,1)]:
        i,j,k = (round(t) for t in _orient(x,y,z))
        m.box((i,j,k),(i+1,j+1,k+1),'7593d6~')
        m.put(i+1,j+1,k+1,'efffff!')
    return m


def _hood(m, fabric):
    # The cowl is hollowed in front of an inset mask. Use an ogee opening
    # with a pointed brow and two long corners hanging past the jaw.
    m.part('cowl')
    for x in range(-12,27):
        for y in range(-3,27):
            for z in range(-12,18):
                a = .96*x - .28*z - 7
                b = y - 13
                d = .28*x + .96*z - 3
                r = sqrt((a/12)**2+(b/11.4)**2)
                outer = ((d+1)/12.4)**2 + r**2
                if outer>1.0: continue
                shade = 0.55*b/11 - .42*a/12 + .22*d/11
                col = fabric[sum(shade>v for v in [-.53,-.20,.08,.39,.62])]
                if d > 0:
                    brow = 9 - .50*abs(a)
                    gap = max((abs(a)/8.7)**2 + (b/9.2)**2, b/brow if brow>0 else 2)
                    if gap<1:
                        if d>6-.026*a*a: continue
                        col='08061a' if d<3 else '0c0719'
                        if 1.8<=abs(a)<=6.3 and abs(b-.79*(abs(a)-4)+.6)<1.43:
                            col='ff8d19!' if abs(b-.79*(abs(a)-4)+.6)>.76 else 'ffed89!'
                    elif gap<1.29 and d>4:
                        col='5a376d' if b>0 else '342244'
                m.put(x,y,z,col)


def _lantern(m):
    """Dark glass in a riveted brass cage. The wick has just gone out."""
    m.part('snuffed_lantern')
    x,y,z=23,-24,4
    def box(a,b,c):
        m.box((x+a[0],y+a[1],z+a[2]),(x+b[0],y+b[1],z+b[2]),c)
    base='5a3540~'
    gold='d49652~'
    high='ffd392~'
    dark='2f1d32'
    box((-4,0,-4),(4,1,4),base)
    box((-4,2,-4),(4,2,4),gold)
    box((-3,3,-3),(3,9,3),'313356*')
    for s in [-1,1]:
        for t in [-1,1]:
            box((s*4,2,t*4),(s*4,10,t*4),base)
            box((s*4,3,t*4),(s*4,3,t*4),high)
            box((s*4,9,t*4),(s*4,9,t*4),high)
        box((s*2,4,3),(s*2,8,3),'4b5281*')
        box((3,5,s*2),(3,8,s*2),'626791*')
        for j in range(-3,4):
            box((s*j,6+j,4),(s*j,6+j,4),gold)
            box((4,6+j,s*j),(4,6+j,s*j),gold)
    m.put(x,y+4,z+3,'cb7141')
    box((-5,10,-5),(5,10,5),base)
    box((-4,11,-4),(4,11,4),gold)
    box((-3,12,-3),(3,12,3),base)
    box((-2,13,-2),(2,13,2),dark)
    box((-1,14,-1),(1,14,1),gold)
    m.path([(x+i,y+j,z) for i,j in [(0,14),(-2,16),(-2,18),(0,19),(2,18),(2,16),(0,14)]],0,gold)


def _eater():
    m = Model('lantern_eater',.032)
    shade = ['0f0b24','171230','231838','30204d','45295e','623778']
    fabric = ['120f2a','20143c','302148','422960','563573','754987']
    edge = ['1d1232','2b1e47','392455','50346c','693d84','915b9b']
    _wisp(m,'tail_back',[(9,10,-2,5),(6,1,-2,8),(-7,-4,-7,7),
                         (-19,-8,-8,4),(-24,-15,-6,2),(-29,-14,-4,.7)],shade)
    _wisp(m,'scarf_back',[(3,13,-3,5),(-9,8,-5,6),(-20,13,-4,3.8),
                          (-27,12,-2,2.1),(-30,8,0,1.3),(-28,4,2,.65)],fabric)
    _wisp(m,'cloak',[(7,9,2,7),(-1,0,0,10),(-9,-8,1,8),(-14,-17,4,5),
                     (-19,-21,7,2),(-25,-21,9,.7)],shade)
    _wisp(m,'shroud',[(-3,5,4,5),(-8,6,5,5.5),(-18,8,8,3.6),
                      (-23,5,11,1.9),(-24,1,13,.8)],fabric)
    _wisp(m,'shroud_lip',[(-3,7,8,2),(-10,9,10,2.3),(-16,10,11,1.7),
                          (-21,7,13,.7)],edge)
    _wisp(m,'cloak_mid',[(6,3,3,5),(-1,-5,7,4.5),(-5,-14,9,3.2),
                         (-11,-21,7,1.9),(-12,-25,7,1.1),(-16,-27,4,.6)],fabric)
    _wisp(m,'hem',[(13,11,-1,4),(13,3,1,4.1),(9,-5,4,3.4),(4,-9,4,2),
                   (1,-16,1,2.4),(0,-21,-1,1.3),(-4,-23,1,.6)],fabric)
    _wisp(m,'tongue',[(8,2,6,2.2),(6,-4,9,1.8),(0,-10,12,1.5),
                      (-1,-16,14,1.),(-3,-18,12,.7)],edge)
    _wisp(m,'billow',[(0,2,3,2.9),(-10,-1,7,3.7),(-18,-3,7,3.2),
                      (-20,-10,9,2.1),(-27,-14,9,1),(-29,-18,8,.7)],fabric)
    _wisp(m,'hood_tip',[(7,15,3,6),(2,21,1,6.5),(-7,25,-1,3.8),(-14,24,0,2.3),
                        (-17,20,2,1.3),(-16,18,2,.7)],fabric)
    _wisp(m,'reaching',[(14,8,-2,2.5),(17,4,0,2),(22,2,-1,1.8),
                        (24,-2,-2,1.1),(22,-5,-2,.75)],fabric)
    _hood(m,fabric)
    _lantern(m)
    return m


def _spark(m,name,center,radius):
    """A hot core with rays on three axes and four diagonal points."""
    m.part(name)
    center = tuple(round(a) for a in center)
    def point(x,y,z):
        a,b,c = _orient(x,y,z)
        return (center[0]+a,center[1]+b,center[2]+c)
    for x,y,z in ((1,0,0),(-1,0,0),(0,1,0),(0,-1,0),(0,0,1),(0,0,-1)):
        m.line(center,point(x*radius,y*radius,z*radius*.72),0,'ff7e09!')
        if radius>=5:
            m.line(center,point(x*radius*.63,y*radius*.63,z*radius*.42),1,'ff9a13!')
    if radius>=8:
        for i in (-1,1):
            for j in (-1,1):
                m.line(center,point(i*radius*.48,j*radius*.48,0),.8,'ff7506!')
    if radius>=4:
        r = round(radius*.40)
        m.ball(center,r+.5,'ff7f10!')
        m.ball(point(.28*r,.18*r,.3*r),r-.15,'ffd449!')
        m.ball(point(.18*r,.3*r,.77*r),r*.62,'fffad0!')
    elif radius>1:
        m.ball(center,1.1,'ffdb4b!')
        m.put(*point(0,0,1),'ffffcd!')


def _grain():
    m = Model('star_grain',.014)
    rng=Random(71)
    orbit_colors=[
        ('472579','703eb4','b059db','de80fd!'),
        ('3c2679','7847c4','b66df5','ff92fa!'),
        ('592685','8b3cbd','c761ed','f496ff!')]
    sparks=[]
    for i,(radius,tilt,inc,phase) in enumerate([
            (31,.32,-.24,1.53),(26,.74,-.34,.84),(19,-.27,-.24,1.97)]):
        m.part('orbit_'+str(i))
        palette=orbit_colors[i]
        def point(t):
            x = radius*cos(t)
            y = radius*sin(t)*sin(inc)
            z = radius*sin(t)*cos(inc)
            return _orient(x*cos(tilt)-y*sin(tilt),x*sin(tilt)+y*cos(tilt),z)
        # Distinct speeds and staggered gaps leave the trail visible in profile.
        for j in range(361):
            t = 2*pi*j/360
            strength = (phase-t) % (pi*2/3)
            if strength > 1.57 and rng.random() < .65: continue
            col = palette[3 if strength<.33 else 2 if strength<.86 else 1 if strength<1.57 else 0]
            q=point(t)
            m.put(*q,col)
            if strength < .62 and j%2==0:
                m.put(q[0],q[1]+1,q[2],palette[1])
            if rng.random()<.08:
                m.put(*(a+rng.uniform(-2,2) for a in q),rng.choice(palette))
        for j in range(3):
            sparks.append((point(phase+j*2*pi/3),((5,5,5),(4,4,4),(3,3,3))[i][j]))
    m.part('stardust')
    for _ in range(78):
        theta = rng.random()*2*pi
        d = rng.uniform(.3,1.)
        a,b,c = _orient(32*d*cos(theta),24*d*sin(theta),rng.uniform(-13,13))
        m.put(a,b,c,rng.choice(['ffa329!','f58fde!','a84de1','e598fd!']))
    for i,(pos,r) in enumerate(sparks):
        _spark(m,'point_'+str(i),pos,r)
    _spark(m,'sun',(0,0,0),10)
    return m


def build():
    return [_echo(), _mirror(), _eater(), _grain()]
