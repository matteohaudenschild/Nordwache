"""Scheinwerfer nach den Konturen der Blender-Karosserien, Längen in m."""
import numpy as np


def normalise(v):
    return v / np.maximum(1.e-10, np.linalg.norm(v, axis=-1, keepdims=True))


def triangles(p, uv, faces, kind, color, normal=None, brightness=1.):
    # Die Front zeigt im Spiel nach -Z. Die linke Seite ist gespiegelt.
    f = np.asarray(faces, dtype=np.int32).reshape(-1, 3)
    v = p[f]
    ng = np.cross(v[:,1]-v[:,0], v[:,2]-v[:,0])
    mask = np.linalg.norm(ng,axis=1) > 1.e-10
    f = f[mask]
    ng = ng[mask]
    invert = ng[:,2] > 0.
    f[invert] = f[invert,::-1]
    ng[invert] *= -1.
    idx = f.reshape(-1)
    out = np.empty((len(idx),14), dtype='<f4')
    out[:,:3] = p[idx]
    out[:,3:6] = normalise(ng).repeat(3,0) if normal is None else normalise(normal[idx])
    out[:,6:9] = np.array([color>>16, (color>>8)&255, color&255])/255.
    out[:,9] = 1.
    out[:,10:12] = uv[idx]
    out[:,12] = kind
    out[:,13] = brightness
    return out


def apertures(t):
    # Topologische Außenkante. Die kleinen Stege an der Stoßstange
    # gehören bereits zur Lackfläche und dürfen sich nicht verschieben.
    p, at, idx = np.unique(t[:,:,:3].reshape(-1,3).round(5),axis=0,
                            return_index=True,return_inverse=True)
    p = t[:,:,:3].reshape(-1,3)[at].astype(float)
    idx = idx.reshape(-1,3)
    edges = np.sort(np.stack([idx,np.roll(idx,-1,axis=1)],axis=-1).reshape(-1,2),1)
    edges, count = np.unique(edges,axis=0,return_counts=True)
    adjacency = {}
    for i, j in edges[count==1]:
        adjacency.setdefault(i,[]).append(j)
        adjacency.setdefault(j,[]).append(i)
    seen=set()
    for i in adjacency:
        if i in seen:continue
        queue=[i]
        seen.add(i)
        for j in queue:
            for n in adjacency[j]:
                if n not in seen:
                    queue.append(n)
                    seen.add(n)
        if len(queue)<5:continue
        contour = p[queue]
        mid = .5*(contour.min(0)+contour.max(0))
        order = np.argsort(np.arctan2(contour[:,1]-mid[1],contour[:,0]-mid[0]))
        yield contour[order]


def projector(outer, model):
    # Ein gemeinsamer Ring pro Stufe erhält den genauen äußeren Ausschnitt.
    # Auf geraden Abschnitten azimutal unterteilen, damit der innere
    # Linsenrand auch beim Transporter rund bleibt.
    low=outer.min(0)
    high=outer.max(0)
    centre=.5*(high+low)
    span=high-low
    van=model==4
    side=np.sign(centre[0])
    if van:centre[0]=side*.705
    if van:centre[1]=.748
    rise=.05*side if not van else .0
    local=outer[:,:2]-centre[:2]
    # Die innere Optik wird zum Fahrzeug ausgerichtet. Den Übergang zur
    # gewölbten Schale bildet die Brechung am breiten Reflektorrand.
    axis=np.column_stack([np.ones(len(outer)),local])
    plane=np.linalg.lstsq(axis,outer[:,2],rcond=None)[0]
    centre[2]=plane[0]
    angle=np.arctan2(local[:,1],local[:,0])
    step=np.mod(np.roll(angle,-1)-angle,np.pi*2)
    if abs(step.sum()-np.pi*2)>.0001:raise ValueError("Nicht konvexer Reflektor")
    shell=[]
    for j,dtheta in enumerate(step):
        n=max(1,int(np.ceil(dtheta*(27 if van else 21)/(np.pi*2))))
        x=outer[j]
        y=outer[(j+1)%len(outer)]
        for t in range(n):
            angle_t=angle[j]+dtheta*t/n
            ray=np.array([np.sin(angle_t),-np.cos(angle_t)])
            den=ray.dot((y-x)[:2])
            s=-ray.dot((x-centre)[:2])/den if abs(den)>.000001 else .0
            shell.append(x+np.clip(s,0.,1.)*(y-x))
    shell=np.asarray(shell)
    uv=shell[:,:2]-centre[:2]
    dirs=normalise(uv)
    N=len(shell)
    j=np.arange(N)
    k=(j+1)%N
    tris=np.column_stack([j,k,k+N,k+N,j+N,j]).reshape(-1,3)
    disc=np.column_stack([j,k,np.full(N,N)])
    height=span[1]
    r=height*(.345 if van else .356)
    rx=r*(1.015 if van else [1.32,1.66,1.,1.16,1.][model])
    axis_r=np.sqrt((dirs[:,0]/rx)**2+((dirs[:,1]-dirs[:,0]*rise)/r)**2)
    circle=dirs/axis_r[:,None]
    surface=plane[0]+circle@plane[1:]*.21
    lens_uv=circle/np.array([rx,r])
    depth=.059 if van else .026
    def rim(rad,h):
        return np.column_stack([centre[:2]+circle*rad,plane[0]+(surface-plane[0])*rad+depth*h])
    def edge(amount,h):
        a=centre+(shell-centre)*amount
        a[:,2]+=depth*h
        return a
    def bridge(a,b,kind,color,gain):
        xy=np.vstack([a[:,:2],b[:,:2]])-centre[:2]
        return triangles(np.vstack([a,b]),xy/np.array([rx,r]),tris,kind,color,None,gain)
    parts=[]
    a=edge(.966,.011)
    b=edge(.906,.198)
    c=edge(.818,.863)
    d=rim(1.122,.702)
    e=rim(1.,.254)
    f=rim(.899,.212)
    g=rim(.811,.316)
    h=rim(.723,.423)
    parts.append(bridge(shell,a,29,0x151b21,.76))
    parts.append(bridge(a,b,27,0xd1d8da,.98))
    parts.append(bridge(b,c,27,0x8c989e,.72))
    parts.append(bridge(c,d,27,0xd4e1e6,.977))
    parts.append(bridge(d,e,29,0x323d49,.83))
    parts.append(bridge(e,f,27,0xe5f1f3,1.))
    parts.append(bridge(f,g,29,0x11161a,.852))
    parts.append(bridge(g,h,27,0xa0abb2,.92))
    # Die Facetten des Spiegels sind scharfkantig. Die optische Linse
    # hat im Gegensatz dazu analytische, stetige Normalen.
    rings=[h,rim(.583,.273),rim(.344,.142)]
    normal=lambda r:normalise(np.column_stack([lens_uv*r,np.full(N,-1.)]))
    lens_normals=[normal(.856),normal(.544),normal(.322)]
    for i in range(2):
        tex=np.vstack([lens_uv*[1.,.806][i],lens_uv*[.806,.476][i]])
        parts.append(triangles(np.vstack(rings[i:i+2]),tex,tris,28,0x344656,
                               np.vstack(lens_normals[i:i+2])))
    middle=centre+np.array([0.,0.,depth*.076])
    parts.append(triangles(np.vstack([rings[2],middle]),np.vstack([lens_uv*.476,[0.,0.]]),
                 disc,28,0x344656,np.vstack([lens_normals[2],[0.,0.,-1.]])))
    # Klare äußere Abdeckung in der gemeinsamen Glasfläche des Fahrzeugs.
    tip=centre.copy()
    tip[2]=np.min(np.concatenate([shell[:,2]-uv@plane[1:], [centre[2]]]))-.0031
    shade=normalise(np.column_stack([plane[1:]+uv*(.994 if van else 1.951),np.full(N,-1.)]))
    glass=triangles(np.vstack([shell,tip]),np.vstack([uv/span[:2],[0.,0.]])+.5,
                    disc,30,0xbed0dd,np.vstack([shade,[plane[1],plane[2],-1.]]),-2.)
    return np.vstack(parts),glass


def build(parts,glass,index):
    # Das Modell der Limousine hat eigene runde Projektoren im Lampentopf.
    model=index%5
    q=np.concatenate(parts,axis=0).reshape(-1,3,14)
    x,y,z=q[:,:,:3].mean(1).T
    if model==2:
        # Die beiden serienmäßigen Optiken als eigene Reflektoren und
        # Projektoren binden. Das obere LED-Band bleibt davon getrennt.
        typ=q[:,0,12]
        side=np.abs(x)
        use=((typ==4)|(typ==5))&(side>.46)&(side<.667)&(y>.657)&(y<.721)&(z<-1.989)
        inner=side[use]<.559
        center=np.column_stack([np.sign(x[use])*np.where(inner,.51055,.62479),
                                np.where(inner,.69363,.69312)])
        q[use,:,10:12]=(q[use,:,:2]-center[:,None,:])/.01256
        q[use,:,12]=np.where(typ[use]==4,27.,28.)[:,None]
        parts[:]=[q.reshape(-1,14)]
        return
    use=(q[:,0,12]==4)&(np.abs(x)>.369)&(z<-1.7)&(y>.53)&(y<.99)
    cut=q[use]
    base=q[~use].reshape(-1,14)
    additions=[]
    for outer in apertures(cut):
        cluster,cover=projector(outer,model)
        additions.append(cluster)
        glass.append(cover)
    assert len(additions)==(2 if model==4 else 4),(model,len(additions))
    parts[:]=[base]+additions
