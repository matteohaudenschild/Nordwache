extends Node3D
# Der C++-Bauer schreibt nach Materialien sortierte Dreiecke und Grundrisse.
var meshes := {}
var materials := {}
var lichtplan:ImageTexture
var wetter=preload("res://code/Wetter.gd").new()
var obstacles: Array[Rect2] = []
var heights:=PackedFloat32Array()
# Normal-, Farb- und Kombikarten. Der Faktor berücksichtigt die mittlere
# Helligkeit des Scans und die in der Geometrie angelegten Farbtöne.
const PHOTOS={
	"asphalt": ["asphalt_04",Vector3(1.87,1.96,2.0),.74,.81,.97,.88],
	"pflaster": ["concrete_pavement_02",Vector3(1.58,1.704,1.87),.98,.86,.848,.48],
	"plattenweg": ["concrete_pavers_02",Vector3(1.62,1.848,2.04),.91,.89,.73,.43],
	"rasen": ["leafy_grass",Vector3(1.36,1.81,1.97),1.05,1.,.865,.73],
	"platte": ["concrete_wall_004",Vector3(1.85,1.91,2.18),.58,.85,.85,.14],
	"stein": ["concrete_tile_facade",Vector3(3.38,3.41,3.24),.83,.715,.74,.12],
	"klinker": ["brick_wall_001",Vector3(1.78,1.735,1.69),1.,.915,.61,.255],
	"kies": ["gravel_ground_01",Vector3(1.475,1.51,1.765),.97,.94,.79,.69],
	"rinde": ["bark_platanus",Vector3(1.816,1.945,2.11),1.075,.885,.65,.0],
	"putz": ["white_plaster_02",Vector3(1.494,1.527,1.633),.873,.94,.812,.35],
	"stoff": ["cotton_jersey",Vector3(1.28,1.432,1.55),.66,.974,.96,.0],
	"leder": ["leather_white",Vector3(1.68,1.752,1.96),.981,.912,.941,.0],
	"mosaik": ["pavement_05",Vector3(1.59,1.72,1.95),1.03,.86,.72,.491],
	"beton": ["concrete_wall_004",Vector3(1.47,1.515,1.761),.954,.855,.7,.21]
}
const HIMMEL=["kloofendal_48d_partly_cloudy_puresky","evening_road_01_puresky"]
const SPIEGEL=["german_town_street","modern_evening_street"]
func material_scan(label:String) -> Material:
	var x=PHOTOS[label]
	var m=ShaderMaterial.new()
	m.shader=preload("res://code/Oberflaeche.gdshader")
	m.set_shader_parameter("licht",lichtplan)
	m.set_shader_parameter("strasse",1. if label=="asphalt" else 0.)
	m.set_shader_parameter("nass",{"asphalt":1.,"pflaster":.71,"mosaik":.676,"plattenweg":.737,"platte":.44,"beton":.41}.get(label,0.))
	m.set_shader_parameter("lokal",label in ["leder","stoff","rinde"])
	var path="res://pbr/"+x[0]+"_"
	m.set_shader_parameter("farbe",load(path+"Diffuse.jpg"))
	m.set_shader_parameter("arm",load(path+"arm.jpg"))
	m.set_shader_parameter("relief",load(path+"nor_gl.jpg"))
	for i in 5:m.set_shader_parameter(["pegel","staerke","rauheit","masse","korn"][i],x[i+1])
	materials[label]=m
	return m
var environment := Environment.new()
var sky_mat := ShaderMaterial.new()
var sun := DirectionalLight3D.new()
var small_gate: MeshInstance3D
var big_gate: MeshInstance3D
var night := 0.0
var world_nodes := {}
var lamps: Array = []
var groups=[]
var fluid=SubViewport.new()
var reflection=Camera3D.new()
var previous=Transform3D.IDENTITY
var refresh:=0.
var showing:=false
var detail_level:=1
var mirror_pos:=Vector3.ZERO
var elements=[]
var silhouettes=[]
var copies_by_name:Dictionary={}
var close_cars=[]
func batch(key:String,transforms:Array,lo:float,hi:float,shadows:=true):
	var group=MultiMeshInstance3D.new()
	group.multimesh=MultiMesh.new()
	group.multimesh.transform_format=MultiMesh.TRANSFORM_3D
	group.multimesh.mesh=meshes[key]
	if key in ["baum","linde"]:group.layers=2
	group.multimesh.instance_count=transforms.size()
	group.visibility_range_begin=lo
	group.visibility_range_end=hi
	group.visibility_range_begin_margin=.0
	group.visibility_range_end_margin=.0
	if not shadows:group.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(group)
	for i in transforms.size():
		group.multimesh.set_instance_transform(i,transforms[i])
	groups.append(group)
func scatter(f:FileAccess):
	for i in f.get_32():
		var key=read_name(f)
		var data={}
		var tree=key in ["baum","linde"]
		var tile_side=45. if tree else 73.
		var copies=[]
		for j in f.get_32():
			var p=Vector3(f.get_float(),f.get_float(),f.get_float())
			var yaw=f.get_float()
			var scl=Vector3(f.get_float(),f.get_float(),f.get_float())
			var tf=Transform3D(Basis(Vector3.UP,yaw).scaled(scl),p)
			var tile=Vector2i(floori(p.x/tile_side),floori(p.z/tile_side))
			if not tile in data:data[tile]=[]
			data[tile].append(tf)
			copies.append(tf)
			elements.append([key,tf,tf*meshes[key].get_aabb()])
		copies_by_name[key]=copies
		for tile in data:
			var rows=data[tile]
			if key.begins_with("parkauto"):
				for tf in rows:
					var light=put(key)
					light.transform=tf
					light.layers=17
					light.visibility_range_begin=24.
					light.visibility_range_end=121.
					light.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					var near=put("parknah"+key.right(1))
					near.transform=tf
					near.layers=17
					near.visibility_range_end=24.
					close_cars.append([near,light])
			elif tree:
				batch(key,rows,0.,39.)
				batch(key+"_fern",rows,39.,72.,false)
				groups.back().layers=2
				batch(key+"_weit",rows,72.,149.,false)
				var trees=groups.back()
				trees.layers=2
				batch(key+"_weit",rows,0.,81.,false)
				groups.back().layers=4
			else:
				batch(key,rows,0.,126.)
				if key=="papierkorb":groups.back().layers=2
	print("Stadt • ",elements.size()," platzierte Objekte und ",obstacles.size()," Kollisionsflächen")


func read_name(f:FileAccess) -> String:
	return f.get_buffer(f.get_32()).get_string_from_utf8()

func build():
	var data=FileAccess.get_file_as_bytes("res://art/licht.nord")
	var plan=Image.create_from_data(2048,2048,false,Image.FORMAT_RGBA8,data)
	plan.generate_mipmaps()
	lichtplan=ImageTexture.create_from_image(plan)
	var f := FileAccess.open("res://art/stadt.nord", FileAccess.READ)
	assert(f != null)
	var version := f.get_32()
	assert(version == 0x4e573033)
	for i in f.get_32():
		var p := Vector2(f.get_float(),f.get_float())
		var size := Vector2(f.get_float(),f.get_float())
		obstacles.append(Rect2(p-.5*size,size))
		heights.append(f.get_float())
		if minf(size.x,size.y)>7. and heights[-1]>8. and heights[-1]<32.:
			var oc=OccluderInstance3D.new()
			var volume=BoxOccluder3D.new()
			volume.size=Vector3(size.x-.28,heights[-1]-.23,size.y-.28)
			oc.position=Vector3(p.x,heights[-1]*.5,p.y)
			oc.occluder=volume
			add_child(oc)
	for i in f.get_32():
		var key := read_name(f)
		var mesh := ArrayMesh.new()
		for j in f.get_32():
			var label := read_name(f)
			var n := f.get_32()
			var c := f.get_32()
			var a := []
			a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX] = f.get_buffer(n*12).to_vector3_array()
			a[Mesh.ARRAY_NORMAL] = f.get_buffer(n*12).to_vector3_array()
			a[Mesh.ARRAY_COLOR] = f.get_buffer(n*16).to_color_array()
			a[Mesh.ARRAY_TEX_UV] = f.get_buffer(n*8).to_vector2_array()
			a[Mesh.ARRAY_INDEX] = f.get_buffer(c*4).to_int32_array()
			if f.get_32():
				a[Mesh.ARRAY_TANGENT]=f.get_buffer(n*16).to_float32_array()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
			mesh.surface_set_material(j,make_mat(label))
		meshes[key]=mesh
	scatter(f)
	f.close()
	for key in meshes:
		if key.left(1) in ["B","H","Q","R"] or key=="wasser":
			var group=put(key)
			world_nodes[key]=group
			if key!="wasser":
				group.visibility_range_end=0. if key in ["Q_Ufer","Q_Park","R_West","R_Ost"] else 206.
				if key.left(1)=="R":group.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				silhouettes.append([group,group.get_aabb()])
			else:
				group.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				group.layers=8
	for key in ["botschaft","strasse","stadt","park","gruen","hof","detail","umfeld"]:
		if key in meshes:
			world_nodes[key]=put(key)
	put("flagge",Vector3(.93,9.97,6.217))
	var glow:=put("laternen")
	glow.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lamps.append(glow)
	lamp(Vector3(5.41,3.376,14.61),Color("ffdaa7"),9.,1.62)
	lamp(Vector3(10.39,2.38,9.5),Color("ffe2b7"),5.349,1.1)
	lamp(Vector3(6.39,3.59,2.53),Color("fbdbb5"),7.,1.87)
	small_gate=put("fuss",Vector3(5.5,0,11.816))
	big_gate=put("zufahrt",Vector3(17.743,0,11.795))
	var we := WorldEnvironment.new()
	we.environment=environment
	environment.background_mode=Environment.BG_SKY
	environment.sky=Sky.new()
	sky_mat.shader=preload("res://code/Himmel.gdshader")
	sky_mat.set_shader_parameter("panoramatag",load("res://pbr/"+HIMMEL[0]+".hdr"))
	sky_mat.set_shader_parameter("panoramaabend",load("res://pbr/"+HIMMEL[1]+".hdr"))
	environment.sky.sky_material=sky_mat
	environment.sky.radiance_size=Sky.RADIANCE_SIZE_64
	environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	environment.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
	environment.fog_enabled=true
	environment.fog_mode=Environment.FOG_MODE_DEPTH
	environment.fog_depth_begin=26
	environment.fog_depth_end=193
	environment.fog_depth_curve=1.675
	environment.fog_density=1.
	environment.fog_sky_affect=.0
	add_child(we)
	add_child(sun)
	sun.shadow_enabled=true
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance=60
	sun.directional_shadow_split_1=.32
	sun.shadow_normal_bias=1.38
	sun.shadow_bias=.179
	sun.light_angular_distance=0
	fluid.size=Vector2i(528,297)
	fluid.render_target_update_mode=SubViewport.UPDATE_DISABLED
	add_child(fluid)
	fluid.add_child(reflection)
	reflection.current=true
	reflection.cull_mask=5
	reflection.near=.145
	reflection.far=96.
	materials.wasser.set_shader_parameter("bild",fluid.get_texture())
	add_child(wetter)
	wetter.build(self)
	set_time(0.0)

func reflect_water(cam:Camera3D,dt:float):
	var eye=cam.global_position
	var gap=absf(eye.z-136.)
	var away=(136.-eye.z)*cam.global_basis.z.z
	var active=detail_level>0 and gap<53. and (gap<19. or away<gap*.76)
	if active!=showing:
		showing=active
		materials.wasser.set_shader_parameter("real",1. if active else 0.)
	if not active:
		refresh=0.
		return
	refresh-=dt
	if refresh>0.:return
	refresh=.122 if detail_level==1 else .054
	var face=-cam.global_basis.z
	reflection.global_position=Vector3(eye.x,-3.114-eye.y,eye.z)
	reflection.look_at(reflection.global_position+Vector3(face.x,-face.y,face.z))
	reflection.fov=cam.fov
	fluid.render_target_update_mode=SubViewport.UPDATE_ONCE

func set_detail(level:int):
	detail_level=level
	get_viewport().use_occlusion_culling=true
	fluid.size=Vector2i(832,468) if level==2 else Vector2i(488,275)
	for models in close_cars:
		models[0].visibility_range_end=[14.,22.,32.][level]
		models[1].visibility_range_begin=models[0].visibility_range_end
	for m in groups:
		if m.layers==4:continue
		if m.visibility_range_begin>=70.:m.visible=level>0
		if m.visibility_range_begin==0. and m.visibility_range_end<50.:
			m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if level>0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wetter.apply()

func put(key:String,pos:=Vector3.ZERO,angle:=0.0,parent:Node3D=null) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh=meshes[key]
	if parent == null: parent=self
	parent.add_child(m)
	m.name=key
	m.position=pos
	m.rotation.y=angle
	return m

func make_mat(label:String) -> Material:
	if label in materials: return materials[label]
	if label in PHOTOS:return material_scan(label)
	if label=="bruenierung":
		var metall=ShaderMaterial.new()
		metall.shader=preload("res://code/Metall.gdshader")
		metall.set_shader_parameter("koernung",load("res://pbr/leather_white_nor_gl.jpg"))
		materials[label]=metall
		return metall
	if label in ["glasbuero","altglas","wasser"]:
		var window=ShaderMaterial.new()
		if label=="wasser":
			window.shader=preload("res://code/Wasser.gdshader")
			window.set_shader_parameter("welle",load("res://pbr/asphalt_04_nor_gl.jpg"))
		else:
			window.shader=preload("res://code/Fenster.gdshader")
			window.set_shader_parameter("modern",float(label=="glasbuero"))
		window.set_shader_parameter("stadt",load("res://pbr/"+SPIEGEL[0]+".hdr"))
		window.set_shader_parameter("abend",load("res://pbr/"+SPIEGEL[1]+".hdr"))
		materials[label]=window
		return window
	if label=="laub":
		var tree=ShaderMaterial.new()
		tree.shader=preload("res://code/Blatt.gdshader")
		tree.set_shader_parameter("blatt",load("res://art/laub.png"))
		materials[label]=tree
		return tree
	if label in ["schein","lichtkegel"]:
		var lighting=ShaderMaterial.new()
		lighting.shader=preload("res://code/Licht.gdshader")
		lighting.set_shader_parameter("kern",2.3 if label=="schein" else 0.)
		materials[label]=lighting
		return lighting
	if label in ["fenster","autoglas","fahne","stern","lack"]:
		var shader_mat := ShaderMaterial.new()
		if label=="fahne":
			shader_mat.shader=preload("res://code/Stoff.gdshader")
			shader_mat.set_shader_parameter("motiv",load("res://art/fahne.png"))
		elif label=="stern":
			shader_mat.shader=preload("res://code/Raster.gdshader")
			shader_mat.set_shader_parameter("raster",load("res://art/stern.png"))
		else:
			shader_mat.shader=preload("res://code/Lack.gdshader") if label=="lack" else preload("res://code/Glas.gdshader")
			if label!="lack":shader_mat.set_shader_parameter("wagen",1.0 if label=="autoglas" else 0.0)
			shader_mat.set_shader_parameter("stadt",load("res://pbr/"+SPIEGEL[0]+".hdr"))
			shader_mat.set_shader_parameter("abend",load("res://pbr/"+SPIEGEL[1]+".hdr"))
		materials[label]=shader_mat
		return shader_mat
	var mat:=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.vertex_color_is_srgb=true
	mat.roughness=.84
	if label.begins_with("spiegel"):
		mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.texture_repeat=false
	elif label=="stahl":
		mat.metallic=.4
		mat.roughness=.42
	elif label=="scheibe":
		mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color=Color(1,1,1,.29)
		mat.cull_mode=BaseMaterial3D.CULL_DISABLED
		mat.roughness=.13
	elif label=="licht" or label=="signal":
		mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	elif label!="base":
		mat.albedo_texture=load("res://art/"+label+".png")
		mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		if label in ["shade","logo","laub","schacht"]:
			mat.cull_mode=BaseMaterial3D.CULL_DISABLED
			if label=="shade":
				mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
				mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
			else:
				mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				mat.alpha_scissor_threshold=.4
		if label in ["display","leser"]:
			mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	materials[label]=mat
	return mat

func set_time(t:float):
	night=t
	var towards:=Vector3(-.905,1.09,.46).lerp(Vector3(.76,.193,.59),t).normalized()
	sun.look_at_from_position(towards*40.0,Vector3.ZERO)
	sun.light_color=Color("fff1d9").lerp(Color("ffd3b3"),t)
	sun.light_energy=lerpf(.795,.361,t)
	environment.ambient_light_color=Color("bdcfe3").lerp(Color("98afe9"),t)
	environment.ambient_light_energy=lerpf(.436,.328,t)
	environment.fog_light_color=Color("a7bbce").lerp(Color("867687"),t)
	sky_mat.set_shader_parameter("sonnenseite",towards)
	sky_mat.set_shader_parameter("spaet",t)
	if "wasser" in materials:materials["wasser"].set_shader_parameter("sonnenseite",towards)
	for key in ["fenster","stern","autoglas","lack","glasbuero","altglas","wasser","laub"]:
		if key in materials: materials[key].set_shader_parameter("spaet",t)
	for key in PHOTOS:
		if key in materials:materials[key].set_shader_parameter("spaet",t)
	for light in lamps: light.visible=t>.42
	wetter.apply()

func lamp(pos:Vector3,tint:Color,radius:float,power:float):
	var bulb:=OmniLight3D.new()
	add_child(bulb)
	bulb.position=pos
	bulb.light_color=tint
	bulb.light_energy=power
	bulb.omni_range=radius
	bulb.omni_attenuation=1.65
	bulb.shadow_enabled=false
	lamps.append(bulb)
