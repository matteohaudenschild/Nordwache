"""Durchgehende Streuscheiben. Koordinaten und Stärken in Metern."""
import numpy as np


def projection(xyz):
    a,b=.88294759286,.46947156279
    pos=xyz.copy()
    pos[...,0]=a*xyz[...,0]+b*xyz[...,2]
    pos[...,2]=b*xyz[...,0]-a*xyz[...,2]
    return pos


def edging(source):
    raw=source[:,:,:3].reshape(-1,3)
    _,at,indices=np.unique(np.round(raw,5),axis=0,return_index=True,return_inverse=True)
    indices=indices.reshape(-1,3)
    edges=np.stack((indices,np.roll(indices,-1,1)),2).reshape(-1,2)
    pairs,counts=np.unique(np.sort(edges,axis=1),axis=0,return_counts=True)
    adj={}
    for i,j in pairs[counts==1]:
        adj.setdefault(i,[]).append(j)
        adj.setdefault(j,[]).append(i)
    loops=[]
    done=set()
    for start in adj:
        if start in done:continue
        cur=start
        poly=[]
        while cur not in done:
            done.add(cur)
            poly.append(cur)
            cur=next((k for k in adj[cur] if k not in done),start)
        if len(poly)>18:loops.append(raw[at[poly]])
    return max(loops,key=lambda t:np.ptp(t[:,0]))


def outline(contour,index):
    # Bei der Limousine läuft die Innenkante in den Lampentopf.
    if index==2:contour=contour[contour[:,0]>.3974]
    ring=projection(contour.astype(float))
    toward=np.roll(ring,-1,0)-ring
    h=toward[:,:2]/np.maximum(.00001,np.linalg.norm(toward[:,:2],axis=1)[:,None])
    hard=(h*np.roll(h,1,axis=0)).sum(1)<.9891
    low,high=ring[:,0].min(),ring[:,0].max()
    # Eine Stützstelle an den Ecken. Dazwischen höchstens 13 mm.
    u=[low+.0006]
    for v in np.sort(ring[hard,0]):
        if .003<v-u[-1] and v<high-.004:u.append(v)
    u.append(high-.0006)
    u=np.array([v for a,b in zip(u,u[1:]) for v in np.linspace(a,b,int(np.ceil((b-a)/.0125)),endpoint=False)]+[u[-1]])
    x=toward[:,0].copy()
    x[np.abs(x)<.0000001]=1.e-7
    f=(u[:,None]-ring[:,0])/x
    q=ring+toward*f[:,:,None]
    live=(f>=0)&(f<=1)
    first=(np.where(live,q[:,:,1],5.)).argmin(1)
    last=(np.where(live,q[:,:,1],-5.)).argmax(1)
    lr=q[np.arange(len(u))[:,None],np.column_stack((first,last))]
    assert np.min(lr[:,1,1]-lr[:,0,1])>.00015
    return u,lr[:,:,1],lr[:,:,2]


def target(q,covers,index):
    p=q[:,:,:3].mean(axis=1)
    tag=q[:,0,12]
    take=(p[:,0]>(.492 if index==4 else .369))&(p[:,1]>(.614 if index in (1,4) else .627))&(p[:,2]<-1.715)
    take&=(p[:,1]<(.932 if index in (3,4) else .803))
    # Die Dichtung liegt auf der Außenkante des dunklen Gehäuses.
    housing=q[take&(tag==9)]
    lamp=q[take&np.isin(tag,[9,8,5,27,28,29])]
    shade=covers[(covers[:,0,12]==30)&(covers[:,0,0]>0.)] if len(covers) else np.empty((0,3,14))
    ring=edging(housing)
    u,h,d=outline(ring,index)
    points=projection(np.concatenate([lamp,shade])[:,:,:3].astype(float))
    samples=np.vstack((points.reshape(-1,3),points.mean(axis=1),((points+np.roll(points,1,axis=1))*.5).reshape(-1,3)))
    samples=np.unique(samples,axis=0)
    return u,h,d,samples


def skin(u,h,d,samples,index):
    # Die Leiste und die Projektoren stehen abschnittsweise vor der
    # Gehäusekante. Die Streuscheibe glatt über die obersten Punkte legen.
    n=18 if index==4 else 10
    v=np.linspace(0.,1.,n+1)
    r=np.arange(len(u)*(n+1)).reshape(-1,n+1)
    a=r[:-1,:-1].ravel()
    f=np.vstack((np.column_stack([a,a+1,a+n+1]),np.column_stack([a+1,a+n+2,a+n+1])))
    def line(p):
        return p[:,0,None]*(1.-v)+p[:,1,None]*v
    y=line(h)
    x=np.broadcast_to(u[:,None],y.shape)
    base=line(d)
    l=(u-u[0])/np.ptp(u)
    rise=(4.*l*(1.-l))**.45
    target=base+.00236+(.0047 if index!=4 else .0123)*rise[:,None]*4.*v*(1.-v)
    val=target.copy()
    # Baryzentrische Gewichte im endgültigen Dreiecksnetz.
    ua=np.clip(np.searchsorted(u,samples[:,0])-1,0,len(u)-2)
    dx=np.diff(u)
    t=(samples[:,0]-u[ua])/dx[ua]
    b=h[ua,:]*(1.-t[:,None])+h[ua+1,:]*t[:,None]
    dv=(samples[:,1]-b[:,0])/np.maximum(.00001,b[:,1]-b[:,0])*n
    ok=(t>=0.)&(t<=1.)&(dv>=0.)&(dv<=n)
    t=t[ok]
    ua=ua[ok]
    dv=dv[ok]
    va=np.minimum(n-1,np.floor(dv).astype(int))
    y0=y[ua,va]*(1.-t)+y[ua+1,va]*t
    yp=samples[ok,1]-y0
    q=yp/(y[ua,va+1]-y[ua,va])
    top=q+t>1.
    q2=(yp-(y[ua,va+1]-y[ua,va])*(1.-t))/(y[ua+1,va+1]-y[ua+1,va])
    idx=r[ua,va]
    faces=np.column_stack([idx+1,idx+n+1,np.where(top,idx+n+2,idx)])
    weights=np.where(top[:,None],np.column_stack([1.-t,t-q2,q2]),np.column_stack([q,t,1.-q-t]))
    assert weights.min()>-.000001
    aim=samples[ok,2]+.00248
    # Glätten der Wölbung. Rand und Neigung der Karosserie als Bezug
    # erhalten, danach den Mindestabstand an der Hülle wiederherstellen.
    ratio=(dx[:-1]/(dx[:-1]+dx[1:]))[:,None]
    xw=np.minimum(.43,.34*(.013**2)/(dx[:-1]*dx[1:]))[:,None]
    support=weights/np.sum(weights*weights,1)[:,None]
    for j in range(117):
        if j<114:
            smooth=val.copy()
            smooth[1:-1,:]+=xw*(val[:-2,:]*(1.-ratio)+val[2:,:]*ratio-val[1:-1,:])
            smooth[:,1:-1]+=.158*(val[:,:-2]+val[:,2:]-2.*val[:,1:-1])
            val=np.maximum(.935*smooth+.065*target,target-.0014)
        deficit=aim-np.sum(val.ravel()[faces]*weights,1)
        inc=np.zeros_like(val)
        active=deficit>1.e-7
        np.maximum.at(inc.ravel(),faces[active],support[active]*deficit[active,None])
        val+=inc
    # Wo auf sehr kurzer Breite die ganze Höhe einer Leiste beginnt,
    # sind die äußersten Dreiecke schmal. Ihre Tiefe entlang der Höhe
    # vom nächsten vollständigen Querschnitt fortsetzen.
    for sign in [1,-1]:
        a=val[::sign]
        hb=y[::sign]
        reach=np.diff(h[::sign],axis=1).ravel()
        for i in [3,2,1,0]:
            if reach[i]>.73*reach[i+1]:continue
            trend=np.interp(hb[i],hb[i+1],a[i+1])
            a[i]=trend+np.max(a[i]-trend)
    gap=np.sum(val.ravel()[faces]*weights,1)-samples[ok,2]
    assert gap.min()>.00247,(index,gap.min())
    pos=np.stack([x,y,val],axis=-1).reshape(-1,3)
    coords=np.stack(np.meshgrid(l,v,indexing='ij'),axis=-1).reshape(-1,2)
    border=np.concatenate([r[0,:-1],r[:-1,-1],r[-1,:0:-1],r[:0:-1,0]])
    foot=pos[border].copy()
    foot[:,2]=base.ravel()[border]-.00183
    print("STREUGLAS",index,len(pos),len(gap),round(1000.*gap.min(),3),round(np.max(val-base)*1000,2))
    return pos,f,coords,border,foot


def normal(unit):
    return unit/np.maximum(np.linalg.norm(unit,axis=-1,keepdims=True),.00000001)


def smooth(pos):
    # Die Scheibe erhält stetige Normalen aus einer örtlichen quadratischen
    # Fläche. Eine Leiste hinter dem Glas wirft keine harte Kante im Reflex.
    normals=[]
    for p in pos:
        delta=pos-p
        mask=np.sum(delta[:,:2]**2,axis=1)<.063**2
        a,b,d=delta[mask].T/.027
        weights=np.exp(-(a*a+b*b)*.782)
        m=np.stack([a*0+1,a,b,a*a,b*b,a*b],axis=-1)
        data=m.T*weights
        fit=np.linalg.solve(data@m+np.diag([.0,.068,.068,.14,.14,.14]),data@d)
        normals.append([-fit[1],-fit[2],1.])
    return projection(normal(np.asarray(normals)))


def twin(p):
    item=p.reshape(-1,3,14)
    other=item[:,::-1,:].copy()
    other[:,:,[0,3]]*=-1.
    return np.concatenate([item,other]).reshape(-1,14)


def build(parts,glass,index):
    source=np.concatenate(parts).reshape(-1,3,14)
    covers=np.concatenate(glass).reshape(-1,3,14)
    model=index%5
    u,h,d,samples=target(source,covers,model)
    pos,faces,uv,loop,foot=skin(u,h,d,samples,model)
    v=projection(pos)
    shade=smooth(pos)
    out=np.empty((len(pos),14),dtype='<f4')
    out[:,:3]=v
    out[:,3:6]=shade
    out[:,6:9]=[.69,.784,.872]
    # Tatsächliche Entfernung von der Dichtung, unabhängig vom Raster.
    a=pos[loop,:2]
    b=np.roll(a,-1,axis=0)-a
    at=pos[:,None,:2]-a
    t=np.clip(np.sum(at*b,axis=2)/np.maximum(.00000001,(b*b).sum(1)),0.,1.)
    distance=np.min(np.linalg.norm(at-t[:,:,None]*b,axis=2),axis=1)
    out[:,9]=np.clip(distance/.064,.0,1.)
    out[:,10:12]=uv
    out[:,12:]=[32.,-4.]
    glass.append(twin(out[faces]))
    # Schmale, nach innen verlängerte Dichtlippe zwischen Rand und Gehäuse.
    outer=v[loop]
    inner=projection(foot)
    lower=inner+np.array([.0,.0,.0046])
    strip=np.stack((outer,inner,lower),1)
    rib=strip.reshape(-1,3)
    ids=np.arange(len(rib)).reshape(-1,3)
    triangles=[]
    for i in [0,1]:
        a=ids[:,i]
        b=np.roll(a,-1)
        triangles.extend((np.column_stack([a,a+1,b]),np.column_stack([b,a+1,b+1])))
    faces=np.vstack(triangles)
    tri=rib[faces]
    normals=normal(np.cross(tri[:,1]-tri[:,0],tri[:,2]-tri[:,0]))
    lip=np.ones((len(faces),3,14),dtype='<f4')
    lip[:,:,:3]=tri
    lip[:,:,3:6]=normals[:,None,:]
    lip[:,:,6:9]=[.061,.078,.099]
    lip[:,:,10:12]=.0
    lip[:,:,12:]=[9.,.73]
    parts.append(twin(lip))
