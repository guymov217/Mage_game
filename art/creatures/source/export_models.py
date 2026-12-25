"""Build GLB meshes, MagicaVoxel source and the in-game model catalog. Python 3.10+."""
import json, sys, struct, re, importlib, base64, zlib
from bones import SKELETONS, bake
from collections import defaultdict
from pathlib import Path
from math import prod

OUT=Path(__file__).resolve().parents[1]
MODELS={
'ink_drops':('טיפות דיו','Ink Drops'), 'glyph_moth':('עש סמלים','Glyph Moth'),
'wandering_echo':('הד תועה','Wandering Echo'), 'mana_leech':('עלוקת מאנה','Mana Leech'),
'rune_snake':('נחש רונות','Rune Snake'), 'alchemy_toad':('קרפדת אלכימיה','Alchemy Toad'),
'mirror_shard':('רסיס מראה','Mirror Shard'), 'root_lurker':('אורב שורשים','Root Lurker'),
'living_bell':('פעמון חי','Living Bell'), 'foldling_crane':('קיפולית • עגור','Foldling • Crane'),
'lantern_eater':('אוכל פנסים','Lantern Eater'), 'star_grain':('גרגר כוכבים','Star Grain'),
'open_tome':('הכרך הפתוח','The Open Tome'), 'forgotten_lecturer':('המרצה שנשכח','The Forgotten Lecturer'),
'ink_whale':('לווייתן הדיו','Ink Whale'), 'moth_mother':('אם העש','Mother of Moths'),
'mirror_double':('כפיל המראה','Mirror Double'), 'pot_heart':('לב העציץ','Heart of the Pot'),
'devouring_cloud':('הענן הבולע','Devouring Cloud'), 'ink_drop':('טיפת דיו','Ink Drop'),
'great_ink_drop':('טיפת דיו גדולה','Great Ink Drop'), 'foldling_frog':('קיפולית • צפרדע','Foldling • Frog'),
'foldling_box':('קיפולית • תיבה','Foldling • Box'), 'foldling_sheet':('קיפולית • דף','Foldling • Sheet')}
MODULES=['chapter','wild','spirits','rooted','sky','academy']
def pack(fmt,*v):
    return struct.pack('<'+fmt,*v)

def bounds(cells):
    return [(min(c),max(c)) for c in zip(*cells)]

def rgb(c):
    return bytes.fromhex(c.lstrip('#').rstrip('!~*'))

def linear(c):
    return tuple((v/255/12.92 if v/255<=.04045 else ((v/255+.055)/1.055)**2.4) for v in rgb(c))

def magica(m,limits):
    def chunk(key,data):
        return key+pack('II',len(data),0)+data
    (x0,x1),(y0,y1),(z0,z1)=limits
    palette=sorted(set(rgb(c) for c,p in m.cells.values()))
    assert len(palette)<=255 and max(b-a for a,b in limits)<256
    ids={c:i+1 for i,c in enumerate(palette)}
    data=chunk(b'SIZE',pack('III',x1-x0+1,z1-z0+1,y1-y0+1))
    data+=chunk(b'XYZI',pack('I',len(m.cells))+b''.join(pack('BBBB',x-x0,z1-z,y-y0,ids[rgb(c)]) for (x,y,z),(c,p) in m.cells.items()))
    data+=chunk(b'RGBA',b''.join(c+b'\xff' for c in palette).ljust(1024,b'\x00'))
    return b'VOX '+pack('I',150)+b'MAIN'+pack('II',0,len(data))+data

def quads(cells):
    """Join adjacent, coplanar faces of equal color per rigid part."""
    for axis in range(3):
        u,v=(axis+1)%3,(axis+2)%3
        for sign in (1,-1):
            planes=defaultdict(dict)
            for p,col in cells.items():
                q=list(p); q[axis]+=sign
                if tuple(q) not in cells:
                    planes[(p[axis],col)][(p[u],p[v])]=True
            for (a,col),face in planes.items():
                for i,j in sorted(face,key=lambda p:(p[1],p[0])):
                    if (i,j) not in face: continue
                    w=h=1
                    while (i+w,j) in face: w+=1
                    while all((ii,j+h) in face for ii in range(i,i+w)): h+=1
                    for ii in range(i,i+w):
                        for jj in range(j,j+h): del face[ii,jj]
                    n=[0,0,0]; n[axis]=sign
                    verts=[]
                    for s,t in ((0,0),(w,0),(w,h),(0,h)):
                        p=[0,0,0]; p[axis]=a+.5*sign; p[u]=i+s-.5; p[v]=j+t-.5
                        verts.append(p)
                    yield col,n,(verts if sign>0 else verts[::-1])

def skinned_quads(cells,layers):
    """One face per exposed cell side, never joined, so a bend runs through every row of cells. A side between two layers is
    closed on both: what moves apart shows its inside, never a hole."""
    for p,col in cells.items():
        for axis in range(3):
            u,v=(axis+1)%3,(axis+2)%3
            for sign in (1,-1):
                q=list(p); q[axis]+=sign; q=tuple(q)
                if q in cells and layers[q]==layers[p]: continue
                n=[0,0,0]; n[axis]=sign
                verts=[]
                for s,t in ((0,0),(1,0),(1,1),(0,1)):
                    w=[0,0,0]; w[axis]=p[axis]+.5*sign; w[u]=p[u]+s-.5; w[v]=p[v]+t-.5
                    verts.append(w)
                yield col,n,(verts if sign>0 else verts[::-1]),layers[p]

def glb(m,limits,layers=None):
    doc={'asset':{'version':'2.0','generator':'Ordan voxel mesh builder'},'scene':0,'scenes':[{'nodes':[0]}],
         'nodes':[{'name':m.name,'children':[]}],'meshes':[],'materials':[],'accessors':[],'bufferViews':[]}
    binary=bytearray()
    def access(raw,target,n,kind,component,**kwargs):
        binary.extend(bytes(-len(binary)%4))
        view={'buffer':0,'target':target,'byteOffset':len(binary),'byteLength':len(raw)}
        doc['bufferViews'].append(view); binary.extend(raw)
        doc['accessors'].append(dict(bufferView=len(doc['bufferViews'])-1,componentType=component,count=n,type=kind,**kwargs))
        return len(doc['accessors'])-1

    mats={}
    def material(key):
        if key in mats: return mats[key]
        pbr={'metallicFactor':.52 if key=='~' else .0,'roughnessFactor':.26 if key=='~' else .18 if key=='*' else .76}
        mat={'name':{'~':'Silver','*':'Glaze','':'Matte'}.get(key,'Light_'+key.strip('#!')),'pbrMetallicRoughness':pbr}
        if key.endswith('!'): mat['emissiveFactor']=linear(key)
        mats[key]=len(doc['materials']); doc['materials'].append(mat)
        return mats[key]

    root=[(lo+hi)/2 if i!=1 else lo-.5 for i,(lo,hi) in enumerate(limits)]
    parts=defaultdict(dict)
    for xyz,(col,part) in m.cells.items():
        assert re.fullmatch('#?[a-fA-F0-9]{6}[!~*]?',col), (m.name,col)
        parts[part][xyz]=col.lstrip('#').lower()
    total=0
    for part,cells in parts.items():
        pivot=[(lo+hi)/2 for lo,hi in bounds(cells)]
        trans=[(pivot[i]-root[i])*m.scale for i in range(3)]
        mesh={'name':part,'primitives':[]}
        by_mat=defaultdict(list)
        for col,n,verts,*layer in (skinned_quads(cells,layers) if layers else quads(cells)):
            key=col if col.endswith('!') else col[6:]
            by_mat[key].append((col,n,verts,*layer))
        for key,faces in by_mat.items():
            uvs=bytearray(); pos=bytearray(); normals=bytearray(); colors=bytearray(); idx=bytearray()
            lo=[1e6]*3; hi=[-1e6]*3
            for f,(col,n,quad,*layer) in enumerate(faces):
                k=f*4
                idx.extend(pack('6I',k,k+1,k+2,k,k+2,k+3))
                normals.extend(pack('3f',*n)*4)
                if layer: uvs.extend(pack('2f',(layer[0]+.5)/16,.5)*4)
                colors.extend(pack('4H',*(round(l*65535) for l in linear(col)),65535)*4)
                for vertex in quad:
                    xyz=[(v-p)*m.scale for v,p in zip(vertex,pivot)]
                    for axis,t in enumerate(xyz):
                        lo[axis]=min(lo[axis],t); hi[axis]=max(hi[axis],t)
                    pos.extend(pack('3f',*xyz))
            nf=len(faces); total+=2*nf
            prim={'attributes':{'POSITION':access(pos,34962,nf*4,'VEC3',5126,min=lo,max=hi),
                                'NORMAL':access(normals,34962,nf*4,'VEC3',5126),
                                'COLOR_0':access(colors,34962,nf*4,'VEC4',5123,normalized=True)},
                  'indices':access(idx,34963,nf*6,'SCALAR',5125),'material':material(key)}
            if uvs: prim['attributes']['TEXCOORD_0']=access(uvs,34962,nf*4,'VEC2',5126)
            mesh['primitives'].append(prim)
        doc['nodes'][0]['children'].append(len(doc['nodes']))
        doc['nodes'].append({'name':part,'mesh':len(doc['meshes']),'translation':trans})
        doc['meshes'].append(mesh)
    doc['buffers']=[{'byteLength':len(binary)}]
    meta=json.dumps(doc,separators=(',',':')).encode()
    meta+=b' '*(-len(meta)%4)
    data=pack('4sII',b'glTF',2,28+len(meta)+len(binary))+pack('I4s',len(meta),b'JSON')+meta+pack('I4s',len(binary),b'BIN\0')+binary
    return data,total,list(parts)

def export(m):
    limits=bounds(m.cells)
    rig=SKELETONS[m.name]() if m.name in SKELETONS else None
    layers={p:rig.layer_of(*p,part) for p,(_,part) in m.cells.items()} if rig else None
    glbdata,tris,parts=glb(m,limits,layers)
    if rig:
        (OUT/'bones').mkdir(exist_ok=True)
        (OUT/'bones'/(m.name+'.json')).write_text(json.dumps(bake(rig,layers,limits,m.scale))+'\n',encoding='ascii')
    voxdata=magica(m,limits)
    for directory,ext,raw in [('models','.glb',glbdata),('voxels','.vox',voxdata)]:
        (OUT/directory).mkdir(exist_ok=True)
        (OUT/directory/(m.name+ext)).write_bytes(raw)
    dims=[b-a+1 for a,b in limits]
    print(m.name,dims,len(m.cells),'cells',tris,'triangles',len(parts),'parts',flush=True)
    he,en=MODELS[m.name]
    number=list(MODELS).index(m.name)
    return dict(id=m.name,he=he,en=en,category=('creature' if number<12 else 'boss' if number<19 else 'variant'),
                voxel_m=m.scale,dimensions=dims,size_m=[round(d*m.scale,4) for d in dims],
                cell_count=len(m.cells),triangles=tris,parts=parts)

def part_indices(m):
    """One part index per XYZI record. Keep the VOX itself standard MagicaVoxel."""
    table = {name: idx for idx, name in enumerate(dict.fromkeys(p for _,p in m.cells.values()))}
    indices = bytes(table[p] for _,p in m.cells.values())
    return base64.b64encode(zlib.compress(indices, 9)).decode('ascii')

def main():
    selected=sys.argv[1:] or MODULES
    info={}
    cell_parts={}
    for module in selected:
        assert module in MODULES
        for m in importlib.import_module(module).build():
            assert m.name not in info
            info[m.name]=export(m)
            cell_parts[m.name]=part_indices(m)
    if not sys.argv[1:]:
        assert set(info)==set(MODELS),set(MODELS)^set(info)
        (OUT/'cell_parts.json').write_text(json.dumps(cell_parts,indent=2)+'\n', encoding='ascii')
        (OUT/'catalog.json').write_text(json.dumps([info[k] for k in MODELS],ensure_ascii=False,indent=2)+'\n',encoding='utf8')

if __name__=='__main__': main()
