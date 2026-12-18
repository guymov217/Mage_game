"""Ordan: the Living Bell, the Ink Whale, and the Devouring Cloud."""
from math import atan2, cos, sin, pi, tau, sqrt, hypot, exp, floor
from random import Random

from vox import Model


def _lerp(stops, x):
    for (a, b), (c, d) in zip(stops, stops[1:]):
        if x <= c:
            return b + (d - b) * (x - a) / (c - a)
    return stops[-1][-1]


def _bell():
    m = Model('living_bell', .043)
    gold, glint, copper, bronze = 'df9636~', 'ffd681~', 'a76024~', '663623~'
    umber, wood, maple = '412836', '69392e', '996044'
    lapis, violet, amethyst = '331e51', '532377', '7639a1'
    light, fire = 'fff19e!', 'ffa322!'
    # A wall mounting, the carved oak arm and its arch.
    m.part('corbel')
    m.box((-34,30,-3),(-29,58,3),umber)
    for z in (-3,3):
        m.box((-33,32,z),(-30,57,z),wood)
        m.line((-33,32,z),(-33,57,z),0,maple)
    m.box((-34,52,-2),(4,57,2),wood)
    m.box((-34,57,-2),(4,57,2),maple)
    for z in (-3,3):
        m.box((-32,54,z),(3,56,z),umber)
        m.box((-33,55,z),(4,56,z),wood)
        m.line((-32,56,z),(3,56,z),0,maple)
        m.path([(-27,55,z),(-13,55,z),(-12,54,z),(-7,54,z)],0,umber)
    for x in (-32,-28,-4,3):
        m.box((x,52,-3),(x+1,57,3),copper)
        m.box((x,57,-3),(x+1,57,3),gold)
        for s in (-1,1):
            m.line((x,53,3*s),(x,56,3*s),0,gold)
            m.put(x,55,4*s,glint)
            m.put(x+1,53,3*s,bronze)
    for y in (31,36,50):
        m.box((-35,y,-4),(-28,y+1,4),copper)
        m.box((-35,y+1,-4),(-28,y+1,4),gold)
        m.put(-32,y+1,5,glint)
    arch = [(-29,34,0),(-25,41,0),(-20,46,0),(-13,50,0),(-6,52,0)]
    m.path(arch,2,umber)
    for z in (-2,2):
        m.path([(x,y,z) for x,y,_ in arch],0,gold)
        m.path([(x,y-1,z) for x,y,_ in arch],0,copper)
    m.path([(-29,42,0),(-27,48,0),(-24,50,0),(-21,49,0),(-21,47,0),
            (-23,46,0),(-24,47,0)],.9,copper)
    m.path([(-29,48,0),(-25,52,0)],1.3,wood)
    m.ball((-24,47,1),1.25,glint)
    # Velvet banner and flanking tassels.
    m.part('pennant')
    m.box((-38,30,0),(-26,31,1),copper)
    m.box((-38,31,1),(-26,31,1),glint)
    for x in range(-37,-26):
        u = abs(x+32)
        y0 = 7 + u
        m.line((x,y0,1),(x,30,1),0,[violet,amethyst,violet,lapis,violet,gold][u])
        m.line((x,y0,1),(x,y0+1,1),0,gold if u % 2 else glint)
    for s in (-1,1):
        for x0 in (-38,-26):
            m.ball((x0,31,0),1.4,gold)
        m.path([(-32,25,1+s),(-29,20,1+s),(-32,15,1+s),(-35,20,1+s),(-32,25,1+s)],0,gold)
        m.line((-32,18,1+s),(-32,22,1+s),0,glint)
        m.line((-33,20,1+s),(-31,20,1+s),0,glint)
        m.put(-32,20,1+s,light)
    for x,y in [(-38,9),(-26,6),(-32,2)]:
        m.line((x,y+2,1),(x,7 if x==-32 else 31,1),0,copper)
        m.ball((x,y+2,1),1.3,glint)
        m.box((x-1,y-1,0),(x+1,y+1,2),gold)
        m.put(x,y,2,glint)
    # Suspension rings alternate planes.
    m.part('yoke')
    for i in range(2):
        for j in range(48):
            a = j*tau/48
            d = round(cos(a)*3)
            m.ball((d*(1-i),50-i*5+round(3*sin(a)),d*i),1,
                   gold if sin(a)>.1 else copper)
    # Distances are measured from the crown along the slanted bell axis.
    m.part('shell')
    dx,dz = .30,.57
    dy = -sqrt(1-dx*dx-dz*dz)
    k = sqrt(1-dx*dx)
    rim = [(0,5),(1,7),(2,8),(3,8),(3.7,10),(5,11),(7,12),
           (9,12),(11,11.7),(17,12.6),(20,13.5),(22,14.6),
           (23,15.7),(24,15.7),(26,17),(28,19),(30,20),(31,20)]
    for x in range(-16,32):
        for y in range(4,46):
            for z in range(-13,41):
                h = dx*x + dy*(y-42) + dz*z
                if h<0 or h>31: continue
                u = (x-h*dx)/k
                v = ((y-42)*dz-z*dy)/k
                r = hypot(u,v)
                R = _lerp(rim,h)
                if r>R or (h>4 and r<R-2.45): continue
                # Compasses engraved into alternating enamel panels.
                ph = (atan2(u,v)*6/pi+.5)%2 - 1
                groove = abs(ph)
                line = abs((h-15)/5) + abs(ph)*1.17
                if r < R-1.45 and 4<h<29:
                    color = ['422431~','532b2b~','66372a~'][min(2,int(h/10))]
                    if groove > .91: color = '361e2a~'
                elif h<3.5 or 6.2<h<8.1 or 22<h<23.8 or h>28.8:
                    color = gold if groove < .87 else copper
                    if 6.2<h<7.1 or 22<h<22.8 or h>30.15: color = glint
                elif 8.1<h<9.2 or 20.6<h<21.6 or 27<h<28:
                    color = copper
                elif 9.2<h<20.6:
                    color = '3b2939~' if groove>.85 else '5a3d44~'
                    if .81<line<1.10: color = gold
                    if abs(h-15)<.6 and groove>.7: color = glint
                    if abs(h-15)<.75 and groove<.32 or abs(h-15)<2.25 and groove<.11:
                        color = light
                else:
                    color = '7c4c3d~' if groove<.85 else bronze
                m.put(x,y,z,color)
    # Separate moving striker with a faceted amber core inside a gilded cage.
    m.part('clapper')
    def rod(t):
        return (round((dx+.102)*t),round(42+(dy+.081)*t),round((dz+.07)*t))
    m.line(rod(2),rod(37),1.45,copper)
    for i in (12,20,27,33):
        m.ball(rod(i),2.1,gold)
    a,b,c = rod(37)
    m.ball((a,b,c),4.6,fire)
    m.ball((a,b,c),3.4,light)
    for j in range(4):
        p,q = round(4*sin(j*pi/2)),round(4*cos(j*pi/2))
        m.path([rod(33),(a+p,b+2,c+q-1),(a+p,b-2,c+q+1),rod(42)],0,gold)
    m.ball(rod(42),1.95,glint)
    m.ball(rod(43),1.15,light)
    m.part('sound')
    # Fragments of two concentric wavefronts at the lip.
    for radius,start,end in [(24,.08,.92),(26,.32,.68),(23,3.15,3.75),(26,3.34,3.67)]:
        for i in range(round(start*radius),round(end*radius)+1):
            a=i/radius
            m.put(9+radius*cos(a),18+radius*sin(a),18-5*sin(a),light if i%5==1 else fire)
    return m


def _whale():
    m = Model('ink_whale', .094)
    rng = Random(8171)
    pitch, deep, ink, royal, iris, blue, ice = (
        '070923*','10143a*','15226a*','1b35a9*','384fc7*','4b89ea*','97e4ff*')
    shine, eye = '83edff!', 'edfdff!'
    throat = ['333a87*','5861a8*','878ed4*','acb6f0*','d1ddfa*']
    # A single cubic backbone, starting below the spill and breaching in an arc.
    m.part('whale')
    spine = []
    for i in range(221):
        t=i/220
        v=1-t
        x=-10*v**3-132*t*v*v+12*t*t*v+44*t**3
        y=3*v**3+108*t*v*v+180*t*t*v+82*t**3
        spine.append((x,y))
    depth = [(0,3.7),(.18,3.9),(.39,6),(.53,9),(.65,12.3),(.76,13.6),
             (.82,13),(.87,12.3),(.93,10),(.97,6.4),(.993,3.5),(1,1)]
    breadth = [(0,4.4),(.18,4.2),(.38,6),(.53,8.7),(.65,11.9),(.78,13.2),
               (.83,13),(.89,11.6),(.94,9.1),(.974,5.7),(.993,3),(1,1)]
    for x in range(-31,46):
        for y in range(1,90):
            idx = min(range(len(spine)), key=lambda i:
                      (spine[i][0]-x)**2+(spine[i][1]-y)**2)
            t=idx/220
            u,v=spine[idx]
            h=hypot(x-u,y-v)
            H=_lerp(depth,t)
            if h>H: continue
            u0,v0=spine[max(idx-1,0)]
            u1,v1=spine[min(idx+1,220)]
            s=h/H * (1 if (y-v)*(u1-u0) > (x-u)*(v1-v0) else -1)
            W=_lerp(breadth,t)
            # The lip rises to meet the tip of the rostrum.
            lip = -.24 + max(0,t-.80)*1.5 + .035*cos(33*t)
            groove = .78 < t and abs(s-lip) < .105
            w = W * sqrt(1-s*s) - (.65 if groove else 0)
            for z in range(-floor(w),floor(w)+1):
                # Longitudinal throat pleats take the highlights of the spill.
                white = min(lip-.10,-.60 + .31*t + .025*sin(60*t))
                if s < white:
                    stripe = cos(22.0*atan2(z/W,-s))
                    value = (1 if t<.52 else 2) + (.8 if t>.78 else 0) + stripe*1.27
                    color = throat[max(0,min(4,round(value)))]
                    if t<.42: color = blue if stripe>-.2 else iris
                elif groove:
                    color = pitch
                else:
                    wave = sin(29*s+4*sin(11*t)+1.6*cos(6*s))
                    color = [pitch,deep,ink,royal,iris][max(0,min(4,round(.94+1.45*s+.66*wave)))]
                    if s>.80 and sin(40*t+7*s)>-.05: color=iris
                    if s>.95: color=blue if t>.45 else iris
                    if .81<t and -.19<s-lip<-.08: color=ink
                    if .15<s<.91 and rng.random()<.012: color=blue
                m.put(x,y,z,color)
    # Humpback tubercles along the ridge of the rostrum.
    for j in range(6):
        i=round((.73+j*.043)*220)
        u,v=spine[i]
        a=_lerp(depth,i/220)
        for s in (-1,0,1):
            h=a*(1 if s==0 else .77)
            p=round(u-.51*h),round(v+.85*h),round(a*.57*s)
            m.ball(p,1.6,royal if s else iris)
            m.put(p[0],p[1]+1,p[2],ice)
    for s,side in [(-1,'far'),(1,'near')]:
        m.part('eye_'+side)
        x,y,z = 20,67,13*s
        m.ell((x,y,z),(3.7,3.3,1.5),pitch)
        m.path([(x-4,y,z),(x-2,y+3,z),(x+1,y+4,z),(x+4,y+3,z)],0,royal)
        m.ell((x,y,z+s),(2.4,2.15,1.2),iris)
        m.ell((x,y,z+2*s),(1.5,1.5,.7),shine)
        m.put(x,y+1,z+2*s,eye)
    # Each flipper is lofted across its leading and trailing edges.
    def flipper(name, stations, thickness):
        m.part(name)
        for i,(a,b) in enumerate(zip(stations,stations[1:])):
            for j in range(41):
                t=j/40
                x,y,z,breadth=[u+t*(v-u) for u,v in zip(a,b)]
                along=(i+t)/(len(stations)-1)
                for k in range(-32,33):
                    d=k/32
                    h=d*breadth
                    width=thickness*sqrt(1-d*d)*(.95-.53*along)
                    if name=='dorsal':
                        A=(x,y+h,z-width)
                        B=(x,y+h,z+width)
                    else:
                        A=(x+h,y+h*.16,z-width)
                        B=(x+h,y+h*.16,z+width)
                    c = (iris if d>.68 else royal if d>.05 else ink if d>-.7 else deep)
                    if name!='dorsal' and d<-.3: c = throat[1+int(-d*2)]
                    if d>.86: c=blue
                    m.line(A,B,0,c)
    flipper('dorsal',[(-5,59,0,5),(-13,65,-1,6),(-23,69,0,5.7),
                      (-33,70,3,4.6),(-40,70,6,3),(-47,67,9,.5)],3.3)
    flipper('fin_far',[(9,58,-9,4.4),(12,54,-17,6),(14,48,-23,5.6),
                         (17,41,-25,3.8),(18,34,-27,1.1)],2.7)
    flipper('fin_near',[(9,58,9,4.4),(9,55,17,5.4),(8,49,23,5.8),
                          (6,42,27,4.6),(5,35,30,2.4),(4,31,31,.5)],2.8)
    # Heavy ink running off fins, still connected by narrow filaments.
    def drip(x,y,z,length,size):
        m.line((x,y,z),(x,y-length,z),0,ink)
        m.ell((x,y-length,z),(size,size*1.48,size),ink)
        m.put(x,y-length+1,z+round(size),blue)
        m.put(x,y-length,z+round(size),ice)
    m.part('drips')
    for drop in [(-46,67,9,9,1.95),(-35,66,4,6,1.35),(-26,65,1,4,.96),
                 (4,32,31,6,1.38),(11,46,25,8,1.05),(18,36,-27,5,1.2),
                 (20,54,0,7,1.22),(25,58,1,5,.93),(-12,39,5,8,1.1)]:
        drip(*drop)
    for p in [(1,51,24),(5,40,30),(8,43,29),(10,51,26),(-23,75,0),(-36,74,4)]:
        m.ball(p,1.5,royal)
        m.put(p[0],p[1]+1,p[2]+1,ice)
    # Concentric ridges from the breach in a spreading irregular stain.
    m.part('ink_pool')
    for x in range(-36,23):
        for z in range(-25,26):
            r=hypot(x+7,1.26*z)
            a=atan2(z,x+7)
            R=24+2*sin(5*a+.4)+1.5*cos(8*a)+1.25*sin(13*a-.2)
            if r>R: continue
            H=1+max(0,4.6-.30*r)+sin(1.3*r+.6*sin(4*a))*.66
            c=ink if H<2 else royal
            if H>3: c=blue if H>4 else iris
            if H<1.2 or r>R-1: c=pitch
            m.line((x,0,z),(x,H,z),0,c)
    m.part('splash')
    for j in range(12):
        a=tau*j/12+.32
        R=rng.uniform(19,31)
        H=rng.uniform(10,22)
        if j in [2,7,11]: H*=1.45
        for i in range(36):
            t=i/35
            r=8+(R-8)*t*t
            b=a+.32*(1-t)
            x,y,z=-7+r*cos(b),1+H*(t-.16*t**3),r*.81*sin(b)
            w=4.3*(1-t)**2+.76
            m.ball((x,y,z),w,pitch if j%2 else deep)
            m.ball((x-.58*w*cos(b),y+.45*w,z-.58*w*sin(b)),w*.65,royal)
            m.put(x-w*cos(b),y+w*.7,z-w*sin(b),ice if i%15==0 else iris)
        w=rng.choice([1.5,1.9,2.35])
        m.ball((x,y,z),w,ink)
        m.put(x,y+.5*w,z+w*.65,blue)
        m.put(x,y+.7*w,z+w*.44,ice)
    for i in range(24):
        a=rng.random()*tau
        R=rng.uniform(23,34)
        x,y,z=-7+R*cos(a),rng.uniform(4,32),.8*R*sin(a)
        r=rng.choice([.55,1.1,1.65])
        m.ball((x,y,z),r,royal if i%3 else ink)
        m.put(x,y+r*.6,z+r*.6,ice if i%4==0 else blue)
    return m


def _cloud():
    m = Model('devouring_cloud', .092)
    rng = Random(802)
    fog=['1b1436','251e47','332b5d','473b76','5d4b90','7261a1','8b76c2','aa91e7']
    ions=['33145b','561579','912dca','bd38fc!','f079ff!','ffc5ff!','fff7ff!']
    # Large buoyant towers of cloud with progressively smaller curling lobes.
    m.part('thunderheads')
    puffs=[(0,55,-2,23),(-18,52,0,17),(21,53,0,15),(3,69,-2,15),
           (-18,66,-2,14),(15,68,-3,12),(-27,61,-1,10),(28,60,0,11),
           (28,45,1,11),(-28,43,1,9),(-16,37,-1,10),(14,37,1,12),
           (-2,33,0,10),(-2,76,1,10),(33,52,-1,8),(-34,54,1,8)]
    for i,(x,y,z,r) in enumerate(puffs):
        m.ell((x,y,z),(r,r,.82*r),fog[3])
        for j in range(13):
            a=tau*(j+rng.random())/13
            b=rng.uniform(-.9,.9)
            X=x+cos(a)*r*.78*cos(b)
            Y=y+sin(a)*r*.78*cos(b)
            Z=z+sin(b)*r*.75
            q=rng.uniform(.29,.5)*r
            m.ell((X,Y,Z),(q,q,q*.9),fog[2])
            for _ in range(4):
                c=a+rng.uniform(-1.3,1.3)
                m.ball((X+q*.8*cos(c),Y+q*.8*sin(c),Z+q*rng.uniform(-.6,.6)),
                       q*rng.uniform(.3,.49),fog[4])
    for (x,y,z) in m.cells:
        bands=.7*sin(.55*x+.3*z)+.8*sin(.55*y-.33*z)+.4*cos(x*.9+y*.4)
        i=(y-30)/11+bands+(.6 if (x,y+1,z) not in m.cells else -.25)
        m.put(x,y,z,fog[max(0,min(7,round(i)))])
    # The eye of the squall is a conical cavity. Curl its lip into six
    # interleaved ridges and light each inner edge from the captive spell.
    for x in range(-25,39):
        for y in range(23,83):
            u=x-7
            v=(y-52)*1.06
            r=hypot(u,v)
            angle=atan2(v,u)
            phase=(6*angle+14.5*sqrt(r+1))/tau
            frac=phase-floor(phase)
            curl=sin(frac*pi)**.66
            sweep=25+1.8*sin(angle*6+2.2)+.9*sin(angle*13)
            if r>sweep+3: continue
            twist = .46*sin(x*.76+y*.58)+.4*cos(x*1.6-y*.61)
            lip = 9+18*(1-exp(-r*.1))+(.14*r+1.5)*curl
            lip -= max(0,r-sweep+6)*1.25 + .24*u+.15*v
            if r>sweep: lip -= (r-sweep)*1.7
            front = round(lip+twist)
            if r<sweep-3:
                for z in range(front+1,34):
                    m.cells.pop((x,y,z),None)
            m.part('vortex')
            power = 1+2.6*curl+twist+v*.055
            dark = fog[min(6,max(0,round(power)))]
            for z in range(1,front+1):
                if r>sweep-3 and (x,y,z) in m.cells: continue
                c=dark
                if r<3.6: c=ions[6 if r<2.2 else 4]
                elif r<6: c=ions[5 if frac<.42 else 3 if frac<.68 else 2]
                elif r<10: c=ions[4 if frac<.22 else 2 if frac<.62 else 1]
                elif r<15: c=ions[3 if frac<.12 else 2 if frac<.34 else 0]
                elif r<21 and frac<.19: c=ions[2 if r<18 and frac<.1 else 1]
                elif frac<.105: c=fog[0]
                elif r<21 and frac<.3: c=fog[1]
                m.put(x,y,z,c)
    # Lightning follows the curved surface. Link adjacent columns at cliffs.
    zfront={}
    for x,y,z in m.cells:
        zfront[x,y]=max(zfront.get((x,y),-50),z)
    def crack(points):
        path=[]
        for (x,y),(u,v) in zip(points,points[1:]):
            n=max(abs(u-x),abs(v-y))
            for j in range(n):
                a,b=round(x+(u-x)*j/n),round(y+(v-y)*j/n)
                if (a,b) in zfront:
                    path.append((a,b,zfront[a,b]+1))
        for x,y,z in path:
            for dx,dy in [(1,0),(0,-1),(-1,0),(0,1)]:
                if (x+dx,y+dy) in zfront:
                    m.put(x+dx,y+dy,zfront[x+dx,y+dy],ions[2])
        m.path(path,0,ions[4])
        for j,p in enumerate(path):
            if j%4<2: m.put(*p,ions[5])
    m.part('surface_arcs')
    for chain in [
            [(-9,83),(-7,79),(-9,76),(-6,72),(-16,70),(-16,66),(-24,61),(-26,54),(-36,50)],
            [(-8,73),(-1,73),(1,70),(7,69)], [(-17,66),(-23,69),(-27,67)],
            [(16,83),(20,78),(19,74),(23,72),(23,67),(28,65),(29,60),(35,58),(38,51)],
            [(23,67),(19,64),(20,61)], [(37,50),(34,43),(29,44),(26,38),(21,38),(20,33)],
            [(-29,44),(-24,41),(-20,43),(-16,39),(-12,39),(-6,36),(0,37),(6,39),(7,44),(9,44)],
            [(-15,39),(-13,35),(-16,31)], [(6,40),(2,34),(2,31),(-4,30),(-5,25)]]:
        crack(chain)
    # A forked main bolt, accompanied by hairline branches of varying depth.
    m.part('bolt')
    strike=[(7,40,30),(3,33,26),(4,30,23),(-4,29,19),(-6,22,16),
            (-12,18,13),(-10,13,10),(-16,10,9),(-17,7,6),(-23,1,4)]
    m.path(strike,1,ions[3])
    m.path([(x,y,z+1) for x,y,z in strike],0,ions[6])
    for ps in [
            [(-6,22,16),(0,19,16),(-1,16,15),(5,12,18),(7,13,18),(11,7,16)],
            [(-12,18,13),(-20,17,10),(-22,13,7),(-28,12,6),(-33,7,6)],
            [(-15,10,9),(-12,6,11),(-14,2,13)],
            [(-25,39,8),(-32,33,8),(-31,30,9),(-36,29,9),(-41,22,7),(-40,20,6)],
            [(-31,30,9),(-29,25,11),(-31,21,10)],
            [(29,43,13),(32,36,15),(29,34,15),(30,30,16),(25,28,17),(21,22,15)],
            [(31,36,15),(36,33,18),(37,30,17),(40,29,17)]]:
        m.path(ps,0,ions[4])
    for _ in range(30):
        x=rng.randrange(-35,36)
        y=rng.randrange(10,32)
        z=rng.randrange(-5,14)
        m.put(x,y,z,rng.choice(ions[1:5]))
    return m


def build():
    return [_bell(), _whale(), _cloud()]
