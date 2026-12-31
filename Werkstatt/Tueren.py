"""Türkanten in der gemeinsamen Außenhaut entlang der gefalzten Bleche lösen."""
from collections import defaultdict
from heapq import heappop, heappush
import numpy as np
import Polster


# Wegpunkte in mm. Zwischen den Marken den wirklichen Blechkanten
# im Dreiecksnetz folgen. Die Spaltbreite der Quelle bleibt erhalten.
CONTOURS=[
    [(852,977,-719),(883,740,-732),(870,292,-716),(874,293,507),
     (854,993,507),(752,1017,507),(747,1015,24),(744,999,-259),(738,995,-464)],
    [(834,940,-636),(866,745,-648),(853,285,-635),(856,285,579),
     (836,965,579),(733,983,559),(732,974,8),(729,964,-260),(724,955,-465)],
    [],
    [(839,1014,-671),(876,757,-686),(862,428,-665),(862,428,493),
     (840,1044,493),(740,1067,470),(740,1040,-58),(736,1039,-258),(733,1035,-482)],
    [(963,1120,-1473),(964,846,-1283),(957,521,-1129),(955,503,-596),
     (962,1106,-596),(919,1953,-590),(865,1954,-920),(840,1952,-944),
     (859,1776,-1055),(920,1428,-1290)]
]


def topology(q):
    p, at, ids=np.unique(np.rint(q[:,:,:3].reshape(-1,3)*100000).astype(np.int32),
                         axis=0,return_index=True,return_inverse=True)
    p=q[:,:,:3].reshape(-1,3)[at].astype(float)
    ids=ids.reshape(-1,3)
    edges=defaultdict(list)
    for face, (a,b,c) in enumerate(ids.tolist()):
        for left,right in ((a,b),(b,c),(c,a)):
            if left!=right:edges[(min(left,right),max(left,right))].append(face)
    return p,ids,edges


def skin_group(q,index):
    p,ids,edge=topology(q)
    gap=q[:,0,9]<.001
    g=defaultdict(list)
    order=list(edge)
    ij=np.array(order)
    length=np.linalg.norm(p[ij[:,1]]-p[ij[:,0]],axis=1)
    for j,(a,b) in enumerate(order):
        weight=length[j]
        if any(gap[v] for v in edge[(a,b)]):weight*=.325
        g[a].append((b,weight))
        g[b].append((a,weight))

    # Linie zwischen zwei Kontrollpunkten. Knicke in der Kontur dürfen
    # abweichen, die nahe gelegene Fuge kostet weniger als freies Blech.
    def follow(start,end):
        u=p[start]
        d=p[end]-u
        scale=d@d
        if scale<1.e-12:return [start]
        offset=p-u
        delta=offset-np.clip((offset@d)/scale,0.,1.)[:,None]*d
        score=1.+np.sum(delta*delta,1)*1900.
        heap=[(.0,start)]
        cost={start:.0}
        prev={}
        while heap:
            value,a=heappop(heap)
            if value>cost[a]:continue
            if a==end:break
            for b,length in g[a]:
                candidate=value+length*(score[b]+score[a])
                if candidate<cost.get(b,1.e9):
                    cost[b]=candidate
                    prev[b]=a
                    heappush(heap,(candidate,b))
        path=[end]
        while path[-1]!=start:path.append(prev[path[-1]])
        return path[::-1]

    route=np.asarray(CONTOURS[index],float)*.001
    marks=[int(np.argmin(np.sum((p-m)**2,axis=1))) for m in route]
    ring=[]
    for start,end in zip(marks,marks[1:]+marks[:1]):
        ring.extend(follow(start,end)[:-1])
    # Liegt eine Marke um eine kurze Stichkante neben der Naht, bleibt
    # nur der geschlossene Hauptumlauf erhalten.
    while len(set(ring))!=len(ring):
        for j,c in enumerate(ring):
            if c in ring[:j]:
                i=ring.index(c)
                if (j-i)>.5*len(ring):ring=ring[i:j]
                else:ring=ring[:i]+ring[j:]
                break
    fence={tuple(sorted((a,b))) for a,b in zip(ring,ring[1:]+ring[:1])}
    candidates=q[:,:,:3].mean(1)
    probe=[.961,.725,-.823] if index==4 else [.883,.716,.11]
    seed=int(np.argmin(np.sum((candidates-probe)**2,axis=1)))
    track=[seed]
    seen={seed}
    faces=ids.tolist()
    for current in track:
        a,b,c=faces[current]
        for x,y in ((a,b),(b,c),(c,a)):
            pair=(min(x,y),max(x,y))
            if pair in fence:continue
            for j in edge[pair]:
                if j not in seen:
                    seen.add(j)
                    track.append(j)
    return track,p[ring]

# Vom Boden bis zum Fensterschacht. Innenbreite, Sicke, A- und B-Säule,
# Höhe der Schwelle, Höhe der Brüstung sowie Oberkante im Innenraum.
SHAPES=[
    (.740,.875,-.718,.507,.294,.995,.280),
    (.724,.856,-.636,.579,.286,.963,.27216),
    (.743,.847,-.812,.322,.322,.938,.2904),
    (.733,.862,-.670,.493,.430,1.043,.33984),
    (.888,.957,-1.472,-.592,.503,1.126,.52192),
]


def pieces(q):
    _,ids,edges=topology(q)
    roots=list(range(len(q)))
    def root(i):
        while i!=roots[i]:
            roots[i]=roots[roots[i]]
            i=roots[i]
        return i
    for groups in edges.values():
        for j in groups[1:]:
            a,b=root(groups[0]),root(j)
            if a!=b:roots[b]=a
    result=defaultdict(list)
    for i in range(len(q)):result[root(i)].append(i)
    return sorted(result.values(),key=lambda z:-len(z))



# Lage der Stirnwand, Bezugsfläche, Sollabstand zum Rad und Tiefe.
# Beim Blick durch geschlossene Fenster bleibt ein günstiges Fernmodell.
# Die aufwendige C++-Baugruppe wird erst im Türbereich eingeblendet.
DASH=[
    (-.688,-.030,-.310,.74),
    (-.642,-.028,-.306,.71),
    (-.701, .033,-.194,1.21),
    (-.671,-.060,-.342,.68),
    (-1.555,-1.092,-1.351,.418),
]


def dashboard(parts,index):
    wall,back,face,ratio=DASH[index]
    q=np.concatenate(parts).reshape(-1,3,14)
    cover=np.zeros(len(q),dtype=bool)
    console=np.zeros(len(q),dtype=bool)
    for ids in pieces(q):
        p=q[ids,:,:3]
        a=p.min((0,1))
        b=p.max((0,1))
        if a[0]<-.66 and b[0]>.66 and a[1]<.562 and (b[2]>.5 or index==4):
            # Spritzwand im Fußraum hinter die neue Baugruppe versetzen.
            z=q[ids,:,2]
            depth=Polster.PEDAL[index]-.218
            ramp=np.clip((q[ids,:,1]-Polster.MAT[index]-.066)/.304,0.,1.)
            well=depth+(wall-depth)*ramp
            q[ids,:,2]=np.where(z<a[2]+.004,well,z)
        elif index==4:
            if b[2]<-1.08:cover[ids]=True
        elif a[1]>.58 and b[2]<.052 and (b[0]-a[0]>.065 or abs(a[0])<.04):
            cover[ids]=True
        elif a[0]>-.143 and b[0]<.143 and b[2]>.275:
            console[ids]=True
    assert cover.any()
    q[cover,:,2]=face+(q[cover,:,2]-back)*ratio
    q[cover,:,5]/=ratio
    normal=q[cover,:,3:6]
    q[cover,:,3:6]=normal/np.maximum(np.linalg.norm(normal,axis=2,keepdims=True),1.e-9)
    q[cover|console,:,13]-=4.
    start=0
    for part in parts:
        part[:]=q.reshape(-1,14)[start:start+len(part)]
        start+=len(part)


def cells(dst,p,kind,paint,ao=.91,inside=None,move=False):
    """Erzeuge Dreiecke mit harter Kante. inside ist die sichtbare Normale."""
    p=np.asarray(p,dtype=float).reshape(-1,3,3)
    n=np.cross(p[:,1]-p[:,0],p[:,2]-p[:,0])
    length=np.linalg.norm(n,axis=1)
    n/=np.maximum(1.e-12,length)[:,None]
    if inside is not None:
        flip=np.sum(n*np.asarray(inside),axis=1)<0.
        p=p.copy()
        p[flip]=p[flip,::-1]
        n[flip]*=-1.
    take=length>1.e-9
    q=np.zeros((np.count_nonzero(take),3,14),dtype='<f4')
    q[:,:,:3]=p[take]
    q[:,:,3:6]=n[take,None,:]
    q[:,:,6:9]=np.array([paint>>16,(paint>>8)&255,paint&255])/255.
    q[:,:,9]=1.
    q[:,:,12]=kind
    q[:,:,13]=ao+(4. if move else 0.)
    dst.append(q)


def band(dst,a,b,kind,color,ao=.91,move=False,rim=True,inside=None):
    if rim:
        a=np.vstack([a,a[0]])
        b=np.vstack([b,b[0]])
    t=np.stack([a[:-1],b[:-1],a[1:],a[1:],b[:-1],b[1:]],axis=1)
    cells(dst,t.reshape(-1,3,3)[:,::-1],kind,color,ao,inside,move)


def case(dst,lo,hi,kind,color,move=False):
    unit=np.asarray([[0,0,0],[1,0,0],[1,1,0],[0,1,0],[0,0,1],[1,0,1],[1,1,1],[0,1,1]])
    v=lo+unit*(np.asarray(hi)-lo)
    quad=np.array([[0,1,2,3],[4,7,6,5],[0,4,5,1],[3,2,6,7],[0,3,7,4],[1,5,6,2]])
    tri=v[quad[:,[0,1,2,2,3,0]]].reshape(-1,3,3)
    cells(dst,tri,kind,color,.857,tri.mean(1)-v.mean(0),move)


# Auflage des umlaufenden Dichtprofils an A-Säule, Dach und B-Säule.
PILLAR=[
 [(710,956,-408),(709,1004,-337),(700,1054,-247),(689,1125,-186),
  (676,1193,-127),(665,1259,-65),(658,1297,-24),(653,1320,11),
  (652,1330,87),(651,1341,185),(651,1348,300),(650,1349,412),
  (651,1346,447),(653,1338,462),(656,1318,471),(689,1162,472),
  (716,1041,470),(715,940,470)],
 [(687,921,-375),(688,973,-306),(690,1000,-211),(677,1074,-139),
  (663,1150,-72),(648,1224,-6),(642,1264,34),(634,1290,79),
  (635,1306,154),(635,1318,254),(634,1321,377),(635,1322,488),
  (635,1320,530),(638,1311,549),(647,1271,559),(679,1129,559),
  (699,1006,554),(700,906,555)],
 [(672,886,-588),(643,938,-561),(619,1015,-393),(596,1115,-210),
  (584,1173,-132),(579,1226,-41),(574,1270,53),(570,1301,152),
  (565,1321,222),(564,1321,247),(566,1308,263),(610,1161,267),
  (679,974,257),(680,901,258)],
 [(695,996,-381),(698,1041,-331),(699,1072,-233),(681,1166,-169),
  (669,1258,-103),(657,1344,-38),(653,1385,1),(645,1420,42),
  (645,1434,119),(644,1448,236),(645,1450,343),(646,1450,418),
  (647,1449,448),(649,1436,462),(654,1402,468),(682,1229,472),
  (708,1077,469),(707,988,469)],
 [(907,1060,-1418),(916,1178,-1364),(900,1278,-1314),(881,1369,-1255),
  (866,1461,-1197),(856,1552,-1138),(852,1644,-1082),(852,1735,-1023),
  (853,1795,-986),(855,1817,-958),(866,1829,-895),(876,1829,-835),
  (883,1829,-765),(892,1830,-698),(895,1825,-668),(899,1810,-653),
  (914,1451,-660),(919,1187,-671),(916,1057,-671)]
]


def channel(dst,index):
    # Der breitere innere Holm wird nach innen mit Stoff verkleidet.
    # Zum Fenster hin schließen zwei schmale, runde Gummilippen ab.
    arch=np.asarray(PILLAR[index],float)*.001
    tangent=np.gradient(arch,axis=0)
    out=np.column_stack([np.zeros(len(arch)),tangent[:,2],-tangent[:,1]])
    out/=np.linalg.norm(out,axis=-1)[:,None]
    section=[(-.036,.022),(-.029,.005),(-.016,-.002),(-.006,-.003),
             (.003,-.009),(.008,-.007),(.013,-.003),(.013,.009),(.004,.016),(-.006,.021),(-.031,.027)]
    colors=[0x495056,0x353b41,0x1b2024,0x15181c,0x2d3237,0x242931,
            0x141619,0x212329,0x282d31,0x30363c,0x474e54]
    rails=[arch+out*h+[x,0.,0.] for x,h in section]
    for j,(a,b) in enumerate(zip(rails,rails[1:]+rails[:1])):
        # Auf der rechten Seite erzeugen die aufsteigenden
        # Profilpunkte die nach außen gerichtete Vorderseite.
        band(dst,b,a,0,colors[j],.872,False,False)
    wall,outer,front,rear,sill,top,floor=SHAPES[index]
    reach=[-.551,-.343,-.553,-.376,-1.379][index]
    # Fußraum hinter dem Radkasten, bis an die Stirnwand geführt.
    floor=max(floor,.786) if index==4 else floor
    case(dst,[wall-.104,floor-.011,front-.022],[wall+.034,top-.084,reach],0,0x161b20)
    case(dst,[wall-.029,floor-.011,front-.011],[wall+.034,top-.063,reach+.026],0,0x292f33)
    case(dst,[wall-.022,sill+.022,rear-.025],[outer-.019,top+.001,rear+.049],0,0x202428)


def liner(index,ring):
    wall,outer,front,rear,sill,top,floor=SHAPES[index]
    dst=[]
    channel(dst,index)
    # Schacht unten zur Türverkleidung hin falzen. Am Transporter
    # läuft die obere Hälfte des Ausschnitts um das gesamte Fenster.
    if index==4:
        ring=ring[:int(np.argmin(np.sum((ring-[.962,1.111,-.591])**2,1)))+1]
    if index==2:
        ring=np.array([[.834,.924,-.806],[.854,.845,-.805],[.870,.735,-.811],
            [.855,.583,-.813],[.848,.325,-.803],[.851,.322,.313],
            [.856,.585,.321],[.872,.83,.323],[.834,.951,.322]])
    # Hohlraum mit Kunststoffverkleidung. Die vorhandenen Polster,
    # Armlehnen, Lautsprecher und inneren Griffe bleiben auf der Tür.
    pivot=.5*(rear+front)
    mid=np.array([wall+.006,(sill+top)*.5,pivot])
    inner=mid+(ring-mid)*[0.,.94,.968]
    if index==2:inner[:,0]=.786
    elif index==4:inner[:,0]=.882
    fold=ring+(inner-ring)*[.263,.29,.26]
    along=ring+(inner-ring)*[.769,.24,.31]
    band(dst,ring,fold,0,0x353a41,.812,True)
    band(dst,fold,along,0,0x22272d,.714,True)
    band(dst,along,inner,0,0x13181d,.677,True)
    p=np.stack([inner,np.roll(inner,-1,axis=0),np.broadcast_to([inner[0,0],mid[1],mid[2]],inner.shape)],1)
    cells(dst,p,0,0x292d32,.838,[-1.,0.,0.],True)
    # Der senkrechte Falz bleibt am Wagen. Oben bleibt der Schacht offen.
    last=int(np.argmin(np.sum((ring-[outer-.019,top-.009,rear])**2,axis=1)))
    fixed=ring[:last+1]
    u=fixed.copy()
    u[:,0]=fixed[:,0]-.009
    v=mid+(fixed-mid)*[0.,.915,.943]
    v[:,0]=wall+.024
    w=v.copy()
    w[:,0]=wall-.008
    r=w.copy()
    r[:,1]=floor+(fixed[:,1]-sill)*(top-.071-floor)/(top-sill)
    r[:,2]=pivot+(fixed[:,2]-pivot)*1.003
    r[:,0]=wall-.012
    band(dst,u,fixed,0,0x171b1f,.88,False,False)
    band(dst,v,u,0,0x282e33,.788,False,False)
    band(dst,w,v,0,0x13161a,.612,False,False)
    band(dst,r,w,0,0x242a2f,.846,False,False)
    # Unterer Schweller, Chrom und Dichtung.
    z0=front+.14 if index!=4 else -1.018
    z1=rear-.053
    base=sill+.018
    case(dst,[wall-.062,min(floor,sill)-.004,z0-.135],[wall+.074,base,z1+.066],0,0x191d21)
    case(dst,[wall-.037,base-.001,z0+.087],[wall+.032,base+.0054,z1-.071],0,0x44494c)
    case(dst,[wall-.025,base+.002,z0+.103],[wall+.012,base+.006,z1-.085],4,0xa6acb2)
    # Abschluss zur Stirnwand, innen am festen Scharnier.
    zf=front+.094
    if index==4:zf=-1.375
    console=.768 if index==4 else floor
    case(dst,[wall-.087,console,zf-.086],[outer-.024,top-.026,zf+.014],0,0x202728)
    case(dst,[wall-.016,console,zf-.016],[wall+.026,top-.013,zf+.046],0,0x101419)
    case(dst,[wall-.041,floor,rear-.025],[outer-.029,top-.023,rear+.049],0,0x15191e)
    for h in (.271,.764):
        base=(1.-h)*sill+h*top
        if index==4 and h<.5:base=.852
        x=outer-.042
        case(dst,[x-.043,base-.034,zf-.084],[x+.013,base+.029,zf+.02],0,0x454a52)
        case(dst,[x-.017,base-.032,zf-.021],[x+.015,base+.038,zf+.006],4,0x545e64)
    if index==4:
        # An den drei Gehrungen der seitlichen Verglasung lässt die
        # Vorlage kleine Dreiecke zwischen Tür und schwarzem Rahmen.
        # Die inneren Gummilippen sitzen hinter der Außenkante, mitsamt
        # dem Falz in der beweglichen Tür (keine Nähte am festen Holm).
        for a,b,y,low,z,top in [
                (.868,.879,1.793,-.972,-.921,1.849),
                (.918,.924,1.792,-.695,-.643,1.853),
                (.945,.951,1.154,-.697,-.637,1.212)]:
            p=np.array([[a,y,low],[b,y,z],[b,top,z],[a,top,low]])
            quad=p[[0,1,2,2,3,0]].reshape(-1,3,3)
            for s in (-1,1):
                cells(dst,quad,0,0x23292d,.83,[s,0.,0.],True)
        # Der Transporter hat eine schmale, eigens abgestützte Armlehne.
        case(dst,[.853,.673,-1.127],[.887,1.038,-.660],0,0x333739,True)
        case(dst,[.794,.822,-1.115],[.878,.867,-.673],10,0x272c33,True)
        case(dst,[.823,.924,-1.135],[.859,.951,-.972],4,0xa6acb2,True)
    Polster.door(dst,index)
    return np.concatenate(dst)


def trim_tub(g,zmax):
    # Die alte Innenhaut ist ein einziger Kasten bis in den Kofferraum.
    # Nur die Seiten im Türbereich entfernen. Boden und Trennwand behalten.
    trimmed=[]
    for t in g:
        if np.min(t[:,2])>zmax or np.min(t[:,0])*np.max(t[:,0])<=0.:
            trimmed.append(t)
            continue
        poly=[]
        for a,b in zip(t,t[[1,2,0]]):
            if a[2]>=zmax:poly.append(a)
            if (a[2]>=zmax)!=(b[2]>=zmax):
                poly.append(a+(zmax-a[2])/(b[2]-a[2])*(b-a))
        for j in range(2,len(poly)):trimmed.append(np.stack([poly[0],poly[j-1],poly[j]]))
    return np.asarray(trimmed)


def window_side(dst,q,mask,glass,index):
    # Die schmalen Dichtungen des Ausgangsmodells sind von innen offen.
    # An der Rückseite absetzen und die sichtbaren Ränder schließen.
    top=SHAPES[index][5]
    select=mask&(q[:,:,:3].mean(1)[:,1]>top-.038)
    typ=np.rint(q[:,0,12])
    include=(typ==9)
    if index==4:include|=(typ==1)&(q[:,:,1].mean(1)>top+.025)
    valid=select&include
    shell=q[valid,:,:3]
    assert len(shell)>12,(index,len(shell))
    inner=shell.copy()
    inner[:,:,0]-=np.sign(inner[:,:,0])*.015
    cells(dst,inner[:,::-1],0,0x1d2126,.816,None,True)
    p,ids,edges=topology(q[valid])
    borders=[pair for pair,faces in edges.items() if len(faces)==1]
    if borders:
        a,b=p[np.asarray(borders)].transpose(1,0,2)
        shift=np.zeros_like(a)
        shift[:,0]=np.sign(a[:,0])*.015
        strip=np.stack([a,b,a-shift,b,b-shift,a-shift],axis=1).reshape(-1,3,3)
        cells(dst,strip,0,0x23292d,.83,None,True)
        cells(dst,strip[:,::-1],0,0x23292d,.83,None,True)
    if index==2:return  # Stärkere Seitenscheiben mit vorhandener Innenseite.
    sides=np.vstack(glass).reshape(-1,3,14)
    back=sides[sides[:,0,12]==27.,::-1].copy()
    back[:,:,3:6]*=-1.
    back[:,:,13]=-.615
    glass.append(back.reshape(-1,14))


def build(parts,glass,index):
    # Kein eigener Zeichenaufruf. Die Türinformation wird in einem
    # freien Wertebereich des zweiten Texturkanals mitgeführt.
    q=np.concatenate(parts,axis=0).reshape(-1,3,14)
    norm=np.cross(q[:,1,:3]-q[:,0,:3],q[:,2,:3]-q[:,0,:3])
    q=q[np.linalg.norm(norm,axis=1)>1.e-9]
    groups=pieces(q)
    cut=np.zeros(len(q),bool)
    remove_seat=np.zeros(len(q),bool)
    move=np.zeros(len(q),bool)
    add=[]
    wall,outer,front,rear,sill,top,floor=SHAPES[index]
    for j,u in enumerate(groups):
        g=q[u]
        mn=g[:,:,:3].min((0,1))
        mx=g[:,:,:3].max((0,1))
        if Polster.remove(g,mn,mx,index):
            remove_seat[u]=True
        elif j==0:
            assert len(g)>12500
            for sign in (-1,1):
                ring=None
                if index!=2:
                    x,y,z=g[:,:,:3].mean(1).T
                    face=np.flatnonzero((sign*x>.502)&(y>.201)&(z<.92)&(z>(-1.812 if index==4 else -1.05)))
                    out=g[face].copy()
                    out[:,:,0]*=sign
                    take,ring=skin_group(out,index)
                    assert 500<len(take)<950,(index,sign,len(take))
                    move[np.asarray(u)[face[take]]]=True
                extra=liner(index,ring)
                if sign<0:
                    extra[:,:,0]*=-1.
                    extra[:,:,3]*=-1.
                    extra=extra[:,::-1]
                add.append(extra)
        elif max(abs(mx[0]-wall),abs(mn[0]+wall),abs(mn[1]-floor))<.002 and len(g)<=20:
            cut[u]=True
            add.append(trim_tub(g,rear-.025))
        elif mn[0]*mx[0]>0.:
            x=min(abs(mn[0]),abs(mx[0]))
            width=max(abs(mn[0]),abs(mx[0]))
            if (x>.551 and width>(.861 if index==4 else .61) and mn[1]>sill-.01
                and mn[2]>front-.112 and mx[2]<rear+.027 and len(g)>11):
                move[u]=True
    assert np.count_nonzero(cut) in (10,12,20),index
    seat_count=np.count_nonzero(remove_seat)
    seat=Polster.build(index)
    print("SITZ",index,seat_count,len(seat))
    assert 115<seat_count<4600,(index,seat_count)
    cut|=remove_seat
    add.append(seat)
    x,y,z=q[:,:,:3].mean(1).T
    # Am unteren Glasrand sind Schachtleisten und Dichtungen Teil
    # des Rohbaus. Sie dürfen nach dem Öffnen nicht stehen bleiben.
    if index==2:
        stripe=(np.abs(x)>.686)&(z>-.799)&(z<.313)&(y>.896+.032*z)&(y<.981+.038*z)
        move=q[:,0,13]>2.5
        move|=stripe
    elif index!=4:
        move|=(np.abs(x)>.71)&(z>-.153)&(z<rear-.057)&(y>top-.023)&(y<top+.056)&(y<1.135)
    q[move&(q[:,0,13]<2.5),:,13]+=4.
    window_side(add,q,move,glass,index)
    print("TUER",index,np.count_nonzero(move),len(q),sum(map(len,add)))
    parts[:]=[q[~cut].reshape(-1,14)]+[p.reshape(-1,14) for p in add]
