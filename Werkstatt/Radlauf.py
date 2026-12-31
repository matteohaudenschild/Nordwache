"""An die eingeschlagenen Räder angepasste Radhausschalen (Meter)."""
import numpy as np


def curve(t):
    x=np.clip(t,0.,1.)
    return (3.-2.*x)*x*x


def outer(parts,centers,index):
    # Die gekürzten Ausgangsmodelle haben im Unterboden nur gerade
    # Radschächte. Der innere Steg muss die überstrichene Breite bei
    # Ackermann-Lenkung freilassen. Die Außenflanke bleibt an ihrem Ort.
    fixed=[.640,.609,.609,.602,.649][index]
    for name in ('FR','RR'):
        front=name=='FR'
        x,y,z=centers[name]
        gap=[.071,.072,.062,.092,.096][index]
        skin=[.360,.363,.350,.381,.405][index]
        rise=max(0.,gap+y-skin)
        depth=x-[.327,.323,.334,.325,.295][index]
        for q in parts:
            if len(q)==0:continue
            if int(q[0,12]) not in (1,11):
                color=int(np.rint(q[0,6:9]*255.)@np.array([65536,256,1]))
                if color not in (0x202327,0x080a0c):continue
            u=np.abs(q[:,0])
            dz=q[:,2]-z
            dy=q[:,1]-y
            radius=np.hypot(dy,dz)
            use=(u>.115)&(radius<.541)
            if not np.any(use):continue
            a=u[use]
            r=radius[use]
            k=curve((.541-r)/.115)
            # Der Scheitel hebt sich unter Last. Lippenwinkel und
            # Blechfuge gehen mit. An der Basis genügt wenig Zugabe.
            if rise>.00001:
                smooth=curve((a-.287)/.177)*curve((.53-r)/.103)
                ramp=curve((dy[use]+.023)/.303)
                to=rise*smooth*(.272+.728*ramp)
                q[use,1]+=to*dy[use]/np.maximum(.001,r)
                q[use,2]+=to*dz[use]/np.maximum(.001,r)
            # Unter voller Ausfederung läuft die Schulter näher an die
            # untere Schwellerkante. Hier den Bogen in Längsrichtung
            # aufweiten, ohne die Kontur an der Tür zu verschieben.
            lip=([.012,.015,.015,.008,.003] if front else [.006,.007,.008,.004,.0])[index]
            edge=curve((.451-r)/.074)*curve((.412-q[use,1])/.166)
            edge*=curve((a-.238)/.184)*curve((np.abs(dz[use])-.164)/.129)
            q[use,2]+=np.sign(dz[use])*edge*lip
            if front:
                # Querschnitte innen streng monoton abbilden, damit sich
                # auch die Unterseite zwischen den Achsen nicht umstülpt.
                inner=np.maximum(.0,a-.115)/(fixed-.115)
                outer=curve((x+.056-a)/(x+.056-fixed))
                shape=np.where(a<fixed,inner,outer)
                q[use,0]-=np.sign(q[use,0])*(fixed-depth)*shape*k


def trim(data,region,sign):
    # Gegen die vier senkrechten Wände und den Deckel schneiden.
    # An jeder Ebene nur die verbleibende Fläche weiter zerlegen.
    x,y,a,b=region
    result=[]
    for tri in data:
        points=list(tri)
        for ax,s,border in ((0,sign,x),(1,-1,-y),(2,1,a),(2,-1,-b)):
            keep=[]
            out=[]
            for p,q in zip(points,points[1:]+points[:1]):
                d=p[ax]*s-border
                e=q[ax]*s-border
                (keep if d>0. else out).append(p)
                if (d>0.)!=(e>0.):
                    t=p+(q-p)*(d/(d-e))
                    keep.append(t)
                    out.append(t)
            for i in range(2,len(out)):result.append([out[0],out[i-1],out[i]])
            points=keep
            if len(points)<3:break
    return np.asarray(result,dtype='<f4').reshape(-1,3,14)


def lining(dst,region,side,floor,wall,front):
    # Radhaus von innen. Die sechs mm starke Lippe und der weiche Bogen
    # liegen über der Verkleidung und führen bis unter die Fußmatte.
    from Tueren import cells
    x,y,a,b=region
    top=y+.003
    start=x-.002
    def connect(p,q):
        r,t=p[:-1],p[1:]
        u,v=q[:-1],q[1:]
        strip=np.stack([r,t,u,u,t,v],axis=1).reshape(-1,3,3)
        visible=(strip.mean(axis=1)-np.array([(wall+x)*.5*side,floor,(a+b)*.5]))
        cells(dst,strip,26,0x222832,.791,visible)
    # Gerundeter Absatz statt eines frei durch die Haube laufenden Quaders.
    rows=[]
    for offset,height in [(0.,floor-.012),(0.,floor+.017),(.008,floor+.041),
            (.013,top-.073),(.017,top-.037),(.029,top-.019),
            (.049,top-.006),(.077,top),(.106,top)]:
        bend=.027 if front else .049
        if height<floor-.001:bend=.006
        coords=[[wall,a],[start+offset+bend,a],[start+offset+.006,a+bend*.325],
                [start+offset,a+bend],[start+offset,b-bend],
                [start+offset+.006,b-bend*.325],[start+offset+bend,b],[wall,b]]
        ring=np.array([[p*side,height,w] for p,w in coords])
        if rows:connect(rows[-1],ring)
        rows.append(ring)
    ring=rows[-1]
    center=ring.mean(axis=0)
    cap=np.stack([ring,np.roll(ring,-1,axis=0),np.broadcast_to(center,ring.shape)],axis=1)
    cells(dst,cap,26,0x282e37,.832,[0.,1.,0.])


def inset(parts,centers,index):
    from Tueren import SHAPES
    # Der Boden der ursprünglichen, vereinfachten Innenwanne war ein
    # Rechteck von der Spritzwand bis zur Heckklappe, auch durch die Räder.
    u=np.concatenate(parts).reshape(-1,3,14)
    if index==2:
        # Der Motorblock der Limousine besteht aus zwei langen Gehäusen
        # über dem Unterboden. Beide reichen in den Lenkeinschlag hinein.
        plastic=np.rint(u[:,0,6:9]*255.).astype('i')@np.array([65536,256,1])
        block=(plastic==0x202327)&(np.ptp(u[:,:,2],axis=1)>.816)&(u[:,:,2].min(1)<-1.865)
        cut=u[block]
        for sign in (-1,1):
            cut=trim(cut,(.389,.712,-1.784,-.882),sign)
        u=np.concatenate([u[~block],cut])
    rgb=np.rint(u[:,0,6:9]*255.).astype('i')@np.array([65536,256,1])
    typ=np.rint(u[:,0,12])
    dst=[]
    wall,_,_,_,_,_,floor=SHAPES[index]
    front=index==4
    x,y,z=centers["FR" if front else "RR"]
    if front:region=(.514,.768,-1.879,-1.175)
    else:region=(x-.191,2.*y+.116,z-.449,z+.448)
    take=(typ==0)&(rgb==0x22252b)
    if front:
        take|=((typ==26)&np.isin(rgb,[0x272d32,0x484d52]))|((typ==31)&(rgb==0x343a42))
    selected=u[take]
    for sign in (-1,1):
        selected=trim(selected,region,sign)
        lining(dst,region,sign,floor,wall,front)
    out=[u[~take],selected]
    parts[:]=[a.reshape(-1,14) for a in out+dst if len(a)]
