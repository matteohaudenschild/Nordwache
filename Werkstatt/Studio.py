"""Neutraler Fotohintergrund für die bearbeitbare Blender-Fassung."""
import bpy
import math
from mathutils import Vector

def set_up(scene):
    # Die Hohlkehle geht tangential in den Boden über. Die Kontur
    # bleibt auch ohne Compositing und bei Kameraschwenks durchgehend.
    floor=bpy.data.objects['Studioboden']
    look=Vector(scene.camera.location)
    look.z=0
    look.normalize()
    across=Vector((look.y,-look.x,0.))
    profile=[(15.,0.),(0.,0.),(-3.825,0.)]
    for i in range(1,49):
        a=.5*math.pi*i/48
        profile.append((-3.825-3.175*math.sin(a),3.175*(1.-math.cos(a))))
    profile.append((-7.,14.))
    pts=[tuple(across*x+look*y+Vector((0.,0.,h))) for y,h in profile for x in (-17.,17.)]
    mesh=floor.data
    mesh.clear_geometry()
    mesh.from_pydata(pts,[],[(i,i+2,i+3,i+1) for i in range(0,len(pts)-2,2)])
    mesh.update()
    for face in mesh.polygons:face.use_smooth=True
    mat=mesh.materials[0]
    mat.use_nodes=True
    shader=mat.node_tree.nodes.get('Principled BSDF')
    shader.inputs['Base Color'].default_value=(.076,.097,.119,1.)
    shader.inputs['Roughness'].default_value=.279
    shader.inputs['Specular IOR Level'].default_value=.36
    scene.world.color=(.119,.151,.19)
    scene.camera.data.lens=54.1
    aim=Vector((.034,.1,.699))
    scene.camera.location=Vector((-5.56,5.132,1.777))
    scene.camera.rotation_euler=(aim-scene.camera.location).to_track_quat('-Z','Y').to_euler()
    for light in list(scene.objects):
        if light.type=='LIGHT':bpy.data.objects.remove(light,do_unlink=True)
    def softbox(name,pos,to,size,height,power,color,rotation=.0):
        data=bpy.data.lights.new(name,'AREA')
        data.shape='RECTANGLE'
        data.size=size
        data.size_y=height
        data.energy=power
        data.color=color
        lamp=bpy.data.objects.new(name,data)
        scene.collection.objects.link(lamp)
        lamp.location=pos
        if name in ('Lichtband rechts','Streiflicht am Dach'):lamp.visible_glossy=False
        lamp.rotation_euler=(Vector(to)-Vector(pos)).to_track_quat('-Z','Y').to_euler()
        if rotation:lamp.rotation_euler.rotate_axis('Z',rotation)
    softbox('Lichtband vorn',(-1.084,3.64,4.26),(0.,.667,.763),4.81,1.202,418,(1.,.945,.84),.154)
    softbox('Fläche links',(-4.448,-.023,3.633),(-.84,-.43,.947),6.215,.586,253,(.81,.939,1.),.015)
    softbox('Streiflicht am Dach',(2.699,-2.61,4.559),(0.,-1.11,1.),4.35,.72,798,(.905,.913,1.),.576)
    softbox('Lichtband rechts',(3.655,2.86,2.86),(.775,.12,1.07),3.998,.532,144,(1.,.968,.946),.05)
    softbox('Aufheller vorn',(-.732,5.396,1.268),(-.128,1.55,.364),3.199,2.671,67,(1.,1.,1.))
    softbox('Rückwand',tuple(look*-3.875+Vector((0,0,3.38))),tuple(look*-6.683+Vector((0,0,1.177))),6.741,2.82,211,(.612,.787,1.))
    scene.view_settings.view_transform='AgX'
    scene.view_settings.look='AgX - Medium High Contrast'
    scene.cycles.samples=48
    scene.cycles.use_adaptive_sampling=True
    scene.cycles.adaptive_threshold=.055
    scene.cycles.sample_clamp_indirect=3.0
    scene.cycles.use_adaptive_sampling=True
    scene.cycles.adaptive_threshold=.055
    scene.cycles.sample_clamp_indirect=3.0
    scene.cycles.max_bounces=10
    scene.render.resolution_x=1800
    scene.render.resolution_y=1080
    scene.render.resolution_percentage=100
