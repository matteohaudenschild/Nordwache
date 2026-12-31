"""An die Sitzpose angepasste Vordersitze, Fußraum und Bedienelemente."""
import numpy as np
from math import sin,cos,pi

# Sitzmittelpunkt, Hüfthöhe und Längsposition der Figuren.
HIP=[(.368,.537,.204),(.365,.539,.155),(.370,.527,.251),(.373,.657,.215),(.463,.818,-.838)]
MAT=[.291,.28316,.3014,.35084,.53292]
PEDAL=[-.569,-.616,-.530,-.584,-1.635]
# Steppung Mitte, Wangen und Grundfarbe der Seitenteile je Bauform.
FINISH=[(0x474e57,0x353b46,0x222730),(0x545353,0x39393a,0x272728),
        (0x4e4541,0x393534,0x29272b),(0x504b42,0x34363a,0x28282c),
        (0x515b63,0x343e45,0x252b31)]


def remove(m,a,b,index):
    # Die alten Quader der vorderen Reihe, ihre Kopfstützen und
    # deren Führungsstangen. Rückbank und Türtafeln bleiben erhalten.
    kind=int(round(m[0,0,12]))
    if (m[:,0,13]>2.5).any() or (m[:,0,13]<0).any():return False
    if index==4:
        return (a[2]>-1.09 and b[2]<-.39 and
                ((kind==10 and b[1]>.851) or (kind==0 and a[1]>.502 and b[1]<.84)))
    if index==2 and kind==4 and a[1]>1.032 and b[1]<1.16 and a[2]>.658 and b[2]<.713:return True
    return (kind==10 and a[2]>-.182 and b[2]<.742 and a[0]*b[0]>.0 and
            min(abs(a[0]),abs(b[0]))<.571 and max(abs(a[0]),abs(b[0]))<.645)


def rgb(color):
    return np.array([color>>16,(color>>8)&255,color&255])/255.


def fabric(dst,points,tri,paint,uv,code,shade=1.,move=False):
    p=np.asarray(points).reshape(-1,3)
    ids=np.asarray(tri).reshape(-1,3)
    a,b,c=p[ids].transpose(1,0,2)
    fn=np.cross(b-a,c-a)
    fn/=np.maximum(np.linalg.norm(fn,axis=1,keepdims=True),1.e-10)
    norm=np.zeros_like(p)
    for k in range(3):np.add.at(norm,ids[:,k],fn)
    norm/=np.maximum(np.linalg.norm(norm,axis=1,keepdims=True),1.e-10)
    n=len(p)
    data=np.column_stack([p,norm,np.broadcast_to(paint,p.shape),np.full(n,code),uv,
                         np.full(n,31.),np.broadcast_to(shade,n)+(4. if move else 0.)])
    dst.append(data[ids].astype('<f4'))


def pad(dst,index,origin,kind):
    # Die Querschnitte drehen sich von der Sitzfläche in die Lehne.
    # An der Kante der Mittelbahn liegen Keder und die gepresste Naht.
    back=kind!=0
    head=kind==2
    van=index==4
    width=[.243,.241,.234,.241,.256][index] if not head else (.144 if index!=4 else .159)
    depth=.117 if back else .093
    edge=.045 if kind==0 else .058
    if head:edge=.006
    # (Seitliche Lage, Dicke, Licht am Profil, Farbzone)
    half=[(.29,.0,1.,0),(.54,.002,.97,0),(.618,-.002,.918,0),(.64,-.006,.584,1),
          (.656,.001,.908,1),(.706,.32*edge,.977,1),(.829,.947*edge,1.,1),
          (.903,edge,1.,1),(.964,.72*edge,.971,1),(.999,.006,.914,1),
          (1.,-depth*.47,.814,1),(.972,-depth*.826,.799,2),
          (.899,-depth*.984,.672,2),(.693,-depth,.658,2)]
    if head:
        half=[(.574,0,1.,1),(.813,-.005,1.,1),(.951,-.024,.95,1),
              (1.,-.052,.928,1),(.993,-.084,.877,1),(.917,-.109,.777,2),(.713,-depth,.74,2)]
    profile=[(-x,y,t,c) for x,y,t,c in reversed(half)]+[(0,.001,1.,int(head))]+half
    if kind==0:
        stations=[(-.337,.83,.03),(-.334,.914,.36),(-.322,.969,.716),(-.302,.991,.929),(-.267,1.,1.),
                  (-.239,1.,1.),(-.229,1.,1.),(-.214,1.,1.),(-.123,1.,1.),
                  (-.075,.99,1.),(.0,.981,1.),(.057,.975,1.),(.128,.958,.93),(.158,.904,.78),(.168,.836,.38)]
    elif head:
        stations=[(.536,.786,.047),(.541,.891,.48),(.563,.974,.88),(.597,1.,1.),
                  (.638,.993,1.),(.675,.944,.936),(.706,.817,.552),(.711,.719,.042)]
    else:
        stations=[(-.098,.81,.24),(-.078,.9,.716),(-.036,.949,.943),(.046,1.,1.),
                  (.124,1.,1.),(.211,.972,1.),(.253,.97,1.),(.271,.975,1.),
                  (.302,.967,1.),(.372,.977,1.),(.4,.981,1.),(.424,.983,1.),
                  (.452,.954,.98),(.471,.862,.834),(.499,.759,.42),(.504,.674,.051)]
    p=[];uv=[];color=[];ao=[];faces=[]
    palettes=FINISH[index]
    for i,(l,w,k) in enumerate(stations):
        for j,(u,d,oc,zone) in enumerate(profile):
            x=u*width*w
            y=(d+.5*depth)*k-.5*depth
            if back:
                z=(.085+(l-.54)*.133 if head else
                   .094+.116*l-.015*np.exp(-((l-.167)/.101)**2))
                if not head:
                    y-=max(.0,1.-abs(u)*1.6)*(.0043*np.exp(-((l-.271)/.019)**2)+.004*np.exp(-((l-.404)/.014)**2))
                point=[x,l,z-y]
                fade=.73+.27*np.clip((l+.037)*7.,0.,1.)
                if head:
                    point[0]*=1.-.044*np.clip((l-.585)*9.,0.,1.)
                    if index==2:point[1]-=.019
                    point[2]+=.018
            else:
                h=-.073-.021*np.clip((l+.161)/.214,0.,1.)
                point=[x,h+y+.014*np.clip((-l-.098)*5.,0.,1.),l]
                fade=.73+.27*np.clip((.118-l)*6.,0.,1.)
            p.append(origin+point)
            uv.append([u,l])
            color.append(rgb(palettes[zone]))
            ao.append(oc*fade)
            if i:
                a=(i-1)*len(profile)+j
                b=(i-1)*len(profile)+(j+1)%len(profile)
                faces.extend([[a,a+len(profile),b],[b,a+len(profile),b+len(profile)]])
    fabric(dst,p,faces,color,uv,.12 if head else (.24 if back else .35),ao)
    # Runde Endstücke separat schließen, damit die Normalen an der
    # kleinen Falte am oberen und unteren Rand unterbrochen bleiben.
    from Tueren import cells
    rows=np.asarray(p).reshape(len(stations),-1,3)
    for row,s in [(rows[0],-1),(rows[-1],1)]:
        cap=np.stack([row,np.roll(row,1,axis=0),np.broadcast_to(row.mean(0),row.shape)],axis=1)
        cells(dst,cap,26,palettes[2],.852,[0.,s,0.] if back else [0.,0.,s])


def rod(dst,p,q,r,kind=4,paint=0x938f89,move=False,n=10):
    from Tueren import band,cells
    d=np.subtract(q,p)
    v=d/np.linalg.norm(d)
    f=np.array([1.,0.,0.]) if abs(v[0])<.9 else np.array([0.,1.,0.])
    x=np.cross(v,f)
    x/=np.linalg.norm(x)
    a=np.arange(n)*2*pi/n
    ring=r*(np.outer(np.cos(a),x)+np.outer(np.sin(a),np.cross(v,x)))
    band(dst,p+ring,q+ring,kind,paint,.92,move)
    for c,s in [(p,-1),(q,1)]:
        cap=np.stack([ring,np.roll(ring,1,axis=0),np.zeros_like(ring)],axis=1)+c
        cells(dst,cap,kind,paint,.874,s*v,move)


def piece(dst,center,extent,kind=26,shade=0x2d353d,move=False):
    from Tueren import case
    b=np.asarray(extent)*.5
    case(dst,np.asarray(center)-b,np.asarray(center)+b,kind,shade,move)


def foot(dst,index,side):
    from Tueren import cells
    h=MAT[index]
    x,y,z=HIP[index]
    x*=side
    end=PEDAL[index]
    a=end-.205
    b=z-.053
    wide=.243 if index!=4 else .292
    points=np.array([[x-wide,h,a],[x-wide,h,b],[x+wide,h,b],[x+wide,h,a]])
    piece(dst,(x,h-.0065,(a+b)*.5),(2.*wide,.011,b-a),26,0x272d32)
    fabric(dst,points,[[0,1,2],[0,2,3]],rgb(0x343a42),[[0,a],[0,b],[2.*wide,b],[2.*wide,a]],.52,.865)
    for s in (-1,1):
        piece(dst,(x+s*(wide-.015),h+.0007,(a+b)*.5),(.005,.002,b-a-.029),26,0x484d52)
    if side>0:return
    # Vom Scharnier zur Oberkante des hängenden Brems- und Gaspedals.
    for delta,w,height in [(.084,.082,.127),(-.051,.109,.082)]:
        px=x+delta+(.043 if index==4 else .0)
        z0=end
        base=np.array([px,h+.08,z0-.096])
        step=np.array([0.,1.,-1.2])/np.sqrt(2.44)
        norm=np.array([0.,1.2,1.])/np.sqrt(2.44)
        def platte(mid,width,amount,depth,color,kind):
            shape=np.asarray([[sx*width*.5,0.,0.] for sx in (-1,1,1,-1)])+np.outer([-1,-1,1,1],step)*amount*.5+mid
            cap=shape-depth*norm
            cells(dst,shape[[0,1,2,2,3,0]],kind,color,.93,norm)
            from Tueren import band
            band(dst,shape,cap,kind,color,.812,False,True,shape.repeat(2,axis=0)-mid)
        platte(base-.005*norm,w,height,.014,0x999995,4)
        platte(base-.002*norm,w-.008,height-.009,.006,0x191c20,26)
        for i in np.linspace(-height*.381,height*.381,6):
            platte(base+i*step,w-.016,.005,.005,0x333943,26)
        start=base-norm*.022
        rod(dst,start,start+np.array([.008,.124,-.023]),.009,26,0x262b30)


def build(index):
    dst=[]
    x,y,z=HIP[index]
    for side in (-1,1):
        o=np.array([x*side,y,z])
        for kind in (0,1,2):pad(dst,index,o,kind)
        for sign in (-1,1):
            # Chromstangen, obere Führungen und Gleitschienen.
            location=sign*.074
            rod(dst,o+[location,.467,.157],o+[location,.589,.165],.0066)
            rod(dst,o+[location,.483,.156],o+[location,.509,.158],.0145,26,0x171b22)
            tube=x*side+sign*.142
            piece(dst,(tube,MAT[index]+.017,z-.028),(.042,.034,.45),26,0x20262d)
            piece(dst,(tube,MAT[index]+.032,z-.027),(.019,.009,.422),4,0x686b72)
        top=y-.145
        h=MAT[index]+.019
        piece(dst,(x*side,(top+h)*.5,z-.065),(.366,top-h,.354),26,0x202327)
        piece(dst,o+[0,-.153,-.065],(.435,.061,.428),26,0x282d33)
        # Hebel der Sitzverstellung und Drehrad.
        piece(dst,o+[side*.224,-.147,-.151],(.029,.026,.097),26,0x626771)
        rod(dst,o+[side*.218,-.148,.063],o+[side*.238,-.148,.063],.039,26,0x3e444d,False,16)
        rod(dst,o+[side*.237,-.148,.063],o+[side*.24,-.148,.063],.024,26,0x25282f)
        # Gurtschloss mit roter Drucktaste und Führung.
        buckle=o+[-side*.233,.016,.026]
        piece(dst,buckle-[.0,.098,.015],(.038,.169,.04),26,0x12171a)
        piece(dst,buckle,(.043,.061,.064),26,0x202327)
        piece(dst,buckle+[0,.031,.01],(.028,.004,.021),26,0x17181a)
        piece(dst,buckle+[0,.033,-.012],(.034,.009,.024),26,0xb5252a)
        foot(dst,index,side)
    return np.concatenate(dst)


# x der unteren Verkleidung und der Armablage, Oberkante, Länge, Griff.
# Die Teile sind in der geschlossenen rechten Tür konstruiert. Tueren.py
# spiegelt sie für die Fahrerseite und setzt den jeweiligen Drehpunkt.
PANEL=[
    (.690,.620,.663,-.130,.290,.800,-.220,.650,-.413,.519,.297),
    (.676,.609,.644,-.129,.259,.778,-.213,.638,-.398,.503,.295),
    (.768,.703,.624,-.350,.114,.755,-.505,.732,-.407,.519,.151),
    (.667,.602,.748,-.162,.227,.878,-.245,.630,-.411,.602,.31),
    (.853,.794,.867,-1.115,-.673,.937,-1.054,.823,-1.067,.799,-.791)]


def door(dst,index):
    from Tueren import cells,band
    wall,arm,rest,z0,z1,grip,hole,hx,center,y,end=PANEL[index]
    # Griffmulde. Die vordere Kante taucht unter den Chromgriff.
    def face(at,radius,w,h,depth,tint,material,mode=0.):
        x,y,z=at
        edge=[]
        for i in range(4):
            for a in np.linspace(i*pi*.5,(i+1)*pi*.5,5):
                edge.append([x,y+(1 if i<2 else -1)*(h*.5-radius)+sin(a)*radius,
                             z+(1 if i in (0,3) else -1)*(w*.5-radius)+cos(a)*radius])
        edge=np.asarray(edge)
        rim=at+(edge-at)*.963
        rim[:,0]-=.0023
        base=edge+np.array([depth,0.,0.])
        band(dst,base,edge,material if material!=31 else 26,tint,.76,True)
        band(dst,edge,rim,26,tint,.971,True)
        poly=np.vstack([rim,rim.mean(0)])
        tri=np.array([[len(rim),i,(i+1)%len(rim)] for i in range(len(rim))])
        if mode:
            uv=(poly[:,[2,1]]-[z,y])/[.5*w,.5*h]
            fabric(dst,poly,tri,rgb(tint),uv,mode,.96,True)
        else:
            cells(dst,poly[tri],material,tint,.87,[-1.,0.,0.],True)
    # Weich gepolsterte Stoffbahn unter der Leiste.
    half=.193 if index==4 else .328 if index!=2 else .289
    start=hole-(.036 if index==4 else .107)
    hl=rest+(grip-rest)*.36
    height=(grip-rest)*1.23
    if index==4:height=.086
    outer=wall-.023
    face([outer,min(hl,grip-.04),start+half],.025,2*half,height,.034,
         FINISH[index][1],31,.638)
    face([hx+.021,grip-.007,hole+.021],.022,.219 if index!=4 else .178,
          .065,.047,0x15191e,26)
    face([hx+.014,grip-.003,hole+.023],.018,.199 if index!=4 else .166,
          .054,.018,0x0b0f13,26)
    if index==4:
        piece(dst,(.891,1.116,-1.009),(.112,.034,.793),26,0x272d34,True)
        piece(dst,(.875,1.135,-1.005),(.044,.014,.784),26,0x1b1e24,True)
    piece(dst,(hx-.001,grip+.005,hole-.086),(.012,.016,.018),26,0x2d353b,True)
    piece(dst,(hx-.008,grip+.005,hole-.083),(.002,.003,.009),26,0x9d3e2d,True)
    # Bedienfeld auf der Armauflage, Fensterwippen mit beleuchteten Symbolen.
    length=z1-z0
    start=z0+.092
    width=min(.074,wall-arm-.007)
    use=arm+.006+.5*width
    piece(dst,(use,rest+.001,start),(width,.012,.124),26,0x1d2126,True)
    for i in (-1,1):
        for j in (0,1):
            x=use+i*.23*width
            z=start-.035+.045*j
            piece(dst,(x,rest+.009,z),(width*.361,.009,.038),26,0x333a43,True)
            piece(dst,(x,rest+.013,z-.008),(.014,.0013,.003),26,0xabb9c5,True)
            piece(dst,(x,rest+.015,z+.012),(.017,.004,.004),4,0x858f97,True)
    rod(dst,[use,rest+.006,start+.044],[use,rest+.016,start+.044],.012,4,0x818b95,True)
    rod(dst,[use,rest+.013,start+.044],[use,rest+.018,start+.044],.009,26,0x242a34,True)
    element=z0+.46*length
    link=np.array([arm-.002,rest-.019,element])
    tip=np.array([outer-.022,hl+.006,element+.161])
    rod(dst,link,tip,.023,26,0x22272b,True)
    rod(dst,link+[-.021,0.,0.],tip+[-.021,0.,0.],.0042,4,0x9fa7a9,True,7)
    # Tieftöner mit bündigem Lochblech und der schmalen Lichtkante.
    radius=.087 if index!=4 else .065
    bx=wall-.012 if index!=4 else wall-.007
    z=center
    if index==2:bx=.751
    hy=y-.018 if index!=4 else y
    count=36
    rim=np.arange(count)*2*pi/count
    vectors=np.array([np.zeros(count),np.sin(rim),np.cos(rim)]).T
    center=np.array([bx,hy,z])
    last=center+vectors*radius+[.034,0.,0.]
    for delta,r,material,tint in [(0.,1.,26,0x464f58),(-.003,.974,4,0x747f8a),
            (-.004,.943,26,0x32383d),(-.001,.89,26,0x13181c)]:
        row=center+vectors*(radius*r)+[delta,0.,0.]
        band(dst,last,row,material,tint,.86,True)
        last=row
    disk=np.vstack([last,last.mean(0)])
    tri=np.array([[len(last),i,(i+1)%len(last)] for i in range(len(last))])
    grid=(disk[:,[2,1]]-[z,hy])/(.89*radius)
    fabric(dst,disk,tri,rgb(0x282e33),grid,.83,1.,True)
    # Fach mit umgelegtem Rand und roter Türwarnleuchte.
    left=z+radius+.044
    right=end+.03
    zc=(left+right)*.5
    bh=hy-.031
    face([wall-.012,bh+.006,zc],.023,right-left,.094,.036,0x181d22,26)
    face([wall-.039,bh-.014,zc],.016,right-left-.018,.068,.015,0x2a3036,26)
    piece(dst,(wall-.033,bh+.018,zc),(.025,.003,right-left-.051),26,0x495158,True)
    face([wall-.012,hy,end+.073],.01,.058,.031,.023,0x9b2625,31,.97)
