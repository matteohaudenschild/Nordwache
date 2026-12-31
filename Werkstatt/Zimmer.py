# Blender 4.5 LTS, Maße in Metern. Mit --background und --factory-startup ausführen.
# Beispiel: --python Zimmer.py -- <Projekt> <Ausgabe> 512 24 alle
# Der Raum ist 3 m breit, 3 m hoch und 3 m tief. Die hintere Ebene wird
# perspektivisch aufgenommen, die Auslage orthografisch und mit Alphakanal.
import bpy, math, sys, random, struct, time
from pathlib import Path
from math import sin, cos, pi, tau
from mathutils import Vector as V, Euler

args=sys.argv[sys.argv.index('--')+1:]
project=Path(args[0])
dest=Path(args[1])
size=int(args[2])
samples=int(args[3])
dest.mkdir(exist_ok=True,parents=True)
front=False
matlib={}
parts={}
labels=[]
rnd=random.uniform
pick=random.choice
def lin(c):
    return tuple(((int(c[i:i+2],16)/255+.055)/1.055)**2.4 for i in [0,2,4])
def material(spec):
    if spec in matlib:return matlib[spec]
    tokens=spec.split('@')
    col=lin(tokens[0])
    kind=tokens[1] if len(tokens)>1 else ''
    paint=bpy.data.materials.new(spec)
    matlib[spec]=paint
    paint.use_nodes=True
    tree=paint.node_tree
    node=tree.nodes['Principled BSDF']
    node.inputs['Base Color'].default_value=(*col,1.)
    node.inputs['Roughness'].default_value={'lac':.21,'metal':.286,'glass':.131,'mat':.725}.get(kind,.487)
    if kind=='metal':node.inputs['Metallic'].default_value=.766
    if kind=='glass':
        node.inputs['Metallic'].default_value=.32
        node.inputs['Coat Weight'].default_value=.84
    if kind.startswith('lit'):
        node.inputs['Emission Color'].default_value=(*col,1.)
        node.inputs['Emission Strength'].default_value=float(kind[3:])
    prefix={'oak':'wood_table_001','cloth':'cotton_jersey','brick':'brick_wall_001','sofa':'leather_white',
            'lime':'white_plaster_02','stone':'concrete_tile_facade'}.get(kind)
    if prefix:
        v=tree.nodes.new('ShaderNodeTexCoord')
        tex=tree.nodes.new('ShaderNodeTexImage')
        tex.image=bpy.data.images.load(str(project/'pbr'/(prefix+'_Diffuse.jpg')),check_existing=True)
        tex.projection='BOX'
        tex.projection_blend=.12
        scale=tree.nodes.new('ShaderNodeVectorMath')
        scale.operation='MULTIPLY'
        scale.inputs[1].default_value=(.895,.697,.826) if kind!='brick' else (.468,.468,.468)
        tree.links.new(v.outputs['Object'],scale.inputs[0])
        tree.links.new(scale.outputs[0],tex.inputs[0])
        mix=tree.nodes.new('ShaderNodeMixRGB')
        mix.blend_type='MULTIPLY'
        mix.inputs[0].default_value=1.
        mix.inputs[2].default_value=(*[x*{'oak':2.17,'brick':1.68,'sofa':1.2,'cloth':1.52,'lime':1.38,'stone':1.87}[kind] for x in col],1.)
        tree.links.new(tex.outputs['Color'],mix.inputs[1])
        tree.links.new(mix.outputs[0],node.inputs['Base Color'])
        bump=tree.nodes.new('ShaderNodeBump')
        bump.inputs['Strength'].default_value=.35
        bump.inputs['Distance'].default_value=.021 if kind!='brick' else .052
        tree.links.new(tex.outputs['Color'],bump.inputs['Height'])
        tree.links.new(bump.outputs[0],node.inputs['Normal'])
    return paint

def link(obj):
    bpy.context.scene.collection.objects.link(obj)
    return obj

def assembly():
    for (layer,coat,bevel,soft),(points,faces) in parts.items():
        geom=bpy.data.meshes.new(coat)
        geom.from_pydata(points,[],faces)
        geom.materials.append(material(coat))
        if soft:
            for poly in geom.polygons:poly.use_smooth=True
        geom.update()
        item=link(bpy.data.objects.new(coat,geom))
        if bevel:
            modifier=item.modifiers.new('Rundkante','BEVEL')
            modifier.width=bevel
            modifier.segments=3 if bevel>.019 else 2
            modifier.harden_normals=True
            item.modifiers.new('Flächennormalen','WEIGHTED_NORMAL')
        labels.append((layer,item))
    parts.clear()

def geom(points,faces,coat,bevel=.0,soft=False):
    vs,fs=parts.setdefault((front,coat,bevel,soft),([],[]))
    n=len(vs)
    vs.extend(points)
    fs.extend(tuple(n+i for i in f) for f in faces)

def box(p,d,c,b=.003,spin=None):
    v=V(p)
    rot=Euler(spin).to_matrix() if spin is not None else None
    h=V(d)*.5
    basis=[(-1,-1,-1),(1,-1,-1),(1,1,-1),(-1,1,-1),(-1,-1,1),(1,-1,1),(1,1,1),(-1,1,1)]
    points=[V((x*h.x,y*h.y,z*h.z)) for x,y,z in basis]
    geom([v+(rot@q if rot else q) for q in points],
         [(0,3,2,1),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],c,min(b,min(d)*.419))
def rod(a,b,r,c,top=None,n=12):
    a=V(a);b=V(b)
    if top is None:top=r
    z=(b-a).normalized()
    x=z.cross(V((0,0,1)) if abs(z.z)<.88 else V((0,1,0))).normalized()
    y=z.cross(x)
    ring=[x*cos(tau*j/n)+y*sin(tau*j/n) for j in range(n)]
    faces=[(i,(i+1)%n,n+(i+1)%n,n+i) for i in range(n)]
    faces.extend((tuple(reversed(range(n))),tuple(range(n,n*2))))
    geom([a+v*r for v in ring]+[b+v*top for v in ring],faces,c)

def ball(p,d,c,spin=(0,0,0),n=12):
    rot=Euler(spin).to_matrix()
    points=[]
    faces=[]
    m=n//2
    for j in range(m+1):
        a=(j/m-.5)*pi
        for i in range(n):
            t=tau*i/n
            points.append(V(p)+rot@V((d[0]*cos(a)*cos(t),d[1]*cos(a)*sin(t),d[2]*sin(a))))
            k=j*n+i;q=j*n+(i+1)%n
            if j:faces.append((k-n,q-n,q,k))
    geom(points,faces,c,0,True)

def ring(p,r,tube,c,spin=(0,0,0),n=32):
    rot=Euler(spin).to_matrix()
    points=[];faces=[]
    for i in range(n):
        a=tau*i/n
        for j in range(8):
            b=tau*j/8
            points.append(V(p)+rot@V(((r+tube*cos(b))*cos(a),(r+tube*cos(b))*sin(a),tube*sin(b))))
            k=i*8+j;q=i*8+(j+1)%8
            faces.append((k,(k+8)%(8*n),(q+8)%(8*n),q))
    geom(points,faces,c,0,True)
def sign(p,words,h,c,w=5.,yaw=0.):
    font=bpy.data.curves.new('Schrift','FONT')
    font.align_x='CENTER';font.align_y='CENTER'
    font.body=words
    font.size=h
    font.space_character=1.09
    font.extrude=.0015
    font.bevel_depth=.0006
    font.materials.append(material(c))
    item=link(bpy.data.objects.new('Schrift',font))
    item.location=p
    item.rotation_euler=(pi*.5,0,yaw)
    bpy.context.view_layer.update()
    item.scale.x=min(1.,w/max(.001,item.dimensions.x))
    labels.append((front,item))

def light(p,to,color='ffebce',energy=48.,w=1.,h=1.):
    data=bpy.data.lights.new('Leuchte','AREA')
    data.color=lin(color)
    data.energy=energy
    data.shape='RECTANGLE'
    data.size=w;data.size_y=h
    lamp=link(bpy.data.objects.new('Leuchte',data))
    lamp.location=p
    lamp.rotation_euler=(V(to)-V(p)).to_track_quat('-Z','Y').to_euler()
    return lamp


oak='dbad7b@oak'
walnut='895439@oak'
ash='f9dfb1@oak'
wax='f9eeda@lac'
black='191d21@metal'
steel='bec6c4@metal'
gold='ce9956@metal'
lightbulb='ffcd7b@lit5'
whitebulb='fff3ce@lit3'
def cord(x,y,height,style=0):
    rod((x,y,height),(x,y,3.),.006,black)
    rod((x,y,2.966),(x,y,3.),.056,black)
    if style==0:
        rod((x,y,height-.092),(x,y,height+.08),.182,'234948@lac',.062,28)
        rod((x,y,height-.095),(x,y,height-.088),.166,lightbulb,.164,28)
        rod((x,y,height+.081),(x,y,height+.14),.036,gold)
    else:
        ball((x,y,height),(.126,.126,.14),lightbulb,n=24)
        rod((x,y,height+.132),(x,y,height+.192),.044,gold)
    light((x,y,height-.161),(x,y,.0),'ffd6a2',19.,.235,.235)
def shrub(x,y,z,scale=1.,pot='ce9a64@mat',flowers=False):
    a=V((x,y,z))
    def p(i,j,k):return a+V((i,j,k))*scale
    rod(p(0,0,0),p(0,0,.305),.123*scale,pot,.187*scale,24)
    ring(p(0,0,.286),.178*scale,.016*scale,pot)
    rod(p(0,0,.302),p(0,0,.311),.162*scale,'362c1d')
    for i in range(24):
        phase=i*2.39
        h=rnd(.382,.912)
        reach=rnd(.121,.278)
        b=p(cos(phase)*reach,sin(phase)*reach,h)
        rod(p(0,0,.26),b,scale*.0047,'466938',n=6)
        c=pick(['526f2a','648748','4b7134','719349','285031','426131'])
        ball(b,(.145*scale,.041*scale,.009*scale),c,(.13,-rnd(-.61,.62),phase),8)
        if flowers and i%2==0:
            petal=pick(['ffb62c','f16649','fff0c8','db4962'])
            for j in range(6):
                a0=tau*j/6
                ball(b+V((.042*cos(a0),.042*sin(a0),.038))*scale,(.045*scale,.035*scale,.041*scale),petal,(0,-.8,a0),8)
            ball(b+V((0,0,.062))*scale,(.032*scale,)*3,'d5821c',n=8)

def bottle(x,y,z,h,c,r=None):
    if r is None:r=h*.172
    rod((x,y,z),(x,y,z+h*.705),r,c)
    rod((x,y,z+h*.705),(x,y,z+h*.838),r,c,r*.48)
    rod((x,y,z+h*.838),(x,y,z+h*.986),r*.48,c)
    rod((x,y,z+h*.96),(x,y,z+h),r*.531,pick([gold,black,'faf1bd']))
    rod((x,y,z+h*.171),(x,y,z+h*.55),r*1.018,pick(['f5dabe','ddd5c5','a3342d','103c38','e5c15d','f1e4ce']))
def cup(x,y,z,c=wax,h=.13):
    rod((x,y,z),(x,y,z+h),.376*h,c,.473*h,20)
    rod((x,y,z+h),(x,y,z+h+.0008),.412*h,'4a2514',n=20)
    ring((x+h*.454,y,z+h*.544),h*.283,h*.054,c,(pi*.5,0,.0))
def shelf(x,y,z,w,c=oak,h=.06,d=.33):
    box((x,y,z-h*.5),(w,d,h),c,.005)
    for i in [-1,1]:
        a=(x+.388*i*w,y+.432*d,z-.205)
        rod(a,(a[0],y-d*.337,z-h),.014,black)
        rod(a,(a[0],a[1],z-h),.018,black)
def books(x,y,z,w):
    t=-.5*w
    while t<w*.5-.056:
        d=rnd(.022,.082);h=rnd(.2,.344)
        col=pick(['782d2c','7c877b','aae0d1','ded7bc','bb893a','2e534e','112443','cf8a69','dac7ab','6f453e','1e4058','bf5627'])
        q=y+rnd(-.024,.012)
        box((x+t+d*.5,q,z+h*.5),(d-.002,.177,h),col,.0015)
        for f in [.162,.766,.824]:
            box((x+t+d*.5,q-.09,z+h*f),(d*.718,.003,.008 if f<.8 else .015),pick(['f4ecce',gold,'aaa9a1']),0)
        t+=d
def art(x,z,w,h,kind=0,y=2.93,frame=walnut):
    box((x,y,z),(w,.066,h),frame,.011)
    box((x,y-.035,z),(w-.053,.012,h-.053),wax)
    box((x,y-.044,z),(.778*w,.01,.811*h),['eee8ca','164c56','e9c79e'][kind%3],.0)
    if kind%3==0:
        ball((x-.115*w,y-.051,z+.12*h),(.17*w,.006,.173*w),'df5a34',n=28)
        for j in range(7):
            box((x,y-.064-j*.003,z-h*(.034+.041*j)),(.655*w,.004,h*.037),pick(['376560','324656','9d6f49','433535','a8b291']),.0,(0,.032*cos(j*1.71),0))
    elif kind%3==1:
        for i in range(7):
            box((x+(i-3)*w*.085,y-.053-i*.002,z+.051*h*sin(2.*i)),(w*.083,.003,.483*h),pick(['e3ab4a','bb3726','bda483','527762','7a3832','e9b86c']),.0,(.0,.084,.0))
    else:
        for j in range(11):
            a=.334*j
            ball((x+cos(a)*w*.192,y-.056-j*.002,z+sin(a)*h*.16),(.108*w,.001,.169*h),pick(['135749','754531','bd7329','fff8dd','8f5b38','d59233']),(.0,-a,.0),16)

def shell(theme):
    rear,side,floor=theme
    box((0.,3.057,1.5),(3.22,.114,3.11),rear,.0)
    for i in [-1,1]:
        box((1.555*i,1.452,1.5),(.11,3.124,3.1),side,0)
        box((1.472*i,1.49,.07),(.045,3.04,.132),walnut)
        box((1.467*i,1.5,2.941),(.06,3.04,.114),wax)
    box((0,1.476,-.07),(3.21,3.175,.12),'312b24',.0)
    for j in range(15):
        box((.20*(j-7),1.455,-.023),(.1984,3.16,.045),floor,.001)
    box((0,1.5,3.069),(3.16,3.19,.138),'faf6ef@lime',.0)
    box((0,2.98,.061),(2.987,.06,.122),walnut)
    light((0.,-.994,1.997),(.0,2.16,.777),'d6e8ff',108.,2.943,2.32)
    light((-.4,1.71,2.861),(.01,1.41,.016),'ffecd5',54.,1.4,1.33)
    light((.788,2.36,2.89),(.36,2.69,.99),'ffe5bd',34.,.79,.65)
    # Abgehängte Decke, Garderobenleisten und schmale Wandrahmen.
    for i in [-1,1]:
        box((1.461*i,1.52,2.833),(.038,2.9,.024),gold,.004)
        for t in range(3):
            y=.651+.72*t
            x=1.477*i
            box((x,y,1.727),(.047,.544,.778),walnut,.011)
            box((x-.028*i,y,1.727),(.021,.491,.721),wax,.003)
            box((x-.042*i,y,1.727),(.007,.418,.649),['58746c','dca555','36555e'][(t+i)%3],.0)
            for q in range(6):
                box((x-.053*i,y-.136+q*.053,1.714+.133*sin(t+.65*q)),(.013,.052,.319),['637460','e3b57e','eee6cb','6f4a3e'][(q+t)%4],.0,(.046*cos(q),.0,.0))
def tracks():
    for s in [-1.,1.]:
        x=s*.86
        box((x,1.42,2.95),(.033,2.64,.045),black)
        for i in range(3):
            y=.52+i*.95
            rod((x,y,2.931),(x,y,2.77),.068,black,n=16)
            rod((x,y,2.769),(x,y,2.763),.059,whitebulb,n=16)
def bookshop(variant):
    global front
    shell(('afc3b4@lime','939975@lime',oak))
    for j in [-1,0,1]:
        x=.953*j
        for signum in [-1,1]:
            box((x+signum*.467,2.689,1.349),(.041,.44,2.698),walnut)
        for i in range(7):
            z=.18+i*.395
            box((x,2.684,z-.023),(.916,.46,.046),walnut)
            if variant and i==5 and j==0:
                shrub(x,2.616,z,.39,wax)
            else:books(x,2.589,z,.856)
    for i in [-1,1]:
        cord(i*.77,1.62,2.269,1)
    box((0,2.46,2.678),(2.824,.107,.253),'20433f@mat')
    sign((0,2.399,2.668),'REISEN   ·   KUNST' if variant else 'BUCHHANDLUNG',.182,'ffe3a2@lit1')
    art(-1.221,2.074,.34,.51,1,2.41)
    box((-.973,1.803,.823),(.871,.664,1.638),walnut,.011)
    box((-.973,1.46,1.556),(.846,.039,.127),'293a38')
    sign((-.973,1.432,1.545),'NEU',.103,'eadaac')
    for i in range(4):
        box((-.965,1.472,.274+.393*i),(.866,.062,.047),oak)
        books(-.957,1.384,.299+.393*i,.795)
    if variant:shrub(-.964,1.706,1.642,.847,'94a37c@lac')
    shrub(1.151,1.768,0.,1.53,'be7c4c@mat')
    front=True
    box((0.,.458,.326),(2.696,.482,.652),'425a52@oak',.014)
    box((0.,.466,.68),(2.791,.523,.074),oak,.01)
    for i in range(22):
        box(((i-10.5)*.117,.209,.366),(.096,.033,.554),walnut)
    for j in range(-4,5):
        h=.3+rnd(.0,.13)
        x=j*.276
        y=.439+.038*cos(j)
        for i in range(random.randint(2,7)):
            z=.73+i*.033
            box((x,y,z),(.205,.281,.033),pick(['cd9c56','eae2ca','537273','608074','8f3a24','313b52']))
        c=pick(['ae622d','c5b790','738c72','2a3244','af3f2a','dae9da','374048'])
        box((x,y,z+h*.5+.016),(.236,.043,h),c)
        sign((x,y-.024,z+h*.801),pick(['ATLAS','BERLIN','ARCHIV','KUNST','STADT','BAUEN','ZEIT']),.042,'eee1b9',.2)
        ball((x,y-.026,z+h*.421),(.081,.005,.087),pick(['e28a39','102d43','d7cfa9','752f26']),n=16)
    if variant:
        box((.962,.561,1.545),(.613,.051,.886),'314736@mat',.009)
        sign((.962,.532,1.773),'LESUNG',.141,'f5d992',.55)
        sign((.962,.532,1.606),'FREITAG',.066,'e8ddcb',.41)
        sign((.962,.532,1.48),'19 UHR',.114,'fbebbc',.48)
        rod((.962,.592,.71),(.962,.592,1.68),.018,black)



def stool(x,y,z,c):
    for i in [-1,1]:
        for j in [-1,1]:
            rod((x+.227*i,y+.227*j,0),(x+.162*i,y+.159*j,z-.047),.019,walnut,.028)
    box((x,y,z),(.446,.442,.105),c,.047)
    ring((x,y,z*.36),.262,.013,black)
def cafe(v):
    global front
    shell(('dca883@brick','e8d1b3@lime',oak))
    for j in range(3):
        cord(-1.01+1.01*j,.93,2.312+.118*(j%2),j%2)
    box((-.64,2.893,2.007),(1.32,.19,1.538),walnut)
    box((-.64,2.768,2.007),(1.211,.023,1.442),'192622@mat')
    sign((-.64,2.737,2.482),'CAFÉ LINDEN',.152,'e8c590',1.112)
    for i,words in enumerate(['Espresso       2,50','Cappuccino    3,60','Flat White     4,20','Tee               2,80','Apfelkuchen  3,90']):
        sign((-.64,2.734,2.235-i*.157),words,.088,'e6e5d7')
    for j in range(3):
        h=1.521+j*.432
        shelf(.742,2.783,h,1.29,oak)
        for i in range(5):
            if j==1:
                cup(.251+.234*i,2.736,h,wax,.141)
            else:
                bottle(.261+.231*i,2.681,h,rnd(.23,.336),pick(['305138@glass','672c1f@glass','863919@glass','354333@glass']))
    box((0.,2.46,.531),(2.947,.734,1.038),'2d4539',.015)
    box((0.,2.457,1.09),(2.981,.829,.085),'f7eedc@stone',.026)
    for i in range(43):
        box(((i-21)*.067,2.082,.561),(.045,.054,.979),walnut)
    # Siebträger mit zwei Gruppen und poliertem Boiler.
    box((.457,2.458,1.473),(.896,.523,.415),'c7d0cf@metal',.039)
    box((.454,2.217,1.496),(.844,.077,.256),'222729@lac',.022)
    box((.454,2.304,1.144),(.879,.561,.039),steel)
    for i in range(2):
        x=.261+.391*i
        rod((x,2.19,1.285),(x,2.19,1.361),.084,steel)
        rod((x,2.19,1.286),(x+.136,1.967,1.249),.017,black)
        cup(x,2.131,1.174,wax,.092)
        for j in range(4):
            ball((x+(j-1.5)*.069,2.177,1.496),(.021,.017,.021),pick([whitebulb,steel,steel]))
    for i in range(5):cup(.141+i*.144,2.388,1.688)
    shrub(-1.077,2.41,1.134,.656,wax)
    front=True
    if not v:
        box((0,.418,.742),(2.828,.625,.102),oak,.021)
        for x in [-1.,1.]:
            rod((x,.432,0),(x,.432,.738),.043,black)
            rod((x,.432,0),(x,.432,.038),.289,black,.269)
        for x in [-.764,.618]:
            stool(x,.875,.459,'3a6457@sofa')
            cup(x,.368,.793,wax,.132)
            rod((x+.27,.389,.79),(x+.27,.389,.823),.144,wax,n=28)
            ball((x+.267,.39,.87),(.105,.066,.059),'c57b36')
        shrub(-.071,.441,.794,.682,'76997b@lac')
        sign((0.,.098,.736),'CAFÉ   LINDEN',.102,'fff7dc',1.52)
    else:
        box((.0,.463,.336),(2.666,.572,.673),'375541@oak',.026)
        for j in range(5):
            z=.681+j*.252
            box((.0,.448,z),(2.644,.536,.053),oak)
            box((.0,.189,z),(2.569,.044,.036),gold)
            for i in range(9):
                x=(i-4)*.281
                if j%2==0:
                    ball((x,.369,z+.108),(rnd(.105,.131),rnd(.082,.107),rnd(.079,.091)),pick(['c67532','b66825','dd9846','ca7e32']),n=16)
                    for q in range(3):
                        box((x+.057*(q-1),.333,z+.179),(.011,.108,.028),'f2c07f',.004,(0,0,.16))
                else:
                    rod((x,.38,z+.022),(x,.38,z+.175),.081,'b27543',.102,18)
                    ball((x,.38,z+.183),(.105,.08,.04),pick(['612818','f7e0b3','e4cc9d','884833']))
                    ball((x,.37,z+.231),(.021,.021,.027),'9b2417@lac')
        for q in [-1,1]:
            box((q*1.338,.43,1.348),(.048,.48,1.397),gold)
        box((.0,.442,2.102),(2.74,.578,.156),'154138@lac')
        sign((0,.15,2.104),'AUS DER BACKSTUBE',.123,'f1dfb8')


def stock(x,y,z,length,medical=False,seed=0):
    colors=['e9e9e1','e9e9e1','348388','b7cbd7','e8eeed','f3f5e8'] if medical else ['edae37','336876','f8eab9','c34520','385488','caa560','719354','edb531','d96316']
    count=int(length/(.089 if medical else .164))
    d=length/count
    for i in range(count):
        q=x+(i-.5*(count-1))*d
        if i%4==0:
            height=rnd(.146,.273)
            col=pick(colors)
            label=pick(colors if not medical else ['0e9390','e37b32','ba5730','619fce','8bc0b2','df9a43'])
        if medical or seed%3==0:
            box((q,y,z+.5*height),(d*.942,.129,height),col,.003)
            box((q,y-.066,z+height*.238),(d*.937,.008,height*.146),label,0)
            for h in [.66,.77]:
                box((q,y-.066,z+height*h),(d*rnd(.39,.812),.006,.008),'3a4445',0)
            ball((q,y-.069,z+height*.466),(d*.226,.003,d*.144),label,n=8)
        elif seed%3==1:
            bottle(q,y,z,rnd(.258,.321),pick(['406041@glass','5d3229@glass','ae521e@glass','34647a@glass']))
        else:
            rod((q,y,z),(q,y,z+height),d*.424,col+'@lac')
            rod((q,y,z+height),(q,y,z+height+.01),d*.441,steel)
            rod((q,y,z+height*.62),(q,y,z+height*.738),d*.43,'fff4de')

def market(v,medical=False):
    global front
    theme=('e8ede7@lime','d7e3da@lime','f9f9ee@stone') if medical else ('bed0cd@lime','acc1be@lime','d5cebc@stone')
    board='287c61@lac' if medical else '1c4268@lac'
    tone='f0f3ec@lac' if medical else '8e989c@metal'
    shell(theme)
    tracks()
    for j in range(3):
        x=(j-1)*.939
        box((x,2.833,1.42),(.91,.18,2.762),board)
        for i in range(7):
            h=.222+i*.349
            box((x,2.569,h-.024),(.93,.483,.048),tone)
            box((x,2.333,h-.038),(.913,.042,.049),board,.002)
            stock(x,2.542,h,.866,medical,j+i)
            for q in range(3):
                box((x+(q-1)*.26,2.308,h-.026),(.111,.008,.036),wax if medical else 'ead264',0)
            if i%2==1:
                box((x,2.437,h-.049),(.89,.049,.016),whitebulb)
        box((x-.463,2.583,1.41),(.041,.524,2.782),tone)
    box((0.,2.326,2.691),(2.93,.178,.389),board)
    sign((.0,2.223,2.694),'APOTHEKE' if medical else 'SPÄTKAUF',.235,'faf1d8@lit1')
    box((-.939,1.582,.588),(.862,.761,1.172),tone,.017)
    box((-.939,1.583,1.184),(.923,.822,.078),board,.008)
    rod((-.863,1.596,1.239),(-.863,1.596,1.476),.033,steel)
    box((-.863,1.596,1.593),(.466,.099,.321),black,.01,(.137,0.,0.))
    if medical:shrub(-1.23,1.335,1.223,.481,wax)
    else:
        for i in range(4):bottle(-1.198+.189*i,1.293,1.227,.232,'508767@glass')
    front=True
    if not v:
        if medical:
            box((0,.441,.31),(2.672,.466,.62),wax,.017)
            box((0,.427,.642),(2.746,.471,.077),board)
            for i in range(4):
                z=.708+i*.214
                box((-.588,.437,z),(1.38-.093*i,.441,.066),wax)
                stock(-.591,.426,z+.033,1.32-.093*i,True,i)
            shrub(.888,.463,.681,1.,'6c9683@lac',True)
            box((0.,.217,.327),(2.613,.056,.269),board,.01)
            sign((0.,.181,.322),'BERATUNG   •   GESUNDHEIT',.127,'fff8e4')
        else:
            # Gemischte Getränkekisten mit abgesetzten Griffen und Etiketten.
            for j in range(3):
                x=(j-1)*.78
                for i in range([2,3,2][j]):
                    z=i*.337
                    col=['922e27','deac3d','32593f'][j]
                    box((x,.432,z+.143),(.759,.441,.286),col,.017)
                    for a in range(5):bottle(x+(a-2)*.138,.44,z+.13,.201,'275936@glass',.044)
                    box((x,.211,z+.156),(.723,.025,.165),'192733')
                    sign((x,.194,z+.157),['APFEL','LIMO','WASSER'][j],.103,'ffe9cd')
                    for a in [-1,1]:box((x+a*.286,.206,z+.234),(.094,.046,.039),black,.009)
            for x in [-.76,.76]:
                for a in range(4):bottle(x+(a-1.5)*.167,.483,.674,.412,'633528@glass')
    else:
        for q in [-1,1]:
            x=q*.933
            box((x,.445,.611),(.74,.417,1.233),tone,.01)
            for i in range(4):
                h=.212+i*.323
                shelf(x,.192,h,.747,tone,.037,.173)
                stock(x,.149,h,.705,medical,i+1)
        if medical:
            for width,height in [(.968,.31),(.31,.968)]:
                box((0.,.468,1.52),(width+.09,.08,height+.09),board,.019)
                box((.0,.366,1.52),(width,.042,height),'39ed8a@lit2',.019)
            for x in [-.31,.31]:
                rod((x,.42,1.854),(x,.42,3.),.006,black)
        else:
            box((0,.381,1.773),(1.001,.073,.726),'ae3427@lac',.023)
            sign((0,.339,1.869),'GEÖFFNET',.142,'ffe6ae@lit2',.847)
            sign((0,.339,1.621),'7 – 23 UHR',.103,'fff9da')
            for x in [-.292,.292]:
                rod((x,.41,2.099),(x,.41,3.),.005,steel)
def chemist(v):market(v,True)


def bike(x,y,h,scale,c,road=False):
    a=V((x,y,h))
    def p(i,k,j=.0):return a+V((i,j,k))*scale
    ink='171a1d'
    for i in [-1,1]:
        t=i*.538
        ring(p(t,.36),.337*scale,.029*scale,ink,(pi*.5,0,0),52)
        ring(p(t,.36),.308*scale,.012*scale,steel,(pi*.5,0,0),52)
        rod(p(t,.36,-.092),p(t,.36,.092),.034*scale,steel)
        for j in range(24):
            q=tau*j/24
            rod(p(t,.36,.066 if j%2 else -.066),p(t+.317*cos(q),.36+.317*sin(q)),.0027*scale,steel,n=5)
        if not road:
            for j in range(22):
                q=tau*j/44-.105
                rod(p(t+.388*cos(q),.36+.388*sin(q)),p(t+.388*cos(q+.144),.36+.388*sin(q+.144)),.013*scale,black,n=7)
    aa=p(-.077,.299);rear=p(-.538,.36);seat=p(-.243,.876)
    head=p(.369,.831);base=p(.407,.688)
    for begin,end,width in [(aa,rear,.016),(rear,seat,.015),(seat,aa,.029),(aa,base,.038),(head,base,.039),(head,seat if road else p(-.132,.509),.023),(base,p(.538,.36),.023)]:
        rod(begin,end,width*scale,c)
    rod(seat,p(-.271,.991),.018*scale,steel)
    ball(p(-.283,1.008),(.149*scale,.074*scale,.033*scale),ink,n=16)
    rod(head,p(.318,1.025),.018*scale,steel)
    rod(p(.318,1.024),p(.449,1.063),.022*scale,black)
    rod(p(.449,1.063,-.216),p(.449,1.063,.216),.016*scale,steel)
    for signum in [-1,1]:
        rod(p(.449,1.063,.196*signum),p(.426,1.047,.286*signum),.023*scale,ink)
        rod(p(-.077,.299,.083*signum),p(-.157*signum,.299+.127*signum,.083*signum),.014*scale,steel)
        box(p(-.157*signum,.299+.127*signum,.099*signum),(.111*scale,.107*scale,.023*scale),black)
        rod(p(-.564,.36+.029*signum,-.062),p(-.077,.299+.101*signum,-.062),.006*scale,black)
    ring(p(-.077,.299,-.063),.099*scale,.013*scale,black,(pi*.5,0,0))
    rod(p(-.077,.299,-.081),p(-.077,.299,.081),.042*scale,steel)
    if not road:
        rod(p(-.984,.735),p(-.282,.735),.014*scale,black)
        for i in [-.901,-.436]:rod(rear,p(i,.733),.011*scale,steel)
        box(p(.691,.832),(.32*scale,.312*scale,.237*scale),oak,.009)
        for j in range(3):box(p(.69,.748+j*.086,-.162),(.33*scale,.015,.035*scale),walnut)
        rod(p(.506,.732),p(.361,.775),.019*scale,steel)
def shopbike(v):
    global front
    shell(('e4c4a4@brick','bcbdaf@lime','abaca5@stone'))
    tracks()
    box((0.,2.74,.436),(2.879,.489,.871),'274846',.023)
    box((0.,2.694,.895),(2.896,.636,.089),oak,.012)
    for i in range(5):
        for j in [-1,0,1]:
            box((.936*j,2.482,.143+i*.154),(.893,.061,.137),'506465@metal',.009)
            box((.936*j,2.439,.164+i*.154),(.417,.038,.023),steel)
    bike(.0,2.266,1.169,1.048,'c38645@metal' if v else '5d8581@lac',True)
    box((0.,2.847,2.658),(2.284,.095,.35),'141b20@mat')
    sign((0.,2.787,2.66),'RADWERK',.251,'feeac8@lit2')
    for s in [-1,1]:
        for j in range(3):
            ring((s*1.336,.473+j*.899,1.67),.343,.029,'252323',(0,pi*.5,0),42)
            ring((s*1.336,.473+j*.899,1.67),.308,.017,steel,(0,pi*.5,0),42)
    front=True
    box((0.,.511,.151),(2.721,.759,.303),walnut,.031)
    box((0.,.501,.318),(2.796,.781,.058),'b2835b@oak')
    bike(.024,.529,.35,1.247,'336677@lac' if v else 'b73422@lac',v)
    sign((0.,.127,.151),'WERKSTATT' if v else 'STADTRÄDER',.173,'f2e7cb')
def florist(v):
    global front
    shell(('9fa187@lime','dce7dc@lime','ceb897@stone'))
    for i in [-1,1]:
        cord(i*.787,1.418,2.546)
    for j in range(3):
        h=.237+j*.822
        shelf(0,2.668,h,2.803,oak,.059,.543)
        for i in range(6):
            shrub(.451*(i-2.5),2.574,h,rnd(.566,.969),pick([wax,'b66042@mat','6a8c77@lac']),j%2 or i%2)
    for j in [-1,1]:
        shrub(1.121*j,1.454,.0,1.823,'b2744b@mat',True)
    front=True
    box((0.,.518,.245),(2.897,.687,.504),oak,.011)
    for j in range(3):
        box((0.,.158,.085+.171*j),(2.883,.062,.157),walnut,.007)
    for i in range(7):
        x=(i-3)*.396
        z=.507
        if (i%2==1)==v:
            box((x,.566,.716),(.372,.384,.428),'4d5a40')
            z+=.426
        shrub(x,.478,z,rnd(.836,1.491),pick(['ddb48f@mat','965440@mat','738d76@lac',wax]),i%3!=0 or v)
    sign((0,.121,.259),'SCHNITTBLUMEN' if v else 'BLUMEN   •   HAUS',.149,'ffedc8',2.336)
    for i in [-1,1]:
        for d in [-1,1]:
            rod((1.079*i,.39+.132*d,2.283),(1.079*i,.407,3.019),.008,walnut)
        shrub(i*1.079,.407,2.26,.916,'865739@mat',True)


def couch(x,y,w,c,seats=2):
    for i in [-1,1]:
        for j in [-1,1]:
            rod((x+i*(w*.5-.124),y+j*.301,.0),(x+i*(w*.5-.142),y+j*.29,.224),.036,walnut,.061)
    box((x,y,.262),(w,.825,.228),c,.071)
    box((x,y+.315,.623),(w,.222,.777),c,.092,(.0,0.,0.))
    for i in [-1,1]:box((x+i*(w*.5-.087),y,.484),(.194,.837,.493),c,.082)
    for i in range(seats):
        span=(w-.386)/seats
        q=x+(i-.5*(seats-1))*span
        box((q,y-.102,.429),(span-.01,.67,.193),c,.072)
        box((q,y+.16,.738),(span-.016,.213,.564),c,.085,(-.136,0,0))
    if w>1.3:
        for i in [-1,1]:
            box((x+i*(w*.5-.426),y-.092,.741),(.424,.151,.426),'d0904a@cloth' if i<0 else 'dfc487@cloth',.073,(-.242,i*.265,.073))
def small_table(x,y,r,z,c=oak):
    rod((x,y,z-.063),(x,y,z),r,c,n=36)
    ring((x,y,z-.012),r,.008,gold,n=40)
    rod((x,y,.041),(x,y,z-.057),.048,black)
    rod((x,y,.0),(x,y,.054),r*.663,black,r*.576,28)
def standing_lamp(x,y,c=gold):
    rod((x,y,.014),(x,y,.04),.231,black,.216,27)
    rod((x,y,.04),(x,y,1.81),.012,c)
    rod((x,y,1.55),(x,y,1.901),.253,'ffe8b7@lit1',.182,28)
    ring((x,y,1.55),.254,.006,c)
    ring((x,y,1.9),.182,.006,c)
    light((x,y,1.49),(x+.136,y,.2),'ffcb8f',17,.29,.29)
def gallery(v):
    global front
    shell(('f3e8d1@lime','ede5d7@lime','d7c6a9@stone'))
    tracks()
    art(0.,1.636,1.859,1.666,2 if v else 1)
    box((-.973,2.911,.493),(.017,.073,.986),black)
    box((.973,2.911,.493),(.017,.073,.986),black)
    box((.0,2.481,.49),(2.102,.467,.116),oak,.009)
    for i in [-1,1]:box((i*.951,2.498,.231),(.06,.388,.458),black)
    for i in [-1,1]:
        light((i*.863,1.162,2.853),(.0,2.998,1.344),'ffe7b9',22.,.231,.194)
    front=True
    if v:
        box((.0,.38,.633),(.658,.674,1.266),'f8f6e8@lime',.017)
        box((.0,.363,1.299),(.55,.559,.062),black)
        for i in range(12):
            q=i*.257
            x=.157*sin(q*2.)
            y=.421+.126*cos(q)
            box((x,y,1.389+i*.083),(.687,.273,.074),gold if i%2 else 'b45d24@metal',.019,(0,-.076,q))
        box((0.,.04,.982),(.334,.039,.22),wax)
        sign((0.,.012,1.045),'FORM   12',.041,'163331')
    else:
        for i in [-1,0,1]:
            h=1.066+.218*cos(i*2.7+.3)
            box((i*.718,.418,.5*h),(.502,.446,h),'f9f4e3@lime',.017)
            ring((i*.718,.413,h+.37),.31,.071,[gold,black,'a6351a@lac'][i+1],(pi*.5,.0,.482*sin(i)),48)
            rod((i*.718,.413,h),(i*.718,.413,h+.33),.014,gold)
            ball((i*.718,.413,h+.36),(.213,.163,.163),gold if i else '324957@lac',n=24)
def hotel(v):
    global front
    shell(('c5b88a@oak','cee0c9@lime','f0e2c6@stone'))
    for i in [-1,1]:
        cord(.974*i,1.671,2.026,1)
        shrub(i*1.14,1.978,.0,1.557,'2e524d@lac')
    if v:
        couch(.0,2.412,1.97,'23575e@sofa')
        art(.0,1.907,1.653,1.036,0,2.932,gold)
    else:
        for i in range(41):
            box(((i-20)*.074,2.963,1.5),(.05,.074,2.98),walnut)
        box((.0,2.864,2.064),(1.796,.088,.736),'203a36@mat',.019)
        sign((.0,2.81,2.171),'HOTEL',.179,'f9d59b@lit2')
        sign((.0,2.81,1.936),'AM KANAL',.171,'f8dfbf@lit1')
        box((.0,1.993,.552),(1.96,.79,1.102),'eee9d9@stone',.034)
        box((.0,1.982,1.141),(2.07,.862,.092),walnut,.022)
        box((-.33,2.027,1.427),(.632,.081,.383),black,.013)
        rod((-.33,2.024,1.191),(-.33,2.024,1.413),.021,steel)
        shrub(.686,2.047,1.203,.526,gold,True)
    front=True
    for i in [-1,1]:
        couch(i*.917,.501,1.053,'45635a@sofa' if v else 'ae6a33@sofa',1)
    small_table(0.,.47,.365,.516)
    shrub(.0,.483,.517,.467,wax,True)
    if not v:
        for q in range(3):
            x=-.973+.113*q
            h=2.492+.163*q
            rod((x,.562,h),(x,.562,3.012),.005,black)
            ball((x,.562,h),(.039,)*3,whitebulb,n=12)
        for q in [-1,1]:
            rod((.317*q,.366,2.341),(.317*q,.366,3.015),.006,black)
        box((0.,.368,2.25),(.887,.065,.331),'213d33@lac')
        sign((0.,.331,2.26),'LOBBY',.18,'efd69d@lit1')


def pc(x,y,z,screen=True):
    box((x,y,z+.014),(.302,.213,.024),black)
    rod((x,y,z+.016),(x,y,z+.312),.022,steel)
    box((x,y,z+.288),(.681,.052,.418),'141719@lac',.011)
    if screen:
        box((x,y-.027,z+.291),(.634,.011,.373),'142c44@lit1')
        box((x-.221,y-.04,z+.291),(.146,.007,.366),'314955@lit1')
        for q in range(8):
            w=rnd(.098,.302)
            box((x-.124+w*.5,y-.046,z+.432-q*.042),(w,.008,.012),pick(['d8edf8@lit1','74a6b3','e5ad6a','5cd0c1']),0)
    box((x,y-.253,z+.021),(.523,.149,.032),'30373e@lac',.011)
    ball((x+.331,y-.241,z+.026),(.034,.059,.022),black,n=16)
def office(v):
    global front
    theme=[('dde2da@lime','b2b7c8@lime','9c9591@cloth'),('bcb59f@lime','889b8b@lime','a69479@oak'),
           ('cbc0a7@brick','e3e3da@lime','cdb499@oak'),('ecd9c0@lime','93a6af@lime','8d8a86@cloth')][v]
    shell(theme)
    for i in [-1,1]:
        box((i*.676,1.582,2.939),(.327,1.696,.075),steel,.019)
        box((i*.676,1.582,2.89),(.291,1.597,.042),whitebulb,.012)
    for i in range(-2,3):box((i*.591,1.471,2.991),(.017,3.01,.018),'a6b1b1@metal')
    for j in range(5):box((.0,j*.593,2.99),(3.001,.016,.018),'a6b1b1@metal')
    if v!=2:
        for i in range(3):
            x=-1.118+.741*i
            box((x,2.654,1.172),(.722,.454,2.34),ash if v==1 else 'a7ada9')
            for j in range(5):
                h=.327+j*.416
                if (i+j*3+v)%4:
                    for m in range(7):
                        q=x+.096*(m-3)
                        box((q,2.356,h),(.084,.187,.357),pick(['7b8182','1d394a','8f532f','e2d7bf','386070','e1dbcd']))
                        box((q,2.26,h+.043),(.073,.008,.134),'e9ede3')
                        ball((q,2.246,h-.077),(.013,.007,.013),black,n=8)
                else:
                    box((x,2.393,h),(.692,.043,.384),wax)
                    box((x,2.358,h),(.198,.023,.021),steel)
                box((x,2.35,h-.198),(.738,.283,.03),'eee8da')
    else:
        art(.0,1.72,2.4,1.376,1)
        couch(-.389,2.43,2.021,'4f756d@cloth')
    shrub(1.089,2.246,.0,1.815,'787674@stone')
    if v==3:
        for i in range(2):
            box((-.861,1.587,.864+i*.43),(.91,.679,.38),'9c9b95@metal')
            box((-.861,1.232,.855+i*.43),(.846,.039,.249),'bfd3d5')
    front=True
    for q in [-1,1]:
        x=q*1.218
        box((x,.432,.354),(.078,.674,.716),steel)
    box((0.,.464,.759),(2.768,.784,.086),[wax,oak,walnut,wax][v],.012)
    for q in [-1,1]:
        if v==2:
            cup(q*.874,.531,.805,wax,.141)
            box((q*.698,.354,.82),(.31,.229,.024),'e7e1d7',.003,(0.,0.,.121*q))
            stool(.816*q,1.089,.436,'3f6358@sofa')
        else:
            pc(q*.632,.564,.805,v!=3 or q==1)
            if q==1 or v==1:
                box((q*.678,.936,.859),(.648,.156,.796),'243d47@cloth',.063)
                box((q*.678,.792,.46),(.663,.456,.144),'243d47@cloth',.05)
                rod((q*.678,.883,.0),(q*.678,.883,.492),.044,steel)
    if v in [1,2]:shrub(.041,.419,.808,.654,'557384',True)
    else:
        cup(-1.178,.256,.802,'bc702a@lac')
        for i in range(4):box((1.12,.34,.83+.037*i),(.212,.301,.036),pick(['fcf4da','385456','372f3b']),.002)
def home(v):
    global front
    shell([('bb8f6e@brick','dbcdb2@lime',oak),('96ae9a@lime','ded7c9@lime',oak),
           ('e9dfbc@lime','feebc6@lime','bfbaa7@stone'),('4a665a@lime','f0dfc7@lime',ash)][v])
    if v==2:
        for i in range(6):
            x=(i-2.5)*.49
            for z,h in [(.41,.818),(2.285,.836)]:
                box((x,2.701,z),(.479,.59,h),'bac5bb@lac' if i!=4 else walnut,.019)
                box((x,2.377,z-.226 if z>1 else z+.226),(.232,.042,.024),gold,.007)
        box((0.,2.66,.864),(2.941,.712,.086),'e8d4af@stone')
        box((0.,2.787,1.851),(2.827,.11,.031),whitebulb)
        for i in range(6):bottle(-1.281+i*.189,2.49,.918,rnd(.263,.41),'3c5a37@glass')
        shrub(.93,2.528,.919,.739,wax)
        rod((.234,2.601,.923),(.234,2.601,1.237),.031,steel)
        ring((.234,2.51,1.236),.096,.022,steel,(0,pi*.5,0))
        box((.219,2.499,.913),(.692,.299,.052),black)
        cord(.0,1.11,2.045)
    elif v==1:
        for j in range(5):
            z=.685+.424*j
            shelf(-.28,2.773,z,2.211,oak)
            books(-.28,2.669,z,2.119)
        couch(-.161,1.821,1.85,'89604a@sofa')
        standing_lamp(1.173,2.17)
    else:
        couch(-.236,2.35,2.186,'496458@cloth' if v==0 else 'dfc99e@sofa',3)
        art(-.236,1.939,1.866,1.327,v//3,2.941,gold)
        standing_lamp(1.131,2.26)
        shrub(-1.19,1.463,.0,1.203,'a35e32@mat')
        cord(-.521,1.611,2.374,1)
    front=True
    if v==2:
        box((.0,.481,.741),(2.384,.722,.096),walnut,.016)
        for q in [-1,1]:
            box((q*.968,.482,.357),(.074,.583,.709),black)
            stool(.661*q,.683,.481,'913523@sofa')
            cup(q*.667,.419,.793)
        shrub(.0,.45,.793,.729,wax,True)
    else:
        small_table(-.454,.589,.532,.485,oak)
        shrub(-.531,.547,.486,.497,wax,v==3)
        cup(-.163,.517,.486)
        if v%2:shrub(1.043,.549,.0,1.49,'bc6839')
        else:
            stool(.717,.473,.419,'955236@sofa')
            shrub(1.126,.603,.0,1.138,wax)
def upper(n):
    if n<4:home(n)
    else:office(n-4)

def stages(i):
    if i<16:[cafe,bookshop,market,chemist,shopbike,florist,gallery,hotel][i%8](i>=8)
    else:upper(i-16)

def render(index):
    global front
    start=time.monotonic()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    matlib.clear();parts.clear();labels.clear()
    random.seed(403155+587*index)
    front=False
    scene=bpy.context.scene
    scene.render.engine='CYCLES'
    scene.cycles.device='CPU'
    scene.render.threads_mode='FIXED'
    scene.render.threads=3
    scene.cycles.samples=samples
    scene.cycles.max_bounces=4
    scene.cycles.diffuse_bounces=2
    scene.cycles.glossy_bounces=2
    scene.cycles.use_denoising=True
    scene.cycles.use_adaptive_sampling=True
    scene.cycles.adaptive_threshold=.055
    scene.cycles.sample_clamp_indirect=4.
    scene.cycles.seed=67998+index
    scene.render.resolution_x=size
    scene.render.resolution_y=size
    scene.render.resolution_percentage=100
    scene.render.image_settings.file_format='PNG'
    scene.render.image_settings.color_mode='RGBA'
    scene.render.image_settings.color_depth='8'
    scene.render.film_transparent=True
    scene.view_settings.view_transform='AgX'
    scene.view_settings.look='AgX - Medium High Contrast'
    scene.view_settings.exposure=.29
    scene.world=bpy.data.worlds.new('Außen')
    scene.world.use_nodes=True
    scene.world.node_tree.nodes['Background'].inputs['Color'].default_value=(.48,.67,.98,1.)
    scene.world.node_tree.nodes['Background'].inputs['Strength'].default_value=.21
    camera=bpy.data.cameras.new('Auslage')
    item=link(bpy.data.objects.new('Aufnahme',camera))
    scene.camera=item
    item.location=(0,-2.4,1.5)
    item.rotation_euler=(pi*.5,0,0)
    camera.lens=28.8
    camera.sensor_width=36.
    camera.clip_start=.08
    stages(index)
    assembly()
    for layer in [False,True]:
        camera.type='ORTHO' if layer else 'PERSP'
        camera.ortho_scale=3.
        # Die Auslage wirft Schatten auf sich selbst. Ihre Bodenabdunklung
        # folgt im Shader dem Blickwinkel, damit sie am Fuß des Möbels bleibt.
        for own,obj in labels:
            obj.hide_render=own and not layer
            obj.visible_camera=layer==own
        scene.render.filepath=str(dest/('%02d_%d.png'%(index,int(layer))))
        bpy.ops.render.render(write_still=True)
    print('FERTIG %02d · %.2f s'%(index,time.monotonic()-start),flush=True)

def pack():
    data=bytearray(struct.pack('<III',0x534e5731,24,size))
    for layer in range(2):
        for i in range(24):
            image=(dest/('%02d_%d.png'%(i,layer))).read_bytes()
            if image[:8]!=b'\x89PNG\r\n\x1a\n' or struct.unpack_from('>II',image,16)!=(size,size):
                raise ValueError('Falsche Auflösung')
            data.extend(struct.pack('<I',len(image)))
            data.extend(image)
    (dest/'zimmer.nord').write_bytes(data)
    print('ZIMMER',len(data))
for code in args[4:]:
    if code=='alle':
        for index in range(24):render(index)
        pack()
    elif code=='packen':pack()
    else:render(int(code))
