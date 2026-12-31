"""Blender 4.5 – Stadtmöbel und Vegetation aus CC0-Modellen.
Die Geometrie kommt in Kiez-Koordinaten und teilt die Bilddaten zwischen Instanzen.
"""
from pathlib import Path
import bpy,sys,json,struct
import numpy as np
work,project=[Path(v) for v in sys.argv[sys.argv.index('--')+1:][:2]]
directory=work/'Bauformen'
items=[
  ('platane','plane-tree_1',.504),
  ('buche','european-beech_1',.443),
  ('ginkgo','ginkgo-tree_1',.84),
  ('bankholz','park-bench_1',(1.18,.953,.89)),
  ('stand','bike-rack_1',1),
  ('fahrrad','city-bicycle_2',1),
  ('rennrad','road-bicycle_2',1),
  ('roller','electric-kick-scooter_2',1),
  ('kuebel','concrete-planter_1',1),
  ('wacholder','juniper-shrub_1',1),
  ('busch','bilberry-bush_1',1),
  ('grashorst','grass-clump_1',1),
  ('gitter','street-gully-grate_1',.84),
  ('eimer','city-litter-bin_2',.94),
  ('leitkegel','traffic-cone_1',1),
  ('pfahl','black-steel-street-bollard_1',1)
]
images={};objects={};materials={}
def seq(f,n):f.write(struct.pack('<I',int(n)))
def label(f,s):
    data=s.encode('utf-8')
    seq(f,len(data))
    f.write(data)
def pack_image(doc,info):
    if not info or 'index' not in info:return ''
    p=doc['images'][doc['textures'][info['index']]['source']]['uri']
    if not p in images:
        assert Path(p).name==p and p.endswith('.png')
        images[p]=(directory/p).read_bytes()
    return p
def crown_light(data,alpha_file,leaf):
    # Die Dichte berücksichtigt die ausgeschnittenen Blätter. Ein Polygon
    # wirft nur an den tatsächlich belegten Stellen Schatten.
    points=data[:,:3]
    scale=8.
    size=112
    center=np.array([56.,5.,56.],dtype='f4')
    if leaf:
        image=bpy.data.images.load(str(directory/alpha_file),check_existing=True)
        w,h=image.size
        rgba=np.empty(w*h*4,'f4')
        image.pixels.foreach_get(rgba)
        alpha=rgba.reshape(h,w,4)[::-1,:,3]
        grid=np.zeros((size,size,size),'f4')
        triangles=points.reshape(-1,3,3)
        coords=data[:,10:12].reshape(-1,3,2)
        da=triangles[:,1]-triangles[:,0]
        db=triangles[:,2]-triangles[:,0]
        side=12
        units=.5*np.linalg.norm(np.cross(da,db),axis=1)*scale**2/side**2
        for a,b in np.ndindex(side,side):
            u=(a+.5)/side
            v=(b+.5)/side
            u,v=1.-np.sqrt(u),v*np.sqrt(u)
            weights=[1.-u-v,u,v]
            uv=np.einsum('t,vtj->vj',np.asarray(weights,'f4'),coords)
            occupied=alpha[(uv[:,1]*h).astype(int)%h,(uv[:,0]*w).astype(int)%w]>.4
            xyz=triangles[:,0]+u*da+v*db
            index=(xyz*scale+center).astype(int)
            np.add.at(grid,tuple(index[occupied].T),units[occupied])
        def soften(field):
            for j in range(3):
                field=(np.roll(field,-1,j)+np.roll(field,1,j)+2.*field)*.25
            return field
        fine=soften(soften(grid))
        broad=fine.copy()
        for _ in range(7):broad=soften(broad)
        crown_light.density=fine,broad
    fine,broad=crown_light.density
    # Lichtdurchlass oberhalb und von den vier Himmelsrichtungen. Die
    # Samples liegen im Modellraum, daher dreht das Feld mit dem Baum.
    p,idx=np.unique(points,axis=0,return_inverse=True)
    loc=p*scale+center
    def sun(x,y,z):
        ray=np.array([x,y,z],'f4')
        ray/=np.linalg.norm(ray)
        amount=np.zeros(len(loc),'f4')
        for d in range(2,65,2):
            q=(loc+ray*d).astype(np.int32)
            q=np.minimum(np.maximum(q,0),size-1)
            rho=fine if d<12 else broad
            amount+=rho[q[:,0],q[:,1],q[:,2]]
        return np.exp(-.913*amount)
    light=np.stack([sun(1,.75,0),sun(-1,.75,0),sun(0,.75,1),sun(0,.75,-1)],axis=1)
    sky=.581*light.mean(axis=1)+.419*sun(0,1,0)
    if leaf:
        data[:,12:16]=light[idx]
        data[:,16]=sky[idx]
        data[:,17]=np.clip(.76+(points[:,1]-5.)*.064,.52,1.)
    else:
        # Am Stamm unter der Krone fehlen weite Teile des Himmels.
        data[:,12:15]*=(.673+.322*sky[idx,None])
    print("LICHT",len(p),np.round(np.percentile(sky,[2,25,50,91]),2))

def read_geo(tag,key,scale):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    file=directory/(key+'.gltf')
    doc=json.loads(file.read_text('utf-8'))
    bpy.ops.import_scene.gltf(filepath=str(file),merge_vertices=False)
    surfaces={}
    lookup={m['name']:m for m in doc['materials']}
    flora=tag in ['platane','ginkgo','buche','wacholder','busch','grashorst']
    scl=np.broadcast_to(np.array(scale,dtype='f4'),(3,))
    for obj in bpy.context.scene.objects:
        if obj.type!='MESH' or obj.name.startswith('tree_grate'):continue
        mesh=obj.data
        n=len(mesh.vertices);m=len(mesh.loops)
        if n<3:continue
        assert m==3*len(mesh.polygons)
        select=np.zeros(len(mesh.polygons),np.int32)
        mesh.polygons.foreach_get('material_index',select)
        vid=np.empty(m,np.int32);mesh.loops.foreach_get('vertex_index',vid)
        vertices=np.empty(n*3,np.float32);mesh.vertices.foreach_get("co",vertices)
        mat=np.array(obj.matrix_world)
        mat=mat[[0,2,1],:]*np.array([[1.],[1.],[-1.]])*scl[:,None]
        xyz=(vertices.reshape(n,3)@mat[:,:3].T+mat[:,3])[vid]
        nrm=np.empty(m*3,np.float32)
        mesh.corner_normals.foreach_get("vector",nrm)
        nrm=nrm.reshape(m,3)@np.linalg.inv(mat[:,:3])
        nrm/=np.maximum(np.linalg.norm(nrm,axis=1),1.e-9)[:,None]
        tex=np.zeros((m,2),np.float32)
        tan=np.zeros((m,4),np.float32)
        if mesh.uv_layers:
            mesh.uv_layers[0].data.foreach_get('uv',tex.ravel())
            tex[:,1]=1-tex[:,1]
            mesh.calc_tangents(uvmap=mesh.uv_layers[0].name)
            tangent=np.empty(m*3,np.float32);mesh.loops.foreach_get('tangent',tangent)
            tangent=tangent.reshape(m,3)@mat[:,:3].T
            signs=np.empty(m,np.float32);mesh.loops.foreach_get('bitangent_sign',signs)
            tan[:,:3]=tangent/np.maximum(np.linalg.norm(tangent,axis=1),1.e-9)[:,None]
            tan[:,3]=-signs
        for j,material in enumerate(mesh.materials):
            mask=(select==j).repeat(3)
            if not mask.any():continue
            meta=lookup.get(material.name) or lookup.get(material.name.split('.')[0])
            assert meta,(material.name,list(lookup))
            info=meta.get('pbrMetallicRoughness',{})
            color=pack_image(doc,info.get('baseColorTexture'))
            leaf=meta.get('alphaMode')=='MASK'
            normal=pack_image(doc,meta.get('normalTexture'))
            orm=pack_image(doc,None if leaf else info.get('metallicRoughnessTexture'))
            desc=(color,normal,orm,leaf,flora)
            label=str(materials.setdefault(desc,len(materials)))
            nrows=np.count_nonzero(mask)
            data=np.empty((nrows,18),np.float32)
            data[:,:3]=xyz[mask];data[:,3:6]=nrm[mask];data[:,6:10]=tan[mask];data[:,10:12]=tex[mask]
            data[:,12:15]=np.array(info.get('baseColorFactor',[1.,1.,1.,1.])[:3])**(1/2.2)
            data[:,15]=1.
            data[:,16]=info.get('roughnessFactor',1.)
            data[:,17]=info.get('metallicFactor',1.)
            if leaf and tag in ['platane','ginkgo','buche']:
                # Weiche Kronennormalen. Die Blätter behalten ihre feine Struktur.
                outer=data[:,:3]-np.array([0.,6.96,0.])
                outer[:,1]*=.66
                outer/=np.maximum(1.e-5,np.linalg.norm(outer,axis=1))[:,None]
                mix=outer*.86+data[:,3:6]*.205+np.array([0.,.39,0.])
                data[:,3:6]=mix/np.maximum(1.e-5,np.linalg.norm(mix,axis=1))[:,None]
            surfaces.setdefault(label,[]).append(data)
    packed=[]
    for name,pieces in surfaces.items():
        data=np.concatenate(pieces,axis=0)
        assert np.isfinite(data).all()
        record=np.ascontiguousarray(data).view(np.dtype((np.void,data.dtype.itemsize*data.shape[1]))).ravel()
        _,first,inverse=np.unique(record,return_index=True,return_inverse=True)
        order=np.argsort(first)
        verts=data[first[order]].astype('<f4')
        faces=np.argsort(order)[inverse].reshape(-1,3)[:,[0,2,1]].astype('<i4')
        packed.append((int(name),verts,faces))
    if tag in ['platane','buche','ginkgo']:
        catalog=list(materials)
        for mat,verts,faces in sorted(packed,key=lambda x:not catalog[x[0]][3]):
            key=catalog[mat]
            if key[3]:
                entries=verts[faces.reshape(-1)].copy()
                crown_light(entries,key[0],True)
                verts[faces.reshape(-1)]=entries
            else:
                crown_light(verts,None,False)
    objects[tag]=packed
    print('KIEZ',tag,len(packed),sum(t[2].shape[0] for t in packed))
for item in items:read_geo(*item)
with (project/'art'/'kiez.nord').open('wb') as f:
    seq(f,0x53544D31)
    seq(f,len(images))
    for name,data in images.items():
        label(f,name)
        seq(f,len(data));f.write(data)
    seq(f,len(materials))
    for desc in materials:
        for i in range(3):label(f,desc[i])
        seq(f,desc[3]);seq(f,desc[4])
    seq(f,len(objects))
    for nm,entries in objects.items():
        label(f,nm);seq(f,len(entries))
        for mat,verts,faces in entries:
            seq(f,mat);seq(f,len(verts));seq(f,faces.size)
            for a,b in [(0,3),(3,6),(6,10),(10,12),(12,16),(16,18)]:f.write(verts[:,a:b].tobytes())
            f.write(faces.tobytes())
    print('KIEZ_GROESSE',f.tell())
