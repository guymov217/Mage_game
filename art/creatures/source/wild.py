"""Four of the Academy's spell-eating animals, in their neutral display poses."""
from math import sin, cos, pi, hypot, sqrt, atan2
from vox import Model

GOLD = "ebaa40~"
GILT = "ffda75~"
BRASS = "976030~"
RAY = "ffd579!"
SIDES = [(-1, "left"), (1, "right")]


def _distance(x, y, polygon):
    """Signed distance to a wing silhouette. Positive on the inside."""
    inside = False
    nearest = 100.
    a, b = polygon[-1]
    for p, q in polygon:
        u, v = p-a, q-b
        if (b > y) != (q > y) and x < a + u * (y-b)/v:
            inside = not inside
        t = min(1., max(0., (u*(x-a)+v*(y-b))/(u*u+v*v)))
        nearest = min(nearest, hypot(a+t*u-x, b+t*v-y))
        a, b = p, q
    return nearest if inside else -nearest


def glyph_moth():
    m = Model("glyph_moth", .005)
    # The long tails on the lower pair of wings hang behind the folded upper pair.
    wings = [
        [(1,2),(15,2),(24,-3),(24,-9),(22,-14),(18,-16),(17,-22),
         (19,-26),(14,-24),(12,-17),(8,-16),(5,-12),(4,-6),(1,-3)],
        [(1,1),(11,10),(19,15),(28,17),(35,16),(36,13),(35,8),
         (32,4),(32,2),(29,1),(28,-2),(25,-2),(23,-5),(20,-5),
         (17,-7),(10,-6),(4,-3)]]
    for s, side in SIDES:
        for k, polygon in enumerate(wings):
            m.part(("hindwing_" if k == 0 else "forewing_") + side)
            # A folded surface rising at the leading edge. Inlaid lunar eyespots.
            for x in range(1, 37):
                for y in range(-26, 18):
                    d = _distance(x, y, polygon)
                    if d < -.1:
                        continue
                    if k == 1:
                        z = .14*x - .008*x*x + .25*y - .09*s*x
                        unit = hypot(x, y)
                        orb = hypot((x-24)*.86, y-8)
                        phase = atan2(y-1, x)*15
                    else:
                        z = -3 - .22*x + .12*y - .09*s*x
                        unit = hypot(x, y)*1.25
                        orb = hypot(x-16, (y+10)*1.2)
                        phase = atan2(y+1, x)*11
                    scallop = .7*cos(phase*2)
                    if d < .65:
                        color = "694196" if y < 4 else "efd5ed"
                    elif d < 1.6:
                        color = "e1bafe" if y < 4 else "fff4d3"
                    elif d < 3.6+scallop:
                        color = GOLD if (x+y*2)%7==0 else "995ac3"
                    elif unit < 15 + scallop:
                        color = "fff1c3" if sin(phase) < .84 else "df9cc7"
                    elif abs(sin(phase)) < .17:
                        color = "8a56b0"
                    else:
                        color = "e6abe7" if unit < 19+scallop else "c483d9"
                    if orb < 4.45:
                        color = "884b9f"
                    if orb < 3.5:
                        color = GILT
                    if orb < 2.5:
                        color = "583381"
                    if (k and abs(x-24)+abs(y-8) <= 1) or (not k and orb < 1.1):
                        color = RAY
                    if k and ((x == 15 and 3 <= y <= 7) or (y == 5 and 14 <= x <= 16)):
                        color = RAY
                    # Two layers hold together along stepped creases.
                    m.put(s*x, y, round(z)-1, color)
                    m.put(s*x, y, round(z), color)
        m.part("feelers_"+side)
        m.path([(s,7,4), (4*s,14,5),(8*s,18,5),(12*s,19,4),(14*s,18,4)],0,GOLD)
        m.ball((14*s,18,4),1,RAY)
        m.part("legs_"+side)
        for j in range(3):
            m.path([(2*s,2-j*2,2), ((6+j)*s,4-j*4,5),
                    ((6+j)*s,2-j*5,7),((5+j)*s,1-j*5,7)],0,"c78d63")
    m.part("abdomen")
    for j in range(6):
        m.ell((0,-2-2.3*j,1-.38*j),(3.4-.33*j,2.4,3-.25*j),
              ["a25da1","cc83bb","efb2cb","c887ac","a65f9d","ffc78b"][j])
    m.part("ruff")
    m.ell((0,1,2),(5.3,5.7,4),"ffe1b3")
    for s, side in SIDES:
        for j in range(3):
            m.line((3*s,-j+1,4),((4+j)*s,-2-j,3),1,"fff4cd")
        m.ell((2*s,3,1),(3,3,3),"ffedc2")
    m.part("head")
    m.ell((0,6,4),(3.7,3.6,3.4),"714679")
    m.ell((0,8,4),(3.5,2.4,3),"efbfe0")
    for s, _ in SIDES:
        m.ell((s*2.6,6,6.3),(1.6,2,1.3),"362653*")
        m.ell((s*3,6,7),(1,1.5,.9),"ffab38!")
        m.put(s*3,7,8,"ffefb7!")
        m.line((s,4,6),(2*s,3,8),0,GILT)
    m.part("brooch")
    m.ball((0,1,6),1.85,GOLD)
    m.put(0,1,8,"f8de6a!")
    return m


def mana_leech():
    m = Model("mana_leech", .008)
    # Muscle rings follow a crook in 3D. Each band is a separate rigid part.
    arc = [(-14,17,8,8.7),(-14,20,5,8.5),(-13,23,2,8.1),(-11,26,0,8.3),
           (-8,29,-2,8.8),(-4,31,-4,9.0),(0,32,-6,9.2),(4,32,-7,9.1),
           (8,31,-8,8.6),(12,29,-9,8.2),(15,26,-9,7.8),(17,22,-8,7.3),
           (17,18,-6,6.6),(16,15,-3,5.8),(15,12,0,5.1),(15,9,3,4.4),
           (17,7,6,3.8),(20,6,8,3.2),(23,5,10,2.6),(25,3,12,1.9),
           (26,1,14,1.1)]
    for j, (x,y,z,r) in enumerate(arc):
        m.part("ring_%02d"%j)
        a, b = arc[max(0,j-1)], arc[min(j+1,len(arc)-1)]
        dx,dy,dz = [b[i]-a[i] for i in range(3)]
        u = hypot(dx,dy,dz)
        # The discs are perpendicular to the tangent. Staggered rows of scales
        # and a dorsal line of mana pearls catch the light around each bevel.
        for i in range(-10,11):
            for k in range(-10,11):
                for l in range(-10,11):
                    t=(dx*i+dy*k+dz*l)/u
                    if abs(t)>3.55:
                        continue
                    rad=sqrt(max(0,i*i+k*k+l*l-t*t))
                    if rad > r-.55*max(0,abs(t)-1):
                        continue
                    sunlight = (l*.55 + k*.85)/r
                    c = "652056*" if sunlight < .05 else "b72770*"
                    if sunlight < -.5:
                        c = "431b50*"
                    if sunlight > .52:
                        c = "d53d82*"
                    if abs(t)>1.5:
                        c = "6b1e56*" if sunlight > 0 else "391a47*"
                    elif t < -.45 and sunlight > .24:
                        c = "ea5987*"
                    if l > .55*r and k < -.3*r and j%2==0:
                        c = "e34c9e*"
                    m.put(x+i,y+k,z+l,c)
        if 2 < j < 16 and j%2 == 0:
            # little paired photophores embedded in the skin
            outward = hypot(dx,dy)
            if outward > 0:
                for v in (1,-1):
                    loc = (x-v*.58*r*dy/outward, y+v*.58*r*dx/outward, z+.8*r)
                    m.ball(loc,1.7,"762863")
                    m.ball((loc[0],loc[1],loc[2]+1),1.2,"3bc8ff!")
    m.part("sucker")
    cx, cy = -14, 17
    # Deep circular mouth with concentric lips, teeth, and a luminous throat.
    m.ell((cx,cy,11),(9.4,9.4,4.2),"a62d63*")
    for x in range(-10,11):
        for y in range(-10,11):
            d=hypot(x,y)
            if d > 9.65:
                continue
            if d < 7.4:
                m.box((cx+x,cy+y,11),(cx+x,cy+y,16),None)
                color = "200f38" if d<5.3 else "57204b"
                if d<3.1:
                    color = "1563bf*" if d>1.8 else "67e0ff!"
                m.put(cx+x,cy+y,11,color)
            else:
                color = "f45777*" if d<8.7 else "ae2857*"
                m.box((cx+x,cy+y,12),(cx+x,cy+y,15),color)
    for j in range(12):
        ang=2*pi*j/12
        c,s=cos(ang),sin(ang)
        m.ball((cx+7.45*c,cy+7.45*s,15),1.1,"ffc499")
        m.line((cx+7.3*c,cy+7.3*s,15),
               (cx+(4.5+j%2)*c,cy+(4.5+j%2)*s,14),0,"fff0ba")
        m.put(cx+8*c,cy+8*s,16,"ffe3a5")
    m.part("mana_stream")
    m.path([(-14,17,12),(-14,16,18),(-13,13,21),(-12,8,22),(-14,5,22)],1.2,"248efd!")
    m.path([(-14,17,13),(-13,16,19),(-12,13,22),(-11,8,23),(-13,5,23)],0,"b7faff!")
    m.ball((-14,4,22),1.65,"57cfff!")
    for loc in [(-17,7,22),(-15,11,23),(-9,4,20),(-14,1,22),(-18,3,18)]:
        m.put(*loc,"8aedff!")
    return m


def rune_snake():
    m = Model("rune_snake", .028)
    # Miniatures of Ordan's actual one-stroke school symbols (data/schools.json).
    stones = [
        ("fire", (-3,65,-3), "ff8533!", [(-3,-2),(-3,2),(0,0),(3,2),(3,-2)]),
        ("water", (-16,59,-4), "439aff!", [(-3,-1),(-2,1),(-1,1),(1,-1),(2,-1),(3,1)]),
        ("telekinesis", (-20,46,0), "d775ff!", [(2,2),(1,3),(-1,3),(-3,1),(-3,-1),(-1,-3),(2,-3)]),
        ("earth", (-9,37,4), "ffd079!", [(-2,-2),(-2,2),(2,2),(2,-2),(-2,-2)]),
        ("psychic", (5,34,4), "ff7ccf!", [(-3,0),(0,2),(3,0),(0,-2),(-3,0)]),
        ("ice", (17,27,1), "60eeff!", [(-3,-2),(0,3),(3,-2),(-3,-2)]),
        ("lightning", (17,14,-5), "fff24a!", [(-2,3),(2,3),(-2,-3),(2,-3)]),
        ("necromancy", (5,7,-3), "64ff9a!", [(-2,-3),(0,3),(2,-3),(-3,1),(3,1),(-2,-3)]),
        ("metal", (-8,6,1), "ade7ff!", [(-2,3),(-2,-1),(-1,-2),(1,-2),(2,-1),(2,3)]),
        ("air", (-20,7,7), "b6ffdf!", [(0,0),(1,0),(1,1),(-1,1),(-1,-1),(2,-1),(2,2),(-2,2),(-2,-2)])]
    prev = (11,66,3)
    for j, (_,loc,tint,_) in enumerate(stones):
        m.part("joint_%02d"%j)
        mid = tuple((a+b)/2 for a,b in zip(loc,prev))
        m.line(prev,loc,2.0,BRASS)
        m.ball(mid,3.1,GOLD)
        m.ball((mid[0],mid[1],mid[2]+2.8),1.15,tint)
        prev = loc
    m.part("rattle")
    m.path([prev,(-24,9,12),(-22,12,16),(-18,13,18)],2,GOLD)
    m.ball((-18,13,18),2.7,BRASS)
    m.line((-18,13,18),(-13,15,20),1,GILT)
    m.put(-12,16,20,"e3ffbc!")
    rocks = ["344069", "424574", "3c536b", "363451"]
    for j,(school,(x,y,z),tint,glyph) in enumerate(stones):
        m.part("stone_"+school)
        for u in range(-5,6):
            for v in range(-5,6):
                for w in range(-5,6):
                    a,b,c = sorted(map(abs,(u,v,w)),reverse=True)
                    if a+b>9 or a+b+c>12:
                        continue
                    col = rocks[j%4]
                    if a+b>=8:
                        col="71769a" if v>=0 else "494663"
                    if b+c>=6 and a>=4:
                        col=GILT if v>2 else GOLD
                    if a==5 and b<4:
                        col="25233c"
                    m.put(x+u,y+v,z+w,col)
        # Carve the same rune on all four sides.
        for axis in range(4):
            def face(u,v):
                dx,dz = [(u,5),(5,-u),(-u,-5),(-5,u)][axis]
                return x+dx,y+v,z+dz
            m.path([face(u,v) for u,v in glyph],0,tint)
            if school=="psychic":
                m.put(*face(0,0),tint)
    m.part("head")
    # Upper jaw, hood, eyebrows, and small swept-back golden horns.
    for z in range(-6,12):
        radius = 9-.5*max(0,z-2)-.7*max(0,-z-2)
        for y in range(-4,7):
            w = int(radius-.76*max(0,abs(y)-2)-.4*max(0,z+y-10))
            if w<0:
                continue
            c = "435075" if y<4 else "69799b"
            if y==-4 or y==4:
                c=GOLD
            if y==6:
                c="414a71"
            m.box((11-w,66+y,z+3),(11+w,66+y,z+3),c)
    for s,_ in SIDES:
        m.line((11+6*s,70,3),(11+10*s,75,-3),1.7,GOLD)
        m.line((11+10*s,75,-3),(11+11*s,77,-6),1,GILT)
        m.ell((11+s*6.5,67.5,10),(2.4,2.6,2.1),"1b1738")
        m.ell((11+s*6.5,67.5,11.4),(1.9,1.7,1.5),"fbb833!")
        m.line((11+s*7,67,13),(11+s*7,69,13),0,"311929")
        m.line((11+s*4,69,12),(11+s*9,71,7),1,GOLD)
        m.put(11+3*s,67,14,"251639")
    m.path([(11,73,13),(7,73,7),(11,73,1),(15,73,7),(11,73,13)],0,GILT)
    m.ball((11,73,7),2.1,"64f9ff!")
    m.part("jaw")
    m.ell((11,59,8),(6.5,1.9,6.7),"624761")
    m.ell((11,60,9),(6.1,1.2,6.5),"bb5074")
    for s,_ in SIDES:
        m.line((11+4*s,63,12),(11+4*s,61,13),1,"ffde97")
        m.put(11+4*s,60,13,"fff0ba")
    m.part("tongue")
    m.path([(11,61,10),(11,61,16),(12,59,21)],.7,"ff4868!")
    for s,_ in SIDES:
        m.line((12,59,21),(12+s*2,57,24),0,"ff4868!")
    return m


def alchemy_toad():
    m = Model("alchemy_toad", .021)
    leaf, moss, grass, lime = "29543e","478147","77ab4d","bdd75f"
    purple, velvet = "462c62","76459c"
    m.ell((0,17,-3),(21,15.6,17),moss)
    m.ell((0,15,-7),(19,14,15),leaf)
    for s, side in SIDES:
        m.part("haunch_"+side)
        m.ell((21*s,11,-5),(10.6,10.6,13),moss)
        m.ell((23*s,12,-3),(8,9,12),grass)
        m.ell((23*s,7,-6),(7,4.4,12),leaf)
        m.ell((23*s,4,1),(6.5,3.4,11),moss)
        for x,y,z in ((24,17,5),(29,14,4),(28,17,-2),(30,12,-9),(25,20,-6)):
            m.ball((x*s,y,z),1.85,moss)
            m.put((x+1)*s,y+1,z,lime)
        for j in range(3):
            tip=((24+j*4)*s,1,15-j*3)
            m.line((24*s,3,6),tip,1.5,moss)
            m.ell(tip,(2,1.2,2.4),"e5b55b")
        m.part("arm_"+side)
        m.line((13*s,21,4),(21*s,16,9),4.6,moss)
        m.line((21*s,16,9),(17*s,4,15),4.1,grass)
        m.line((19*s,15,11),(15*s,6,16),1.9,lime)
        m.ell((17*s,3,16),(5.2,2.6,5),grass)
        for j in range(3):
            tip=((14+4*j)*s,1,23-abs(j-1))
            m.line((17*s,3,16),tip,1.75,"a3bf4a")
            m.ell(tip,(2.2,1.35,2.4),"f7ca6e")
            m.put(tip[0],2,tip[2]+1,"ffe6a1")
        # A cloth stole leaves the front of the jar exposed.
        m.part("stole_"+side)
        m.ell((14*s,24,-6),(8,8,11),purple)
        m.ell((17*s,24,1),(5.4,6.2,8.4),velvet)
        m.path([(7*s,26,13),(14*s,24,10),(19*s,23,8),(22*s,24,2),
                (21*s,25,-9),(18*s,25,-14),(6*s,25,-17)],1,GOLD)
        m.path([(7*s,30,11),(16*s,29,7),(20*s,29,1),(17*s,29,-10),
                (9*s,29,-14)],1,GILT)
        m.ball((19*s,25,7),2.3,GOLD)
        m.ball((20*s,26,8),1.4,"88e0e6!")
    m.part("collar")
    m.ell((0,27,0),(20,5,16),purple)
    m.ell((0,28,1),(20,3,16),velvet)
    # The bottle is opaque voxel art. Reflections on both sides and a meniscus
    # distinguish the glass shell from its replaceable potion.
    m.part("jar")
    m.ell((0,14,11),(14.6,13.6,14.6),"6c5373*")
    for (x,y,z) in list(m.cells):
        if m.cells[(x,y,z)][1]!="jar":
            continue
        if y>=17:
            if y==17:
                c="ffed9a!"
            elif y==18:
                c="fbb94c*"
            elif y<=21:
                c="ac6a5f*"
            else:
                c="805669*"
        else:
            c="ff9c13*" if y>10 else "e05b16*"
            if abs(x)>11 or y<6:
                c="a74328*"
        if abs(x)>13 or y in (1,2):
            c="704960*"
        m.put(x,y,z,c)
    m.part("glints")
    def surface(x,y):
        return (x,y,11+int(14.6*sqrt(max(0,1-(x/14.6)**2-((y-14)/13.6)**2))))
    for s, _ in SIDES:
        for x,y in [(10,22),(11,21),(11,20),(12,20),(12,19),(12,18),(13,16),
                    (13,15),(13,13),(13,11),(12,9),(11,7),(10,6),(8,5)]:
            m.put(*surface(s*x,y),"ffddad" if y<17 else "fff4d5!")
    for x,y in [(-8,21),(-8,20),(-7,21),(-6,21),(-9,19),(-9,15),(-8,14),
                (1,19),(10,17),(10,16),(10,15)]:
        m.put(*surface(x,y),"ffe1aa!")
    for x,y,r in [(-4,9,2), (5,13,2), (0,15,1), (7,7,1), (1,6,1), (-6,14,1),
                  (-2,21,1), (5,20,1)]:
        for dx in range(-r,r+1):
            for dy in range(-r,r+1):
                if r-.5 < hypot(dx,dy) < r+.45:
                    m.put(*surface(x+dx,y+dy),"fff2a1!" if dy>=0 else "fbbe37")
    m.part("jar_rim")
    for y,w,c in [(24,9,BRASS),(25,9,GOLD),(26,8,BRASS),(27,9,GILT),(28,9,GOLD)]:
        m.ell((0,y,11),(w,.5,w),c)
    m.part("charm")
    m.path([(7,27,16),(12,24,17),(15,21,17),(15,18,17)],.75,GILT)
    m.line((15,17,17),(15,14,17),2,BRASS)
    m.path([(15,19,18),(18,16,18),(15,13,18),(12,16,18),(15,19,18)],0,GOLD)
    m.ball((15,16,19),1.45,"84f6db!")
    m.part("head")
    m.ell((0,33,1),(18.6,8.7,14.6),moss)
    m.ell((0,32,5),(17,6,13.4),grass)
    m.ell((0,29,6),(15.6,3.5,12.9),"e7c97a")
    m.ell((0,31,6),(17,2.6,13),"3a3626")
    m.ell((0,33,6),(17,3.5,13.6),"98bb4d")
    m.ell((0,36,5),(14.2,4.8,11.3),grass)
    m.ell((0,34,14),(8,3.7,5.3),"97b947")
    for s, side in SIDES:
        m.ell((10*s,37,5),(7,7.2,8.2),grass)
        m.ell((10*s,39,7),(6.6,6,7),moss)
        m.ell((10*s,40,7),(6.2,5.6,6),grass)
        m.ell((4*s,35,18),(1.4,.95,1.1),leaf)
        for x,y,z in [(14,35,12),(15,36,10),(7,37,13),(16,33,11),(16,37,5),(4,40,8)]:
            m.ball((x*s,y,z),1.2,lime)
        m.part("eye_"+side)
        m.ball((10*s,39,11),5.15,leaf)
        m.ell((10*s,39,12),(4.7,4.6,4.6),"f4a532*")
        m.ell((10*s,39,13),(4.2,3.8,4.1),"ffcd4d*")
        m.ell((10*s,39,15),(3.9,1.55,3),"271d37*")
        m.ell((9*s,40,17),(1.2,1.2,1.1),"fff4d5!")
        m.line((6*s,42,13),(13*s,44,10),1.5,lime)
    return m


def build():
    return [glyph_moth(), mana_leech(), rune_snake(), alchemy_toad()]
