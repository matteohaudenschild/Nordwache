# Blender 4.5 LTS. Die Kurven und Polster bleiben in der Blend-Datei editierbar.
# --background --factory-startup --python-exit-code 1 --python Foyer.py -- <Projekt> <Ziel>
import bpy, math, sys, struct
from math import sin, cos, pi, tau
from pathlib import Path
from mathutils import Vector, Matrix
from collections import defaultdict
import numpy as np

args=sys.argv[sys.argv.index('--')+1:]
root=Path(args[0])
path=Path(args[1])
path.mkdir(exist_ok=True,parents=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
sc=bpy.context.scene
sc.name='Empfang'
sc.unit_settings.system='METRIC'
def paint(name,code,kind):
    m=bpy.data.materials.new(name)
    m['ton']=code
    m['art']=kind
    srgb=[int(code[a:a+2],16)/255 for a in range(0,6,2)]
    rgb=[((v+.055)/1.055)**2.4 for v in srgb]
    m.use_nodes=True
    shader=m.node_tree.nodes.get('Principled BSDF')
    shader.inputs['Base Color'].default_value=(*rgb,1.)
    shader.inputs['Roughness'].default_value={2:.28,3:.42,5:.72,6:.232}.get(kind,.54)
    shader.inputs['Metallic'].default_value=1. if kind in (6,2) else .0
    m.diffuse_color=(*rgb,1.)
    return m

gold=paint('Gebürstetes Messing','e9bb70',6)
frames=paint('Palisander','bc9776',3)
feet=paint('Bronzefarbener Fuß','7d6651',2)
green=paint('Smaragd • Bezug','305b56',5)
side=paint('Smaragd • Seiten','234442',5)
cord=paint('Einfassung','456a5c',5)
sand=paint('Kissen','c19b67',5)
def link(obj,mat):
    obj.data.materials.append(mat)
    sc.collection.objects.link(obj)
    return obj

# Subpixelkontur aus der bestehenden zweisprachigen Schildergrafik. Dunkle
# Zeichen und helle Wappen sind getrennt. Löcher bleiben echte Innenkonturen.
def outlines(file,light=False):
    image=bpy.data.images.load(str(root/'art'/(file+'.png')))
    image.colorspace_settings.name='Non-Color'
    w,h=image.size
    raw=np.empty(w*h*4,dtype=np.float32)
    image.pixels.foreach_get(raw)
    red=raw.reshape(h,w,4)[:,:,0]
    value=np.pad((red-.57) if light else (.53-red),1,constant_values=-1.)
    pos=value>0.
    crossing=(pos[1:,1:]!=pos[:-1,1:]) | (pos[1:,1:]!=pos[1:,:-1]) | (pos[1:,1:]!=pos[:-1,:-1])
    corners={}
    edges=defaultdict(list)
    def edge(p,q):
        a,b=sorted((p,q))
        key=(a,b)
        if key not in corners:
            u=float(value[a[1],a[0]])
            v=float(value[b[1],b[0]])
            t=min(.988,max(.012,u/(u-v)))
            corners[key]=Vector((a[0]+t*(b[0]-a[0])-.5-w*.5,a[1]+t*(b[1]-a[1])-.5-h*.5))
        return key
    for y,x in zip(*np.where(crossing)):
        x=int(x)
        y=int(y)
        pts=[(x,y),(x+1,y),(x+1,y+1),(x,y+1)]
        cut=[edge(a,b) for a,b in zip(pts,pts[1:]+pts[:1]) if pos[a[1],a[0]]!=pos[b[1],b[0]]]
        if len(cut)==4:
            mid=sum(value[y+v,x+u] for u,v in [(0,0),(1,0),(0,1),(1,1)])>0
            if mid!=pos[y,x]:cut=cut[1:]+cut[:1]
        for i in range(0,len(cut),2):
            a,b=cut[i:i+2]
            edges[a].append(b)
            edges[b].append(a)
    def reduce(line,slack):
        if len(line)<=2:return line
        a=line[0]
        u=line[-1]-a
        length=max(.001,u.length)
        score,where=max((abs(u.cross(line[i]-a))/length,i) for i in range(1,len(line)-1))
        if score<=slack:return [a,line[-1]]
        return reduce(line[:where+1],slack)[:-1]+reduce(line[where:],slack)
    contours=[]
    done=set()
    for start in edges:
        if start in done:continue
        parent=None
        here=start
        poly=[]
        while here not in done:
            done.add(here)
            poly.append(corners[here])
            a,b=edges[here]
            parent,here=here,b if a==parent else a
        if here!=start:raise ValueError('Kontur nicht geschlossen')
        if len(poly)<7:continue
        mark=max(range(len(poly)),key=lambda i:(poly[i]-poly[0]).length_squared)
        tol=.89 if light else .65
        pts=reduce(poly[:mark+1],tol)[:-1]+reduce(poly[mark:]+poly[:1],tol)[:-1]
        if len(pts)>2:contours.append(pts)
    return w,h,contours

def sign(file,p,sx,sy,d,bevel,bright=False):
    w,h,rings=outlines(file,bright)
    text=bpy.data.curves.new(file,'CURVE')
    text.dimensions='2D'
    text.resolution_u=1
    text.fill_mode='BOTH'
    text.extrude=d*.5
    text.bevel_depth=bevel
    text.bevel_resolution=0
    for ring in rings:
        piece=text.splines.new('POLY')
        piece.points.add(len(ring)-1)
        for q,a in zip(piece.points,ring):
            q.co=(a.x*sx/w,a.y*sy/h,0.,1.)
        piece.use_cyclic_u=True
        piece.use_smooth=False
    item=link(bpy.data.objects.new(file,text),gold)
    item.location=(p[0],-p[2],p[1])
    item.rotation_euler=(pi*.5,0,0)
    item['rueckwand']=p[2]-.5*d+.0001
    print(file,w,h,len(rings),sum(len(s) for s in rings),'Konturpunkte',flush=True)
    return item

sign('botschaft',(7.,1.926,-5.772),5.961,.974,.024,.0027)
sign('wappen',(7.,2.858,-5.767),.815,.815,.034,.003,True)
# Ein Modul hat einen Holzrahmen, zwei lose Polster und umlaufende Keder.
# Das örtliche X zeigt nach hinten, Y entlang der Bank, Z nach oben.
def cushion(o,w,shade,trim,bevel,angles=(0.,0.,0.),segments=3):
    bpy.ops.mesh.primitive_cube_add(size=1,location=o)
    ob=bpy.context.object
    ob.name=trim
    ob.data.materials.append(shade)
    ob.dimensions=w
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    ob.rotation_euler=angles
    if bevel>0:
        rim=ob.modifiers.new('Rundung','BEVEL')
        rim.segments=segments
        rim.width=bevel
        rim.harden_normals=True
        for p in ob.data.polygons:p.use_smooth=True
        normal=ob.modifiers.new('Flächennormalen','WEIGHTED_NORMAL')
        normal.keep_sharp=True
    return ob
def seam(parent,z,hx,hy,r,thread):
    data=bpy.data.curves.new('Einfassung','CURVE')
    data.dimensions='3D'
    data.bevel_depth=.0032
    data.bevel_resolution=0
    data.fill_mode='FULL'
    line=data.splines.new('POLY')
    line.points.add(4*5-1)
    for i in range(20):
        corner=i//5
        a=(corner+(i%5)/4.)*pi*.5
        x=(hx-r)*(1 if corner in [0,3] else -1)
        y=(hy-r)*(1 if corner in [0,1] else -1)
        line.points[i].co=(x+cos(a)*r,y+sin(a)*r,z,1)
    line.use_cyclic_u=True
    line.use_smooth=True
    ob=link(bpy.data.objects.new('Keder',data),thread)
    ob.parent=parent

def chair(cx,y,side_sign):
    tilt=.142
    for a in [-1,1]:
        for b in [-1,1]:
            cushion((cx+a*.361,y+b*.371,.132),(.048,.048,.221),feet,'Bein',.004,(0,a*.065,b*.05),1)
            cushion((cx+a*.356,y+b*.371,.047),(.049,.049,.043),gold,'Fußkappe',.002,segments=1)
    cushion((cx,y,.227),(.89,.904,.078),frames,'Rahmen',.021,segments=2)
    cushion((cx,y,.296),(.874,.875,.104),side,'Unterbau',.03,segments=2)
    cushion((cx+.39,y,.618),(.126,.91,.806),side,'Rücken',.052,(0,tilt,0))
    for a in [-1,1]:
        cushion((cx-.032,y+a*.392,.475),(.816,.131,.488),side,'Armlehne',.043,(0,-.045,0.))
        batten=cushion((cx-.042,y+a*.395,.718),(.821,.137,.061),frames,'Armauflage',.025,(0,-.045,0.),2)
        seam(batten,-.012,.413,.069,.023,feet)
    seat=cushion((cx-.099,y,.415),(.729,.66,.171),green,'Sitzpolster',.069,(0.,.043,0.),4)
    seam(seat,.039,.368,.33,.079,cord)
    back=cushion((cx+.248,y,.702),(.191,.674,.632),green,'Lehnenpolster',.083,(.016,tilt*1.32,0.),4)
    pillow=cushion((cx+.07,y+side_sign*.119,.671),(.166,.365,.36),sand,'Zierkissen',.072,(side_sign*.185,.377,-side_sign*.243),4)
for i in [-1,1]:chair(13.661,2.973+i*.942,i)
def table():
    for z,r,h,c,count in [(.056,.249,.06,feet,24),(.255,.043,.384,gold,16),(.457,.304,.062,frames,28),(.477,.305,.008,gold,28)]:
        bpy.ops.mesh.primitive_cylinder_add(vertices=count,radius=r,depth=h,location=(13.537,2.973,z))
        t=bpy.context.object
        t.name='Beistelltisch'
        t.data.materials.append(c)
        for part in t.data.polygons:part.use_smooth=len(part.vertices)==4
table()

def export():
    bpy.context.view_layer.update()
    deps=bpy.context.evaluated_depsgraph_get()
    stream=bytearray()
    indices=[]
    vertex={}
    to_world=Matrix.Rotation(-pi*.5,4,'X')
    def index(p,n,mat):
        key=struct.pack('<ffffffI',*p,*n,(mat['art']<<24)|int(mat['ton'],16))
        if key not in vertex:
            vertex[key]=len(vertex)
            stream.extend(key)
        return vertex[key]
    for o in sc.objects:
        if o.type not in {'MESH','CURVE'}:continue
        obj=o.evaluated_get(deps)
        mat=o.data.materials[0]
        m=obj.to_mesh()
        m.calc_loop_triangles()
        world=to_world@obj.matrix_world
        rotation=world.to_3x3().inverted_safe().transposed()
        pos=[world@v.co for v in m.vertices]
        back=o.get('rueckwand',-100.)
        before=len(indices)
        for t in m.loop_triangles:
            if max(pos[j].z for j in t.vertices)<back:continue
            if t.area<1e-10:continue
            for k in [0,2,1]:
                n=(rotation@m.corner_normals[t.loops[k]].vector).normalized()
                indices.append(index(pos[t.vertices[k]],n,mat))
        if back>-100.:print(o.name,(len(indices)-before)//3,'Dreiecke')
        obj.to_mesh_clear()
    with (path/'Foyer.nord').open('wb') as f:
        f.write(struct.pack('<III',0x534e4631,len(vertex),len(indices)))
        f.write(stream)
        f.write(np.asarray(indices,dtype='<u4').tobytes())
    print('Foyer',len(vertex),'Ecken,',len(indices)//3,'Dreiecke')
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(path/'Foyer.blend'),compress=True)
export()
