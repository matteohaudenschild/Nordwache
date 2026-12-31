"""Reifenschulter, Längsrillen, Nabe und gekühlte Bremsen am Nahmodell.

Die Drehachse ist X. Maße in Metern, Außenansicht des rechten Vorderrads.
Zum Abrollen rotiert im Spiel das ganze Rad. Nur der Sattel und sein
Träger erhalten im Vertexshader die Gegenrotation.
"""
import math
import numpy as np


def mesh(p,n,mat,color,uv=None,factor=1.,height=1.):
    v=np.empty((*p.shape[:-1],14),np.float32)
    v[...,:3]=p
    v[...,3:6]=n
    v[...,6:9]=np.array([color>>16,(color>>8)&255,color&255])/255.
    v[...,9]=height
    v[...,10:12]=uv if uv is not None else (0.,0.)
    v[...,12]=mat
    v[...,13]=factor
    return v


def ring(profile,steps,mat,tint,kind='metal',radius=.31,span=.1):
    # Die Profilpunkte folgen dem Querschnitt von innen nach außen.
    # An Hinterschneidungen getrennte Kanten, auf der Wange runde Übergänge.
    p=np.asarray(profile,float)
    x,r=p[:,0,None],p[:,1,None]
    a=np.linspace(0.,math.tau,steps+1)
    co,si=np.cos(a),np.sin(a)
    out=np.stack((x+0*a,r*co,r*si),axis=2)
    d=np.diff(p[:,:2],axis=0)
    d/=np.linalg.norm(d,axis=1)[:,None]
    t=np.vstack((d[0],d))+np.vstack((d,d[-1]))
    t/=np.maximum(1.e-6,np.linalg.norm(t,axis=1)[:,None])
    axis,side=-t[:,1,None],t[:,0,None]
    normal=np.stack((axis+0*a,side*co,side*si),axis=2)
    uv=np.empty(out.shape[:2]+(2,))
    if kind=='tyre':
        uv[:,:,0]=.5+.5*x/span
        uv[:,:,1]=a*8/math.tau
    elif kind=='wall':
        uv[:,:,0]=.5-.481*out[:,:,2]/radius
        uv[:,:,1]=.5-.481*out[:,:,1]/radius
    else:
        uv[:,:,0]=a/math.tau
        uv[:,:,1]=r/radius
    data=mesh(out,normal,mat,tint,uv,radius,p[:,2,None] if p.shape[1]>2 else 1.)
    parts=[]
    for section in range(len(p)-1):
        a,b=data[section],data[section+1]
        q=np.stack((a[:-1],a[1:],b[1:],a[:-1],b[1:],b[:-1]),axis=1)
        if kind!='wall':
            for j in (0,-1):
                edge=section+(j!=0)
                if edge==0 or edge==len(d) or d[edge-1]@d[edge]>.81:continue
                idx=[0,1,3] if j==0 else [2,4,5]
                q[:,idx,3]=-d[section,1]
                q[:,idx,4:6]=q[:,idx,1:3]/max(p[edge,1],1.e-5)*d[section,0]
        parts.append(q.reshape(-1,14))
    return np.concatenate(parts)


def tyre(radius,span,rim):
    # Vier umlaufende Rillen sitzen genau unter der zugehörigen Textur.
    # Ihr Grund liegt sieben Millimeter tiefer als die benachbarten Blöcke.
    def patch(x,off,ao):return (x*span,radius-off,ao)
    core=[patch(.0,.0,1.)]
    for x in (.204,.558):
        base=x*x*.00328
        for delta,cut,ao in [(-.046,0,1.),(-.036,.00087,.75),(-.025,.00694,.33),
                             (.025,.00694,.33),(.036,.00087,.75),(.046,0.,1.)]:
            core.append(patch(x+delta,base+cut,ao))
    core.extend((patch(.748,.00202,1.),patch(.834,.00336,.991),patch(.907,.00789,.976)))
    tread=[(-x,y,ao) for x,y,ao in core[:0:-1]]+core
    flank=[core[-1],patch(.954,.0153,1.),patch(.974,.026,1.)]
    end=radius-rim
    for x,f in [(1.,.452),(.999,.587),(.984,.72),(.949,.864),(.937,.945),(.914,1.012),(.879,1.037)]:
        flank.append(patch(x,f*end,1. if f<.89 else .744))
    inner=[(-x,y,ao) for x,y,ao in flank[::-1]]
    # Die beiden Normalkanten am Übergang von Lauffläche zu Schulter
    # folgen gemeinsam der gerundeten Außenkontur.
    ret=[ring(tread,88,3,0x353639,'tyre',radius,span),
         ring(flank,88,21,0x303134,'wall',radius,span),
         ring(inner,88,21,0x25272a,'wall',radius,span)]
    for s,w in zip((1.,-1.),ret[1:]):
        for a in [ret[0],w]:
            ix=np.abs(a[:,0]-s*core[-1][0])<.00001
            a[ix,3]=s*.694
            a[ix,4:6]=a[ix,1:3]*(math.sqrt(1.-.694**2)/core[-1][1])
    return ret


def facets(corners,material,color):
    v=np.asarray(corners,float)
    q=v[:,[0,1,2,0,2,3],:].reshape(-1,3,3)
    normal=np.cross(q[:,1]-q[:,0],q[:,2]-q[:,0])
    normal/=np.maximum(1.e-8,np.linalg.norm(normal,axis=1)[:,None])
    return mesh(q,normal[:,None],material,color).reshape(-1,14)


def cap(profile,steps,ty,col,loc):
    p=ring(profile,steps,ty,col)
    p[:,:3]+=loc
    return p


def block(x1,x2,r1,r2,a1,a2,ty,col,steps=6,edge=.003):
    # Gusskörper mit schrägen Kanten als Kreisausschnitt.
    a=np.linspace(a1,a2,steps+1)
    loops=[]
    for x,delta in [(x1,edge),(x1+edge,0.),(x2-edge,0.),(x2,edge)]:
        angles=a+np.linspace(1.,-1.,len(a))*delta/r2
        wall=np.concatenate((angles,angles[::-1]))
        r=np.array([r1+delta]*len(a)+[r2-delta]*len(a))
        loops.append(np.stack((wall*0.+x,r*np.cos(wall),r*np.sin(wall)),axis=1))
    faces=[]
    for i in range(len(loops[0])):
        for j in range(len(loops)-1):
            p,q=loops[j:j+2]
            faces.append([p[i-1],p[i],q[i],q[i-1]])
    for i in range(steps):
        p,q=loops[0],loops[-1]
        faces.append([p[i],p[-1-i],p[-2-i],p[i+1]])
        faces.append([q[i+1],q[-2-i],q[-1-i],q[i]])
    return facets([f[::-1] for f in faces],ty,col)


def brake(radius,key):
    r=radius
    # Zwei Reibringe mit einer innen belüfteten, offenen Kante.
    def disc(a,b):
        pts=[(a+.004,r*.532),(a,r*.551),(a,r-.001),(a+.001,r),
             (b-.001,r),(b,r-.001),(b,r*.586),(b-.002,r*.532)]
        return ring(pts,64,37,0x868788,radius=r)
    parts=[disc(-.032,-.026),disc(-.015,-.009)]
    for j in range(28):
        z=j*math.tau/28
        parts.append(block(-.0261,-.0149,r*.763,r*.997,z,z+.055,38,0x544e49,1,.00052))
    parts.append(ring([(-.037,.041),(-.037,r*.55),(-.033,r*.588),(-.008,r*.588),
                       (-.006,r*.55),(-.005,r*.51),(.012,r*.491),(.015,r*.465),(.015,.039)],
                      40,38,0x57595b,radius=r))
    # Der Sattel umfasst die Scheibe an beiden Seiten. Die Beläge
    # reichen an den Reibring, das Gehäuse darf die Felge nicht berühren.
    a=1.172
    color=[0x697077,0x4e5659,0x984338,0x656466,0x594e45,0x586165][key]
    parts.extend((
        block(-.053,-.0324,r*.665,r*1.024,a-.43,a+.43,40,0x46484a),
        block(-.048,.013,r+.0008,r+.018,a-.395,a+.395,40,color),
        block(-.0084,.016,r*.706,r+.015,a-.328,a+.328,40,color),
        block(.015,.019,r*.786,r+.003,a-.22,a+.22,41,0x777d81,4,.001),
        block(.0187,.0201,r*.837,r*.933,a-.17,a+.17,40,0x272b31,4,.0002)))
    for s in (-1,1):
        d=a+s*.362
        parts.append(block(-.002,.014,r*.638,r+.013,d-.075,d+.075,40,color,3))
        parts.append(cap([(.011,.0056),(.015,.0056),(.017,.0048),(.017,0.)],
                          8,41,0xd4caae,(.0,r*.816*math.cos(d),r*.816*math.sin(d))))
        for j in range(3):
            m=a+s*(.113-.043*j)
            parts.append(block(.0199,.0206,r*.855,r*.912,m-.008,m+.008,41,0xa7aeb2,1,.0001))
    return parts


PROFILE={}


def medium(parts,key):
    # Der mittlere Satz folgt demselben Querschnitt. Nur die umlaufenden
    # Rillen werden schon ganz von der Laufflächentextur übernommen.
    radius,span,rim,rot=PROFILE[key]
    q=np.concatenate(parts).reshape(-1,3,14)
    kind=q[:,0,12]
    body=np.isin(kind,[3.,21.])&(np.linalg.norm(q[:,:,1:3],axis=2).mean(axis=1)>.123)
    disc=(kind==4.)&(q[:,0,6]<.38)
    star=q[~(body|disc)].copy()
    center=np.isin(star[:,0,12],[3.,21.])
    star[center,:,12]=4.
    star[center,:,6:9]=(.195,.199,.216)
    tread=[(s*span,radius-w) for s,w in [(-.907,.00789),(-.773,.0023),(0.,0.),(.773,.0023),(.907,.00789)]]
    flank=[tread[-1],(.972*span,radius-.023),(.999*span,radius*.453+rim*.547),(.88*span,rim-.003)]
    parts=[star.reshape(-1,14),ring(tread,40,3,0x353639,'tyre',radius,span),
           ring(flank,40,21,0x303134,'wall',radius,span),
           ring([(-x,r) for x,r in reversed(flank)],40,21,0x25272a,'wall',radius,span)]
    parts.append(ring([(-.032,rot*.329),(-.032,rot),(-.009,rot),(-.009,rot*.329)],
                      28,37,0x868788,radius=rot))
    # Der kraftschlüssig montierte Sattel lenkt mit dem Rad. Seine Lage
    # gegen die Scheibenrotation bestimmt wie in der Nahansicht Rad.gdshader.
    a=1.172
    color=[0x697077,0x4e5659,0x984338,0x656466,0x594e45][key]
    parts.append(block(-.043,.013,rot+.001,rot+.018,a-.379,a+.379,40,color,2))
    parts.append(block(-.0084,.016,rot*.706,rot+.015,a-.328,a+.328,40,color,2))
    return parts


def wheel(parts,key,nominal):
    # Der originale Felgenstern und das Felgenbett bleiben erhalten. Bei
    # der Limousine besteht zusätzlich die Radkappe aus demselben Material
    # wie die Lauffläche. Sie wird über ihren Abstand zur Achse erkannt.
    q=np.concatenate(parts).reshape(-1,3,14)
    d=np.linalg.norm(q[:,:,1:3],axis=2).mean(axis=1)
    mat=q[:,0,12]
    body=np.isin(mat,[3.,21.])&(d>.123)
    disc=(mat==4.)&(q[:,0,6]<.38)
    assert np.count_nonzero(body)>1100 and np.count_nonzero(disc)>200
    width=float(q[body,:,0].max())
    hub=q[(mat==4.)&~disc]
    rim=float(np.linalg.norm(hub[:,:,1:3],axis=2).max())
    rot=float(np.linalg.norm(q[disc,:,1:3],axis=2).max())
    PROFILE[key]=(float(nominal),width,rim,rot)
    rubber=tyre(float(nominal),width,rim)
    brakes=brake(rot,key)
    star=q[~(body|disc)].copy()
    center=np.isin(star[:,0,12],[3.,21.])
    star[center,:,12]=4.
    star[center,:,6:9]=(.195,.199,.216)
    # Radschrauben auf den Kreisen der jeweiligen Originalnabe.
    pieces=[]
    x=[.0595,.064,.076,.068,.071,.0595][key]
    count=6 if key==4 else (0 if key==2 else 5)
    for i in range(count):
        theta=(i+.5)*(math.tau/count)
        p=(0.,.047*math.cos(theta),.047*math.sin(theta))
        pieces.append(cap([(x-.009,.0104),(x,.0104),(x+.002,.0098),(x+.002,.0063)],12,35,0x353236,p))
        pieces.append(cap([(x+.001,.0075),(x+.0067,.0075),(x+.0076,.0063),(x+.0076,.0)],6,36,0xa2a1a1,p))
    # Das Ventil sitzt am inneren Horn, einschließlich Überwurfmutter
    # und geriffelter Kunststoffkappe.
    a=math.tau/(12 if key==4 else 10)
    port=cap([(-.036,.0051),(-.029,.0051),(-.027,.0078),(-.018,.0078),
              (-.015,.0057),(-.004,.0057),(-.003,.0043),(-.003,.0)],8,35,0x292a30,(0.,0.,0.))
    v=np.array([.395,-.919*math.cos(a),-.919*math.sin(a)])
    y=np.array([0.,-math.sin(a),math.cos(a)])
    rotator=np.array([v,y,np.cross(v,y)])
    port[:,:3]=port[:,:3]@rotator+np.array([.081,(rim-.044)*math.cos(a),(rim-.044)*math.sin(a)])
    port[:,3:6]=port[:,3:6]@rotator
    pieces.append(port)
    parts=[star.reshape(-1,14)]+rubber+brakes+pieces
    print('RAD',key,'R =',round(float(nominal),6),'B =',round(width*2.,6),
          'Felge',round(rim,5),'Scheibe',round(rot,5),'Dreiecke',sum(map(len,parts))//3)
    return parts



def studio(parts,centers,pr,combined):
    """Vier bewegliche Räder mit separatem, nicht mitrollendem Träger.

    Das Spiel kompensiert die Rotation des Trägers im Shader. Hier
    sind es zwei Objekte je Rad mit identischem Achsmittelpunkt.
    """
    import bpy
    scene=bpy.context.scene
    # Nur die ursprünglichen Räder der eingelesenen Fahrzeugkopie.
    old=[o for o in scene.objects if o.type=='MESH' and o.name.startswith('wheel_')]
    assert len(old)==4
    for o in old:
        assert not o.children
        bpy.data.objects.remove(o,do_unlink=True)

    def shader(name,rgb,metal,rough,texture='',normal=''):
        m=bpy.data.materials.new(name=name)
        m.use_nodes=True
        bs=m.node_tree.nodes.get('Principled BSDF')
        color=[(((rgb>>j)&255)/255.)**2.2 for j in (16,8,0)]+[1.]
        m.diffuse_color=color
        bs.inputs['Base Color'].default_value=color
        bs.inputs['Metallic'].default_value=metal
        bs.inputs['Roughness'].default_value=rough
        if texture or normal:
            img=bpy.data.images.load(str(pr/'art'/(texture or normal)),check_existing=True)
            pic=m.node_tree.nodes.new('ShaderNodeTexImage')
            pic.image=img
            pic.location=(-775,-12)
            if normal:
                img.colorspace_settings.name='Non-Color'
                norm=m.node_tree.nodes.new('ShaderNodeNormalMap')
                norm.inputs['Strength'].default_value=.856
                norm.location=(-361,-202)
                m.node_tree.links.new(pic.outputs['Color'],norm.inputs['Color'])
                m.node_tree.links.new(norm.outputs['Normal'],bs.inputs['Normal'])
            else:
                m.node_tree.links.new(pic.outputs['Color'],bs.inputs['Base Color'])
        return m

    mats={
        3:shader('Profil',0x2d2e31,.018,.741,normal='ProfilGL.png'),
        21:shader('Reifenflanke',0x282b30,.019,.692,normal='FlankeGL.png'),
        4:shader('Felgenstern',0x646976,.74,.337),
        5:shader('Glanzkante',0xe8ecf1,.859,.172),
        16:shader('Radplakette',0xeeeeee,.462,.254,texture='einsaetze.png'),
        35:shader('Ventilkappe',0x292a30,.237,.633),
        36:shader('Radschrauben',0xa2a1a1,.881,.302),
        37:shader('Bremsscheibe',0x96948e,.742,.393),
        38:shader('Scheibentopf',0x555459,.461,.607),
        40:shader('Bremssattel',0x526167,.49,.426),
        41:shader('Haltefeder',0xb7b7b2,.76,.327),
    }

    def build(label,v,ids):
        p=v[:,[0,2,1]].copy()
        n=v[:,[3,5,4]].copy()
        p[:,0]*=-1.
        n[:,0]*=-1.
        faces=ids[:,[0,2,1]]
        # Gemeinsame Eckpunkte erhalten. Getrennte Normalen am Felgenhorn
        # und auf den harten Kanten der Guss- und Drehteile bleiben erhalten.
        target=bpy.data.meshes.new(label)
        target.from_pydata(p.tolist(),[],faces.tolist())
        target.update()
        target.polygons.foreach_set('use_smooth',np.ones(len(faces),dtype=bool))
        n/=np.maximum(np.linalg.norm(n,axis=1)[:,None],1.e-6)
        target.normals_split_custom_set_from_vertices(n.tolist())
        uv=target.uv_layers.new(name='UVMap')
        values=v[faces.ravel(),10:12].copy()
        values[:,1]=1.-values[:,1]
        uv.data.foreach_set('uv',np.ascontiguousarray(values,dtype=np.float32).reshape(-1))
        ids=faces[:,0]
        codes=np.rint(v[ids,12]).astype(int)
        codes[(codes==4)&(v[ids,6]>.624)]=5
        codes[codes==17]=16
        active,inverse=np.unique(codes,return_inverse=True)
        for i in active:target.materials.append(mats[i])
        target.polygons.foreach_set('material_index',np.ascontiguousarray(inverse,dtype=np.int32).ravel())
        return target

    source=np.concatenate(parts)
    fixed=np.isin(source[:,12],[40,41])
    for name,q in [('Rad',source[~fixed]),('Sattel',source[fixed])]:
        v0,ids=combined([q])
        for side in ['L','R']:
            v=v0.copy()
            if side=='L':
                if name=='Sattel':
                    c,s=math.cos(-2.344),math.sin(-2.344)
                    for i in (1,4):v[:,i:i+2]=v[:,i:i+2]@np.array([[c,s],[-s,c]])
                v[:,[0,2,3,5]]*=-1.
            item=build(name+'_'+side,v,ids)
            for axle in ['F','R']:
                tag=axle+side
                x,y,z=centers[tag]
                obj=bpy.data.objects.new(name+'_'+tag,item)
                scene.collection.objects.link(obj)
                obj.location=(-x,z,y)
    bpy.context.view_layer.update()

def compact(parts):
    """Alternative Indizes für denselben Vertexpuffer bei mittlerer Entfernung.

    Schulter, Standhöhe und Ventilsitz hängen an denselben Punkten wie das
    Nahmodell. Bereits unter einem Pixel breite Rillen zeichnet das Material.
    Die Reibfläche und der stillstehende Träger bleiben getrennt.
    """
    def band(part,steps,rows):
        # UV-Naht zwischen dem letzten und ersten Block nicht schließen.
        q=part.reshape(-1,steps,6,14)
        ret=[]
        for a,b in zip(rows,rows[1:]):
            ring=np.stack((q[a,::2,0],q[a,1::2,1],q[b-1,1::2,2],
                           q[a,::2,0],q[b-1,1::2,2],q[b-1,::2,5]),axis=1)
            ret.append(ring.reshape(-1,14))
        return ret
    out=[parts[0]]
    out.extend(band(parts[1],88,[0,1,2,9,15,21,28,29,30]))
    for side in [2,3]:
        out.extend(band(parts[side],88,[0,1,3,6,9]))
    # Von außen bleiben Vorderseite, Außenkante und Rückseite. Nur der
    # Luftkanal der Scheibe und die kleinen Zwischenstege verschwinden.
    for disc in [4,5]:out.extend(band(parts[disc],64,[0,1,2,5,6,7]))
    hub=next(i for i in range(6,len(parts)) if int(parts[i][0,12])==38 and len(parts[i])==8*40*6)
    out.extend(band(parts[hub],40,[0,1,3,6,7,8]))
    out.extend(parts[hub+1:hub+4])
    for entry in parts[hub+4:]:
        mat=int(entry[0,12])
        if mat==36:out.append(entry)
        if mat==35 and len(entry)==7*8*6:out.append(entry)
    return np.concatenate(out)
