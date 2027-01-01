# the plan's drawing rules, as code: masks and heights of one cloth field
import sys; sys.path.insert(0,'../_w')
from geo import *
from r3 import Relief,chance
from PIL import Image,ImageDraw
SCH={"fire":["85362a"],"water":["274f7e"],"earth":["5d4030"],"air":["3c6a66"],"ice":["21627a"],"lightning":["6e5418"],"telekinesis":["6a3480"],"levitation":["5a5080"],"metal":["46566a"],"psychic":["84305f"],"shadow":["34303f"],"necromancy":["22594a"],"life":["33632f"],"blood":["741f32"],"arcane":["3a3f66"],"time":["5e3f22"],"blades":["5c5638"],"gravity":["43286a"],"space":["1c5e58"],"alchemy":["6a4018"],"size":["86452c"],"illusion":["54407e"],"sound":["1f6262"],"nature":["3d5c2e"],"light":["4c4840"],"animation":["764530"],"beasts":["6a3722"],"chaos":["7c1f5c"]}
def hx(s): return np.array([int(s[i:i+2],16) for i in(0,2,4)],float)
def lum(c):
    c=np.asarray(c)/255.; c=np.where(c<=.04045,c/12.92,((c+.055)/1.055)**2.4); return float(c@np.array([.2126,.7152,.0722]))
def ct(a,b): a,b=sorted([lum(a),lum(b)]); return (b+.05)/(a+.05)
import colorsys
def cloth(s):
    h,sa,v=colorsys.rgb_to_hsv(*(hx(SCH[s][0])/255)); return np.array(colorsys.hsv_to_rgb(h,sa*.84,v))*255
CREAM=hx('ffedc4'); BRASS=hx('f2b13c'); EDGE=hx('34182a'); NAIL=hx('ffcf5e'); FRAME=hx('c49156'); TRIM=hx('f0c788')
# widest stroke a sign bears, as a part of its own diagonal (gap between neighbours never narrower than the stroke)
SLIM={'air':.072,'psychic':.062,'sound':.072,'chaos':.058,'necromancy':.066,'light':.085,'nature':.08,'gravity':.072,'beasts':.08,'size':.085,'arcane':.085,'time':.085,'shadow':.085,'blades':.085}
FIRSTDIR=lambda p:(p[min(4,len(p)-1)]-p[0])/np.hypot(*(p[min(4,len(p)-1)]-p[0]))
def resample(p,step):
    L=np.r_[0,np.cumsum(np.hypot(*np.diff(p,axis=0).T))]; n=max(2,int(round(L[-1]/step))+1); t=np.linspace(0,L[-1],n); return np.c_[np.interp(t,L,p[:,0]),np.interp(t,L,p[:,1])]
def corners(p):
    """indices of true corners (> 30 degrees at one point)"""
    out=[]
    for i in range(1,len(p)-1):
        a=p[i]-p[i-1]; b=p[i+1]-p[i]
        t=abs(math.atan2(a[0]*b[1]-a[1]*b[0],a@b))
        if t>.5: out.append((i,t))
    return out
def polymask(w,h,polys,k=6):
    im=Image.new('L',(w*k,h*k)); d=ImageDraw.Draw(im)
    for q in polys: d.polygon([(float(x)*k,float(y)*k) for x,y in q],fill=255)
    return np.asarray(im.resize((w,h),Image.BOX))>127
class Field:
    def __init__(s,w,h): s.w,s.h=w,h; s.Y,s.X=np.mgrid[0:h,0:w]+.5; s.H=np.ones((h,w),int); s.C=np.zeros((h,w,3)); s.part=np.full((h,w),-1); s.way=np.full((h,w),-1e9); s.leg=np.full((h,w),-9)
    def cells(s,m,lv,col,mix=.03,patch=(3,5)):
        yy,xx=np.nonzero(m); k=1+mix*2*(chance(xx//patch[0],yy//patch[1])-.5); s.H[yy,xx]=lv; s.C[yy,xx]=np.asarray(col)[None]*k[:,None]
    def dye(s,x0,x1,school,mix=.05):
        m=(s.X>x0)&(s.X<x1); s.cells(m,1,cloth(school),mix)
    def frame(s,x0,x1,t=2,corner=4):
        for m in ((s.Y<t)|(s.Y>s.h-t)|(s.X<x0+t)|(s.X>x1-t),): s.cells(m&(s.X>x0)&(s.X<x1),3,FRAME,.05,(9,2))
        if corner:
            for cx in(x0,x1-corner):
                for cy in(0,s.h-corner): s.cells((s.X>cx)&(s.X<cx+corner)&(s.Y>cy)&(s.Y<cy+corner),4,TRIM,.02)
    def tri(s,a,b,c):
        g=lambda p,q:(s.X-q[0])*(p[1]-q[1])-(p[0]-q[0])*(s.Y-q[1]); d=[g(a,b),g(b,c),g(c,a)]; return ~(((d[0]<0)|(d[1]<0)|(d[2]<0))&((d[0]>0)|(d[1]>0)|(d[2]>0)))
    def seg(s,a,b,half):
        v=b-a; L=max(v@v,1e-9); t=np.clip(((s.X-a[0])*v[0]+(s.Y-a[1])*v[1])/L,0,1); return np.hypot(s.X-a[0]-t*v[0],s.Y-a[1]-t*v[1]),t*L**.5
    def board(s,p,pen,edge,lv,col,pid,seat=False,rise=1.0):
        """one line as boards: mitred corners, dark edge all round, and at a crossing the later one over the earlier one"""
        p=np.asarray(p,float); cs=corners(p); ci=[c[0] for c in cs]; half=pen/2
        # legs between corners
        cut=[0]+ci+[len(p)-1]; at=0; mw=s.part==pid; total=np.zeros_like(mw)
        for j,(i0,i1) in enumerate(zip(cut,cut[1:])):
            q=p[i0:i1+1]; d=np.full(s.X.shape,1e9); wy=np.zeros(s.X.shape); L=0
            for a,b in zip(q,q[1:]):
                dd,t=s.seg(a,b,half); m=dd<d-1e-9; d=np.where(m,dd,d); wy=np.where(m,L+t,wy); L+=np.hypot(*(b-a))
            m=d<=half
            # flat ends at the line's two ends stay round; mitre at the corner before
            if j>0:
                u=p[i0]-p[i0-1]; v=p[i0+1]-p[i0]; u=u/np.hypot(*u); v=v/np.hypot(*v); tn=math.atan2(u[0]*v[1]-u[1]*v[0],u@v)
                if abs(tn)<2.75:
                    sd=-np.sign(tn); n1=np.array([-u[1],u[0]])*sd*half; n2=np.array([-v[1],v[0]])*sd*half; k=n1+n2; k=k/np.hypot(*k)*min(half/math.cos(tn/2),half*2.3)
                    mm=s.tri(p[i0],p[i0]+n1,p[i0]+k)|s.tri(p[i0],p[i0]+k,p[i0]+n2); m|=mm; wy=np.where(mm,0,wy)
            near=(d<=half+edge)
            old=(s.part==pid)
            wayd=(at+wy)-s.way
            # a crossing: an older board of the same sign, far back on the way, and not the corner both share
            ok=old&(wayd>2.6*pen)
            if j>0 and len(q)<1e9:
                c=p[i0]; th=math.pi-cs[j-1][1]; free=min(pen*1.25/max(math.sin(th/2),.16),pen*5)
                ok&=~((s.leg==j-1)&(np.hypot(s.X-c[0],s.Y-c[1])<free))
            if not seat: 
                e=near&ok&~m
                s.cells(e,lv-1,EDGE,.02)
            if seat: total|=near
            else:
                s.cells(m,lv,col)
            s.part[m]=pid; s.way=np.where(m,at+wy,s.way); s.leg=np.where(m,j,s.leg); at+=L; mw|=m
        if not seat:          # the dark edge round the whole
            g=s.grow(mw,edge)&~mw; g&=(s.H<lv); s.cells(g,max(2,lv-3) if pid==0 else lv-1,EDGE,.02)
        return mw
    def grow(s,m,r):
        k=int(math.ceil(r)); o=m.copy(); 
        for dy in range(-k,k+1):
            for dx in range(-k,k+1):
                if dx*dx+dy*dy<=r*r+.5 and (dx or dy):
                    o[max(0,dy):s.h+min(0,dy),max(0,dx):s.w+min(0,dx)]|=m[max(0,-dy):s.h-max(0,dy),max(0,-dx):s.w-max(0,dx)]
        return o
    def shape(s,m,edge,lv,col,pid=2,under=None):
        g=s.grow(m,edge)&~m; s.cells(g&(s.H<=lv),lv-1 if under is None else under,EDGE,.02); s.cells(m,lv,col); s.part[m]=pid
    def nail(s,c,r,lv):
        d=np.hypot(s.X-c[0],s.Y-c[1]); s.cells(d<=r+1.6,lv-1,EDGE,.02); s.cells(d<=r,lv,NAIL*.82,.02); s.cells(d<=r*.74,lv+1,NAIL,.02); q=np.hypot(s.X-c[0]+r*.22,s.Y-c[1]+r*.22); s.cells(q<=r*.3,lv+2,np.array([255,242,200.]),0)
        s.part[d<=r]=3
LEN=.42; ES=1.0; CAP=.11; SL=1.0          # (the hand's book: shorter and smaller endings, wider boards)
TWOWAY={'earth','ice','psychic','shadow','necromancy','life','blood','arcane','time'}      # the start lies where the line also ends or passes: a notch says which way first
HALF={'wall':2.1,'raise':1.7,'rune':1.3,'beam':1.2}
THING={'wall':1.25,'beam':2.2,'rune':2.1,'raise':.9}
def tail(b,form,pn=.1):
    """the ending as it is shown. Straight ones: of the recogniser's own ways, sides and lengths the one that lies clearest of the sign."""
    sg=sign(b)
    if not form: return sg,None
    d=resample(sg,.02); bx=box(sg); side=max(bx[2]-bx[0],bx[3]-bx[1]); mid=np.array([(bx[0]+bx[2])/2,(bx[1]+bx[3])/2])
    W=ways(form,sg)
    if form not in('bolt','beam','wall','rune','raise'): return sg,ending(form,sg,sg)
    best=None; least=9e9; pe=pn*ES
    for i,w in enumerate(W if form in('bolt','beam','wall') else W[:1]):
        u=(w[-1]-w[0])/math.dist(w[0],w[-1]); n=np.array([-u[1],u[0]])
        for o in [0]+[s*x for x in(1.25*pn,1.6*pn,2.2*pn,3*pn) for s in(1,-1)]:
            for L in np.arange(.12,1.0,.04):
                if L<1.5*pn+(0 if not o else .5*pn): continue
                p=w[0]+n*o; e=np.array([p+u*t for t in np.arange(0,L+.001,.02)]); hd=np.array([p+u*t+n*q for t in np.arange(L,L+pe*(1.9+THING.get(form,0)),.02) for q in(np.array([-1,-.5,0,.5,1])*pe*(HALF.get(form,1.15) if t>L+1.9*pe else 1.15))])
                far=e[np.hypot(*(e-w[0]).T)>1.3*pn]; sh=(np.sqrt(((far[:,None]-d[None])**2).sum(-1).min(1))<pn*1.0).sum()*.02 if len(far) else 0
                h=(np.sqrt(((hd[:,None]-d[None])**2).sum(-1).min(1))<pn*.85).mean()
                ft=0
                if o: q=np.array([w[0]+n*o*t for t in np.linspace(.0,1,8)]); q=q[np.hypot(*(q-w[0]).T)>1.0*pn]; ft=(np.sqrt(((q[:,None]-d[None])**2).sum(-1).min(1))<pn*.7).mean() if len(q) else 0
                c=sh*1.6+h*1.3+ft*.6+(abs(o)/pn*.09+.10 if o else 0)+abs(L-side*LEN)*(.35 if L<side*LEN else .6)+i*(.03 if form in('bolt','beam') else .02)
                if o and n@(mid-w[0])*o>0: c+=.06
                st3=d[(np.arange(len(d))*.02>1.2*pn)&(np.arange(len(d))*.02<3.6*pn)]
                if len(far) and (np.sqrt(((st3[:,None]-far[None])**2).sum(-1).min(1))<pn*.8).mean()>.5: c+=.3
                if c<least: least=c; best=(w[0],n*o,u,L)
    p0,o,u,L=best
    e=np.array([p0+o+u*t for t in np.linspace(0,L,20)])
    return sg,(e if not np.any(o) else np.vstack([p0,e]))
CHAOS=None
def lay(b,form,room,pen,edge,k=None):
    """scale and place: room=(x,y,w,h) in cells. returns sign, ending, pen, scale"""
    def at(k,sg,e):
        pn=min(pen,min(SLIM.get(b,9)*SL,CAP)*k); S=sg*k; E=None if e is None else e*k
        g=pn*.62+edge; a=S if E is None else np.vstack([S,E]); lo=a.min(0)-g; hi=a.max(0)+g
        pts=[S[0]-FIRSTDIR(S)*pn*1.25]
        if E is not None and form!='tether':
            u=E[-1]-E[-2]; u=u/np.hypot(*u); n=np.array([-u[1],u[0]]); R=1.9+THING.get(form,.1); R2=2.0 if form=='wall' else 1.6 if form=='raise' else 1.3
            pts+=[E[-1]+u*pn*ES*R+n*pn*ES*R2,E[-1]+u*pn*ES*R-n*pn*ES*R2]
        if form=='': pts+=[S[-1]+pn*2.2*np.array(q) for q in((1,1),(-1,-1),(1,-1),(-1,1))]
        pts=np.array(pts); return S,E,pn,np.minimum(lo,pts.min(0)-edge),np.maximum(hi,pts.max(0)+edge)
    sg,e=tail(b,form,pen/95); K=10.
    for it in range(2):
        K=10.
        while True:
            S,E,pn,lo,hi=at(K+1,sg,e)
            if hi[0]-lo[0]>room[2] or hi[1]-lo[1]>room[3] or (k and K+1>k): break
            K+=1
        if it==0: sg,e=tail(b,form,min(pen/K,min(SLIM.get(b,9)*SL,CAP))+.3*edge/K)
    S,E,pn,lo,hi=at(K,sg,e); by=np.array([room[0]+room[2]/2,room[1]+room[3]/2])-(lo+hi)/2
    return S+by,(None if E is None else E+by),pn,K
def draw(f,S,E,form,pn,edge,first,seats=(),end=True,base=5,what=('sign','ending'),nailed=True):
    """first: a nail where the wand goes down, else a small one"""
    if 'sign' in what: f.board(S,pn,edge,base,CREAM,0)
    u0=FIRSTDIR(S)
    if 'ending' in what and E is not None:
        pe=pn*ES; bw=pe*.80; u=E[-1]-E[max(0,len(E)-4)]; u=u/np.hypot(*u); n=np.array([-u[1],u[0]]); lv=base+3
        if form=='tether': f.board(E,bw,edge,lv,BRASS,1); tip=None
        else:
            f.board(E,bw,edge,lv,BRASS,1); hp=pe if form not in('orbit','nova') else pe*.95
            def head(c,k=1.0): return polymask(f.w,f.h,[[c+u*hp*1.9*k,c-u*hp*.15+n*hp*1.22*k,c-u*hp*.15-n*hp*1.22*k]])
            m=head(E[-1]); tip=E[-1]+u*hp*1.9
            f.shape(m,edge,lv+1,BRASS)
        if form=='wall':
            c=tip+u*pe*.62; X,Y=f.X-c[0],f.Y-c[1]; a=pe*.52; b=pe*1.9; m=(abs(X)<=a)&(abs(Y)<=b); f.shape(m,edge,lv+1,BRASS)
            rows=4; 
            if pe>7:
                for i in range(1,rows): f.cells(m&(abs(Y+b-2*b*i/rows)<=.75),lv,EDGE,.02)
                for i in range(rows): f.cells(m&(Y>-b+2*b*i/rows)&(Y<-b+2*b*(i+1)/rows)&(abs(X-(a*.28 if i%2 else -a*.28))<=.75),lv,EDGE,.02)
        if form=='raise':
            c=tip+u*pe*.42; f.shape((abs(f.X-c[0])<=pe*1.5)&(abs(f.Y-c[1])<=pe*.36),edge,lv+1,BRASS)
        if form=='beam':
            c=tip+u*pe*1.15; d=np.hypot(f.X-c[0],f.Y-c[1]); f.shape((d<=pe*.98)&(d>=pe*.46),edge,lv+1,BRASS); f.cells(d<pe*.46-.1,2,EDGE,.02)
        if form=='rune':
            c=tip+u*pe*.95; d=abs(f.X-c[0])+abs(f.Y-c[1]); f.shape(d<=pe*1.15,edge,lv+1,BRASS); f.cells(d<=pe*.42,lv-1,EDGE,.02)
    if 'ending' in what and form=='':
        for i in range(8):
            a=ang(22.5+45*i); c=S[-1]; n=np.array([-a[1],a[0]]); m=polymask(f.w,f.h,[[c+a*pn*1.05+n*pn*.30,c+a*pn*2.1,c+a*pn*1.05-n*pn*.30]]); f.shape(m,max(1,edge-1),base+2,BRASS)
    if nailed and ('nail' in what or 'sign' in what):
        r=pn*(.60 if first else .40); S2=resample(S,1.0); far=S2[np.hypot(*(S2-S[0]).T)>pn*1.3]
        if E is not None: far=np.vstack([far,resample(E,1.0)])
        def room_at(c): return np.hypot(*(far-c).T).min()
        nn=np.array([-u0[1],u0[0]]); c0=S[0]; opts=[c0-u0*pn*.72]
        if room_at(opts[0])<pn*1.05: opts+=[c0-u0*pn*.5+nn*pn*.5,c0-u0*pn*.5-nn*pn*.5,c0+nn*pn*.72,c0-nn*pn*.72]
        sc=[room_at(c) for c in opts]; c=opts[int(np.argmax(sc))]
        if max(sc)<pn*.9: c=c0
        if first: f.nail(c,r,base+2)
        else:
            c=S[0]
            L=np.r_[0,np.cumsum(np.hypot(*np.diff(S,axis=0).T))]; t=0; f.slid=0
            while E is not None and t<pn*3 and np.hypot(*(resample(E,1.0)-c).T).min()<pn*.95:
                t+=pn*.15; c=np.array([np.interp(t,L,S[:,0]),np.interp(t,L,S[:,1])]); f.slid=t
            f.nail(c,pn*.36,base+2)
        f.mark=None
def notch(f,S,pn,lv,at):
    """one saw cut across the first board, pointed the way the hand goes"""
    L=np.r_[0,np.cumsum(np.hypot(*np.diff(S,axis=0).T))]; q=lambda t: np.array([np.interp(t,L,S[:,0]),np.interp(t,L,S[:,1])])
    c=q(at); u=q(at+1)-q(at-1); u=u/np.hypot(*u); x=(f.X-c[0])*u[0]+(f.Y-c[1])*u[1]; y=abs((f.X-c[0])*u[1]-(f.Y-c[1])*u[0])
    w=max(.8,pn*.10); m=(y<=pn/2)&(abs(x+y*.9-pn*.3)<=w); f.cells(m,lv-2,EDGE*1.15,.02)
def nn(f,s,S,pn,first):
    if s in TWOWAY and pn>5: notch(f,S,pn,5,pn*2.1 if first else f.slid+pn*1.35)
def pair(w,h,a,b,form,pen=12,edge=2,pad=8,split=None,first_big=1.15):
    f=Field(w,h)
    if b is not None and split is None:          # the seam stands where both signs become largest
        best=-1
        for sp in(.38,.42,.46,.50):
            x=int(round(w*sp)); k2=lay(b,form,(x+pad-1,pad,w-x-2*pad+1,h-2*pad),pen,edge)[3]; k1=lay(a,None,(pad,pad,x-2*pad,h-2*pad),pen,edge,k=k2*first_big)[3]
            if min(k1,k2)+.3*max(k1,k2)>best: best=min(k1,k2)+.3*max(k1,k2); split=sp
    if b is None:
        f.dye(0,w,a); f.frame(0,w); S,E,pn,k=lay(a,form,(pad,pad,w-2*pad,h-2*pad),pen,edge); draw(f,S,E,form,pn,edge,True); f.scale=(k,); return f
    x=int(round(w*split)); f.dye(0,x,a); f.dye(x,w,b); f.frame(0,x+1); f.frame(x-1,w)
    S2,E2,p2,k2=lay(b,form,(x+pad-1,pad,w-x-2*pad+1,h-2*pad),pen,edge)
    S1,_,p1,k1=lay(a,None,(pad,pad,x-2*pad,h-2*pad),pen,edge,k=k2*first_big)
    draw(f,S1,None,None,p1,edge,True); nn(f,a,S1,p1,True); f.part[:]=-1; f.way[:]=-1e9; draw(f,S2,E2,form,p2,edge,False); nn(f,b,S2,p2,False); f.scale=(k1,k2); return f
def flat(f,c=4,light=(.55,.8)):
    """a quick front view: shadow to the lower right, sides under every step"""
    H=f.H.repeat(c,0).repeat(c,1).astype(float); C=f.C.repeat(c,0).repeat(c,1).copy(); sh=np.zeros(H.shape)
    for k in range(1,2*c*2):
        dx,dy=int(k*light[0]),int(k*light[1]); D=np.full_like(H,-9); D[dy:,dx:]=H[:H.shape[0]-dy,:H.shape[1]-dx]; sh=np.maximum(sh,(D-H)>k/c*.9)
    C*=(1-.45*sh)[...,None]
    for k in range(1,c): 
        U=np.full_like(H,-9); U[k:]=H[:-k]; e=(U-H)*.7*1>k/c*1.0; C[e]=np.roll(C,k,0)[e]*.72
    return Image.fromarray(C.clip(0,255).astype('uint8'))
if __name__=='__main__':
    T=[('earth','fire','wall'),('air','blood','bolt'),('air','shadow','wall'),('ice','psychic','beam'),('lightning','light','raise'),('fire','time','wall'),('water','earth','rune'),('psychic','arcane','bolt'),('gravity','necromancy','raise'),('fire','blades','imbue'),('beasts','nature','raise'),('sound','chaos','orbit')]
    im=Image.new('RGB',(4*256*2+50,3*168*2+40),(240,215,165))
    for i,(a,b,fo) in enumerate(T):
        f=pair(256,168,a,b,fo); print(a,b,fo,[round(k) for k in f.scale]); im.paste(flat(f,2),(10+i%4*(522),10+i//4*(346)))
    im.save('twelve.png')
