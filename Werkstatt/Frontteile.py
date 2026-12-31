"""Kennzeichenträger, Schrauben und Kühlerlamellen in Fahrzeugkoordinaten."""
import math
import numpy as np

# Schildmitte und Neigung der Zugrichtung zur Senkrechten. Die Form der
# Halter richtet sich nach der Stoßstange bzw. der schrägen Heckklappe.
PLATES=[
    ((.476,-2.066,.0),(.779,2.035,-.171)),
    ((.454,-2.183,.0),(.734,2.166,-.152)),
    ((.446,-2.154,.0),(.605,2.178,.0)),
    ((.533,-2.166,.0),(.824,2.154,-.148)),
    ((.526,-2.299,-.046),(.679,2.274,-.091)),
    ((.48,-2.066,.0),(.792,2.033,-.171))]
WHITE=0xffffff
HOLDER=0x202529
LIP=0x373f44
RAIL=0x13181c
ZINC=0xc4c9cf
STEEL=0x737b81


def unit(x):
    return x/np.maximum(np.linalg.norm(x,axis=-1,keepdims=True),.0000001)


def pack(pos,index,color,code,normal=None,uv=None,kind=20,ao=1.):
    idx=np.asarray(index,dtype=np.int32).reshape(-1,3)
    fac=np.asarray(pos,dtype=float)[idx]
    face=np.cross(fac[:,1]-fac[:,0],fac[:,2]-fac[:,0])
    mask=np.linalg.norm(face,axis=1)>1.e-10
    q=np.empty((len(fac),3,14),dtype='<f4')
    q[:,:,:3]=fac
    q[:,:,3:6]=unit(face)[:,None,:] if normal is None else normal[idx]
    q[:,:,6:9]=np.array([color>>16,(color>>8)&255,color&255])/255.
    q[:,:,9]=code
    q[:,:,10:12]=.0 if uv is None else uv[idx]
    q[:,:,12:]=[kind,ao]
    return q[mask].reshape(-1,14)


def surround(w,h,r,count,divisions):
    # Die Ecken der schwarzen Dichtung und des Metalls haben die
    # gleiche Zahl von Punkten. Dadurch bleibt die Falz geschlossen.
    v=[]
    for i in range(4):
        a=np.linspace(i*math.pi*.5,(i+1)*math.pi*.5,count+1)
        x=(w*.5-r)*(1 if i in (0,3) else -1)
        y=(h*.5-r)*(1 if i<2 else -1)
        v.extend(np.column_stack([x+r*np.cos(a),y+r*np.sin(a)]))
        if i%2==0:
            v.extend([[x*f,y+np.sign(y)*r] for f in np.linspace(1.,-1.,divisions+1)[1:-1]])
        elif divisions>4:
            v.extend([[x+np.sign(x)*r,y*f] for f in [.5,.0,-.5]])
    return np.asarray(v)


def band(a,b,color,code,ao=1.):
    x=np.arange(len(a))
    y=np.roll(x,-1)
    n=len(x)
    f=np.vstack([np.column_stack([x,y,x+n]),np.column_stack([x+n,y,y+n])])
    return pack(np.vstack([a,b]),f,color,code,ao=ao)


def cap(ring,color,code,back=False):
    x=np.arange(len(ring))
    f=np.column_stack([x,np.roll(x,-1),np.full(len(x),len(x))])
    if back:f=f[:,::-1]
    return pack(np.vstack([ring,ring.mean(0)]),f,color,code)


def plate_text(hi):
    # Das Schild biegt sich bei einem Stoß einschließlich der Prägung.
    # An den äußeren Kanten sitzen die Stützstellen der Kunststofffassung.
    w=.520;h=.112;r=.0064
    left=np.cos(np.linspace(math.pi,math.pi*.5,5 if hi else 3))*r+r-w*.5
    inner=np.linspace(left[-1],-left[-1],17 if hi else 5)[1:-1]
    x=np.hstack([left,inner,-left[::-1]])
    v=np.linspace(-1.,1.,5 if hi else 2)
    height=np.sqrt(np.maximum(.0,r*r-np.maximum(.0,np.abs(x)-w*.5+r)**2))+h*.5-r
    y=height[:,None]*v
    p=np.stack([np.broadcast_to(x[:,None],y.shape),y,np.zeros_like(y)],axis=2).reshape(-1,3)
    s=len(v)
    a=np.arange(len(p)).reshape(-1,s)[:-1,:-1].ravel()
    f=np.vstack([np.column_stack([a,a+s,a+1]),np.column_stack([a+s,a+s+1,a+1])])
    uv=p[:,:2]/[w,-h]+.5
    return pack(p,f,WHITE,1.,uv=uv,kind=13)


def screw(x):
    # Torxähnlicher Antrieb mit sechs Nuten und versenkter schwarzer Kappe.
    a=np.arange(24)*(math.pi/12.)
    v=np.column_stack([np.cos(a),np.sin(a),np.zeros_like(a)])
    def ring(r,z):return v*np.broadcast_to(r,(len(a),))[:,None]+[x,.0,z]
    r=np.array([.00273,.00209,.00183,.00209]*6)
    p=[ring(.0065,-.0012),ring(.0065,.0009),ring(.0059,.0015),
       ring(.0048,.0016),ring(.0041,.00275),ring(r,.00291),ring(.81*r,.00167)]
    out=[]
    for i,(col,code) in enumerate([(RAIL,.08),(HOLDER,.24),(STEEL,.64),(ZINC,.88),(STEEL,.74),(RAIL,.13)]):
        out.append(band(p[i],p[i+1],col,code))
    out.append(cap(p[-1],RAIL,.09))
    return out


def mounting(model,back,level,reach=None):
    y,z,slope=PLATES[model][int(back)]
    s=np.sign(z)
    high=level==0
    count,steps=(4,14) if high else (2,3)
    def ring(w,h,r,depth,shift=.0):
        border=surround(w,h,r,count,steps)
        border[:,1]+=shift
        return np.column_stack([border,np.full(len(border),depth)])
    anchor=-.039 if not back else -.042
    if back and model==2:anchor=-.046
    edge=[ring(.521,.117,.009,anchor,-.002),ring(.524,.121,.011,-.011,-.002),
          ring(.536,.132,.013,-.0095,-.004),ring(.536,.132,.013,-.0039,-.004),
          ring(.533,.129,.0115,-.0017,-.004),ring(.527,.118,.0085,-.00068),
          ring(.524,.115,.007,-.00143),ring(.523,.114,.007,-.00384),
          ring(.519,.111,.0059,-.00384),ring(.5198,.1118,.0063,-.0011),
          ring(.520,.112,.0064,.0)]
    colors=[(RAIL,.078,.54),(HOLDER,.194,.86),(HOLDER,.177,.97),(LIP,.206,1.),
            (HOLDER,.156,1.),(LIP,.24,1.),(RAIL,.097,.94),(RAIL,.07,.82),
            (STEEL,.514,.91),(ZINC,.832,1.)]
    p=[plate_text(high)]
    ids=range(len(edge)) if high else (0,3,4,6,9,10)
    for a,b in zip(ids,ids[1:]):
        p.append(band(edge[a],edge[b],*colors[a]))
    if high:
        p+=screw(-.1924)+screw(.2351)
    pts=np.concatenate(p)
    # Drehung um die Querachse richtet Metall und Träger gemeinsam aus.
    front=unit(np.array([.0,-slope,s]))
    tangent=np.array([s,.0,.0])
    up=np.cross(front,tangent)
    axes=np.stack([tangent,up,front])
    pts[:,:3]=pts[:,:3]@axes+[0.,y,z]
    pts[:,3:6]=pts[:,3:6]@axes
    if reach is not None:
        corners=np.flatnonzero((pts[:,12]==20)&(pts[:,9]<.081))
        old=pts[corners,:3]
        mask=np.abs((old-[0.,y,z])@front-anchor)<.00015
        trim=corners[mask]
        xy=pts[trim,:2]
        unique,ids=np.unique(xy,axis=0,return_inverse=True)
        for j,(px,py) in enumerate(unique):
            depth=reach(px,py)
            if depth>1.653:pts[trim[ids.ravel()==j],2]=s*(depth-.0061)
    return pts

# Mitte, halbe Spannweite, Dicke und Verchromung. Bei den Querlamellen
# wird die vierte Stelle in die Werkstoffkennung übernommen.
STYLE=[
    [(.606,.329,.0092,.41),(.637,.339,.007,.32),(.664,.343,.009,.79),
     (.692,.347,.007,.32),(.721,.339,.009,.68)],
    [(.565,.343,.009,.37),(.604,.355,.012,.68),(.644,.36,.01,.63),(.684,.361,.008,.41)],
    [(.679,.291,.007,.69),(.696,.291,.007,.79)],
    [(.63,.353,.011,.41),(.671,.356,.012,.722),(.761,.368,.012,.804),(.802,.368,.009,.392)],
    [(.636,.475,.013,.26),(.686,.468,.016,.42),(.755,.453,.018,.621),(.827,.422,.018,.493),
     (.367,.445,.012,.26),(.402,.444,.012,.26),(.442,.426,.012,.28)],
    [(.601,.321,.008,.51),(.629,.339,.008,.65),(.656,.344,.009,.844),
     (.683,.345,.008,.649),(.710,.343,.008,.511)]]


def vane(reach,a,b,thick,alloy,high,depth=.014):
    # Die Oberkante hat eine polierte Fase. Die Rückkante verschwindet
    # im ursprünglichen Raster. Die Front folgt seiner Krümmung.
    ax=np.asarray(a)
    direction=np.array(b)-ax
    cross=np.array([-direction[1],direction[0]])/np.linalg.norm(direction)
    n=21 if high and np.linalg.norm(direction)>.4 else 9 if high else 6
    zone=np.linspace(0.,1.,n)
    spine=ax+zone[:,None]*direction
    layer=np.array([reach(*p) for p in spine])
    if layer.min()<1.698:raise ValueError(('Lamelle',a,b,layer.min()))
    offset=np.r_[layer[0],layer,layer[-1]]
    blend=.18*(offset[2:]+offset[:-2])+.64*layer
    z=blend+depth
    seat=layer-.0068
    color=0x9ca9b0 if alloy>.59 else 0x3e474e if alloy>.38 else 0x21292d
    profile=[(-.47,-1.),(-.50,.65),(-.39,.864),(-.204,.988),(.183,1.),(.402,.887),(.50,.623),(.46,-1.)] if high else [
         (-.49,-1.),(-.454,.891),(.363,1.),(.494,-1.)]
    section=[]
    for lift,relief in profile:
        width=thick*(1.-.093*(2.*zone-1.)**4)
        section.append(np.column_stack([spine+cross*lift*width[:,None],-seat if relief<0 else -z+depth*(1.-relief)]))
    profile=np.stack(section,axis=1)
    m=profile.shape[1]
    ids=np.arange(n*m).reshape(n,m)
    k=ids[:-1,:-1].ravel()
    f=np.vstack([np.column_stack([k,k+1,k+m]),np.column_stack([k+1,k+m+1,k+m])])
    t=profile.reshape(-1,3)
    v=pack(t,f,color,alloy)
    # Fasen gehen stetig in die Stirnfläche über.
    if high:
        tangents=np.gradient(profile,axis=1)
        normals=unit(np.cross(tangents,np.gradient(profile,axis=0)))
        v=pack(t,f,color,alloy,normals.reshape(-1,3))
    return [v,cap(profile[0],color,alloy,True),cap(profile[-1],color,alloy)]


def medallion(model,level,back,reach):
    s=1 if back else -1
    x=-.412 if model==4 and back else .0
    y=([.951,.875,.751,.942,.838,.955] if back else [.655,.618,.682,.709,.767,.651])[model]
    top=[2.064,2.175,2.154,2.161,2.253,2.061][model]
    z=reach(x,y)
    outer=max(z if back else top,z)+.006
    # Der Sockel reicht durch die Waben bis in die Karosserie.
    r=.039 if back else .046
    n=48 if level==0 else 20
    a=np.linspace(0.,math.tau,n,endpoint=False)
    u=np.column_stack([s*np.cos(a),np.sin(a),np.zeros_like(a)])
    def ring(d,w):return u*(r+w)+[x,y,s*d]
    stages=[ring(z-.007,.0037),ring(outer-.004,.0037),ring(outer-.00161,.00331),
            ring(outer+.00005,.0015),ring(outer-.0003,-.0012)]
    out=[]
    for i,code in enumerate([.162,.396,.808,.622]):
        out.append(band(stages[i],stages[i+1],STEEL if i>0 else HOLDER,code))
    return out


def build(parts,model,level,surface):
    high=level==0
    t=np.concatenate(parts).reshape(-1,3,14)
    tag=t[:,0,12]
    # Emblem und Parksensoren liegen weiter vorn als das Gitter.
    original=t[~np.isin(tag,[13,14,16,17])].reshape(-1,14)
    out=[]
    for back in (False,True):
        sign=1 if back else -1
        reach=surface([original],2,sign,1.595)
        out.append(mounting(model,back,level,reach))
        out+=medallion(model,level,back,reach)
        if back:continue
        for height,width,thick,alloy in STYLE[model]:
            depth=.0091 if model==2 else .0139 if height>.53 else .011
            out+=vane(reach,(-width,height),(width,height),thick,alloy,high,depth)
        if high:
            low,top=[(.598,.73),(.556,.696),(.669,.708),(.612,.835),(.624,.844),(.598,.73)][model]
            for j in [-1,1]:
                for d in ([.082,.159,.229,.291] if model==3 else [.111,.263] if model!=2 else [.156]):
                    bias=.013 if model==3 else .004
                    out+=vane(reach,(d*j,low),((d+bias)*j,top),.0133 if model==3 else .0086,
                               .415 if model==3 else .196,True,.011 if model==3 else .0067)
    print("ANBAUTEILE",model,level,sum(map(len,out))//3)
    parts.extend(out)
    return np.concatenate(out)
