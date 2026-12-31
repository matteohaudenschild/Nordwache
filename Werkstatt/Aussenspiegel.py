"""Außenspiegel in Fahrzeugkoordinaten, jeweils mit eigenem Klappgelenk."""
from math import tau
import numpy as np


# Gelenk X und Z, Türansatz X und Y, Glasmitte X und Y, Halbbreite und
# halbe Höhe. Der Drehpunkt wird zusammen mit der Geometrie ausgeliefert.
MODELS=[
    (.882,-.492,.843,.949,.957,1.083,.105,.064),
    (.862,-.444,.828,.909,.943,1.044,.103,.063),
    (.862,-.659,.828,.883,.946,1.023,.102,.056),
    (.878,-.481,.831,.988,.961,1.127,.106,.066),
    (1.013,-1.384,.939,1.119,1.124,1.363,.086,.165),
]


def unit(v):
    return v/np.maximum(np.linalg.norm(v,axis=-1,keepdims=True),1.e-10)


def faces(positions,normals,tag,color,reverse,shade):
    """Verbinde benachbarte Ringe. UV bleibt für den Gelenkpunkt frei."""
    shape=positions.shape
    count,steps=shape[:2]
    grid=np.arange(count*steps).reshape(count,steps)
    link=np.roll(grid,-1,axis=1)
    a,b,c,d=grid[:-1],link[:-1],grid[1:],link[1:]
    f=np.stack([a,b,c,c,b,d],axis=2).reshape(-1,3)
    if reverse:f=f[:,::-1]
    result=np.zeros((len(f),3,14),dtype='<f4')
    result[:,:,:3]=positions.reshape(-1,3)[f]
    result[:,:,3:6]=normals.reshape(-1,3)[f]
    result[:,:,6:9]=np.array([color>>16,(color>>8)&255,color&255])/255.
    result[:,:,9]=1.
    result[:,:,12]=tag
    result[:,:,13]=shade
    return result


def tube(centres,widths,radii,a,b,tag,rgb,segments,shade):
    # Die Querachsen legen die Form der abgedichteten Auflage fest.
    angle=np.linspace(.0,tau,segments,endpoint=False)
    p=np.asarray(centres)[:,None,:]+np.outer(widths,np.cos(angle))[:,:,None]*a
    p+=np.outer(radii,np.sin(angle))[:,:,None]*b
    reverse=np.cross(a,b)@(p[-1]-p[0]).mean(0)<0.
    n=unit(np.cross(np.roll(p,-1,axis=1)-np.roll(p,1,axis=1),np.gradient(p,axis=0)))
    return faces(p,-n if reverse else n,tag,rgb,reverse,shade)


def split(tri,normal,height):
    # Die Trennlinie soll auch bei schrägen Dreiecken auf der Fuge
    # laufen. Beide Seiten bekommen exakt dieselben Schnittpunkte.
    sd=tri[:,:,:3]@normal-height
    positive=sd.min(axis=1)>=0.
    negative=sd.max(axis=1)<=0.
    parts=[[],[]]
    for i in np.flatnonzero(~(positive|negative)):
        ring=[[],[]]
        for j in range(3):
            a=tri[i,j]
            b=tri[i,(j+1)%3]
            d=sd[i,j]
            e=sd[i,(j+1)%3]
            ring[int(d<.0)].append(a)
            if (d<.0)!=(e<.0):
                p=a+(b-a)*float(d/(d-e))
                p[3:6]=unit(p[3:6])
                for side in ring:side.append(p)
        for out,side in zip(parts,ring):
            for j in range(2,len(side)):out.append([side[0],side[j-1],side[j]])
    return tuple(np.concatenate([tri[mask],np.asarray(part,dtype='<f4').reshape(-1,3,14)])
                 for mask,part in zip([positive,negative],parts))


def stem(model,sign,coarse):
    joint,z,root,floor,cx,cy,w,h=MODELS[model]
    van=model==4
    neck=cy-h-.008
    steps=10 if coarse else 20
    # Breite Gummimanschette am Blech und verjüngter Träger.
    span=joint-root
    # Die seitliche Auflage schließt nach außen mit einem gewölbten
    # Deckel. Der Gelenkbolzen sitzt auf der höchsten Rippe.
    base=[[root-.022,floor,z-.015],[root+.010,floor,z-.015],
          [root+.023,floor+.003,z-.012],[root+.026,floor+.004,z-.012],
          [root+.028,floor+.004,z-.011],[root+.029,floor+.004,z-.011]]
    wy=[.031,.033,.031,.028,.021,.0]
    wz=[.075,.075,.069,.061,.041,.0]
    if van:wy=[v*1.1 for v in wy]
    base=np.array(base)
    base[:,0]*=sign
    shape=tube(base,wy,wz,[0.,1.,0.],[0.,0.,1.],22,0x191c21,steps,.76)
    # Der Steg geht vom Türansatz in einen runden Zapfen über.
    bridge=np.array([[sign*joint,neck-.024,z],
                     [sign*(root+.74*span),floor+.023,z-.005],
                     [sign*(root+.51*span),floor+.007,z-.010],
                     [sign*(root+.46*span),floor+.003,z-.011]])
    link=tube(bridge,[.024,.029,.026,.0],[.026,.047,.051,.0],
              [1.,0.,0.],[0.,0.,1.],22,0x282e36,steps,.84)
    rings=[(.0,-.041),(.014,-.04),(.028,-.033),(.031,-.017),(.03,-.01),(.024,-.009),
           (.022,-.007),(.023,-.004),(.03,-.003),(.031,.004),(.028,.021),(.018,.035),(.0,.038)]
    if van:rings=[(a*1.03,b) for a,b in rings]
    rr=np.array([p[0] for p in rings])
    centres=np.array([[sign*joint,neck+dy,z] for radius,dy in rings])
    foot=tube(centres,rr,rr,[1.,0.,0.],[0.,0.,1.],22,0x171b21,steps,.86)
    band=(foot[:,:,1].mean(1)>neck-.009)&(foot[:,:,1].mean(1)<neck-.003)
    foot[band,:,6:9]=np.array([68.,72.,76.])/255.
    return [shape,link,foot]


def side(model,sign,color,coarse,surface):
    x,z,root,floor,cx,cy,w,h=MODELS[model]
    van=model==4
    yaw=.157 if van else (.218 if model==2 else .189)
    angle=np.arange(20 if coarse else 44)*tau/(20 if coarse else 44)
    def sidewall(t):
        return np.sign(t)*np.abs(t)**(.42 if van else .649)
    u=sidewall(np.cos(angle))
    v=sidewall(np.sin(angle))
    # Die obere Kante steigt zur Außenseite. Die flachere Unterseite
    # bleibt auch ausfahrend oberhalb der Fensterbrüstung.
    tx=w*u*(1.+(.016 if van else .085)*v)
    ty=h*v+.008*u*(.19 if van else .78+.27*v)
    if not van:ty+=.0031*u*u
    origin=np.array([cx*sign,cy,z+.047])
    cross=np.array([np.cos(yaw)*sign,0.,np.sin(yaw)])
    up=np.array([0.,1.,0.])
    normal=np.array([-np.sin(yaw)*sign,0.,np.cos(yaw)])
    # Von der lackierten Stirn zur Blende am Glas. In der Mitte
    # liegt der gekrümmte Trennfalz der beiden Kunststoffhälften.
    profile=[(.0,-.116),(.248,-.114),(.513,-.106),(.72,-.092),(.854,-.077),
             (.927,-.063),(.977,-.045),(1.,-.029),(1.,-.022),
             (.991,-.018),(.987,-.016),(.991,-.014),(.994,-.01),
             (.987,-.004),(.974,-.001),(.944,.001),(.922,.001),(.909,-.002),(.891,-.011)]
    if coarse:profile=[profile[j] for j in [0,2,4,6,8,11,13,16,18]]
    rings=[]
    for r,depth in profile:
        d=depth*(.98 if van else 1.)
        p=origin+d*normal
        p=p+r*tx[:,None]*cross+r*ty[:,None]*up
        p-=np.maximum(.0,-d-.009)*up*(.032 if van else .064)
        rings.append(p)
    rings=np.array(rings)
    t=np.roll(rings,-1,axis=1)-np.roll(rings,1,axis=1)
    n=unit(np.cross(t,np.gradient(rings,axis=0)))*sign
    n[0]=-normal
    cover=faces(rings,n,22,0x15191e,sign<0,.951)
    if not van:
        end=next(i for i,(_,d) in enumerate(profile) if d>=-.022)*2*len(angle)
        plane=np.array([-.077*sign,1.,.0])
        paint,dark=split(cover[:end],plane,origin@plane-.023)
        paint[:,:,12]=1.
        paint[:,:,6:9]=np.array([color>>16,(color>>8)&255,color&255])/255.
        paint[:,:,13]=.995
        cover=np.concatenate([paint,dark,cover[end:]])
    # Verspiegeltes Glas, sehr leicht konvex. Der Radius bestimmt,
    # wie die Stadt vom Mittelpunkt zu den Rändern hin verzerrt wird.
    glass=[]
    normals=[]
    for radius in ([.914,.526,.0] if coarse else [.921,.908,.866,.724,.511,.27,.0]):
        band=radius*(tx[:,None]*cross+ty[:,None]*up)
        bow=1.58 if van else 1.195
        sag=np.sum(band**2,1)[:,None]/(2.*bow)
        glass.append(origin+band-normal*(.0046+sag))
        normals.append(unit(normal+band/bow))
    layers=[cover,faces(np.array(glass),np.array(normals),30,0xabb9c5,sign<0,.986)]
    # Transparente Kapsel des Spiegelblinkers mit schmaler dunkler
    # Einfassung. Das Glas folgt dem Wölbungsverlauf der Haube.
    cast=surface([cover.reshape(-1,14)],2,-1,.19)
    path=[]
    for f in np.linspace(-.605,.923,12 if coarse else 29):
        y=cy+(.004 if van else -.018)+.012*f+.0035*f*f
        high=(.0076 if van else .0057)*(.68+.32*min(1.,(f+.61)*6.,(.926-f)*8.5))
        x0=sign*(cx+w*f)
        line=[]
        for dy,extra in [(-1.36,.0006),(-1.,.0027),(.0,.0036),(1.,.0027),(1.36,.0006)]:
            y0=y+dy*high
            depth=cast(x0,y0)
            if depth>.19:line.append([x0,y0,-depth-extra])
        if len(line)==5:path.append(line)
    assert len(path)>(6 if coarse else 16)
    path=np.array(path)
    n=unit(np.cross(np.gradient(path,axis=0),np.gradient(path,axis=1)))*(-sign)
    led=faces(path,n,24,0xb7bbc1,sign<0,.96)
    # Der Rand ist hier offen. Nur innerhalb der fünf Spalten verbinden.
    col=(np.arange(len(led))//2)%5
    rim=(col==0)|(col==3)
    led[rim,:,12]=22.
    led[rim,:,6:9]=np.array([39,43,48])/255.
    layers.append(led[col!=4])
    if van:
        # Der untere Teil des Transporters ist ein eigenes Weitwinkelfeld.
        upper,rest=split(layers[1],np.array([0.,1.,0.]),cy-.064)
        seal,lower=split(rest,np.array([0.,1.,0.]),cy-.069)
        lower[:,:,3:6]=unit(lower[:,:,3:6]-up*.146)
        seal[:,:,6:9]=np.array([28.,31.,35.])/255.
        seal[:,:,12]=22.
        seal[:,:,13]=.812
        layers[1]=np.concatenate([upper,seal,lower])
        # Verbindung der Pinne mit den höheren Gehäusen.
        c=np.array([[sign*x,cy-h-.012,z],[sign*x,cy-h+.019,z],
                     [sign*(cx-.066),cy-h+.057,z],[sign*(cx-.045),cy-h+.096,z]])
        layers.append(tube(c,[.024,.033,.036,.027],[.026,.028,.029,.03],
            [1.,0.,0.],[0.,0.,1.],22,0x202327,10 if coarse else 18,.81))
    for part in layers:
        part[:,:,10]=x*sign
        part[:,:,11]=z
        part[:,:,13]+=8.
    return [*layers,*stem(model,sign,coarse)]


def build(index,lod,color,surface):
    parts=[]
    for sign in (-1,1):
        for tri in side(index,sign,color,lod>0,surface):
            if lod==0:tri[:,:,13]+=4.
            parts.append(tri.reshape(-1,14))
    print("SPIEGEL",index,lod,sum(len(p)//3 for p in parts))
    return parts
