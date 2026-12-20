"""Academy greenhouse creatures and the Moth Mother."""
from math import cos, sin, pi, sqrt, dist, atan2, hypot, ceil
from random import Random
from vox import Model

TAU = pi * 2
BARK = ['352139', '502930', '723B2B', '965735', 'B5723E', 'E9A858']
MOSS = ['243F38', '285741', '437340', '6E9737', '9FB837', 'CAD945']
GOLD = ['5C3035~', '9C4A27~', 'D88931~', 'F5BB4F~', 'FFE497~']


def _curve(knots):
    """Sample a 3D Catmull-Rom curve with varying brush width."""
    for i, b in enumerate(knots[:-1]):
        a, c, d = knots[max(0,i-1)], knots[i+1], knots[min(i+2,len(knots)-1)]
        n = max(2, ceil(dist(b,c)*1.7))
        for j in range(n):
            t = j/n
            yield tuple(q+.5*t*(r-p+t*((2*p-5*q+4*r-s)+t*(3*(q-r)+s-p)))
                        for p,q,r,s in zip(a,b,c,d))
    yield tuple(knots[-1])


def _stroke(m, knots, color):
    for x,y,z,r in _curve(knots):
        if r < 0.85:
            m.put(x,y,z,color)
        else:
            m.ball((x,y,z),r,color)


def _branch(m, knots, twist=2.0, strands=6):
    """Carve raised, twisting strips of bark following each branch."""
    samples = list(_curve(knots))
    for x,y,z,r in samples:
        if r < 0.85:
            m.put(x,y,z,BARK[2])
        else:
            m.ball((x,y,z),r,BARK[1])
    for j in range(strands):
        color = BARK[[2,4,2,3,2,4,3][j%7]]
        for i, (x,y,z,r) in enumerate(samples):
            if r < 1.35:
                continue
            x0,y0,z0,_ = samples[max(i-2,0)]
            x1,y1,z1,_ = samples[min(i+2,len(samples)-1)]
            a = atan2(y1-y0,x1-x0)
            b = atan2(z1-z0,hypot(y1-y0,x1-x0))
            theta = twist*i/len(samples)+j*TAU/strands
            u = .87*r*cos(theta)
            v = .87*r*sin(theta)
            p = (x-u*sin(a)-v*sin(b)*cos(a),y+u*cos(a)-v*sin(b)*sin(a),z+v*cos(b))
            width = .47*r*abs(sin(2.55+j*.09))**.35 if j<6 else .3*r
            if width >= .9:
                m.ball(p,width,color)
            else:
                m.put(*p,color)


def _leaf(m, p, direction, size):
    """Folded pointed leaf with a central rib and contrasting planes."""
    x,y,z = p
    dx,dy,dz = direction
    for i in range(size+1):
        t=i/size
        w=round(sin(t*pi)*size*.26)
        for j in range(-w,w+1):
            c = MOSS[5 if j==0 else (4 if j>0 else 3)]
            m.put(x+dx*t-dy*j*.11,y+dy*t+sin(t*pi)*1.4+j*.67,z+dz*t+abs(j)*.35-j*.55,c)


def _root_fan(m, origin, lengths, scale, rng):
    x0,y0,z0 = origin
    for i,l in enumerate(lengths):
        a = i*TAU/len(lengths)+.32
        bend = rng.uniform(-.65,.65)
        points = [(x0,y0,z0,4.6*scale)]
        for t, turn, lift, r in [(.34,.05,.42,3.8),(.6,.17,.27,2.5),(.8,bend,.12,1.5),(1,bend,.05,0)]:
            x = x0+cos(a+turn)*t*l
            z = z0+sin(a+turn)*t*l
            points.append((x, max(lift*y0,r*scale), z, r*scale))
        _branch(m,points,1.8,4)
        if l>18:
            x,y,z,r = points[2]
            _stroke(m,[(x,y,z,r*.62),(x+4*cos(a),2,z+4*sin(a),1.35),
                       (x+9*cos(a-bend-.5),0,z+9*sin(a-bend-.5),0)],BARK[3])


def root_lurker():
    m=Model('root_lurker', .04)
    rng=Random(915)
    m.part('root_fan')
    _root_fan(m,(-7,8,0),[20,15,12,18,14,17,19,11],.82,rng)
    m.part('snare')
    stalk=[(-7,3,0,5.4),(-5,12,1,5),(6,20,-1,4.6),(13,29,-4,4.3),
           (12,38,-3,3.9),(5,44,0,3.3),(-4,43,3,2.8),(-10,37,6,2.2)]
    _branch(m,stalk,4.7,7)
    # Spiralling green runner, inlaid sap and long recurved talon.
    _stroke(m,[(-10,5,3,1.5),(-7,11,6,1.7),(4,17,0,1.7),(8,20,-5,1.6),
               (16,27,-5,1.6),(15,35,1,1.6),(10,40,1,1.4),(7,47,-2,1.4),
               (-2,46,0,1),(-6,42,6,.6)], MOSS[2])
    _stroke(m,[(-11,4,4,.8),(-7,11,7,.9),(4,18,1,.8),(8,21,-5,.6)], MOSS[4])
    _stroke(m,[(-9,39,6,2.4),(-11,35,7,2.1),(-10,31,9,1.4),(-6,30,11,0)], 'DC843D')
    _stroke(m,[(-10,39,7,1.2),(-12,35,8,1.1),(-10,31,10,.86),(-6,30,11,0)], 'FFE49B')
    m.part('thorns')
    for p, v in [((-9,11,2),(-6,4,2)),((0,18,2),(-5,6,1)),((8,18,0),(2,-5,2)),
                 ((14,26,-1),(6,-3,2)),((10,29,-1),(-4,2,4)),((15,36,-3),(5,4,1)),
                 ((7,43,1),(1,7,1)),((0,45,2),(-3,5,-1)),((-7,42,4),(-4,4,0)),
                 ((-3,15,5),(-1,3,5))]:
        x,y,z=p
        dx,dy,dz=v
        q=(x+dx*.6,y+dy*.38,z+dz*.51)
        tip=(x+dx,y+dy,z+dz)
        _stroke(m,[(*p,2.2),(*q,1.55),(*tip,0)],'C76B20')
        m.line((q[0],q[1]+1,q[2]+1),tip,0,'FFCF61')
        m.put(*tip,'FFF6B1!')
    m.part('shoots')
    for base, vec, n in [
        ((-9,9,2),(-8,8,-3),10),((-11,10,3),(-9,2,3),9),
        ((-11,8,4),(-7,-3,6),8),((12,26,0),(10,5,3),10),((15,26,1),(8,-2,7),8),
        ((16,28,-1),(6,8,2),8),((9,40,-1),(7,7,-4),7),
        ((4,43,2),(-2,-6,5),7),((0,43,2),(-5,-2,6),6),
        ((3,16,4),(5,-6,4),7),((8,20,2),(8,2,4),8),((-6,41,6),(-7,-1,-2),7)]:
        _leaf(m,base,vec,n)
    return m


def _crown(m, p, r, rng):
    """Layered green foliage with warm chartreuse tips and white blooms."""
    x,y,z=p
    m.ell(p,(r,.70*r,.84*r), MOSS[1])
    for j in range(18):
        a=j*2.4
        t=j/17
        b=t*2.32-.97
        px=x+cos(a)*r*.77*cos(b)
        py=y+.61*r*sin(b)
        pz=z+sin(a)*r*.71*cos(b)
        size=r*rng.uniform(.28,.49)
        shade=min(4,max(1,round(1.6+t*2+rng.uniform(-.7,.7))))
        m.ell((px,py,pz),(size,size*.83,size), MOSS[shade])
        if j%3==0:
            m.ell((px+size*.28,py+size*.66,pz+.2*size),(size*.62,size*.4,size*.53),MOSS[shade+1])
        if j in [2,5,6]:
            _stroke(m,[(px,py,pz,1.4),(px+.4,py-5,pz+.8,1),(px,py-rng.uniform(6,13),pz+1,0)],MOSS[2])
    for a in (.4,1.4,2.7,4.8):
        k=rng.uniform(.05,.87)
        px = x+cos(a)*r*.97*cos(k)
        py = y+r*.97*sin(k)
        pz = z+sin(a)*r*.94*cos(k)
        m.line((px,py,pz),(x,y,z),0,MOSS[3])
        for j in range(5):
            b = TAU*j/5
            m.ball((px+cos(b)*1.7,py+sin(b)*1.7,pz),1.24,'FDEED4')
        m.ball((px,py,pz+1),1.14,'FCBC32!')


def _heart(m, x0, y0, z0):
    """A hanging faceted bell jar, with an exposed view of the heart."""
    m.part('hanging_chain')
    for i in range(4):
        c = GOLD[3-i%2]
        for j in range(10):
            a=j*TAU/10
            m.put(x0+(1-i%2)*cos(a),y0+16+3*i+2*sin(a),z0+(i%2)*cos(a),c)
    m.part('glass_pot')
    def jar(x,y,z,c):
        m.put(x+x0,y+y0,z+z0,c)
    for y in range(-13,16):
        if y < -10:
            r = 10+(y+10)
        elif y < 7:
            r = 11-abs(y+1)*.09
        else:
            r = max(4,11-(y-6)*1.34)
        gold = y in (-13,-12,-11,11,12,14)
        for i in range(120):
            a=i*TAU/120
            x,z=r*cos(a),r*sin(a)
            if gold:
                jar(x,y,z,GOLD[3 if y%2==0 else 2])
            elif z<-.38*r or x<-.89*r or x>.97*r:
                jar(x,y,z,'5AA4AB*' if y%6 else '44798B*')
            elif i in (9,55):
                jar(x,y,z,'9CE7E7*')
            elif i in (7,10,53,54) and (-6<y<-2 or 3<y<10):
                jar(x,y,z,'E9FFFF*')
            elif (y>6 or y<-9) and i%6<4:
                jar(x,y,z,'B3E1E7*')
    for y,r in [(-13,7),(-14,5),(-15,2),(14,4),(15,3)]:
        m.ell((x0,y0+y,z0),(r,.6,r),GOLD[3 if y%2==0 else 1])
    m.part('heart')
    # Bevel the edges of the ruby, retaining a deep notch between lobes.
    profile=[(5,3),(6,2),(7,1),(8,1),(8,0),(8,0),(8,0),(7,0),(6,0),
             (5,0),(4,0),(3,0),(2,0),(1,0),(0,0)]
    for j,(radius,gap) in enumerate(profile):
        for x in range(-radius,radius+1):
            if abs(x)<gap:
                continue
            depth=min(4,2+radius-abs(x),j+1)
            for z in range(-depth,depth+1):
                c = '8D103B*' if z<=0 else 'D9133E*'
                if z==depth:
                    c = 'EF1433!' if abs(x)<radius else 'BA0C30*'
                    if (abs(x-1)+abs(j-7))<4:
                        c='FF5031!'
                    if (x,j) in [(-5,2),(-4,2),(-6,3),(-6,4)]:
                        c='FFDFC9!'
                # The jar hangs at a slight angle to the trunk.
                jar(x,5-j,z-round(.35*x),c)


def pot_heart():
    m=Model('pot_heart',.075)
    rng=Random(390)
    m.part('roots')
    _root_fan(m,(-9,14,0),[46,38,30,34,31,36,39,32,29,32,30,38,42],1.43,rng)
    for offset in (-2,6):
        _branch(m,[(-4,8,offset,3),(7,6,offset+4,3),(20,9,offset+2,2.5),
                   (30,5,offset-2,1.6),(41,1,offset+1,0)])
    m.part('trunk')
    _branch(m,[(-9,6,0,9),(-13,19,2,8.9),(-9,30,0,9),(-10,42,1,12),(-14,57,1,9),
               (-7,70,-3,4)],2.5,7)
    m.part('bough')
    _branch(m,[(-7,31,0,5.7),(4,41,-1,5),(10,54,-1,4.1),(22,62,3,3.2),
               (33,62,4,2.2),(39,56,1,1.2),(40,50,0,0)])
    _branch(m,[(11,56,0,3),(5,66,1,2),(4,69,9,0)])
    _branch(m,[(-12,26,-3,6),(-26,35,1,4),(-29,46,1,3.3),(-32,54,3,1)])
    _branch(m,[(-26,34,0,4),(-38,33,6,2.9),(-44,38,8,1.5),(-45,47,7,0)])
    _branch(m,[(-12,52,0,5),(-26,58,-3,4),(-34,62,-6,1)])
    m.part('mask')
    m.ell((-8,42,10),(10,10,5),BARK[1])
    for s in (-1,1):
        m.line((-8+3*s,41,14),(-8+8*s,44,13),2.6,'2A1930')
        m.line((-8+3*s,41,16),(-8+7*s,43,15),1.25,'FF9415!')
        m.put(-8+4*s,42,17,'FFF6A1!')
        _stroke(m,[(-8+1*s,44,16,2),(-8+8*s,48,14,2.3),(-8+13*s,54,9,0)],BARK[4])
        _stroke(m,[(-8+11*s,46,9,2.3),(-8+8*s,39,12,2),(-8+7*s,33,12,0)],BARK[3])
        for j in (0,1,2):
            x=-8+s*(1+2*j)
            _stroke(m,[(x,34+j,13,1.8),(x+s,29+j*2,12,1.25),(x,25+j*3,13,.1)],BARK[2+j])
    m.path([(-14,37,13),(-10,35,14),(-7,36,14),(-5,35,14),(-2,37,13)],1.1,'2A1930')
    _stroke(m,[(-8,43,15,2),(-8,39,17,2.1),(-7,38,19,0)],BARK[3])
    m.part('canopy')
    for x,y,z,r in [(-17,65,-8,16),(0,70,-11,12),(-31,61,-2,13),
                    (-26,67,8,11),(-12,72,1,14),(8,65,2,10),
                    (-3,63,9,11),(-17,59,9,10),(28,66,-1,7)]:
        _crown(m,(x,y,z),r,rng)
    m.part('moss')
    for x,y,z in [(-35,35,5),(-20,36,0),(-25,7,12),(16,7,9),(7,49,0),(-11,10,9)]:
        m.ell((x,y,z),(5,3,4),MOSS[2])
        m.ell((x,y+1,z),(4,2.6,3.6),MOSS[3])
        for i in (1,-1):
            _leaf(m,(x,y+2,z),(i*4,4,2),6)
    _heart(m,26,37,5)
    return m


def _moth(m, p, roll, name):
    m.part(name)
    x0,y0,z0=p
    def loc(x,y,z):
        u=x*cos(roll)+y*sin(roll)
        return (x0+u*.9,y0+y*cos(roll)-x*sin(roll),z0+z-u*.43)
    m.line(loc(0,-3,0),loc(0,3,0),.5,'E58628!')
    m.put(*loc(0,1,.5),'FFF1B7!')
    for s in (-1,1):
        m.line(loc(0,2,0),loc(s*2,5,.5),0,'FFC763!')
        for j in range(1,8):
            low=round(.67*j-3)
            top=round(2+j*.66)-(1 if j==7 else 0)
            for h in range(low,top+1):
                c = 'E89B3B' if h==low else 'FFF4C4' if h==top or j<=3 else 'FEAE42!'
                if j in (5,6) and h in (2,3):
                    c='D6873A'
                m.put(*loc(s*j,h,j*.37),c)
        for j in range(1,6):
            for h in range(-5+abs(4-j),-1):
                m.put(*loc(s*j,h,j*.24), 'FDB537!' if h>-4 else 'CE6D10')


def moth_mother():
    m=Model('moth_mother',.055)
    purple=['361E4F','522C70','723795','9C5BA8']
    m.part('lantern')
    # Octagonal lantern. Internal orange light wells up through amber panels.
    for y in range(9,67):
        if y<21: r=max(3,16+(y-21)*1.13)
        elif y<49: r=15+(y-21)*.19
        elif y<54: r=20+(y-49)*.43
        elif y<64: r=22-(y-54)*1.65
        else: r=6
        for x in range(-23,24):
            for z in range(-23,24):
                u,v=sorted((abs(x),abs(z)))
                d=max(v,(u+v)*sqrt(.5))
                if d>r: continue
                if y in (9,10,13,16,19,20,21,22,48,49,51,52,53,54,55,63,65):
                    c=GOLD[3 if y in (10,13,20,22,49,52,54,63,65) else 1]
                elif y<23 or y>48:
                    c=purple[(y//2)%2+1] if d>r-2 else purple[1]
                else:
                    # Bright center behind fine darker ribs.
                    u = min(u,(v-u)/sqrt(2))
                    k=hypot(u*.11,(y-34)*.057)
                    c = ('FFF3AC!' if k<.33 else 'FFBD29!' if k<.57 else 'FF8B0A!' if k<.77
                         else 'E3510F!' if k<.94 else 'A53017')
                m.put(x,y,z,c)
    m.part('filigree')
    for i in range(8):
        a=i*TAU/8+pi/8
        def at(r,y,off=0):
            return (r*cos(a)-off*sin(a),y,r*sin(a)+off*cos(a))
        # Scrollwork at the crown and foot.
        m.path([at(4,10),at(18,21),at(23,49),at(25,54),at(9,63),at(6,66)],1.66,GOLD[1])
        m.path([at(5,11),at(19,21),at(24,49),at(26,54),at(10,63),at(7,66)],1,GOLD[3])
        for y,r in [(20,19),(51,25)]:
            m.ball(at(r,y),2.5,GOLD[3])
            m.ball(at(r+1.5,y),1.55,'CC2055*')
            m.put(*at(r+2.5,y+1),'FF6C65!')
        m.path([at(23,50),at(28,56),at(28,60),at(26,61),at(25,59)],1,GOLD[3])
        m.path([at(17,20),at(22,18),at(23,15),at(21,14)],.5,GOLD[3])
        # Gilded lozenge tracery over the center of each pane.
        a-=pi/8
        for s in (1,-1):
            m.path([at(16,22),at(18,30,s*5),at(20,40,s*5),at(21,48)],.55,GOLD[2])
            m.path([at(22,49),at(21,46,s*4),at(21,43,s*7)],1,GOLD[3])
        m.path([at(18,30),at(20,35,3),at(20,40),at(20,35,-3),at(18,30)],.8,GOLD[3])
        m.ball(at(20,35),1.4,'FFFFCA!')
        m.ball(at(21,53),1.5,'BF2B53*')
        m.put(*at(22,54),'FFB06C!')
    m.part('finial')
    for y,r,c in [(3,2,GOLD[4]),(6,3,GOLD[3]),(8,5,GOLD[2]),(66,6,GOLD[3]),
                  (68,4,GOLD[1]),(69,3,GOLD[3])]:
        m.ell((0,y,0),(r,1.45,r),c)
    m.line((0,1,0),(0,10,0),1,GOLD[2])
    m.put(0,0,0,'FFF078!')
    m.part('handle')
    _stroke(m,[(0,68,0,2),(0,74,0,2.5),(-4,78,2,2.6),(-4,83,2,2.6),
               (3,87,-1,2.4),(10,84,-4,2.2),(13,76,-5,1.8),
               (17,74,-7,1.7),(21,77,-8,1.1),(20,80,-8,0)],GOLD[2])
    _stroke(m,[(-1,74,2,.8),(-5,80,3,1),(-3,85,2,1),(4,89,-1,1.25),(11,85,-4,0)],GOLD[4])
    m.ball((0,70,0),3.4,'C92C4A*')
    m.ball((0,71,3),1.2,'FA6D72!')
    m.part('mote_trail')
    for j in range(95):
        a=j*.044-1
        r=37+sin(4*a)*2
        x,z=cos(a)*r,sin(a)*r
        y=40+sin(2*a+1)*11+cos(a)*7
        if (j%3 or j%8==0) and (abs(x-.48*z)>26 or z<-1):
            m.put(x,y,z,'FFB855!' if j%5 else 'FFFCAE!')
    for i,(x,y,z,roll) in enumerate([(-24,71,6,.52),(-34,49,16,-.7),
                                   (-32,25,6,.39),(-12,17,32,-.58),
                                   (25,32,26,.54),(35,43,1,-.25),
                                   (29,67,-5,.55),(1,58,-34,-.72)]):
        _moth(m,(x,y,z),roll,'moth_%02d'%i)
    return m


def build():
    return [root_lurker(),pot_heart(),moth_mother()]
