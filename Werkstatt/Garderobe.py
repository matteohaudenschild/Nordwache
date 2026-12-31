"""Fünf zusätzliche Garderoben für die vorhandenen, bekleideten Spielfiguren.
Blender im Hintergrund, ab -- sind Quellordner der Grundfiguren und
das Ausgabeverzeichnis anzugeben. Keine Änderungen an den Rohdaten.
Die Bindeposen, Schuhe, Haare und Gesichtszüge bleiben unverändert.
"""
import os,zipfile,io,json,gzip,struct,re,posixpath as pp
from pathlib import Path
import numpy as np
from functools import lru_cache
import bpy,sys
argv=sys.argv[sys.argv.index("--")+1:]
if len(argv)!=2: raise SystemExit("Quell- und Zielordner fehlen.")
pr=Path(argv[1]).resolve()
os.chdir(Path(argv[0]).resolve())
z=zipfile.ZipFile("system.zip")
assets=pr/"personen"
assets.mkdir(parents=True,exist_ok=True)
def read(p):return z.read(p).decode("utf8",errors="replace")
def rows(x):return [l.strip().split() for l in x.splitlines() if l.strip() and not l.startswith('#')]
@lru_cache(maxsize=42)
def obj(name):
  x=read(name) if '/' in name else Path(name).read_text(encoding="utf-8")
  pos=[];uv=[];idx=[];groups={};group="body"
  for l in rows(x):
    if l[0]=='v':pos.append([float(c) for c in l[1:4]])
    if l[0]=='vt':uv.append((float(l[1]),1-float(l[2])))
    if l[0]=='g':group=l[1]
    if l[0]!='f':continue
    for i in range(2,len(l)-1):
      f=[tuple(int(t)-1 for t in s.split("/")[:2]) for s in [l[1],l[i],l[i+1]]]
      if name=='base.obj' and group!='body':
        if group not in groups:groups[group]=set()
        groups[group].update(p[0] for p in f)
      else:
        idx.append(f)
  return np.array(pos),np.array(uv),np.array(idx,dtype='i4'),groups
base,uv,body,groups=obj("base.obj")
rig=json.load(open("rig.game_engine.json"))
weights=json.load(open("weights.game_engine.json"))["weights"]
names=['pelvis','spine_01','spine_03','neck_01','head']
parents=[-1,0,1,2,3]
for side in ('r','l'):
  n=len(names)
  names+=[b+'_'+side for b in ['upperarm','lowerarm','hand','thigh','calf','foot']]
  parents.extend([2,n,n+1,0,n+3,n+4])
W=np.zeros((len(base),len(names)))
for key,pairs in weights.items():
  if not pairs:continue
  name=key
  if key=='spine_02':name='spine_03'
  if key.startswith("clavicle"):name='spine_03'
  if key.startswith("ball_"):name="foot_"+key[-1]
  if not name in names: name=("hand_"+key[-1]) if key[-1] in 'lr' else 'pelvis'
  arr=np.array(pairs)
  W[arr[:,0].astype(int),names.index(name)]+=arr[:,1]
def shape(name):
  fn=Path(name+'.target.gz')
  m=np.zeros_like(base)
  with gzip.open(fn,'rt') as f:
    for l in f:
      if l.startswith('#') or l.strip()=='':continue
      idx,a,b,c=l.split()
      m[int(idx)]=[float(a),float(b),float(c)]
  return m
def source(key):
  basefile=pp.dirname(key)
  l=rows(read(key))
  p=next(t[1] for t in l if t[0].lower()=='diffusetexture')
  return pp.normpath(pp.join(basefile,p))
def mapfile(name,src):
  file=assets/(name+'.png')
  if name in ('clothes_male_casualsuit03','clothes_male_worksuit01') and (not file.exists() or file.stat().st_size!=z.getinfo(src).file_size):
    file.write_bytes(z.read(src))
  return name
def cloth(shape,typ,name,material=''):
  file=typ+'/'+name+'/'+name+'.mhclo'
  data=rows(read(file))
  raw=read(file)
  masks=raw.partition('delete_verts')[2]
  sel=set()
  for a,b in re.findall(r'(\d+)(?:\s*\-\s*(\d+))?', masks):
    if b:sel.update(range(int(a),int(b)+1))
    else:sel.add(int(a))
  scale=np.ones(3)
  ind=[]; wt=[]; ofs=[]
  use=False
  for l in data:
    if l[0]=='verts':use=True;continue
    if l[0]=='delete_verts':break
    if not use:
      if l[0].endswith('_scale') and l[0][0] in 'xyz':
        i='xyz'.index(l[0][0])
        scale[i]=abs(shape[int(l[1]),i]-shape[int(l[2]),i])/float(l[3])
      elif l[0]=='obj_file':mesh=pp.join(pp.dirname(file),l[1])
      elif l[0]=='material' and not material:material=pp.normpath(pp.join(pp.dirname(file),l[1]))
      continue
    if not l[0].isdigit():continue
    if len(l)==1:
      ind.append([int(l[0]),0,0]);wt.append([1.,0,0]);ofs.append([0.,0,0])
    else:
      ind.append(list(map(int,l[:3])));wt.append(list(map(float,l[3:6])));ofs.append(list(map(float,l[6:9])))
  pos,uv,tris,_=obj(mesh)
  if len(pos)!=len(ind):raise ValueError((file,len(pos),len(ind)))
  ix=np.array(ind)
  factor=np.array(wt)[:,:,None]
  fitted=(shape[ix]*factor).sum(axis=1)+np.array(ofs)*scale
  skin=(W[ix]*factor).sum(axis=1)
  if material not in z.namelist():material=pp.join(typ,name,name+".mhmat")
  mat=mapfile(typ+'_'+(name if typ!='eyes' else Path(material).stem),source(material))
  return (fitted,uv,tris,skin,mat),sel
def encode_string(t):
  raw=t.encode()
  stream.write(struct.pack("<I",len(raw)));stream.write(raw)
def numbers(a,fmt='f'):
  stream.write(np.asarray(a,dtype='<'+fmt+'4').tobytes())
def save_mesh(P,T,F,W,tag,origin,scale):
  # Normal vectors are shared at seams, indices are split by UV.
  xyz=(P-origin)*scale
  ijk=F[:,:,0]
  a,b,c=xyz[ijk].transpose((1,0,2))
  fn=np.cross(b-a,c-a)
  normals=np.zeros_like(P)
  for j in range(3):np.add.at(normals,ijk[:,j],fn)
  normals/=np.maximum(1e-10,np.linalg.norm(normals,axis=1,keepdims=True))
  table,flat=np.unique(F.reshape((-1,2)),axis=0,return_inverse=True)
  position,tex=table.T
  # The vertex order for Godot is clockwise.
  inds=flat.reshape((-1,3))[:,[0,2,1]]
  ww=W[position]
  joints=np.argsort(ww,axis=1)[:,-4:][:,::-1]
  strength=np.take_along_axis(ww,joints,axis=1)
  bad=strength.sum(axis=1)<.00001
  if bad.any():strength[bad,0]=1.
  strength/=strength.sum(axis=1,keepdims=True)
  encode_string(tag)
  numbers([len(position),inds.size],'i')
  numbers(xyz[position]);numbers(normals[position]);numbers(T[tex])
  numbers(joints,'i');numbers(strength);numbers(inds,'i')
def make(num,race,sex,age,muscle,bulk,dress,shoes,hair,eyes,brow,height,extension=None):
  stem=f'{race}-{sex}'
  morph=base+shape(stem+'-young')*(1.-age)+shape(stem+'-old')*age
  morph+=shape(f'universal-{sex}-young-maxmuscle-averageweight')*muscle
  morph+=shape(f'universal-{sex}-young-averagemuscle-maxweight')*bulk
  skin='young_'+race+'_'+sex
  tex=mapfile('haut_'+str(race)+'_'+sex,source('skins/'+skin+'/'+skin+'.mhmat'))
  models=[]
  locked=set()
  for ty,name,mat in [('clothes',dress,''),('clothes',shoes,''),('hair',hair,''),('eyes','low-poly','eyes/materials/'+eyes+'.mhmat'),('eyebrows',brow,'')]:
    piece,block=cloth(morph,ty,name,mat)
    models.append(piece)
    if ty in ('hair','clothes'):locked.update(block)
  # Only the dressed game mesh is exported.
  valid=~np.isin(body[:,:,0],list(locked)).all(axis=1)
  models.insert(0,(morph,uv,body[valid],W,tex))
  y0=models[2][0][:,1].min()
  ymax=max(m[0][m[2][:,:,0],1].max() for m in models)
  origin=np.array([0,y0,0]);scale=height/(ymax-y0)
  if extension is not None:return extension(num,models,morph,origin,scale)
  print(num,dress,hair,'Dreiecke',sum(len(m[2]) for m in models[:2]))
  for m in models[:2]:save_mesh(*m,origin,scale)
  return [((morph[list(groups[rig[n]['head']['cube_name']])].mean(axis=0)-origin)*scale) for n in names]

def nums(w,v,fmt="f"):
    w.write(np.array(v,dtype="<"+fmt+"4").tobytes())
def num(f):
    return int.from_bytes(f.read(4),"little")
def arr(f,N,d,fmt="f"):
    return np.frombuffer(f.read(4*N*d),dtype="<"+fmt+"4").reshape(N,d)
def name(f):
    return f.read(num(f)).decode("utf-8")
def putname(w,s):
    raw=s.encode()
    nums(w,[len(raw)],'i')
    w.write(raw)
def resize(f,w,nb,ratio):
    tag=name(f)
    putname(w,tag)
    n,c=num(f),num(f)
    v=arr(f,n,3)
    nor=arr(f,n,3)
    uv=arr(f,n,2)
    joints=arr(f,n,4,'i')
    weights=arr(f,n,4)
    indices=arr(f,c//3,3,'i')[:,[0,2,1]]
    if n<200 or tag.startswith("eyes") or tag.startswith("eyebrow"):
        nums(w,[n,c],"i")
        for a in [v,nor,uv,joints,weights,indices[:,[0,2,1]]]:w.write(a.tobytes())
        return (c//3,c//3)
    m=bpy.data.meshes.new("net")
    # Gleiche Nähte zusammenführen. Ein UV-Wert pro Schleife bleibt erhalten.
    xyz,take,index=np.unique(v,axis=0,return_index=True,return_inverse=True)
    index=index.reshape(-1)
    tris=index[indices].copy()
    keep=np.all(tris!=np.roll(tris,1,axis=1),axis=1)
    tris=tris[keep]
    m.from_pydata(xyz.tolist(),[],tris.tolist())
    m.update()
    lay=m.uv_layers.new()
    lay.data.foreach_set("uv",np.ascontiguousarray(uv[indices[keep]].reshape(-1)))
    obj=bpy.data.objects.new("Objekt",m)
    bpy.context.collection.objects.link(obj)
    bpy.context.view_layer.objects.active=obj
    bones=[obj.vertex_groups.new(name="bone%02d"%j) for j in range(nb)]
    for i,src in enumerate(take):
        for j,k in zip(joints[src],weights[src]):
            if k>.00001:bones[int(j)].add([i],float(k),'REPLACE')
    mod=obj.modifiers.new(name="LOD",type='DECIMATE')
    mod.decimate_type='COLLAPSE'
    mod.use_collapse_triangulate=True
    mod.ratio=max(.4,ratio) if tag.startswith("hair") else ratio
    bpy.ops.object.modifier_apply(modifier=mod.name)
    m=obj.data
    m.calc_loop_triangles()
    m.update()
    pos=np.array([v.co[:] for v in m.vertices])
    normals=np.array([v.normal[:] for v in m.vertices])
    weights=np.zeros((len(pos),nb))
    for j,v in enumerate(m.vertices):
        for g in v.groups:
            weights[j,g.group]=g.weight
    tex=np.array([v.uv[:] for v in m.uv_layers[0].data])
    faces=np.array([t.loops[:] for t in m.loop_triangles])[:,[0,2,1]]
    vert=np.array([l.vertex_index for l in m.loops])[faces].reshape(-1)
    map0=np.column_stack([vert,tex[faces].reshape((-1,2))])
    data,flat=np.unique(map0,axis=0,return_inverse=True)
    idx=data[:,0].astype(int)
    uv=data[:,1:]
    muscle=weights[idx]
    joints=np.argsort(muscle,axis=1)[:,-4:][:,::-1]
    strength=np.take_along_axis(muscle,joints,axis=1)
    strength[strength.sum(axis=1)<.00001,0]=1.
    strength/=strength.sum(axis=1,keepdims=True)
    nums(w,[len(idx),flat.size],'i')
    nums(w,pos[idx]);nums(w,normals[idx]);nums(w,uv)
    nums(w,joints,'i');nums(w,strength);nums(w,flat,'i')
    bpy.data.objects.remove(obj,do_unlink=True)
    bpy.data.meshes.remove(m)
    return c//3,flat.size//3

def targets():
 with io.BytesIO() as data:
  global stream
  stream=data
  pivots={}
  pivots[1]=make(1,'caucasian','female',.17,.16,.13,'female_casualsuit01','shoes03','ponytail01','brown','eyebrow007',1.814)
  pivots[2]=make(2,'asian','male',.24,.21,.128,'male_casualsuit03','shoes03','short01','brown','eyebrow001',1.815)
  pivots[3]=make(3,'african','female',.213,.14,.08,'female_casualsuit01','shoes03','afro01','brown','eyebrow007',1.87)
  pivots[4]=make(4,'caucasian','male',.49,.31,.267,'male_worksuit01','shoes03','short02','blue','eyebrow001',1.829)
  pivots[5]=make(5,'asian','female',.163,.28,.112,'female_elegantsuit01','shoes06','braid01','brown','eyebrow007',1.792)
  return data.getvalue(),pivots

if __name__=="__main__":
    raw,rest=targets()
    target=assets/"garderobe.nord"
    with open(str(target)+".part","wb") as w:
        nums(w,[0x4e575631,5,3],"i")
        for index in range(1,6):nums(w,rest[index])
        w.write(raw)
        for ratio in [.265,.091]:
            f=io.BytesIO(raw)
            print(ratio,[resize(f,w,len(names),ratio) for i in range(10)],flush=True)
            if f.read(1):raise ValueError("Überzählige Daten")
    os.replace(str(target)+".part",target)
    print(target, target.stat().st_size,flush=True)
