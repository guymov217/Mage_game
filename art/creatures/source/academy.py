"""The academy encounters. All coordinates here refer to voxel centers."""
from math import sin, cos, pi, hypot, atan2, sqrt, ceil, floor
from random import Random
from vox import Model

AMBER, GOLD, HONEY, LIGHT = '834221', 'd69231~', 'ffde82', 'ffdc7e!'
SCARLET, CRIMSON, OXBLOOD = 'c52639', '901627', '4f1526'
VELLUM, INK = 'f8dda3', '764130'
MINT, GLOW = '9ce8d2', 'aaffea!'


def glint(m, x, y, z, c, n=2):
    m.line((x-n+1,y,z),(x+n-1,y,z),0,c)
    m.line((x,y-n,z),(x,y+n,z),0,c)
    m.line((x,y,z-1),(x,y,z+1),0,c)


def steps(n):
    return (i / n for i in range(n+1))


def open_tome():
    """Fan the leaves forward in a V. The binding and page artwork use local
    coordinates (x, distance up the spine, depth from the topmost sheet)."""
    m = Model('open_tome', 0.09)
    def xyz(x, t, d):
        # Sloped spine swept back from the lower edge.
        shoulder = abs(x)*0.36 + 2*sin(abs(x)*pi/33)
        return x, 22+0.73*t+0.68*(d+shoulder), 15-0.68*t+0.73*(d+shoulder)
    def pen(x,t,d,c):
        m.put(*xyz(x,t,d),c)
    def draw(points,d,c,r=0):
        m.path([xyz(x,y,d) for x,y in points],r,c)
    rng = Random(57)
    for s,side in [(-1,'left'),(1,'right')]:
        m.part(side+'_binding')
        for u in range(2,43):
            for v in range(-6,104):
                t = v/2
                edge = min(u-2,42-u,t+3,51-t)
                if u >= 41 and min(t+3,51-t)+42-u<1.5:
                    continue
                corner = 42-u + min(t+3,51-t)
                trim = min(42-u,t+3,51-t)
                for h in range(-28,-14):
                    c = CRIMSON if edge<1 else SCARLET
                    if h in (-28,-15): c=CRIMSON
                    if trim < 1 and h in (-27,-26,-17,-16): c=GOLD
                    if corner<10 or (corner<14 and (u>=39 or min(t+3,51-t)<4)):
                        c = HONEY if h in (-27,-16) else GOLD
                    elif trim==3 or (trim==5 and corner<28):
                        c = GOLD
                    elif corner==20 and h==-28: c=AMBER
                    pen(s*u,t,h/2,c)
        # Four brass edge studs on the spine side.
        for t in [0,8,40,48]:
            m.ball(xyz(s*4,t,-12),1.3,HONEY)
        m.part(side+'_pages')
        for u in range(1,40):
            for v in range(97):
                t=v/2
                for h in range(-15,1):
                    if u>=39 and h>-4: continue
                    c = ('d9a555','b77530','e7ba6c','edae4d','f4d280','d99535','f4c678','e4be79')[int(0.5*(h+15))]
                    if h>=-1: c = VELLUM if u>=4 else 'd4ad6c'
                    pen(s*u,t,h/2,c)
        # Illuminated margins and a torn block of manuscript on each leaf.
        def letter(coords, c=INK, r=0):
            draw([(s*u,v) for u,v in coords],0.8,c,r)
        letter([(4,2),(36,2),(36,46),(4,46),(4,2)],'b47835')
        for e in (4,34):
            for t in (4,44):
                letter([(e,t-1),(e+1,t),(e,t+1),(e-1,t),(e,t-1)],'bf4830')
        for row in (5,8,11,14,38,41,44):
            u = 7
            while u<31:
                last=min(33,u+rng.randint(2,7))
                letter([(u,row),(last,row)],'a7784a' if row in (5,44) else INK)
                u=last+rng.randint(2,4)
        def ring(r,c):
            letter([(20+r*sin(p*2*pi),26+r*cos(p*2*pi)) for p in steps(65)],c)
        ring(11,'a15126')
        ring(10,LIGHT)
        if s<0:
            star=[(20+sin(pi*j/4)*(11 if j%2==0 else 4),26+cos(pi*j/4)*(11 if j%2==0 else 4)) for j in range(9)]
            letter(star,CRIMSON,1)
            letter(star,LIGHT)
            ring(2,'fff1b6!')
        else:
            letter([(20,34),(28,21),(12,21),(20,34)],'98412e',1)
            letter([(20,34),(28,21),(12,21),(20,34)],LIGHT)
            letter([(20,17),(20,30)],'8b4f29')
            ring(3,LIGHT)
        # Turning leaves lift off the binding and curl part-way across the text.
        m.part(side+'_turning_leaf')
        for i in range(66):
            q=i/65
            u=1+q*(3 if s<0 else 18)
            for t2 in range(96):
                t=0.5*t2
                bend=sin(t*pi/48)
                d=(15 if s<0 else 23)*q + 2.2*sin(q*pi) + 2*bend*q
                x=s*(u-0.8*sin(q*pi)-1.2*q*bend)
                col='ffe8b3' if s>0 else 'f8d18a'
                if t<1 or t>=46 or i>=63: col='fff0c5'
                elif i==55 or i<5: col='bb762e'
                elif 6<i<49 and int(t)%4==1 and (i//3+int(t))%5:
                    col='c1935c'
                pen(x,t,d,col)
    m.part('spine')
    for v in range(-6,104):
        t=v/2
        for x in range(-4,5):
            for d in range(-17,-4):
                c=OXBLOOD if abs(x)>2 else CRIMSON
                if min(abs(t-i) for i in (0,8,40,48)) < 1.5: c=GOLD
                pen(x,t,d,c)
    # Bookmark streams out towards the player. Its split bottom and sun badge
    # identify the weak point even when viewed from the underside of the book.
    m.part('bookmark')
    ribbon=[xyz(6,23,2),xyz(6,0,2),(7,21,21),(9,18,24),(12,15,26),(14,10,28),(13,6,29),(10,0,30)]
    for j in range(-4,5):
        pts=[(x+j,y,z) for x,y,z in ribbon]
        pts[-1]=(10+j,4-abs(j),30)
        for depth in [0,1]:
            m.path([(x,y,z+depth) for x,y,z in pts],0,HONEY if abs(j)==4 else SCARLET if depth else CRIMSON)
    m.ball((14,10,30),3,GOLD)
    m.ball((14,10,32),2,'ac2831')
    glint(m,14,10,34,LIGHT)
    m.part('cast_sparks')
    for x,t,d in [(-34,44,8),(29,39,13),(-25,51,12),(25,52,9),(6,45,24),(-23,26,10),(-11,49,20)]:
        glint(m,*xyz(x,t,d),LIGHT)
    for i in range(31):
        a=i*pi/15
        pen(36*cos(a),31+16*sin(a),10+sin(3*a)*7,LIGHT)
    ys=[y for x,y,z in m.cells]
    m.scale = 6/(max(ys)-min(ys)+1)
    return m


def forgotten_lecturer():
    m = Model('forgotten_lecturer',0.04)
    sea, teal, cyan, pale = '164456','117477','46bfa8','cbffdc'
    wood, trim = '552d36','ad5f36'
    m.part('easel')
    # Rear props and the little wheeled feet beneath the chalkboard.
    for x in (-24,34):
        m.box((x-1,4,-18),(x+1,66,-15),wood)
        m.box((x-1,4,-14),(x+1,70 if x>0 else 64,-13),trim)
        m.box((x-2,3,-24),(x+2,5,-6),wood)
        for z in (-22,-8):
            m.ball((x,2,z),2,'292138')
            m.put(x+2,2,z,GOLD)
        for y in ((7,12,61,68) if x>0 else (7,12,61)):
            m.box((x-2,y,-17),(x+2,y+1,-12),GOLD)
        if x>0: m.ball((x,71,-15),2,GOLD)
    m.part('slate')
    m.box((-26,15,-16),(36,65,-14),wood)
    m.box((-25,16,-13),(35,64,-12),trim)
    m.box((-23,18,-11),(33,62,-11),'12343c')
    m.box((-22,19,-10),(32,61,-10),'1e4948')
    m.box((-20,21,-10),(30,59,-10),'205450')
    for y in (16,64):
        m.box((-26,y,-12),(36,y+1,-11),wood)
        m.line((-24,y,-10),(34,y,-10),0,GOLD)
    for x in (-24,34):
        for y in (16,64):
            m.ball((x,y,-11),2,GOLD)
            m.put(x,y,-9,HONEY)
    m.box((-28,14,-14),(38,15,-5),wood)
    m.box((-28,15,-5),(38,15,-5),trim)
    m.box((-26,14,-5),(36,14,-5),GOLD)
    m.box((13,16,-8),(17,16,-7),pale)
    m.box((9,16,-6),(11,16,-6),'ff9990')
    m.part('proof')
    # A pentagram, compass circles and linked chalk annotations.
    def circle(x,y,r,c):
        m.path([(x+r*cos(a*2*pi),y+r*sin(a*2*pi),-9) for a in steps(100)],0,c)
    def point(a,r=13):
        return (12+sin(a)*r,43+cos(a)*r,-9)
    circle(12,43,14,'94d5b1')
    circle(12,43,11,'649f91')
    m.path([point(i*4*pi/5) for i in range(6)],0,GLOW)
    for i in range(5):
        x,y,z=point(i*2*pi/5)
        circle(x,y,2,'f6da87!')
    glint(m,12,43,-8,GLOW)
    for i in (0,3):
        for left,right in [(1,5),(7,13),(16,21),(23,29)]:
            if (i+right)%3:
                m.line((left,22+i,-9),(right-i%3,22+i,-9),0,'89bdae')
    for y in [54,50,36,33,30]:
        m.line((27,y,-9),(30,y,-9),0,MINT)
    m.part('desk')
    for i,c in enumerate([CRIMSON,'313655','2d8b76',wood]):
        x=25+(i%2)*2
        m.box((x-6,16+3*i,-10),(x+5,18+3*i,-4),c)
        m.box((x-5,17+3*i,-5),(x+5,17+3*i,-4),'e7be86')
        m.put(x-6,17+3*i,-4,GOLD)
    for x,y in [(34,24),(30,33)]:
        m.box((x-1,16 if x==34 else 28,-8),(x+1,y,-6),'ffce8a')
        m.ell((x,y+2,-7),(1,2,1),'ffab33!')
        m.put(x,y+2,-6,'fff4c4!')
    # Layered robes with streaming spectral tails replacing the legs.
    m.part('mantle')
    for y in range(10,48):
        t=(y-10)/38
        xc=-14-7*(1-t)**2
        rx=9+4*(1-t)+3*cos(t*pi*2)
        rz=6+2*(1-t)
        for x in range(-44,4):
            for z in range(-7,20):
                a=atan2(x-xc,z-5)
                edge=hypot((x-xc)/rx,(z-5)/rz)
                r=1+.055*cos(a*9+t*2)
                hem=10+2*cos(a*6)-2*sin(a*13)
                if edge>r or y<hem: continue
                c=teal if cos(a*9+t*2)>0 else sea
                if y<hem+2: c=MINT
                elif y<hem+5: c=cyan
                elif abs(a)<.4: c=sea
                elif abs(abs(a)-.5)<.115: c=HONEY if y>34 else cyan
                m.put(x,y,z,c)
    for k in range(7):
        x=-9-4*k
        z=3+4*sin(2*k)
        m.path([(x,15,z),(x-3,10,z),(x-7,6-k%3,z),(x-11,6-k%4,z+1)],1.6,cyan)
        m.path([(x-6,6,z),(x-12,4-k%3,z+1),(x-15,7-k%2,z+2)],0,GLOW)
    for i in range(14):
        m.put(-17-(i*13)%24,2+(11*i)%15,8+(i*3)%7,GLOW)
    m.part('sleeve_left')
    m.line((-24,42,4),(-29,30,7),5.5,teal)
    m.line((-29,30,7),(-23,30,13),5,sea)
    m.ell((-24,29,13),(5,6,3),cyan)
    m.ell((-23,29,15),(4,5,2),sea)
    m.ball((-21,29,17),3,MINT)
    # Lecture notes tucked against the off arm.
    m.part('notes')
    m.box((-20,23,13),(-10,33,16),'563139')
    m.box((-19,24,16),(-11,32,16),'ae563e')
    m.box((-20,33,14),(-11,33,15),'efdba1')
    glint(m,-15,28,17,HONEY)
    for i in range(3): m.line((-22,27+i*2,18),(-18,27+i*2,17),0,pale)
    m.part('sleeve_right')
    m.line((-6,42,3),(0,35,7),5,teal)
    m.line((0,35,7),(6,39,6),5,sea)
    m.ell((6,38,6),(4,6,5),cyan)
    m.ell((7,39,6),(4,5,4),sea)
    m.ell((9,41,6),(4,3,3),MINT)
    m.line((8,42,8),(11,43,7),1,pale)
    m.part('pointer')
    m.line((8,37,9),(18,48,-7),.95,'d89d56')
    m.line((9,37,9),(19,48,-7),0,'fcd789')
    glint(m,18,48,-7,'fff1b0!')
    # Hair, brows, patrician nose, and linked brass half-moon glasses.
    m.part('head')
    m.ball((-15,53,3),10,cyan)
    m.ell((-13,54,6),(9,10,8),MINT)
    for s in (-1,1):
        m.ell((-13+9*s,53,6),(2,3,2),pale)
        m.ell((-14+7*s,54,4),(3,7,5),pale)
        x=-12+4*s
        m.box((x-2,54,13),(x+2,57,14),sea)
        m.line((x,55,15),(x+1,55,15),0,GLOW)
        m.path([(x-3,56,15),(x-3,53,15),(x-2,52,15),(x+2,52,15),(x+3,53,15),(x+3,56,15),(x-3,56,15)],0,GOLD)
        m.line((x-s*2,57,14),(x+s*2,59,13),1,pale)
    m.line((-14,55,15),(-11,55,15),0,HONEY)
    m.line((-12,55,14),(-11,52,17),1.5,cyan)
    m.part('beard')
    m.ell((-12,47,11),(7,5,4),MINT)
    for i in range(7):
        x=-18+i*2
        h=37+abs(i-3)*2
        m.line((x,48,13),(-12+(i-3)*1.5,h+2,15),1.9,pale if i%2 else MINT)
        m.line((-12+(i-3)*1.5,h+2,15),(-10+(i-3),h,16),0,pale)
    m.line((-13,48,16),(-10,48,16),0,sea)
    for s in (-1,1):
        m.path([(-12,50,16),(-12+s*4,49,16),(-12+s*7,50,14)],1,pale)
    m.part('mortarboard')
    m.ell((-14,62,5),(10,4,9),sea)
    m.ell((-14,61,5),(10,1,9),GOLD)
    for x in range(-29,2):
        for z in range(-10,21):
            if abs(x+14)+abs(z-5)>15: continue
            y=round(65+0.16*(x+14)-.08*z)
            m.put(x,y,z,sea)
            m.put(x,y+1,z,teal if abs(x+14)+abs(z-5)<15 else cyan)
    m.ball((-14,67,5),1.4,HONEY)
    m.path([(-14,67,5),(-29,64,5),(-29,53,5)],0,HONEY)
    m.ell((-29,52,5),(1.5,3,1.5),GOLD)
    return m

def mirror_double():
    # YOUR reflection: the player's own wizard (slender, robe to the shins with wide sleeves,
    # a tall pointed hat, boots, a wand, never a staff) cut in mirror glass. The glass is the
    # player's slate robe (look.robe_a_hex #4a4f63) in facets with silver and frost highlights;
    # in play the facets are tinted toward the player's actual robe colour (creature_visual.gd).
    # Three mirrored schools still live in its orbit.
    m = Model('mirror_double',0.028)
    night, indigo, silver, frost, amethyst = '23262f','4a4f63~','b9c7d6~','eef8ff~','6f7790~'
    star, ice, void = 'f2f6ff!','9fe2ff!','c9d6e4~'
    palette = [indigo, '5b6176~',silver,'3d4252~',frost,'8a93a8~','626a80~',amethyst,'2f3340~','a7b4c6~']
    def cut(x,y,z):
        # Rows of oblique triangular facets.
        p,q=(x+.4*y+.41*z)/7,(y-.24*x+.15*z)/9
        i,j=floor(p),floor(q)
        f,g=p-i,q-j
        side=int((f if (i+j)%2 else 1-f)<g)
        return palette[(3*i+7*j+11*i*j+side*4)%len(palette)]
    def sliver(name,x,y,z,h,w,lean,tint=star):
        m.part(name)
        for j in range(-h,h+1):
            t=j/h
            rx=w*(1-abs(t))
            cx=x+lean*t
            for i in range(-ceil(rx),ceil(rx)+1):
                d=max(0,round((rx-abs(i))*.68))
                for k in range(-d,d+1):
                    c=indigo if k<0 else silver if i>0 else amethyst
                    if k==d:
                        c=frost if i<0 and j>=0 else '7d879c~' if i>=0 and j<0 else 'a9b8cc~' if i<0 else '4f566a~'
                        if abs(i)<.7: c=tint
                        if abs(i)>=rx-.2: c=silver if i>0 else 'ccfaff'
                    m.put(cx+i,y+j,z+k,c)
    for s in (-1,1):
        m.part('boot_r' if s>0 else 'boot_l')
        m.ell((s*7,2,3),(4,2.5,7),indigo)
        m.line((s*7,3,0),(s*5,16,0),3,night)
        m.line((s*7,3,7),(s*7,4,10),1,silver)
    m.part('mantle')
    for y in range(3,50):
        t=(y-3)/46
        xc=1.5*sin(2*pi*t)
        rx=8+12*(1-t)**2+3*max(0,t-.68)/.32
        rz=6+4*(1-t)
        for x in range(-24,24):
            for z in range(-14,14):
                a=atan2(x-xc,z)
                edge=hypot((x-xc)/rx,z/rz)
                waves=.07*cos(8*a+t*3)
                bottom=6+abs(6*sin(5*a))+(3 if abs(a)<.42 else 0)
                if edge>1+waves or y<bottom: continue
                c=cut(x,y,z)
                if y<bottom+1.3: c=frost
                elif y<bottom+2.5: c=indigo
                elif 31<=y<=33: c=night if y==32 else silver
                elif abs(a)<.23: c=night
                elif abs(a)<.38: c=amethyst if y<29 else frost
                m.put(x,y,z,c)
    # Folded collar and a suspended diamond at the throat.
    m.part('collar')
    for s in (-1,1):
        m.line((0,39,7),(s*11,51,1),2,indigo)
        m.line((0,39,9),(s*12,51,3),.6,frost)
        m.line((s*8,46,-2),(s*12,53,-5),2,amethyst)
        m.line((s*10,48,1),(s*14,55,-5),1,silver)
    sliver('prism',0,41,10,6,3,0,star)
    m.part('clasp')
    m.ball((0,41,12),1.8,star)
    # Long sleeves and cuffs with a suspended left palm.
    for s in (-1,1):
        side='r' if s>0 else 'l'
        m.part('arm_'+side)
        m.line((s*9,45,0),(s*15,34,2),4,indigo)
        wrist=(s*21,40 if s==1 else 33,8)
        m.line((s*15,34,2),wrist,4,night)
        for y in range(24 if s==-1 else 26,48):
            t=(y-24)/24
            dx=s*(19-8*t)
            for x in range(-8,9):
                for z in range(-8,9):
                    if hypot(x/(5.7-1.4*t),z/(6-2*t))>1: continue
                    if y<27+x*s*.43+2*sin(z/2): continue
                    c=cut(x+dx,y,z+3)
                    if y<29+x*s*.43+2*sin(z/2): c=silver
                    m.put(dx+x,y,6-6*t+z,c)
        m.ell(wrist,(4,5,5),silver)
        m.ball((wrist[0]+s,wrist[1]+1,9),4,indigo)
        m.ball((s*24,wrist[1]+2,10),2.6,'c7e4f3~')
        m.line((s*22,wrist[1]+3,12),(s*24,wrist[1]+4,12),1.1,amethyst)
        for i in (-1,0,1):
            m.line((s*24,wrist[1]+1,10+2*i),(s*27,wrist[1]+(4 if s<0 else 1),10+i*2),.6,frost)
        sliver('pauldron_'+side,13*s,46,1,7,5,s*5,ice)
    m.part('mask')
    m.ell((0,54,0),(8,9,7),indigo)
    m.ell((0,54,3),(7,7,6),void)
    for s in (-1,1):
        m.line((s*1,54,9),(s*5,56,7),.6,star)
        m.line((s*2,54,9),(s*4,55,8),.5,'ffffff!')
        m.line((s*2,56,9),(s*6,58,6),.9,silver)
        m.line((s*2,47,6),(s*7,54,5),1,amethyst)
        m.line((s*6,53,7),(s*7,57,4),1,silver)
        m.line((0,46,7),(s*4,50,8),.5,'7d8599~')
    glint(m,0,50,9,ice,1)
    m.part('brim')
    for x in range(-18,19):
        for z in range(-14,15):
            d=hypot(x/18,z/14)
            if d>1: continue
            y=round(60+.18*x+.005*x*x-.05*z)
            m.put(x,y-1,z,indigo if d<.93 else amethyst)
            m.put(x,y,z,cut(x,y,z) if d<.93 else frost)
            if d>.98 and z>0: m.put(x,y-2,z,'d8f0ff!')
    m.part('crown')
    # Crooked taper with a little dangling star.
    for y in range(57,82):
        t=(y-57)/24
        cx=-1+12*t**3
        r=10.5-9*t
        for x in range(-13,16):
            for z in range(-10,11):
                if hypot(x-cx,z*1.12)>r: continue
                c=cut(x,y,z)
                if 62<=y-.18*x<=65: c=night
                if 65<y-.18*x<66.5: c=frost
                m.put(x,y,z,c)
    m.line((10,81,0),(15,79,0),1.4,silver)
    m.line((15,79,0),(16,75,0),0,amethyst)
    glint(m,16,74,0,star,2)
    sliver('hat_gem',-1,64,9,4,3,0,ice)
    # The wand in the reflected hand (the player's own wand, a hand's length: no staff).
    m.part('staff')
    m.line((24,41,11),(31,54,13),.9,night)
    m.line((24,42,12),(31,55,14),.35,frost)
    m.part('staff_gem')
    m.ball((31,55,13),1.6,star)
    sliver('echo_1',-31,49,10,9,4,3,ice)
    sliver('echo_2',-25,65,-3,6,3,-2,star)
    sliver('echo_3',26,18,0,8,3,3,ice)
    m.part('glints')
    for xyz in [(-21,54,9),(-19,16,6),(23,48,7),(33,74,7),(5,21,12),(-8,68,5),(30,31,5),(-29,37,10)]:
        glint(m,*xyz,'deffff!',2)
    return m


def build():
    return [open_tome(),forgotten_lecturer(),mirror_double()]
