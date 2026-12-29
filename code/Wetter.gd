extends Node3D
var k
var showers=MultiMeshInstance3D.new()
var streak=ShaderMaterial.new()
var glass=SubViewport.new()
var reflected=Camera3D.new()
var proxies=[]
var regen:=false
var timer:=0.

func build(world):
	k=world
	var q=QuadMesh.new()
	streak.shader=preload("res://code/Regen.gdshader")
	q.material=streak
	q.size=Vector2.ONE
	var drops=MultiMesh.new()
	drops.transform_format=MultiMesh.TRANSFORM_3D
	drops.use_custom_data=true
	drops.mesh=q
	drops.instance_count=2872
	drops.custom_aabb=AABB(Vector3(-320,-87,-320),Vector3(640,274,640))
	var rng=RandomNumberGenerator.new()
	rng.seed=739104
	for i in drops.instance_count:
		drops.set_instance_transform(i,Transform3D.IDENTITY)
		drops.set_instance_custom_data(i,Color(rng.randf(),rng.randf(),rng.randf(),rng.randf()))
	showers.multimesh=drops
	showers.layers=2
	showers.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(showers)
	showers.visible=false
	glass.size=Vector2i(424,236)
	glass.render_target_update_mode=SubViewport.UPDATE_DISABLED
	add_child(glass)
	glass.add_child(reflected)
	reflected.current=true
	reflected.near=.127
	reflected.far=78.
	reflected.cull_mask=20
	# Einfache Fassaden und ferne Baumkronen für die Spiegelung. Die Fahrbahn
	# selbst kommt in diesem Durchgang nicht vor.
	var matte=StandardMaterial3D.new()
	matte.vertex_color_use_as_albedo=true
	matte.roughness=.83
	for key in k.world_nodes:
		if key[0] in ["R","H","B"] or key in ["strasse","wasser","gruen","hof"]:continue
		var m=k.put(key,Vector3.ZERO,0.,self)
		m.name="Spiegel_"+key
		m.layers=16
		m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.visibility_range_end=121. if key!="Q_Park" else 0.
		var mesh=m.mesh
		for surf in mesh.get_surface_count():
			var mat=mesh.surface_get_material(surf)
			if mat is ShaderMaterial and mat.shader==preload("res://code/Oberflaeche.gdshader"):
				m.set_surface_override_material(surf,matte)
		proxies.append(m)
	for key in k.PHOTOS:
		if key in k.materials:k.materials[key].set_shader_parameter("nassbild",glass.get_texture())
	apply()

func apply():
	showers.visible=regen
	var level=k.detail_level
	showers.multimesh.visible_instance_count=[1126,2208,2872][level]
	glass.size=[Vector2i(320,180),Vector2i(464,261),Vector2i(768,432)][level]
	var real=regen and level>0
	for obj in proxies:obj.visible=real
	for key in k.PHOTOS:
		if key not in k.materials:continue
		var mat=k.materials[key]
		mat.set_shader_parameter("regen",1. if regen else 0.)
		mat.set_shader_parameter("spiegel",1. if real else 0.)
	streak.set_shader_parameter("staerke",1. if regen else 0.)
	k.sky_mat.set_shader_parameter("regen",1. if regen else 0.)
	k.environment.fog_depth_end=([111.,146.,158.] if regen else [137.,184.,212.])[level]
	k.environment.fog_depth_begin=([14.,20.,25.] if regen else [24.,37.,51.])[level]
	if regen:
		k.sun.light_energy=lerpf(.291,.201,k.night)
		k.sun.light_color=Color("d4deeb").lerp(Color("f9d1c3"),k.night)
		k.environment.fog_light_color=Color("9faebd").lerp(Color("4a5368"),k.night)
		k.environment.ambient_light_color=Color("bfd2e3").lerp(Color("a2b3de"),k.night)
		k.environment.ambient_light_energy=lerpf(.536,.295,k.night)
	if not real:glass.render_target_update_mode=SubViewport.UPDATE_DISABLED
	timer=0.

func run(camera,dt:float,inside:bool):
	if not regen:return
	streak.set_shader_parameter("innen",float(inside))
	if k.detail_level==0:return
	timer-=dt
	if timer>0.:return
	timer=.114 if k.detail_level==1 else .054
	var face=-camera.global_basis.z
	var eye=camera.global_position
	reflected.global_position=Vector3(eye.x,-eye.y-.036,eye.z)
	reflected.look_at(reflected.global_position+Vector3(face.x,-face.y,face.z))
	reflected.fov=camera.fov
	glass.render_target_update_mode=SubViewport.UPDATE_ONCE
