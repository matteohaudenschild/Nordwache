"""Wischarm und Blatt auf dem vermessenen Heckglas. Fahrzeugachsen in Metern."""
import math
import numpy as np

# Unterer Drehpunkt, äußerer Blattradius, y(s), z(y,x).
# s ist die abgewickelte Bogenlänge auf der Fahrzeugmitte. Die Koeffizienten
# stammen aus Strahlen auf das jeweilige Blender-Glas. Bei der Limousine und
# am geschlossenen Kastenwagen gibt es keinen Heckwischer.
DATA={
    0:(1.112,.324,(.721173,-.337501,-.069851),
       (1.8775687,-.9650789,-1.0457532,-3.5664079,-.1236769,.1728767,.0183581,-1.6849593)),
    1:(1.061,.207,(.990892,-.001997,-.015067),
       (2.1072089,-.1360053,-.0168278,-.1004509,-.0900370,.0214679,.1692111,.2148795)),
    3:(1.203,.204,(.923610,-.103110,.190642),
       (2.0562762,-.4183987,-.3033848,.5888768,-.0880777,.1035310,.1095256,.0543149))}
ANGLE=2.754
PANES={}

def pane(q,model,lod):
    if model not in DATA or lod==2:return q
    # Auch in der mittleren Entfernung die gleichen Wischpunkte behalten.
    # Das vereinfachte Glas des Kompaktwagens lag bis zu 11 mm tiefer.
    if not lod:PANES[model]=q.copy()
    else:q=PANES[model].copy()
    q[:,10:12]=DATA[model][:2]
    q[:,13]=-1.414
    return q

def build(parts,glass,model,lod,patch,sweep,surface):
    if model not in DATA:return
    y0,length,curve,fit=DATA[model]
    probe=surface(glass,2,1,1.47)
    def xyz(s,t,extra):
        a,b,c=curve
        h=t*(a+t*(b+c*t))
        r=s*s
        o,d,e,f,x,m,n,k=fit
        z=o+h*(d+h*(e+h*f))+r*(x+h*(m+h*k)+r*n)
        return np.stack([-s,y0+h,z+extra],axis=-1)
    # Der Wellenbolzen steht annähernd senkrecht zur Scheibe.
    pt=np.array([0,y0,probe(0.,y0)])
    norm=np.array([0.,-fit[1],1.])
    norm/=np.linalg.norm(norm)
    up=np.array([0.,norm[2],-norm[1]])
    width=.0157 if model==0 else .0135
    radii=np.array([.82,1.,1.,.876,.739,.224])
    sweep([pt+norm*t for t in (-.017,.002,.005,.017,.021,.022)],
        radii*width,radii*width,(1,0,0),up,8 if lod else 14,22,0x292c30)
    def strip(shape,colour,count):
        # Querschnitt in den Scheibenkoordinaten, die Lippenkante
        # und der Träger lassen sich unabhängig voneinander verformen.
        s,t,d,wide,deep=np.array(shape).T
        a=np.arange(count)*math.tau/count
        u=np.broadcast_to(s[:,None],(len(s),count))
        v=t[:,None]+np.outer(wide,np.sin(a))
        rise=d[:,None]+np.outer(deep,np.cos(a))
        p=xyz(u,v,rise)
        cross=np.roll(p,-1,axis=1)-np.roll(p,1,axis=1)
        n=np.cross(cross,np.gradient(p,axis=0))
        f=[]
        for i in range(len(shape)-1):
            for j in range(count):
                x=i*count+j;y=i*count+(j+1)%count
                f.extend(((x,y,x+count),(y,y+count,x+count)))
        patch(p,n,f,25,colour,np.stack([u,v],axis=2))
    strip([(-.006,.0,.019,.005,.003),(.0,.0,.021,.010,.008),
           (.021,.0,.024,.009,.006),(.256*length,.001,.025,.006,.005),
           (.471*length,.006,.021,.0047,.004),(.566*length,.012,.017,.0074,.005),
           (.611*length,.016,.013,.004,.002)],0x2d3136,6 if lod else 10)
    blade=[]
    lip=[]
    for f in np.linspace(0.,1.,7 if lod else 17):
        s=.046+(length-.046)*f
        t=.011+.027*s
        b=math.sin(math.pi*f)
        blade.append((s,t,.0072+.0039*b,.0032+.0027*b,.0026+.0022*b))
        lip.append((s,t,.00393+.00094*b,.00093,.00222+.00101*b))
    strip(blade,0x24282b,6 if lod else 10)
    strip(lip,0x15181c,4 if lod else 6)
    # Auslegung des Anpresswegs am tatsächlichen Glas prüfen.
    clearance=[]
    for s,t,d,wide,deep in lip:
        for a in np.linspace(0.,ANGLE,57):
            u,v=s*math.cos(a)-t*math.sin(a),s*math.sin(a)+t*math.cos(a)
            x,y,z=xyz(u,v,d-deep)
            base=probe(x,y)
            assert base>1.47,(model,x,y,z)
            clearance.append(z-base)
    low,high=min(clearance),max(clearance)
    print("HECKBLATT",model,lod,"Spalt mm",round(low*1000,3),round(high*1000,3))
    assert .0002<low and high<.0033
