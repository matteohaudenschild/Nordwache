"""Passende Wimpern aus demselben MakeHuman-Archiv wie die Figuren.
Blender im Hintergrund, ab -- folgen Quell- und Zielordner. Die
Bindung erfolgt an den Dreiecken der vorhandenen Nahansicht.
"""
from pathlib import Path
import zlib,sys,tempfile
import bpy
import numpy as np
from mathutils.bvhtree import BVHTree
sys.dont_write_bytecode=True
sys.path.insert(0,str(Path(__file__).resolve().parent))
import Garderobe as g

TARGET=g.assets/"wimpern.nord"
ROOTS=[21,24,20,19,18,1,0,2,3,4,5,6,7,23,17,51,16,15,14,13,12,11,10,50,9]
KINDS=(1,2,1,2,1,2)
SIZE=(.773,.84,.789,.878,.749,.821)

def coverage(n):
    k="eyelashes0"+str(n)
    with tempfile.NamedTemporaryFile(dir=g.pr,suffix=".png",delete=False) as tmp:
        tmp.write(g.z.read("eyelashes/"+k+"/"+k+".png"))
    img=None
    try:
        img=bpy.data.images.load(tmp.name)
        w,h=img.size
        rgba=np.empty(w*h*4,np.float32)
        img.pixels.foreach_get(rgba)
        alpha=np.rint(np.clip(rgba.reshape(h,w,4)[::-1,:,3],0,1)*255).astype('u1')
        block=zlib.compress(alpha.tobytes(),9)
        g.numbers([w,h,len(block)],'i')
        g.stream.write(block)
        print(k,w,h,len(block),"Byte",flush=True)
    finally:
        if img is not None:bpy.data.images.remove(img)
        Path(tmp.name).unlink()

def attachment(P,idx,anchors):
    # Die 50 Ansatzpunkte folgen baryzentrisch der Haut. Auch in
    # den Augenwinkeln wird der ursprüngliche Lidanteil übernommen.
    tree=BVHTree.FromPolygons(P.tolist(),idx.tolist(),all_triangles=True)
    index=[];weights=[]
    for p in anchors:
        point,normal,k,distance=tree.find_nearest(p)
        if distance>.0019:raise ValueError((p,distance))
        a,b,c=P[idx[k]]
        mat=np.array([b-a,c-a]).T
        u,v=np.linalg.lstsq(mat,np.array(point)-a,rcond=None)[0]
        w=np.clip([1-u-v,u,v],0,1)
        weights.append(w/np.sum(w))
        index.append(idx[k])
    return np.array(index),np.array(weights)

def assign_quads(F):
    # Von der Lidkante entlang der Querstreben zu den Spitzen.
    quads=F[:, :,0].reshape(-1,2,3)
    if not np.all(quads[:,0,[0,2]]==quads[:,1,:2]):raise ValueError("Quadfolge")
    faces=quads[:,[0,0,0,1],[0,1,2,2]]
    edges=[set() for i in range(250)]
    for f in faces:
        for i,j in zip(f,np.roll(f,1)):
            edges[i].add(j)
            edges[j].add(i)
    order=[]
    for offset in (0,125):
        for start,end in ((0,13),(13,25)):
            row=[offset+i for i in ROOTS[start:end]]
            rings=[row]
            for j in range(4):
                layer=[]
                for p in rings[-1]:
                    rest=edges[p]-set(rings[-1])
                    if j:rest-=set(rings[-2])
                    if len(rest)!=1:raise ValueError((p,rest))
                    layer.append(next(iter(rest)))
                rings.append(layer)
            order.extend(zip(*rings))
    index=np.asarray(order)
    if not np.array_equal(np.sort(index.reshape(-1)),np.arange(250)):raise ValueError("Reihenfolge")
    return index

def lashes(num,models,morph,origin,scale):
    eyes="eyelashes0"+str(KINDS[num])
    (pos,uv,faces,_,_),_=g.cloth(morph,"eyelashes",eyes)
    order=assign_quads(faces)
    pos=(pos-origin)*scale
    # UV-Kanten des Hautnetzes wie beim Bau in Garderobe.py aufteilen.
    skin,_,body,_,_=models[0]
    table,flat=np.unique(body.reshape((-1,2)),axis=0,return_inverse=True)
    xyz=(skin[table[:,0]]-origin)*scale
    triangles=flat.reshape((-1,3))
    anchor=pos[order[:,0]]
    indices,weights=attachment(xyz,triangles,anchor)
    surface=(xyz[indices]*weights[:,:,None]).sum(axis=1)
    # Korrektur vollständig an der Wurzel, weich auslaufend.
    shift=surface-anchor
    fringe=anchor[:,None,:]+SIZE[num]*(pos[order]-anchor[:,None,:])
    fringe+=shift[:,None,:]*np.array([.908,.735,.517,.273,.127])[None,:,None]
    index=np.argsort(order.reshape(-1))
    tex=np.zeros((250,2))
    tex[faces[:,:,0]]=uv[faces[:,:,1]]
    if np.max(np.abs(tex[faces[:,:,0]]-uv[faces[:,:,1]]))>1.e-5:raise ValueError("UV-Naht")
    g.numbers([num,KINDS[num],len(xyz)],'i')
    g.numbers(indices,'i')
    g.numbers(weights)
    g.numbers(fringe)
    g.numbers(tex[order])
    g.numbers(index[faces[:,[0,2,1],0]],'i')
    print("Figur",num,len(faces),"Dreiecke, Ansatz max %.3f mm"%(1000*np.linalg.norm(fringe[:,0]-surface,axis=1).max()))

with open(str(TARGET)+".part","wb") as file:
    g.stream=file
    g.numbers([0x4e575731,6,2],'i')
    coverage(1)
    coverage(2)
    g.make(0,'caucasian','male',.34,.74,.19,'male_elegantsuit01','shoes03','short04','blue','eyebrow001',1.852,extension=lashes)
    g.make(1,'caucasian','female',.17,.16,.13,'female_elegantsuit01','shoes03','ponytail01','brown','eyebrow007',1.814,extension=lashes)
    g.make(2,'asian','male',.24,.21,.128,'male_casualsuit05','shoes03','short01','brown','eyebrow001',1.815,extension=lashes)
    g.make(3,'african','female',.213,.14,.08,'female_elegantsuit01','shoes03','afro01','brown','eyebrow007',1.87,extension=lashes)
    g.make(4,'caucasian','male',.49,.31,.267,'male_casualsuit01','shoes03','short02','blue','eyebrow001',1.829,extension=lashes)
    g.make(5,'asian','female',.163,.28,.112,'female_casualsuit01','shoes06','braid01','brown','eyebrow007',1.792,extension=lashes)
Path(str(TARGET)+".part").replace(TARGET)
print(TARGET.name,TARGET.stat().st_size,"Byte",flush=True)
