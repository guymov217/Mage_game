"""Tiny constructive voxel model API. Coordinates are cell centers, +Y up, +Z front."""
from math import ceil, floor, dist
from functools import lru_cache

@lru_cache(None)
def _offsets(r):
    n=int(r)
    return [(x,y,z) for x in range(-n,n+1) for y in range(-n,n+1) for z in range(-n,n+1)
            if x*x+y*y+z*z<=r*r+1.e-9]

class Model:
    def __init__(self,name,scale):
        self.name=name
        self.scale=scale
        self.cells={}
        self.current='body'

    def part(self,name):
        self.current=name

    def put(self,x,y,z,c):
        xyz=round(x),round(y),round(z)
        if c is None: self.cells.pop(xyz,None)
        else: self.cells[xyz]=(c,self.current)

    def box(self,a,b,c):
        (x0,x1),(y0,y1),(z0,z1)=[sorted((round(v),round(w))) for v,w in zip(a,b)]
        for x in range(x0,x1+1):
            for y in range(y0,y1+1):
                for z in range(z0,z1+1):
                    self.put(x,y,z,c)

    def ell(self,center,radii,c):
        u,v,w=center
        a,b,d=[max(0.001,r) for r in radii]
        for x in range(ceil(u-a),floor(u+a)+1):
            xx=((x-u)/a)**2
            for y in range(ceil(v-b),floor(v+b)+1):
                yy=xx+((y-v)/b)**2
                if yy>1.00000001: continue
                dz=(max(0,1-yy)**.5)*d
                for z in range(ceil(w-dz-1.e-8),floor(w+dz+1.e-8)+1):
                    self.put(x,y,z,c)

    def ball(self,center,r,c):
        if r<0.75: self.put(*center,c)
        else: self.ell(center,(r,r,r),c)

    def line(self,a,b,r,c):
        n=max(1,ceil(dist(a,b)*2))
        offsets=_offsets(r)
        prev=None
        for i in range(n+1):
            center=tuple(round(u+(v-u)*i/n) for u,v in zip(a,b))
            if center==prev: continue
            prev=center
            x,y,z=center
            for dx,dy,dz in offsets:
                self.put(x+dx,y+dy,z+dz,c)
    def path(self,points,r,c):
        for a,b in zip(points,points[1:]): self.line(a,b,r,c)
