"""An die Lackhaut angeschlossene Frontscheiben und Innenverkleidungen."""
import numpy as np
from Tueren import topology,pieces,cells
from Radlauf import curve


def trim_mount(q,index):
    # Die obere Klemme des Gurts sitzt unter der Verkleidung der
    # B-Säule, gemeinsam mit dem Anfang des gewebten Bands.
    if index!=2:return
    for part in q:
        if part[0,12] not in (0,4):continue
        color=int(np.rint(part[0,6:9]*255.)@np.array([65536,256,1]))
        if color not in (0xb6c1ca,0x15161a):continue
        tri=part.reshape(-1,3,14)
        x,y,z=tri[:,:,:3].mean(axis=1).T
        use=(np.abs(x)>.572)&(np.abs(x)<.724)&(z>.285)&(z<.38)&(y>.722)&(y<1.17)
        if not use.any():continue
        t=curve((tri[use,:,1]-.808)/.257)
        tri[use,:,0]-=.047*t*np.sign(tri[use,:,0])
        tri[use,:,2]-=.054*t
        if color==0xb6c1ca:
            tri[use,:,12]=10
            tri[use,:,6:9]=np.array([51,55,62])/255.


def backing(q):
    # Nur die Schale des Displays umlackieren. Der Drehknopf, die
    # Zierleisten und der Bildschirm bleiben eigene Materialien.
    count=0
    for part in q:
        if part[0,12]!=4:continue
        tri=part.reshape(-1,3,14)
        for group in pieces(tri):
            p=tri[group,:,:3]
            a=p.min((0,1))
            b=p.max((0,1))
            if a[1]>.8 and b[1]-a[1]>.14 and .27<b[0]-a[0]<.319:
                tri[group,:,12]=10
                tri[group,:,6:9]=np.array([31,36,43])/255.
                count+=1
    assert count==1,count


def border(shell,parts,index):
    from mathutils.bvhtree import BVHTree
    from mathutils import Vector
    pane=next(q for q in parts if q[0,12]==12)
    trim=next(q for q in parts if q[0,12]==9)
    # Mittlere und feine Stufe behalten dieselbe umlaufende Dichtung.
    # Bei der Limousine umfasst sie auch die Innenseite der Scheibe.
    tri=trim.reshape(-1,3,14)
    outward=tri[:, :,3:6].mean(1)
    if index==2:tri=tri[(outward[:,1]>.056)&(outward[:,2]<.144)]
    points,ids,edges=topology(tri)
    tree=BVHTree.FromPolygons(points.tolist(),ids.tolist(),all_triangles=True)
    lo=points.min(0)-.048
    hi=points.max(0)+.048
    cache={}
    for q in shell:
        if q[0,12] not in (0,1,11):continue
        if q[0,12]==0 and max(q[0,6:9])>.102:continue
        area=(q[:,:3]>lo).all(1)&(q[:,:3]<hi).all(1)
        for v in q[area,:3]:
            key=tuple(v)
            if key in cache:continue
            cache[key]=v.copy()
            p,n,face,distance=tree.find_nearest(Vector(v),.047)
            if p is None:continue
            # Eine geglättete Flächennormale am Übergang statt einzelner
            # Dreiecksnormalen. Der Scheibensitz läuft in vier cm aus.
            side=curve((abs(v[0])-.346)/.321)
            direction=np.array([.793*side*np.sign(v[0]),.853-.352*side,-.539+.267*side])
            direction/=np.linalg.norm(direction)
            signed=(v-np.asarray(p))@direction
            ratio=curve((.047-distance)/.026)
            recess=max(.0,min(.011,signed+.0044)) if distance<.021 else .0057
            cache[key]=v-direction*ratio*recess
        if area.any():q[area,:3]=np.array([cache[tuple(v)] for v in q[area,:3]])
    print('FENSTERFALZ',index,len(cache))
    if index==2:return
    # Die anderen Rahmen sind ursprünglich nur eine Fläche. Die Lippe
    # rundet die sichtbare Außenkante ab und läuft unter die Lackhaut.
    loop=np.asarray([edge for edge,group in edges.items() if len(group)==1])
    glass=np.unique(np.rint(pane[:,:3]*1e5).astype('i'),axis=0)*.00001
    inner=np.min(np.linalg.norm(points[:,None,:]-glass[None,:,:],axis=2),axis=1)<.00015
    outer=loop[~inner[loop].any(axis=1)]
    assert len(outer)>.5*len(inner)-2,len(outer)
    inside=points[inner]
    norm=np.zeros_like(points)
    np.add.at(norm,ids.reshape(-1),tri[:,:,3:6].reshape(-1,3))
    norm/=np.maximum(1.e-9,np.linalg.norm(norm,axis=1)[:,None])
    distance=points[:,None,:]-inside[None,:,:]
    edge=distance[np.arange(len(points)),np.linalg.norm(distance,axis=2).argmin(1)]
    edge-=norm*np.sum(edge*norm,axis=1)[:,None]
    edge/=np.maximum(1.e-9,np.linalg.norm(edge,axis=1)[:,None])
    sections=[]
    prev=points
    for u,v in [(.0014,.0007),(.0022,.002),(.0021,.0147)]:
        row=points+edge*u-norm*v
        p,q=prev[outer[:,0]],prev[outer[:,1]]
        a,b=row[outer[:,0]],row[outer[:,1]]
        direction=(edge[outer[:,0]]+edge[outer[:,1]])*.5+norm[outer[:,0]]*(.43 if v<.01 else .0)
        cells(sections,np.stack([p,q,a],axis=1),0,0x191c20,.85,direction)
        cells(sections,np.stack([q,b,a],axis=1),0,0x191c20,.85,direction)
        prev=row
    shell.extend(s.reshape(-1,14) for s in sections)
