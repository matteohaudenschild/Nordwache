"""Blender 4.5 – CC0-Fahrzeuge aufbereiten, Beklebung, Fahrwerk und Export.
Aufruf: blender -b --factory-startup --python Fahrzeuge.py -- ARBEIT PROJEKT
Die vorbereiteten glTF-Dateien liegen in ARBEIT/Bauformen.
"""
import bpy,json,sys,struct,math
from pathlib import Path
import numpy as np
from mathutils import Matrix, Vector
sys.dont_write_bytecode=True
sys.path.insert(0,str(Path(__file__).resolve().parent))
import Lichtglas,Tueren,Radsatz,Radlauf,Glasrahmen,Aussenspiegel,Heckglas,Streuscheibe,Frontteile,Heckwischer,Studio
args=sys.argv[sys.argv.index('--')+1:]
work=Path(args[0]); pr=Path(args[1])
inp=work/'Bauformen'; out=work/'Modelle'
out.mkdir(parents=True,exist_ok=True)
entries={}
vehicles={}
# Farbwerte des fertigen Vertex-Puffers sind sRGB. Die Kennung in UV2
# steuert Metall, Klarglas, Lichtfunktion und Oberflächenstruktur.
K={'paint':(1,0xffffff),'glass':(2,0x263e50),'tire':(3,0x26282a),
   'rim_paint':(4,0x74797d),'rim_machined':(4,0xd3d9dc),'chrome':(4,0xc3cbd3),
   'reflector':(4,0xb6c1ca),'mirror_glass':(4,0xb5c4d2),'brake_disc':(4,0x585856),
   'light_front':(5,0xeaf0f3),'lamp_red':(6,0xa51120),'lamp_red_inner':(6,0x8e1218),
   'light_rear':(7,0xf32225),'lamp_amber':(8,0xff8821),'projector':(5,0xd8f4ff),
   'trim_matte':(0,0x202327),'trim_gloss':(9,0x141619),'interior':(0,0x22252b),
   'screen':(9,0x09131a),'seat':(10,0x242931),'leather':(10,0x20252d),
   'fabric':(10,0x2a2b31),'caliper':(0,0x35373b),'exhaust':(4,0x777777),
   'lamp_housing':(9,0x191a1c),'plate':(0,0xe5e4d7),'panel_gap':(0,0x080a0c),
   'belt':(0,0x15161a),'lens_red':(6,0x9d1c28)}
def rgb(i):
    return np.array([i>>16,(i>>8)&255,i&255],np.float32)/255.
def projection(p):
    # Stückweise orthografische Projektion an tatsächlichen Karosseriekanten
    tri=p.reshape(-1,3,3)
    c=np.mean(tri,axis=1)
    x,y,z=p.T
    ux=(1024+np.where(c[:,0].repeat(3)>0,-z,z)*480)
    vy=np.where(c[:,0].repeat(3)>0,672.,0.)+np.clip((1.4-y)*456,4,666)
    hood=((c[:,2]<-.703)&(c[:,1]>.735)&(np.abs(c[:,0])<.762)).repeat(3)
    rear=((c[:,2]>1.82)&(np.abs(c[:,0])<.793)).repeat(3)
    front=((c[:,2]<-1.785)&(c[:,1]<.735)&(np.abs(c[:,0])<.742)).repeat(3)
    ux[hood]=512-x[hood]*520
    vy[hood]=np.clip(1352+(-z[hood]-.71)*480,1348,2040)
    ux[rear]=1536+x[rear]*510
    vy[rear]=np.clip(1356+(1.33-y[rear])*470,1348,2040)
    ux[front]=70.;vy[front]=1600.
    return np.stack((ux,vy),axis=1)/2048.
def convert(obj,origin,scl,colour,ao,service=False,nm='',lod=2):
    mesh=obj.data
    if not mesh.polygons:return []
    nv=len(mesh.vertices);nl=len(mesh.loops);nf=len(mesh.polygons)
    assert nl==nf*3, obj.name
    ix=np.empty(nl,np.int32);mesh.loops.foreach_get("vertex_index",ix)
    xyz=np.empty(nv*3,np.float32);mesh.vertices.foreach_get("co",xyz)
    # glTF zeigt nach +Z, unser Fahrzeug nach -Z, dessen rechte Seite nach +X.
    rotation=np.array([[-1.,0.,0.],[0.,0.,1.],[0.,1.,0.]])
    transform=rotation@np.array(obj.matrix_world)[:3,:]
    points=(xyz.reshape(nv,3)@transform[:,:3].T+transform[:,3])*scl
    points=points[ix]-origin
    normals=np.empty((nl,3),np.float32)
    mesh.corner_normals.foreach_get("vector",normals.ravel())
    normals=normals@np.linalg.inv(np.diag(scl)@transform[:,:3])
    normals/=np.maximum(1e-8,np.linalg.norm(normals,axis=1)[:,None])
    tex=np.zeros((nl,2),np.float32)
    if mesh.uv_layers: mesh.uv_layers[0].data.foreach_get('uv',tex.ravel())
    mi=np.empty(nf,np.int32);mesh.polygons.foreach_get('material_index',mi)
    if obj.name=='body' and nm=='hatchback' and lod<2:Heckglas.surface_ids(mesh,points,mi)
    data=[]
    for j,m in enumerate(mesh.materials):
        tag=m.name.replace('_body','').split('.')[0]
        if tag in ('lens','plate'):continue
        mask=(mi==j).repeat(3)
        if not mask.any():continue
        kind,col=K.get(tag,(0,0x262b30))
        if tag=='paint':col=colour
        if obj.name.startswith('Halter'):kind=10
        p=points[mask]
        w=normals[mask]
        uv=tex[mask].copy()
        occlusion=np.ones(len(p))
        if '_body' in m.name and ao is not None and mesh.uv_layers:
            v=(np.clip(uv[:,1],0,.999999)*ao.shape[0]).astype(int)
            u=(np.clip(uv[:,0],0,.999999)*ao.shape[1]).astype(int)
            occlusion=.22+.78*np.sqrt(ao[v,u])
        if service and tag=='paint' and obj.name=='body':
            uv=projection(p);kind=11
            tex[mask]=np.column_stack((uv[:,0],1-uv[:,1]))
        else:
            uv[:,1]=1-uv[:,1]
        if tag=='glass':kind=12
        if tag=='paint' and 'mirror' in obj.name and service:col=0xf5f8fa
        color=np.broadcast_to(rgb(col),(len(p),3))
        data.append(np.column_stack((p,w,color,np.ones(len(p)),uv,np.full(len(p),kind),occlusion)).astype('<f4'))
    if service and obj.name=='interior':Heckglas.instrument(mesh,points,mi)
    if service and obj.name=='body':
        Heckglas.studio(mesh,points,mi,tex,pr/'art')
        layer=mesh.uv_layers.new(name='Dienstlack')
        layer.data.foreach_set("uv",np.ascontiguousarray(tex,dtype=np.float32).reshape(-1))
        mesh.uv_layers.active=layer
        layer.active_render=True
    return data
def crash_shell(data, fine):
    # Kontaktbereiche für die Verformung unterteilen. Ob eine Kante halbiert
    # wird, hängt nur von ihren Endpunkten ab. Dadurch bleiben benachbarte
    # Dreiecke und Materialien auch an einer geteilten UV-Naht geschlossen.
    active=data.reshape(-1,3,14)
    done=[]
    for repeat in range(24):
        pos=active[:,:,:3]
        d=pos-np.roll(pos,-1,axis=1)
        size=(d*d).sum(axis=2)
        # Motorhaube und Kofferraum erhalten am Übergang zum Blech ein
        # engeres Netz. Zum Dach hin bleiben die Ausgangsflächen unverändert.
        x=np.abs(pos[:,:,0])
        y=pos[:,:,1]
        z=np.abs(pos[:,:,2])
        ends=(.106 if fine else .226)+np.maximum(0.,1.76-z)*.42
        sides=(.178 if fine else .34)+np.maximum(0.,.726-x)*.47
        distance=np.maximum(np.maximum(.263-y,y-.884),0.)
        scale=np.minimum(ends,sides)+distance*.48
        insert=np.maximum(np.maximum(0.,x-.345),np.maximum(0.,1.95-z))
        insert=np.maximum(insert,np.maximum(.413-y,y-.871))
        scale=np.minimum(scale,(.073 if fine else .144)+insert*.57)
        span=np.minimum(scale,np.roll(scale,-1,axis=1))
        priority=size/(span*span)
        ids=priority.argmax(axis=1)
        split=priority.max(axis=1)>1
        done.append(active[~split])
        if not split.any():break
        remaining=active[split]
        order=ids[split]
        row=np.arange(len(order))
        a=remaining[row,order]
        b=remaining[row,(order+1)%3]
        c=remaining[row,(order+2)%3]
        m=(a+b)*.5
        normal=np.linalg.norm(m[:,3:6],axis=1)
        good=normal>1.e-6
        m[good,3:6]/=normal[good,None]
        m[~good,3:6]=a[~good,3:6]
        active=np.concatenate((np.stack((a,m,c),axis=1),np.stack((m,b,c),axis=1)))
    else:
        raise RuntimeError('Unterteilung konnte die Kanten nicht schließen')
    return np.concatenate(done).reshape(-1,14)

def combined(parts):
    data=np.concatenate(parts,axis=0)
    assert len(data)%3==0 and np.isfinite(data).all()
    # Kollabierte Dreiecke der glTF-Detailstufen tragen keine Fläche.
    # Bei einer einzelnen fehlenden Normale die erhaltene Fläche verwenden.
    tri=data.reshape(-1,3,14)
    u=tri[:,1,:3]-tri[:,0,:3]
    v=tri[:,2,:3]-tri[:,0,:3]
    vector=np.cross(u,v)
    lengths=np.linalg.norm(vector,axis=1)
    keep=lengths>1.e-9
    tri=tri[keep]
    unit=vector[keep]/lengths[keep,None]
    invalid=np.linalg.norm(tri[:,:,3:6],axis=2)<.0001
    for i,j in zip(*np.where(invalid)):
        tri[i,j,3:6]=unit[i]
    data=tri.reshape(-1,14)
    # Gleiche Eckpunkte nur bei identischen Attributen zusammenfassen.
    # Reihenfolge des ersten Auftretens erhält den optimierten Vertex-Cache.
    record=np.ascontiguousarray(data).view(np.dtype((np.void,data.dtype.itemsize*data.shape[1]))).ravel()
    _,order,indx=np.unique(record,return_index=True,return_inverse=True)
    byindex=np.argsort(order)
    unique=data[order[byindex]]
    ids=np.argsort(byindex)[indx].reshape(-1,3)[:,[0,2,1]].astype('<i4')
    return unique,ids
def add(label,parts,mat):
    if not parts:return
    entry=entries.setdefault(label,[])
    v,i=combined(parts)
    base=len(v)
    new_faces=np.empty(0,dtype='<i4')
    if mat=='radnah':
        simple=Radsatz.compact(parts)
        verts,all_faces=combined(parts+[simple])
        assert np.array_equal(v,verts) and np.array_equal(all_faces[:len(i)],i)
        new_faces=all_faces[len(i):]
        assert 2300<len(new_faces)<5400
    if mat in ('dienstlack','zivillack') and label.startswith(('wagen','verkehr','kolonne','parknah','dienst')):
        assert not entry, 'Die Karosserie muss als erste Fläche vor dem Glas stehen'
        # Ein zweiter Indexsatz beschreibt die eingedrückte Karosserie.
        # Die beiden Stufen teilen ihre Originalpunkte bis einschließlich der
        # UV-Nähte. Kein Nachladen und kein Unterteilen beim ersten Kontakt.
        source=v[i[:,[0,2,1]]].reshape(-1,14)
        fine=crash_shell(source,label.startswith(('wagen','verkehr')))
        verts,all_faces=combined([source,fine])
        assert np.array_equal(v,verts[:base]) and np.array_equal(all_faces[:len(i)],i)
        if len(verts)>base:
            v=verts
            new_faces=all_faces[len(i):]
    entry.append((mat,v,i,base,new_faces))
def read_image(path):
    img=bpy.data.images.load(str(path),check_existing=False)
    img.colorspace_settings.name='Non-Color'
    w,h=img.size
    pixels=np.empty(w*h*4,dtype=np.float32)
    img.pixels.foreach_get(pixels)
    return pixels.reshape(h,w,4)[:,:,0]
def export_blob():
    with (pr/'art'/'fuhrpark.nord').open('wb') as f:
        def number(n):f.write(struct.pack('<I',n))
        def name(s):
            b=s.encode('utf-8');number(len(b));f.write(b)
        number(0x534e4632)
        number(len(entries))
        for label,models in entries.items():
            name(label);number(len(models))
            for mat,verts,faces,base,creased in models:
                name(mat);number(len(verts));number(faces.size)
                number(base);number(creased.size)
                for a,b in [(0,3),(3,6),(6,10),(10,12),(12,14)]:f.write(verts[:,a:b].tobytes())
                f.write(faces.tobytes());f.write(creased.tobytes())
            print("FLOTTE",label,sum(len(p[2]) for p in models),sum(len(p[4]) or len(p[2]) for p in models))
        vehicles['_wischer']=[[q[0],q[2],q[3],q[7],q[4],q[5],q[6],q[8]] for q in WINDSCREEN]
        name(json.dumps(vehicles,separators=(',',':')))
        print("FLOTTE_DATEI",f.tell())
def service_details():
    # Anbauteile in Karosseriekoordinaten, vor der 180°-Drehung für den Export
    def box(name,p,sz,material,r=.003):
        # Die Anbauteile haben konstante Materialien. Interpolierte Würfel-UVs
        # würden beim Abrunden je nach Threadreihenfolge minimal variieren.
        bpy.ops.mesh.primitive_cube_add(size=1,location=(-p[0],p[2],p[1]),calc_uvs=False)
        obj=bpy.context.object
        obj.name=name
        obj.dimensions=(sz[0],sz[2],sz[1])
        bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
        if r:
            mod=obj.modifiers.new('Rundung','BEVEL');mod.width=r;mod.segments=3
            bpy.ops.object.modifier_apply(modifier=mod.name)
        bpy.ops.object.modifier_add(type='TRIANGULATE')
        bpy.ops.object.modifier_apply(modifier=obj.modifiers[-1].name)
        obj.data.materials.append(bpy.data.materials[material])
        return obj
    box('Antenne',(0,1.451,1.01),(.052,.053,.133),'trim_gloss',.024)

def check_mapping(path):
    # Nach dem Zusammenfügen prüfen, auf welche UV-Koordinaten das GLB
    # wirklich verweist. Eine gültige, aber leere Ebene würde z.B. die
    # ganze Fläche mit einer einzelnen Ecke des Kennzeichens ausfüllen.
    raw=path.read_bytes()
    size=struct.unpack_from('<I',raw,12)[0]
    doc=json.loads(raw[20:20+size])
    count=0
    for model in doc['meshes']:
        for element in model['primitives']:
            m=doc['materials'][element['material']]
            props=m['pbrMetallicRoughness']
            for slot in (m.get('normalTexture'),m.get('occlusionTexture'),props.get('baseColorTexture')):
                if not slot:continue
                key='TEXCOORD_'+str(slot.get('texCoord',0))
                assert key in element['attributes'],(model.get('name'),m['name'],key)
                attr=doc['accessors'][element['attributes'][key]]
                view=doc['bufferViews'][attr['bufferView']]
                assert attr['componentType']==5126 and attr['type']=='VEC2'
                offset=28+size+view.get('byteOffset',0)+attr.get('byteOffset',0)
                data=np.ndarray((attr['count'],2),'<f4',raw,offset,(view.get('byteStride',8),4))
                assert np.isfinite(data).all() and np.all(np.ptp(data,axis=0)>1.e-5),(m['name'],key)
                count+=1
    print('TEXTURBELEGUNG',path.name,count)
    assert count>=12

def make_blend():
    mat=bpy.data.materials.get('paint_body')
    mat.use_nodes=True
    nd=mat.node_tree.nodes
    bs=next(n for n in nd if n.type=='BSDF_PRINCIPLED')
    img=nd.new('ShaderNodeTexImage');img.location=(-550,280)
    img.image=bpy.data.images.load(str(pr/'art'/'folierung.png'),check_existing=True)
    uv=nd.new('ShaderNodeUVMap');uv.uv_map="Dienstlack";uv.location=(-800,280)
    mat.node_tree.links.new(uv.outputs[0],img.inputs[0])
    mat.node_tree.links.new(img.outputs[0],bs.inputs['Base Color'])
    bs.inputs['Metallic'].default_value=.22
    bs.inputs['Roughness'].default_value=.255
    if 'Coat Weight' in bs.inputs:bs.inputs['Coat Weight'].default_value=.74
    mat.name='Sicherheit Nord | Fahrzeugfolie'
    for m in bpy.data.materials:
        if m.name=='paint':
            m.diffuse_color=(.92,.94,.96,1.)
            sh=next(n for n in m.node_tree.nodes if n.type=='BSDF_PRINCIPLED')
            sh.inputs['Base Color'].default_value=m.diffuse_color
    for o in bpy.context.scene.objects:
        if o.parent is None:
            o.matrix_world=Matrix.Rotation(math.pi,4,'Z')@o.matrix_world
    # Vor dem Zusammenfassen immer dieselbe primäre UV-Ebene aktivieren.
    # Andernfalls würde z.B. das Kennzeichen die leere Folienebene der
    # Karosserie abtasten. Die Folierung hat eine explizite UV-Zuweisung.
    for obj in bpy.context.scene.objects:
        if obj.type!='MESH' or not obj.data.uv_layers:continue
        layers=obj.data.uv_layers
        layers[0].name='UVMap'
        layers.active_index=0
        layers[0].active_render=True
    bpy.context.view_layer.update()
    bpy.ops.file.pack_all()
    bpy.ops.export_scene.gltf(filepath=str(out/'Revier21.glb'),export_format='GLB',export_apply=True,export_yup=True,export_cameras=False,export_lights=False)
    # Zweite Fassung für die statische Fahrzeugstudie in Unreal.
    bpy.ops.object.select_all(action='DESELECT')
    parts=[q for q in bpy.context.scene.objects if q.type=='MESH']
    for p in parts:
        tf=p.matrix_world.copy();p.parent=None;p.matrix_world=tf
        p.select_set(True)
    bpy.context.view_layer.objects.active=next(o for o in parts if o.name=='body')
    bpy.ops.object.join()
    merged=bpy.context.object
    merged.name='Revier21'
    bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
    bpy.ops.export_scene.gltf(filepath=str(out/'Revier21_Studio.glb'),export_format='GLB',use_selection=True,export_apply=True,export_yup=True)
    check_mapping(out/'Revier21.glb')
    check_mapping(out/'Revier21_Studio.glb')
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.object.delete()
    bpy.ops.import_scene.gltf(filepath=str(out/'Revier21.glb'))
    bpy.ops.file.pack_all()
    scene=bpy.context.scene
    bpy.ops.object.camera_add(location=(-5.9,4.74,1.849))
    cam=bpy.context.object;cam.name='Revier 21 | Kamera'
    scene.camera=cam
    scene.world=bpy.data.worlds.new("Studiolicht")
    bpy.ops.mesh.primitive_plane_add(size=200,location=(0,0,-.002))
    floor=bpy.context.object;floor.name='Studioboden'
    mat=bpy.data.materials.new('Beton');mat.diffuse_color=(.129,.135,.147,1.);mat.roughness=.53
    floor.data.materials.append(mat)
    scene.render.engine='CYCLES'
    scene.cycles.use_denoising=True
    Studio.set_up(scene)
    scene.render.filepath="//Fahrzeugstudie.png"
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.outliner.orphans_purge(do_recursive=True)
    for img in bpy.data.images:
        if img.packed_file and img.source=='FILE':
            img.filepath_raw='//'+(Path(img.filepath).name or img.name+'.png')
    bpy.ops.wm.save_as_mainfile(filepath=str(out/'Revier21.blend'),compress=True)
# Einsatzteile. Der obere Teil der Textur ist ein fein gerastertes
# Wabengitter. Die vier Felder unten werden von allen Karosserien geteilt.
def tiles(uv,kind):
    if kind==14:return uv
    v=uv.copy()
    v[:,0]=(kind-16+.012+v[:,0]*.976)*.25
    v[:,1]=(2+.012+v[:,1]*.976)/3
    return v

def part(p,n,uv,kind,col=0xffffff):
    return np.column_stack((p,np.broadcast_to(n,p.shape),np.broadcast_to(rgb(col),p.shape),
        np.ones(len(p)),tiles(uv,kind),np.full(len(p),kind),np.ones(len(p)))).astype('<f4')

def medallion(parts,center,u,v,size,kind,count=18,depth=.003):
    u=np.array(u);v=np.array(v);front=np.cross(u,v)
    angles=np.arange(count+1)[:,None]*(math.tau/count)
    xy=np.concatenate((np.cos(angles),np.sin(angles)),axis=1)
    ring=xy@np.vstack((u,v))
    face=ring*size+np.asarray(center)
    pts=np.empty((count,3,3))
    pts[:,0]=np.asarray(center)+front*depth
    pts[:,1]=face[:-1];pts[:,2]=face[1:]
    normal=np.empty_like(pts)
    normal[:,0]=front
    normal[:,1]=ring[:-1]*.196+front*.9806
    normal[:,2]=ring[1:]*.196+front*.9806
    uv=np.zeros((count,3,2));uv[:,1]=xy[:-1];uv[:,2]=xy[1:]
    uv=uv.reshape(-1,2)*[.5,-.5]+.5
    parts.append(part(pts.reshape(-1,3),normal.reshape(-1,3),uv,kind,0x353942 if kind==17 else 0xffffff))
    if depth<.0035:return
    # Dunkler Sockel bis leicht unter die Karosserie.
    d=front*(.023 if kind in (14,16) else .006)
    p0=face[:-1];p1=face[1:]
    edge=np.stack((p0,p0-d,p1,p1,p0-d,p1-d),axis=1)
    normals=(ring[1:]+ring[:-1])*.5
    normals/=np.linalg.norm(normals,axis=1)[:,None]
    count=len(p0)*6
    parts.append(part(edge.reshape(-1,3),np.repeat(normals,6,axis=0),np.zeros((count,2)),17,0x292a30))

def hub(parts,index):
    # Rechtes Vorderrad in Nabenkoordinaten, die übrigen Räder werden im Spiel gedreht.
    x=[.062,.066,.079,.069,.069,.064][index]
    bolt=[.057,.059,.069,.071,.071,.062][index]
    number=6 if index==4 else (0 if index==2 else 5)
    for i in range(number):
        w=(i+.5)*(math.tau/number)
        medallion(parts,(bolt,.047*math.cos(w),.047*math.sin(w)),(0,0,-1),(0,1,0),.0095,17,8,.001)
    medallion(parts,(x,0.,0.),(0,0,-1),(0,1,0),.0301,16,16,.0039)

def fittings_glass(parts,index):
    # Die Kühlerflächen behalten das ursprüngliche Netz und bekommen eine
    # Projektion in Fahrzeugkoordinaten. So gibt es keine flimmernde Deckfläche.
    for q in parts:
        if q[0,12] not in (0,9):continue
        pos=q[:,:3].reshape(-1,3,3)
        x,y,z=pos.mean(1).T
        is_dark=np.mean(q[::3,6:9],axis=1)<.167
        upper=(np.abs(x)<[.361,.364,.396,.364,.52,.361][index])&(y>.514)&(y<.905)
        lower=(np.abs(x)<[.49,.491,.566,.476,.0,.49][index])&(y>.29)&(y<=.514)
        active=is_dark&(z<-1.875)&((upper&(q[::3,12]==9))|(lower&(q[::3,12]==0)))
        use=active.repeat(3)
        q[use,12]=15
        q[use,10]=.5+q[use,0]*.5
        q[use,11]=(1.-q[use,1])*(2./3.)

    tri=np.concatenate(parts)[:,:3].reshape(-1,3,3)
    tri=tri[(np.abs(tri[:,:,2].mean(1))>1.55)&(tri[:,:,1].mean(1)<1.17)]
    base=tri[:,0];ex=tri[:,1]-base;ey=tri[:,2]-base
    det=ex[:,0]*ey[:,1]-ex[:,1]*ey[:,0]
    det[np.abs(det)<1e-10]=np.nan
    def outer(x,y,d):
        a,b=x-base[:,0],y-base[:,1]
        r=(a*ey[:,1]-b*ey[:,0])/det
        t=(b*ex[:,0]-a*ex[:,1])/det
        z=(base[:,2]+r*ex[:,2]+t*ey[:,2])*d
        take=(r>=-1.e-5)&(t>=-1.e-5)&(r+t<=1.00001)&(z>1.5)
        return z[take].max() if take.any() else 0.

    def insert(x,y,w,h,kind,d):
        # Den Rand in der Mitte und an den abgerundeten Ecken abtasten.
        samples=[]
        span=outer(x,y,d)
        if span<1.702:return
        for row in (0,.5,1.):
            for col in (0,.25,.5,.75,1.):
                u=x+(col-.5)*w*d
                v=y+(.5-row)*h*(.78 if col==0 or col==1 else 1.)
                z=outer(u,v,d)
                samples.append((u,v,d*(max(span-.038,z)+.0065),col,row))
        a=np.array(samples)
        # Dreiecke gegen den Uhrzeigersinn in der lokalen Ebene.
        indices=np.array([i+np.array((0,5,1,5,6,1)) for i in range(10) if i%5!=4]).ravel()
        pos=a[indices,:3].reshape(-1,3,3)
        normal=np.cross(pos[:,1]-pos[:,0],pos[:,2]-pos[:,0])
        normal/=np.linalg.norm(normal,axis=1)[:,None]
        parts.append(part(pos.reshape(-1,3),np.repeat(normal,3,axis=0),a[indices,3:5],kind))

    # Lage jeweils in Metern, y vom Fahrbahnniveau gemessen.
    y0=[.655,.618,.682,.709,.767,.651][index]
    back=[.951,.875,.751,.942,.838,.955][index]
    z0=[2.064,2.175,2.154,2.161,2.253,2.061][index]
    fog=[(.652,.329,.127,.039),(.649,.321,.117,.037),(.709,.341,.082,.046),
         (.654,.388,.146,.054),(.523,.398,.140,.049),(.651,.327,.134,.043)][index]
    spot=[.501,.512,.514,.571,.533,.504][index]
    for side in (-1,1):
        if index!=4:insert(fog[0]*side,fog[1],fog[2],fog[3],18,-1.)
        if index in (0,2,4,5):
            insert((.681 if index!=4 else .612)*side,.358 if index!=4 else .431,.126,.024,19,1.)
        for direction in (-1.,1.):
            for x in (.375,.612):
                if index==4 and direction>0. and x>.6:continue
                h=spot if direction<0. else (.50 if index!=4 else .455)
                z=outer(x*side,h,direction)
                if z>1.82:
                    medallion(parts,(x*side,h,(z+.0034)*direction),(direction,0,0),(0,1,0),.0118,17,10,.001)
    for d in (-1.,1.):
        x=-.412 if index==4 and d>0 else 0.
        h=y0 if d<0 else back
        extent=max(z0 if d<0 else 0.,outer(x,h,d))
        if extent<1.72:continue
        badge=14 if index==5 else 16
        medallion(parts,(x,h,d*(extent+.006)),(d,0,0),(0,1,0),.046 if d<0 else .039,badge,24,.005)

def surface(parts,axis,side,lower):
    # Schnitt einer achsenparallelen Geraden mit der Außenhaut. Auf die
    # Positionen des jeweiligen Modells und seiner Detailstufe projizieren.
    tri=np.concatenate(parts)[:,:3].reshape(-1,3,3).astype(np.float64)
    tri=tri[(tri[:,:,axis]*side).max(axis=1)>lower]
    plane=[j for j in range(3) if j!=axis]+[axis]
    tri=tri[:,:,plane]
    base=tri[:,0];ex=tri[:,1]-base;ey=tri[:,2]-base
    det=ex[:,0]*ey[:,1]-ex[:,1]*ey[:,0]
    det[np.abs(det)<1.e-10]=np.nan
    def reach(u,v):
        a,b=u-base[:,0],v-base[:,1]
        r=(a*ey[:,1]-b*ey[:,0])/det
        t=(b*ex[:,0]-a*ex[:,1])/det
        w=(base[:,2]+r*ex[:,2]+t*ey[:,2])*side
        hit=(r>=-1.e-5)&(t>=-1.e-5)&(r+t<=1.00001)&(w>lower)
        return w[hit].max() if hit.any() else 0.
    return reach

# Nähere die vordere Scheibe z(x,y) durch ein Polynom der Höhe und des
# seitlichen Abstands an. Koeffizienten aus Schnitten des Nahmodells.
# y0, Distanz in Ruhe, h, h², x², x²h, x⁴, h³, Aufstieg pro Meter Bogen,
# linker/rechter Drehpunkt und Armlänge. Winkel und Achsen in Fahrzeugraum.
WINDSCREEN=[
    (1.068,.704543,-1.581299,1.364179,-.074021,-.236780,-.094120,-5.875804,.523,-.557,-.024,.524),
    (1.033,.635923,-1.657913,1.244218,-.091333,-.167108,-.094425,-4.506764,.503,-.542,-.016,.516),
    (1.013,.762721,-1.769386,.479184,-.107159,-.139650,-.036904,-4.609969,.466,-.473,-.012,.464),
    (1.112,.665208,-1.279530,.635532,-.066765,-.077614,-.106820,-2.385538,.599,-.568,-.024,.534),
    (1.207,1.487317,-.686865,.113825,-.033046,-.004449,.002721,-.164841,.829,-.636,-.019,.603)]

def hardware(parts,glass,index,lod):
    # Die tiefen Griffmulden, Spiegel und Scheiben des Ausgangsmodells
    # bleiben erhalten. Neue Teile kommen in denselben Zeichenaufruf.
    def patch(points,normals,faces,material,colour,uv=None):
        p=np.asarray(points).reshape(-1,3)
        f=np.asarray(faces).reshape(-1,3)
        n=np.asarray(normals).reshape(-1,3)
        n/=np.maximum(1.e-9,np.linalg.norm(n,axis=1)[:,None])
        t=np.zeros((len(p),2)) if uv is None else np.asarray(uv).reshape(-1,2)
        q=np.column_stack((p,n,np.broadcast_to(rgb(colour),p.shape),
            np.ones(len(p)),t,np.full(len(p),material),np.ones(len(p))))
        parts.append(q[f.ravel()].astype('<f4'))

    def sweep(centres,width,depth,rx,ry,count,material,colour,mirror=1,uv=None):
        theta=np.arange(count)*math.tau/count
        ax=np.outer(width,rx)
        ay=np.outer(depth,ry)
        p=np.asarray(centres)[:,None,:]+ax[:,None,:]*np.cos(theta)[None,:,None]+ay[:,None,:]*np.sin(theta)[None,:,None]
        tangent=np.roll(p,-1,axis=1)-np.roll(p,1,axis=1)
        n=np.cross(tangent,np.gradient(p,axis=0))
        f=[]
        for i in range(len(centres)-1):
            for j in range(count):
                a=i*count+j;b=i*count+(j+1)%count
                f.extend(((a,b,a+count),(b,b+count,a+count)))
        if mirror<0:
            n=-n
            f=[(a,c,b) for a,b,c in f]
        patch(p,n,f,material,colour,uv)

    # Länge, Höhe und Neigung der Aussparung sind von Tür zu Tür verschieden.
    # An der Limousine sind die Griffe schon modelliert.
    model=0 if index==5 else index
    locations=[
        [(.8826,.8908,.2275,.16),(.8931,.8908,1.1076,.16)],
        [(.8693,.858,.3576,.15),(.8764,.858,1.2436,.15)],
        [],
        [(.8759,.9644,.257,.16),(.8837,.9645,1.1275,.16)],
        [(.9639,1.0067,-.6836,.113),(.9639,1.0067,-.3993,.124)]][model]
    if locations:
        for side in (-1,1):
            cast=surface(parts,0,side,.75)
            for door,(x,y,z,span) in enumerate(locations):
                if model==4 and door==1 and side<0:continue
                foot=cast(y-.018,z)
                assert abs(foot-x)<.012
                if lod:
                    profile=[(-.516,-.007,.39),(-.427,.016,.95),(-.17,.029,1.),(.299,.028,1.),(.46,.018,.98),(.52,-.006,.49)]
                else:
                    profile=[(-.529,-.007,.39),(-.493,.006,.74),(-.452,.017,.94),(-.364,.024,.99),(-.217,.029,1.),
                        (.06,.031,1.),(.263,.03,1.),(.416,.026,1.04),(.478,.019,1.),(.519,.007,.84),(.529,-.006,.56)]
                # Die Mitte des Bügels steht frei. Nur die beiden Füße tauchen ein.
                profile=np.array(profile)
                dx,dy,dz=profile[:,1],.004*profile[:,0],span*profile[:,0]
                tilt=-.241 if model!=4 else -.01
                c=np.column_stack(((foot-.004+dx+dz*.009)*side,y+dy,z+dz))
                sections=6 if lod else 10
                uv=np.broadcast_to(profile[:,None,0:1],(len(c),sections,2)).copy()
                uv[:,:,1]=np.sin(np.arange(sections)*math.tau/sections)
                scale=profile[:,2]
                tag=22 if model==4 else 23
                sweep(c,.0098*scale,.0143*scale,(side,0.,0.),(tilt*side,1.,0.),sections,
                    tag,0x353a41 if model==4 else 0xc2cbd5,side,uv)

    # Die Außenhaut wird von innen ausgeblendet. Wenn man sich neben
    # eine Tür duckt, sollen durch die Kabine nur die Fenster durchscheinen.
    # Dachhimmel und Querträger liegen je nach Dachlinie anders. Bei der
    # Limousine ist das gefütterte Dach bereits Bestandteil der Vorlage.
    if model!=2:
        # Der Himmel endet innen an der Dachkante. Am steil abfallenden
        # Heck verläuft der letzte Querschnitt vor der Heckscheibendichtung.
        sections=[
            [(-.140,1.377,.608),(.06,1.411,.639),(.344,1.432,.646),(.887,1.431,.642),(1.24,1.401,.634),(1.451,1.369,.606),(1.539,1.328,.544)],
            [(-.063,1.344,.598),(.112,1.383,.627),(.451,1.406,.635),(1.223,1.407,.634),(1.641,1.399,.628),(1.902,1.378,.622),(2.044,1.331,.561)],
            [],
            [(-.104,1.491,.611),(.155,1.537,.637),(.442,1.547,.638),(1.226,1.546,.634),(1.66,1.525,.628),(1.791,1.488,.612),(1.863,1.438,.575)],
            [(-1.063,1.804,.778),(-1.002,1.847,.834),(-.888,1.874,.867),(-.74,1.891,.88),(-.661,1.897,.884),(-.411,1.897,.879)]][model]
        form=[]
        for z,y,width in sections:
            line=[]
            for x in [-1.025,-1.,-.894,-.62,0.,.62,.894,1.,1.025]:
                edge=.043 if abs(x)>1. else 0.
                line.append((x*width,y-.034*x*x-.017*x**6-edge,z))
            form.append(line)
        p=np.array(form)
        n=np.cross(np.gradient(p,axis=1),np.gradient(p,axis=0))
        f=[]
        for j in range(len(p)-1):
            for i in range(8):
                a=j*9+i
                f.extend(((a,a+1,a+9),(a+1,a+10,a+9)))
        patch(p,n,f,26,0x444953 if model!=4 else 0x585860)

    # Fuß, Hals und abgerundetes Gehäuse des Innenspiegels. Die deutlich
    # steilere Scheibe des Transporters verlangt eine niedrigere Anbindung.
    z=[-.157,-.095,-.202,-.116,-1.037][model]
    top=[1.369,1.336,1.276,1.481,1.797][model]
    def visor(L,W,H,center,colour):
        path=np.array([-1.,-.944,-.871,.871,.944,1.])
        c=np.outer(path*L,(1.,0.,0.))+center
        factor=np.array([.18,.859,1.,1.,.859,.18])
        sweep(c,W*factor,H*factor,(0.,1.,0.),(0.,0.,1.),8,26,colour)
    visor(.059,.017,.041,(0.,top-.003,z+.033),0x212329)
    visor(.018,.049,.013,(0.,top-.046,z+.027),0x1d1f24)
    visor(.118,.037,.023,(0.,top-.101,z+.025),0x22262b)
    visor(.106,.030,.005,(0.,top-.101,z+.043),0x7f909d)
    if model!=2 and not lod:
        for side in (-1,1):
            visor(.175,.013,.081,(side*.362,top+.001,z+.122),0x44474d)

    # Die Grundgestalt bleibt in Ruhestellung exportierbar. Der Shader
    # dreht jeden Querschnitt in den Scheibenkoordinaten um den eigenen
    # Lagerpunkt und trägt den Höhenunterschied der Scheibenwölbung nach.
    y0,z0,b,c,d,e,f,g,r,pivot1,pivot2,length=WINDSCREEN[model]
    # Im selben Koordinatensystem interpoliert der Glasshader die örtliche
    # Zeit seit dem letzten Durchgang. Die Heckscheibe hat eine eigene Bahn.
    for q in glass:
        if q[0,13]<=0.:continue
        q[:,10]=(q[:,0]-pivot1)/length
        q[:,11]=(q[:,1]-y0)/(r*length)
        q[:,13]=(pivot2-pivot1)/length
    def front_blade(pivot):
        def place(samples,material,colour,sections):
            # Länge am Arm, seitlicher Versatz, Abstand vom Glas, Halbachsen.
            s,t,h,rx,ry=np.array(samples).T
            x=pivot+s
            y=y0+r*t
            a=y-y0
            z=-(z0+a*(b+a*(c+g*a))+x*x*(d+e*a+f*x*x))
            centers=np.column_stack((x,y,z-h))
            other=math.sqrt(1.-r*r)
            # Die Querschnitte stehen in der tangentialen Ebene senkrecht
            # zum Blatt. Durchmesser der Gummilippe nur wenige Millimeter.
            uv=np.zeros((len(samples),sections,2))
            uv[:,:,0]=pivot
            uv[:,:,1]=t[:,None]+rx[:,None]*np.cos(np.arange(sections)*math.tau/sections)
            sweep(centers,rx,ry,(0.,r,other),(0.,-other,r),sections,material,colour,uv=uv)
        pivot_z=-(z0+pivot*pivot*(d+f*pivot*pivot))
        sweep([(pivot,y0,pivot_z+t) for t in (-.023,-.019,.025)],
            [.003,.013,.013],[.003,.013,.013],(1.,0.,0.),(0.,1.,0.),7,22,0x141619)
        # Gelenk und Spannarm sitzen unter dem Blatt, nur die Welle ist fest.
        place([(-.009,0.,.019,.004,.004),(.014,.0,.024,.014,.009),
            (.073,.0,.024,.011,.007),(.195,.011,.018,.006,.005),
            (.573*length,.023,.021,.007,.006),(.602*length,.024,.019,.004,.005)],
            25,0x2d3035,5 if lod else 7)
        fractions=(.09,.27,.54,.82,1.) if lod else (.09,.16,.28,.41,.536,.61,.746,.872,.964,1.)
        rubber=[]
        tolerance=[.0019,.0022,.0023,.0001,-.0028][model]
        for t in fractions:
            k=math.sin((t-.09)*math.pi/.91)
            rubber.append((length*t,.020+.017*t,.009+tolerance+.005*k,.003+.003*k,.003+.004*k))
        place(rubber,25,0x20232b,5 if lod else 7)
    front_blade(pivot1)
    front_blade(pivot2)

    Heckwischer.build(parts,glass,model,lod,patch,sweep,surface)

def studio_details(parts,mirror,hardware,faces):
    # Gleiche Einbauteile für das bearbeitbare Blender-Modell und die separate
    # Unreal-Studie. Die im Spiel direkt aufgetragene Gitterstruktur wird hier
    # als Materialschicht auf den betreffenden Karosserieflächen zusammengefasst.
    def group(tag,use,texture,metal,rough):
        if not len(use):return
        pos=use[:,:3].copy()
        pos[:,0]*=-1.
        pos=pos[:,[0,2,1]]
        # Koordinatentransformation X, Z, Y inklusive gespiegelter X-Achse
        # erhält die Händigkeit. Vor der finalen Weltrotation anlegen.
        faces=np.arange(len(pos)).reshape(-1,3)
        mesh=bpy.data.meshes.new(tag)
        mesh.from_pydata(pos.tolist(),[],faces.tolist())
        mesh.update()
        mat=bpy.data.materials.new(name=tag)
        mat.use_nodes=True
        bs=mat.node_tree.nodes.get("Principled BSDF")
        if texture:
            tex=mat.node_tree.nodes.new('ShaderNodeTexImage')
            tex.image=bpy.data.images.load(str(pr/'art'/texture),check_existing=True)
            mat.node_tree.links.new(tex.outputs[0],bs.inputs['Base Color'])
        else:
            c=np.clip(use[0,6:9],0.,1.)**2.2
            bs.inputs['Base Color'].default_value=tuple(c)+(1.,)
            normals=use[:,[3,5,4]].copy()
            normals[:,0]*=-1.
            mesh.polygons.foreach_set('use_smooth',np.ones(len(faces),dtype=bool))
            mesh.normals_split_custom_set_from_vertices(normals.tolist())
        bs.inputs['Metallic'].default_value=metal
        bs.inputs['Roughness'].default_value=rough
        # Neue Ebenen erst nach den benutzerdefinierten Normalen anlegen.
        # Blender kann dabei vorher angelegte Attribute umspeichern.
        uv=mesh.uv_layers.new(name="Einsatz")
        values=use[:,10:12].copy();values[:,1]=1.-values[:,1]
        uv.data.foreach_set("uv",np.ascontiguousarray(values,dtype=np.float32).reshape(-1))
        mesh.materials.append(mat)
        obj=bpy.data.objects.new(tag,mesh)
        bpy.context.scene.collection.objects.link(obj)
        return obj
    # In der bearbeitbaren Blender-Datei bleibt die Faltachse je Seite
    # erhalten, der Sockel sitzt fest an der Tür.
    for sign,label in [(-1,'links'),(1,'rechts')]:
        all_parts=np.concatenate(mirror)
        side=all_parts[all_parts[:,0]*sign>0.]
        x,z=Aussenspiegel.MODELS[0][:2]
        pivot=bpy.data.objects.new("Gelenk "+label,None)
        bpy.context.scene.collection.objects.link(pivot)
        pivot.location=(-sign*x,z,1.008)
        pivot.empty_display_size=.041
        bpy.context.view_layer.update()
        for tag,title,metal,rough in [(1,'Spiegelkappe',.34,.243),(30,'Spiegelglas',.936,.071),
                (24,'Spiegelblinker',.472,.187),(22,'Spiegelrahmen',.093,.393)]:
            use=side[(side[:,12]==tag)&(side[:,13]>7.)]
            child=group(title+" "+label,use,None,metal,rough)
            child.parent=pivot
            child.matrix_parent_inverse=pivot.matrix_world.inverted()
        group('Spiegelfuß '+label,side[side[:,13]<7.],None,.137,.378)
    group("Kennzeichen",hardware[hardware[:,12]==13],"kenn.png",.116,.38)
    mount=hardware[hardware[:,12]==20]
    for name,color,rough,metal in [
            ("Kennzeichenfassung",0x202529,.48,.13),("Dichtlippen",0x373f44,.43,.28),
            ("Montagestege",0x13181c,.51,.09),("Schraubenköpfe",0xc4c9cf,.297,.89),
            ("Sockel",0x737b81,.268,.71),("Chromleisten",0x9ca9b0,.186,.765),
            ("Lamellen",0x3e474e,.321,.442),("Luftkanäle",0x21292d,.516,.163)]:
        use=np.abs(mount[:,6:9]-rgb(color)).max(1)<1.e-6
        group(name,mount[use],None,metal,rough)
    clear=group("Scheinwerferglas",faces,None,.082,.086)
    if clear:
        mt=clear.data.materials[0]
        shader=mt.node_tree.nodes.get('Principled BSDF')
        shader.inputs['Alpha'].default_value=.168
        mt.surface_render_method='BLENDED'
    buf=np.concatenate(parts)
    inserts=buf[(buf[:,12]>=15)&(buf[:,12]<20)].copy()
    inserts[inserts[:,12]==15,2]-=.0018
    group("Zierblenden",inserts,"einsaetze.png",.31,.329)
    group("Plaketten",buf[buf[:,12]==14],"lenker.png",.45,.233)
    group("Frontscheibendichtung",buf[(buf[:,12]==0)&(np.abs(buf[:,6:9]-rgb(0x191c20)).max(1)<1.e-6)],None,.0,.622)
    group("Wischeraufnahmen",buf[buf[:,12]==22],None,.061,.598)
    group("Türgriffe",buf[buf[:,12]==23],None,.623,.263)
    group("Frontwischer",buf[(buf[:,12]==25)&(buf[:,2]<0.)],None,.056,.581)
    group("Heckwischer",buf[(buf[:,12]==25)&(buf[:,2]>0.)],None,.056,.581)
    group("Reflektoren",buf[buf[:,12]==27],None,.846,.155)
    group("Projektoren",buf[buf[:,12]==28],None,.497,.074)
    group("Linsenrahmen",buf[buf[:,12]==29],None,.607,.296)
    # Beim Blender-Modell nur die glatten Platzhalter der alten
    # Scheinwerferöffnungen entfernen. Ihr Rand bleibt unverändert.
    import bmesh
    obj=bpy.data.objects['body']
    ids={i for i,m in enumerate(obj.data.materials) if m and m.name.startswith('reflector_body')}
    bm=bmesh.new()
    bm.from_mesh(obj.data)
    sel=[f for f in bm.faces if f.material_index in ids and (obj.matrix_world@f.calc_center_median()).y<-1.7]
    assert len(sel)>0, "Scheinwerfer des Dienstwagens fehlen"
    bmesh.ops.delete(bm,geom=sel,context='FACES')
    bm.to_mesh(obj.data)
    bm.free()
    obj.data.update()

def remove_masks(nm):
    # Einige Modelle haben eine zusätzliche schwarze Blende hinter echtem
    # Fensterglas. Nur parallele, vom Glas überdeckte Flächen entfernen.
    if nm not in ('hatchback','estate-car','suv'):return
    import bmesh
    from mathutils.bvhtree import BVHTree
    body=bpy.data.objects['body']
    to_local=body.matrix_world.inverted()
    glass=[]
    for o in bpy.context.scene.objects:
        if o.type!='MESH' or not o.name.startswith('glass_'):continue
        transform=to_local@o.matrix_world
        for tri in o.data.polygons:
            if o.data.materials[tri.material_index].name.split('.')[0]!='glass':continue
            glass.append([transform@o.data.vertices[i].co for i in tri.vertices])
    if not glass:return
    tree=BVHTree.FromPolygons([v for t in glass for v in t],[(i,i+1,i+2) for i in range(0,len(glass)*3,3)],all_triangles=True)
    mask=[]
    for p in body.data.polygons:
        if not body.data.materials[p.material_index].name.startswith('panel_gap'):continue
        center=p.center
        a,normal,j,d=tree.find_nearest(center,.027)
        if a is None or normal.dot(p.normal)<.935:continue
        if tree.ray_cast(center-p.normal*.008,p.normal,.036)[0] is not None:
            mask.append(p.index)
    m=bmesh.new()
    m.from_mesh(body.data)
    m.faces.ensure_lookup_table()
    bmesh.ops.delete(m,geom=[m.faces[i] for i in mask],context='FACES')
    m.to_mesh(body.data);m.free()
    body.data.update()
    print("KLARSICHT",nm,len(mask))
def round_tyre(parts,mid,scale,axle,texture):
    # Die Karosserie wurde in Fahrtrichtung verkürzt. Am Rad gilt in der
    # Roll-Ebene der gleiche Maßstab für beide Achsen. Nur die Mitte folgt
    # dem verkürzten Radstand. So ändert sich die Aufstandshöhe nicht.
    gain=scale[1]/scale[2]
    for q in parts:
        if abs(gain-1)>1.e-6:
            q[:,2]=mid[2]+(q[:,2]-mid[2])*gain
            q[:,5]/=gain
            q[:,3:6]/=np.maximum(1.e-8,np.linalg.norm(q[:,3:6],axis=1)[:,None])
        if not texture or int(q[0,12])!=3:continue
        side=1. if axle[1]=='R' else -1.
        outside=(q[:,3].reshape(-1,3).mean(1)*side>.50).repeat(3)
        q[outside,12]=21
        q[outside,10]=.5-side*(q[outside,2]-mid[2])*.481/mid[1]
        q[outside,11]=.5-(q[outside,1]-mid[1])*.481/mid[1]

def arches(parts,centers,scale):
    # Platz für die größere Längsausdehnung am Radlauf schaffen. Weiter
    # außen an der Tür und an der Stoßstange klingt die Korrektur weich aus.
    gain=scale[1]/scale[2]-1.
    if abs(gain)<1.e-6:return
    for axle,(x,y,z) in centers.items():
        side=1. if x>0. else -1.
        for q in parts:
            delta=q[:,2]-z
            keep=(np.abs(delta)<.61)&(q[:,1]<.93)&(q[:,0]*side>.42)
            if not keep.any():continue
            u=q[keep]
            a=np.hypot((u[:,2]-z)*(1.+gain),u[:,1]-y)/y
            value=np.clip((1.85-a)/.63,0.,1.)
            strength=value*value*(3.-2.*value)*np.clip((u[:,0]*side-.42)/.168,0.,1.)
            q[keep,2]+=delta[keep]*gain*strength
            u[:,5]/=(1.+gain*strength)
            q[keep,3:6]=u[:,3:6]/np.maximum(1.e-8,np.linalg.norm(u[:,3:6],axis=1)[:,None])

# Jede vordere Seitenscheibe bekommt einen Hubweg entlang ihrer gekrümmten
# Fläche. Die UV-Koordinaten geben den Abstand zur freien Oberkante und die
# gesamte Länge des Hubs an. Damit verwenden Grafik und Kollision dieselbe Kante.
def window_lift(glass,index):
    # Die Grenze liegt in der jeweiligen B-Säule, quer zur Fahrzeugachse.
    pillar=(.49,.574,.279,.489,-.6)[index]
    panels=[]
    for q in glass:
        if q[0,13]>0.:continue
        side=(np.abs(q[:,0])>.52)&(q[:,2]<pillar)
        mask=side.reshape(-1,3).all(1).repeat(3)
        if mask.any():panels.append((q,mask))
    assert panels
    shape=np.vstack([q[mask,:3] for q,mask in panels])
    assert np.min(shape[:,0])<-.56 and np.max(shape[:,0])>.56
    # Von der hinteren Oberkante zur schrägen vorderen Führung. Der
    # Wagenkasten begrenzt das Glas in der Tür, auch bei voller Öffnung.
    z0=shape[:,2].max()
    upright=(np.array([.060,.073,.164,.083,.012])[index])
    frame=np.maximum(0.,z0-shape[:,2]-.075)
    top=(shape[:,1]+upright*frame*frame).max()+.0027
    depth=(top-upright*frame*frame-shape[:,1]).max()+.008
    assert .23<depth<.72
    for q,mask in panels:
        d=np.maximum(0.,z0-q[mask,2]-.075)
        q[mask,10]=top-upright*d*d-q[mask,1]
        q[mask,11]=depth
        q[mask,12]=27.
    print('FENSTER',index,len(shape)//3,round(float(top),5),round(float(depth),5))

def panel_seals(parts):
    # Die einzeln modellierten Türen der Limousine enden an der Fuge.
    # Zwischen parallelen Kanten fehlt stellenweise das schwarze Dichtband.
    # Die gegenüberliegenden Enden dürfen unterschiedliche Teilungen haben.
    skin=np.vstack([p for p in parts if p[0,12]==1]).reshape(-1,3,14)
    dark=np.vstack([p for p in parts if p[0,12]==0 and max(abs(p[0,6:9]-rgb(0x080a0c)))<1.e-6]).reshape(-1,3,14)
    def boundaries(faces):
        coords=np.rint(faces[:,:,:3]*20000).astype(int).tolist()
        pairs={}
        for i,tri in enumerate(coords):
            for j in range(3):
                a,b=tuple(tri[j]),tuple(tri[(j+1)%3])
                key=(a,b) if a<b else (b,a)
                if key in pairs:pairs[key]=None
                else:pairs[key]=(i,j)
        return pairs
    black=boundaries(dark)
    coat=boundaries(skin)
    band=[]
    for edge,id in coat.items():
        if id is None or edge not in black:continue
        i,j=id
        band.append(skin[i,[j,(j+1)%3,(j+2)%3],:])
    if not band:return np.empty((0,14),np.float32)
    line=np.asarray(band)
    a=line[:,0,:3]
    b=line[:,1,:3]
    n=line[:,:2,3:6].mean(1)
    center=(a+b)*.5
    length=np.linalg.norm(b-a,axis=1)
    along=(b-a)/np.maximum(.000001,length[:,None])
    outward=center-line[:,2,:3]
    outward-=along*np.sum(outward*along,axis=1)[:,None]
    outward/=np.maximum(.000001,np.linalg.norm(outward,axis=1)[:,None])
    seals=[]
    for i,org in enumerate(a):
        if length[i]<.001:continue
        across=(center-org)@outward[i]
        related=(along@along[i]<-.75)&(outward@outward[i]<-.49)&(n@n[i]>.57)
        close=(np.sum((center-center[i])**2,axis=1)<((length[i]+length)*.5+.012)**2)
        for j in np.flatnonzero(related&close&(abs(across)<.027)):
            if j<=i:continue
            u0=np.dot(a[j]-org,along[i])
            u1=np.dot(b[j]-org,along[i])
            start=max(0.,u1)
            end=min(length[i],u0)
            if end-start<.00028:continue
            l=org+along[i]*start
            r=org+along[i]*end
            t=a[j]+along[j]*length[j]*((end-u0)/(u1-u0))
            w=a[j]+along[j]*length[j]*((start-u0)/(u1-u0))
            deltas=np.array([t-r,w-l])
            width=deltas@outward[i]
            if min(width)<.00047 or max(np.linalg.norm(deltas,axis=1))>.0096:continue
            if min(-deltas@outward[j])<.00036:continue
            # Keine zweite Fläche hinter einer bestehenden Blechtafel.
            norm=n[i]+n[j]
            norm=norm/np.linalg.norm(norm)
            coords=np.array([l,r,t,l,t,w])
            if np.dot(np.cross(r-l,t-l),norm)<0:coords=coords[[0,2,1,3,5,4]]
            plate=np.zeros((6,14),dtype='<f4')
            plate[:,:3]=coords
            plate[:,3:6]=norm
            plate[:,6:9]=rgb(0x080a0c)
            plate[:,9]=1.
            plate[:,13]=1.
            seals.append(plate)
    print("DICHTUNGEN",len(band),len(seals))
    if not seals:return np.empty((0,14),np.float32)
    return np.vstack(seals)

def panel_clearance(parts,service):
    # Die dunklen Blechnähte sind nur wenige Millimeter breit. Ohne
    # Flächenabdeckung entstehen hinten am Fahrzeug flimmernde Punkte.
    # Für den Übergang in der Kamera die echte Entfernung auf den bereits
    # verformten Quellflächen bestimmen. Das Fahrzeugvolumen bleibt gleich.
    from mathutils.bvhtree import BVHTree
    from mathutils.interpolate import poly_3d_calc
    surfaces=[p for p in parts if p[0,12] in (1,11)]
    gaps=[p for p in parts if p[0,12]==0 and max(abs(p[0,6:9]-rgb(0x080a0c)))<1.e-6]
    if not gaps or not surfaces:return
    def tree(tri):
        points=tri[:,:3].tolist()
        return BVHTree.FromPolygons(points,[(i,i+1,i+2) for i in range(0,len(points),3)],all_triangles=True)
    skin=np.vstack(surfaces)
    body=tree(skin)
    seam=tree(np.vstack(gaps))
    rubbers=[p for p in parts if p[0,12]==0 and max(abs(p[0,6:9]-rgb(0x202327)))<1.e-6]
    rubber=tree(np.vstack(rubbers)) if rubbers else None
    cache={}
    for p in surfaces:
        for i,v in enumerate(p[:,:3]):
            key=tuple(v)
            if key not in cache:
                d=seam.find_nearest(v,.127)[3]
                cache[key]=1. if d is None else (1.+2000.*d)/255.
            p[i,9]=cache[key]
        # Bei einer Ecke liegen teilweise alle drei Eckpunkte des Blechs
        # direkt auf einer Naht. Auf der Diagonalen ins Türblatt ist der
        # echte Abstand aber positiv. Zwei einander zugewandte Abstände
        # interpolieren und im Shader das Minimum nehmen. Die Nachkommastellen
        # der Materialkennung enthalten bei diesen Dreiecken die zweite Ebene.
        faces=p.reshape(-1,3,14)
        ids=np.where((faces[:,:,9]<.312).sum(axis=1)>=2)[0]
        for face_id in ids:
            row=faces[face_id]
            d=(row[:,9]*255.-1.)*.0005
            # Ein Dreieck kann an zwei Kanten zugleich in eine Fuge
            # laufen. Wählt man nur die stärkste Abweichung, erscheint die
            # jeweils andere Diagonale selbst als schwarzer Strich.
            bends=[]
            for i,j in [(0,1),(1,2),(2,0)]:
                if max(d[i],d[j])>.04:continue
                q=(row[i,:3]+row[j,:3])*.5
                dist=seam.find_nearest(q,.127)[3]
                if dist is None:dist=.127
                delta=dist-.5*(d[i]+d[j])
                if delta>.0013:bends.append((delta,i,j))
            if not bends:continue
            bends.sort(reverse=True)
            # Die zwei steilsten Kanten haben einen gemeinsamen Eckpunkt.
            # Die erste Ebene steigt zu ihm an, die zweite von ihm weg.
            a,b=bends[0][1:]
            pivot=a if len(bends)==1 or a in bends[1][1:] else b
            left=d.copy()
            right=d.copy()
            for delta,i,j in bends[:2]:
                outer=j if pivot==i else i
                # Die Winkelhalbierende eines länglichen Blechs schneidet
                # die Kante selten mittig. Steigungen auf beiden Seiten
                # abtasten, damit auch schmale Winkel geschlossen bleiben.
                up=down=2.*float(delta)
                for t in (.125,.25,.75,.875):
                    q=(1.-t)*row[pivot,:3]+t*row[outer,:3]
                    dist=seam.find_nearest(q,.127)[3]
                    if dist is None:dist=.127
                    diff=dist-((1.-t)*d[pivot]+t*d[outer])
                    up=max(up,diff/(1.-t))
                    down=max(down,diff/t)
                left[pivot]=min(.127,max(left[pivot],d[pivot]+up))
                right[outer]=min(.127,d[outer]+down)
            row[:,9]=(1.+2000.*left)/255.
            row[:,12]+=.15-right
    # Material, Glanzrichtung und Folie der jeweils nächsten lackierten
    # Fläche für den vom schmalen Spalt nicht überdeckten Pixelanteil.
    cache={}
    for p in gaps:
        co=p[:,:3]
        rows=p.reshape(-1,3,14)
        mid=rows[:,:,:3].mean(axis=1)
        ix=[]
        for j,c in enumerate(mid):
            d=body.find_nearest(c,.011)[3]
            if d is None:continue
            if rubber and d>.0004 and rubber.find_nearest(c,d*.91)[2] is not None:continue
            ix.extend([3*j,3*j+1,3*j+2])
        if not ix:continue
        if service:p[ix,10:12]=projection(co[ix])
        p[ix,9]=0.
        p[ix,12]=11. if service else 1.
        for i in ix:
            v=co[i]
            key=tuple(v)
            if key not in cache:
                a,n,j,d=body.find_nearest(v)
                face=skin[3*j:3*j+3]
                weights=poly_3d_calc([Vector(tuple(q)) for q in face[:,:3]],a)
                value=np.asarray(weights)@face
                normal=value[3:6]
                if not np.isfinite(normal).all() or np.linalg.norm(normal)<1.e-4:normal=face[0,3:6].copy()
                normal/=np.linalg.norm(normal)
                cache[key]=(normal,face[0,6:9],np.clip(value[13],.2,1.))
            p[i,3:6],p[i,6:9],p[i,13]=cache[key]
        print('FUGEN',len(ix)//3,'von',len(rows))

def transfer_mesh(obj,records):
    """Überträgt geänderte Punkte in das lokale Blender-Netz der Studie."""
    table={}
    for raw,aligned in records:
        changed=(raw!=aligned[:,:3]).any(axis=1)
        for p,q in zip(raw[changed],aligned[changed,:3]):
            table[tuple(np.rint(p*100000))]=q
    if not table:return
    # Dieselbe Matrix und Rundung wie in convert. Auf diese Weise
    # erhalten auch getrennte Punkte an Materialgrenzen dieselbe Lage.
    transform=np.array([[-1.,0.,0.],[0.,0.,1.],[0.,1.,0.]])@np.array(obj.matrix_world)[:3,:]
    inverse=obj.matrix_world.inverted()
    xyz=np.empty(len(obj.data.vertices)*3,np.float32)
    obj.data.vertices.foreach_get("co",xyz)
    pos=(xyz.reshape(-1,3)@transform[:,:3].T+transform[:,3]).astype(np.float32)
    used=set()
    for v,p in zip(obj.data.vertices,np.rint(pos*100000)):
        key=tuple(p)
        if key in table:
            x,y,z=table[key]
            v.co=inverse@Vector((-x,z,y))
            used.add(key)
    assert len(used)==len(table),(obj.name,len(used),len(table))
    obj.data.update()


def load_vehicle(nm,idx,lod,paint,special=False):
    key=nm+'_'+str(lod)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(inp/(key+'.gltf')),merge_vertices=False)
    if lod!=2:remove_masks(nm)
    if lod==0:
        # Der neue Sattel ist über die Achse lenkbar. Die alten vier
        # Platzhalter waren fest mit der Karosserie verbunden.
        fixed=[o for o in bpy.context.scene.objects if o.name.startswith('caliper_')]
        assert len(fixed)==4 and all(o.type=='MESH' and not o.children for o in fixed)
        for obj in fixed:bpy.data.objects.remove(obj,do_unlink=True)
    if lod<2:
        # Das neue Bauteil trägt Lager, Spiegelglas und Blinkleuchte.
        old=[o for o in bpy.context.scene.objects if o.name in ('mirror_L','mirror_R','repeater_L','repeater_R')]
        assert len(old)==(4 if idx==2 else 2) and all(o.type=='MESH' and not o.children for o in old),(nm,lod)
        for obj in old:bpy.data.objects.remove(obj,do_unlink=True)
    if special:service_details()
    desc=json.loads((inp/(key+'.gltf')).read_text(encoding='utf-8'))
    occ=next((x.get('uri') for x in desc.get('images',[]) if x.get('name','').startswith('body_ao')),None)
    ao=read_image(inp/occ) if occ else None
    scale=np.array({'hatchback':(1.,1.,1.),'estate-car':(.952,.972,.923),'family-sedan':(.952,.968,.887),'suv':(.94,.944,.926),'delivery-van':(.955,.932,.768)}[nm])
    split=[];shell=[];glass=[];wheels=[];centers={};turn=[];interior=[];rims=[];studio_wheel=[];studio_body={}
    shield=[]
    for obj in bpy.context.scene.objects:
        if obj.type!='MESH':continue
        parent=obj
        while parent.parent is not None and not parent.name.startswith('wheel_') and not parent.name.startswith('steering_wheel'):parent=parent.parent
        label=obj.name
        if label=="wipers" and lod!=2:continue
        if label.startswith("wheel_"):
            axle=label[6:8]
            p=convert(obj,0.,scale,paint,ao)
            if not p:continue
            co=np.concatenate(p,axis=0)[:,:3]
            mid=(co.min(axis=0)+co.max(axis=0))*.5
            centers[axle]=[round(float(x),5) for x in mid]
            # In der Limousine sind links Felgenfront und Bremsscheibe
            # eigene Kinder des Rads. Ihre Geometrie darf beim Fahren nicht
            # als zweite, feststehende Speiche an der Karosserie hängen.
            for child in obj.children_recursive:
                if child.type=='MESH' and not child.name.startswith('wheel_'):
                    p+=convert(child,0.,scale,paint,ao)
            round_tyre(p,mid,scale,axle,lod<2)
            wheels+=p
            if axle=='FR' and lod<2:
                single=[q.copy() for q in p]
                for q in single:q[:,:3]-=mid
                hub(single,5 if special else idx)
                if not special:
                    for side in ('FR','FL','RR','RL'):
                        for insert in single[len(p):]:
                            q=insert.copy()
                            if side[1]=='L':
                                q[:,[0,2,3,5]]*=-1.
                            # Versetzen erst, wenn alle Naben bekannt sind.
                            rims.append((side,q))
                if lod==0:
                    single=Radsatz.wheel(single,5 if special else idx,mid[1])
                    if special:studio_wheel=single
                else:single=Radsatz.medium(single,idx)
                add('rad' if special else ('rad' if lod==0 else 'rollen')+str(idx),single,'radnah' if lod==0 else 'reifen')
            continue
        if parent.name.startswith('wheel_'):continue
        data=convert(obj,0.,scale,paint,ao,special,nm,lod)
        if lod<2 and label in ('glass_windscreen','glass_windshield'):shield=data
        if lod<2 and idx==2:Glasrahmen.trim_mount(data,idx)
        if label=='interior' and lod<2:
            if special:raw=[(q[:,:3].copy(),q) for q in data]
            Tueren.dashboard(data,idx)
            if idx in (0,1,3):Glasrahmen.backing(data)
            if special:transfer_mesh(obj,raw)
        if label.startswith("steering_wheel") and lod<2:
            # Bewegliche Nabe und Speichen, Material 0 bzw. 10 bleibt erhalten.
            for q in data:q[:,12]+=32.
        if special and label.startswith("steering_wheel"):
            for q in data:q[:,:3]-=np.array([-.37,.94,-.12])
            turn+=data
        elif special and label=="interior":interior+=data
        else:
            for q in data:
                if int(q[0,12])==12:
                    if lod!=2:q[:,13]=1. if label in ('glass_windscreen','glass_windshield') else -.1
                    if label=='glass_rear':q=Heckwischer.pane(q,idx,lod)
                    glass.append(q)
                else:
                    if nm=='family-sedan' and lod==0 and obj.parent and obj.parent.name in ('door_FL','door_FR'):
                        split.append(q)
                    shell.append(q)
                    if special:studio_body.setdefault(obj,[]).append((q[:,:3].copy(),q))
    arches(shell,centers,scale)
    Radlauf.outer(shell,centers,idx)
    if lod<2:Glasrahmen.border(shell,shield,idx)
    for obj,records in studio_body.items():transfer_mesh(obj,records)
    if lod<2:
        window_lift(glass,idx)
        if nm=='family-sedan':
            seals=panel_seals(shell)
            if len(seals):shell.append(seals)
        exterior=list(shell)
    if special:
        fittings_glass(shell,5)
        hardware(shell,glass,5,lod)
        details=Frontteile.build(shell,5,lod,surface)
        panel_clearance(exterior,True)
        Lichtglas.build(shell,glass,5)
        Radsatz.studio(studio_wheel,centers,pr,combined)
        mirror=Aussenspiegel.build(0,0,0xf1f4f6,surface)
        assert len(wheels)>0 and turn and glass
        complete=shell+interior+[np.column_stack((q[:,:3]+[-.37,.94,-.12],q[:,3:])).astype('<f4') for q in turn]
        Tueren.build(complete,glass,0)
        Radlauf.inset(complete,centers,0)
        complete+=mirror
        Heckglas.build(complete,glass,0)
        Streuscheibe.build(complete,glass,0)
        studio_details(shell,mirror,details,glass[-1])
        add("wagen",complete,'dienstlack')
        add("wagen",glass,'getoent')
        add("lenksaeule",turn,"innenraum")
        vehicles['dienst']=centers
        make_blend()
    elif lod==0 or lod==1:
        assert len(centers)==4,(key,centers)
        fittings_glass(shell,idx)
        hardware(shell,glass,idx,lod)
        Frontteile.build(shell,idx,lod,surface)
        for side,q in rims:
            q[:,:3]+=centers[side]
            wheels.append(q)
        panel_clearance(exterior,False)
        if lod==0:
            # Bei der Limousine können die Dichtungen einzelne Bereiche
            # der Tür mit der Karosserie verbinden. Die Zuordnung des
            # ursprünglichen Blender-Bauteils ist in diesem Fall maßgeblich.
            for face in split:face[:,13]+=4.
            if idx==2:assert split
            Lichtglas.build(shell,glass,idx)
            Tueren.build(shell,glass,idx)
            Heckglas.build(shell,glass,idx)
            Streuscheibe.build(shell,glass,idx)
        Radlauf.inset(shell,centers,idx)
        shell+=Aussenspiegel.build(idx,lod,paint,surface)
        name=("verkehr" if lod==0 else "kolonne")+str(idx)
        moving=shell
        if lod==1:
            # Bei fester Parkgeometrie gehört der alte Sattel zum Modell.
            # Bei rollenden Rädern wird er von Radsatz.medium getragen.
            a=np.concatenate(shell).reshape(-1,3,14)
            brake=np.all(np.abs(a[:,0,6:9]-rgb(0x35373b))<.00001,axis=1)
            assert np.any(brake)
            moving=[a[~brake].reshape(-1,14)]
        add(name,moving,'zivillack')
        add(name,glass,'getoent')
        if lod==0:
            vehicles[str(idx)]=centers
        else:
            add("parknah"+str(idx),shell+wheels,'zivillack')
            add("parknah"+str(idx),glass,'getoent')
        if idx==4 and lod==1:
            add('dienst',shell+wheels,'zivillack')
            add('dienst',glass,'getoent')
    else:
        for q in glass:q[:,12]=2
        add("parkauto"+str(idx),shell+wheels+glass,'fernlack')
    print("RADSATZ",key,centers)
for idx,(nm,col) in enumerate([('hatchback',0x9c2026),('estate-car',0xb7bdc3),('family-sedan',0x243b53),('suv',0x455356)]):
    load_vehicle(nm,idx,0,col)
    load_vehicle(nm,idx,1,col)
    load_vehicle(nm,idx,2,col)
load_vehicle('delivery-van',4,0,0xe3e6e8)
load_vehicle('delivery-van',4,1,0xe3e6e8)
load_vehicle('delivery-van',4,2,0xe3e6e8)
load_vehicle('hatchback',0,0,0xeff3f5,True)
export_blob()
