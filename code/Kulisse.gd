extends Node3D
# Der C++-Bauer schreibt nach Materialien sortierte Dreiecke und Grundrisse.
var meshes := {}
var kiez=preload("res://code/Kiez.gd").new()
var flotte=preload("res://code/Fuhrpark.gd").new()
var materials := {}
var lichtplan:ImageTexture
var lights_field:ImageTexture
var window_plan:ImageTexture
var desk_ao:ImageTexture
var patina:ImageTexture
var wetter=preload("res://code/Wetter.gd").new()
var obstacles: Array[Rect2] = []
var circles:Dictionary[Rect2,float]={}
var rotunda:Rect2
var crosswalks:Array[Rect2]=[]
var heights:=PackedFloat32Array()
# Normal-, Farb- und Kombikarten. Der Faktor berücksichtigt die mittlere
# Helligkeit des Scans und die in der Geometrie angelegten Farbtöne.
const PHOTOS={
	"asphalt": ["asphalt_04",Vector3(1.87,1.96,2.0),.74,.81,.97,.88],
	"pflaster": ["concrete_pavement_02",Vector3(1.58,1.704,1.87),.98,.86,.848,.48],
	"plattenweg": ["concrete_pavers_02",Vector3(1.62,1.848,2.04),.91,.89,.73,.43],
	"rasen": ["leafy_grass",Vector3(1.475,1.542,2.184),1.05,1.,.773,.735],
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
	# Die nasse Fahrbahn benötigt mehrere Textur- und Lichtabfragen.
	# Wo Cockpit oder Karosserie den Blick verdecken, genügt der Tiefentest.
	if label=="asphalt":m.render_priority=110
	elif label in ["pflaster","mosaik","plattenweg","platte","beton"]:m.render_priority=98
	m.set_shader_parameter("licht",lichtplan)
	m.set_shader_parameter("dach",wetter.roofs)
	m.set_shader_parameter("laternen",lights_field)
	m.set_shader_parameter("auslagen",window_plan)
	m.set_shader_parameter("patina",patina)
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
const PANE=preload("res://code/Fassadenspiegel.gd")
var facade=PANE.new()
var booth=PANE.new()
var fluid=SubViewport.new()
var reflection=Camera3D.new()
var previous=Transform3D.IDENTITY
var refresh:=0.
var showing:=false
var active_water:=-1
# X, Beckenhöhe, Z. Der Kanal nutzt dieselbe Spiegelkamera wie die Parkgewässer.
const WATER_NAMES=["wasser","becken","becken","teich"]
const WATER_PLANES=[Vector3(0.,-1.557,136.),Vector3(0.,.539,-157.),Vector3(-171.5,.489,211.),Vector3(-63.,.2285,-145.)]
var detail_level:=1
var mirror_pos:=Vector3.ZERO
var elements=[]
var silhouettes=[]
var copies_by_name:Dictionary={}
var close_cars=[]
var city_lod=[]
var mirror_blocks=[]
var shadow_groups=[]
const PROFILE_FROM=[32.,44.,62.]
var shadow_mat:=ShaderMaterial.new()
func car_shadow(parent,key:String):
	var caster=shadow_shape(parent,"profil"+("0" if key=="dienst" else key),39.)
	caster.material_override=shadow_mat
	caster.set_meta("basis",shadow_mat)
	parent.set_meta("wurfschatten",caster)
	return caster

func shadow_shape(parent,key:String,distance:float=74.):
	var caster=put(key,Vector3.ZERO,0.,parent)
	caster.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	caster.visibility_range_end=distance
	shadow_groups.append(caster)
	return caster

func cabin_shadows(node):
	if node is GeometryInstance3D:node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for sub in node.get_children():cabin_shadows(sub)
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
		var tile_side=45. if tree else (14. if key in kiez.LIMITS else 73.)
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
			if key not in ["baumrost","streu","unterholz","parkteich","fontaene"] and not key.begins_with("parkauto"):elements.append([key,tf,tf*meshes[key].get_aabb()])
		copies_by_name[key]=copies
		for tile in data:
			var rows=data[tile]
			if key.begins_with("parkauto"):
				for tf in rows:
					var light=put(key)
					light.transform=tf
					light.layers=1
					light.visibility_range_begin=24.
					light.visibility_range_end=PROFILE_FROM[detail_level]
					var far=put("profil"+key.right(1),Vector3.ZERO,0.,light)
					far.layers=1
					far.visibility_range_begin=light.visibility_range_end
					far.visibility_range_end=121.
					far.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					light.set_meta("fern",far)
					light.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					var near=put("parknah"+key.right(1))
					near.transform=tf
					near.layers=1
					near.visibility_range_end=24.
					# Alle drei Entfernungsstufen teilen einen Messpunkt und wechseln
					# dadurch auch beim Blick aus schrägen Winkeln im selben Bild.
					var hull=near.get_aabb().merge(light.get_aabb()).merge(far.get_aabb())
					near.custom_aabb=hull
					light.custom_aabb=hull
					far.custom_aabb=hull
					close_cars.append([near,light,key.right(1),far])
					car_image(near,key.right(1))
			elif key in kiez.LIMITS:
				kiez.scatter(self,key,rows)
			elif tree:
				kiez.avenue(self,rows,key)
				batch(key+"_fern",rows,0.,58.,false)
				groups.back().layers=2
				groups.back().cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
				shadow_groups.append(groups.back())
				batch(key+"_weit",rows,0.,81.,false)
				groups.back().layers=4
			else:
				batch(key,rows,0.,126.)
				if key=="papierkorb":groups.back().layers=2
	print("Stadt • ",elements.size()," platzierte Objekte und ",obstacles.size()," Kollisionsflächen")


func read_name(f:FileAccess) -> String:
	return f.get_buffer(f.get_32()).get_string_from_utf8()

# Aufnahmen aus Werkstatt/Umfeld.gd. In jedem Satz sind vier Orte je
# Tageszeit enthalten. Ein gemeinsames Texturarray für den ganzen Fuhrpark.
var capture_only:=false
var mirror_city=preload("res://code/Spiegelstadt.gd").new()
var streets:Texture2DArray:
	get:return mirror_city.streets
var rooms=preload("res://code/Zimmer.gd").new()
func load_probe()->bool:
	return capture_only or mirror_city.load_probe()

func set_probe(m:ShaderMaterial):
	mirror_city.set_probe(m)

func build()->bool:
	if not rooms.prepare() or not load_probe() or not preload("res://code/Fahrgrund.gd").prepare():return false
	shadow_mat.shader=preload("res://code/Fahrzeugschatten.gdshader")
	var desk=FileAccess.get_file_as_bytes("res://art/pultlicht.nord")
	if desk.size()!=1536*320:return false
	var interior=Image.create_from_data(1536,320,false,Image.FORMAT_R8,desk)
	interior.generate_mipmaps()
	desk_ao=ImageTexture.create_from_image(interior)
	if not wetter.cover_map():return false
	var poles=FileAccess.get_file_as_bytes("res://art/laternen.nord")
	if poles.size()<128*128*16 or poles.size()>128*1024*16 or poles.size()%2048!=0:return false
	var sources=Image.create_from_data(128,poles.size()/2048,false,Image.FORMAT_RGBAF,poles)
	lights_field=ImageTexture.create_from_image(sources)
	var data=FileAccess.get_file_as_bytes("res://art/licht.nord")
	var abrasion=FileAccess.get_file_as_bytes("res://art/abrieb.nord")
	if data.size()!=2048*2048*4 or abrasion.size()!=1024*1024*4:return false
	var plan=Image.create_from_data(2048,2048,false,Image.FORMAT_RGBA8,data)
	plan.generate_mipmaps()
	var light=FileAccess.get_file_as_bytes("res://art/auslagen.nord")
	if light.size()!=2048*2048*2:return false
	var windows=Image.create_from_data(2048,2048,false,Image.FORMAT_RG8,light)
	if windows.generate_mipmaps()!=OK:return false
	window_plan=ImageTexture.create_from_image(windows)
	lichtplan=ImageTexture.create_from_image(plan)
	var pores=Image.create_from_data(1024,1024,false,Image.FORMAT_RGBA8,abrasion)
	pores.generate_mipmaps()
	patina=ImageTexture.create_from_image(pores)
	var f := FileAccess.open("res://art/stadt.nord", FileAccess.READ)
	if not f:return false
	var revision=f.get_32()
	if revision not in [0x4e573035,0x4e573034,0x4e573033]:return false
	if revision>=0x4e573035:
		var lobby=preload("res://code/Empfang.gd").material()
		if not lobby:return false
		materials.halle=lobby
	for i in f.get_32():
		var p := Vector2(f.get_float(),f.get_float())
		var size := Vector2(f.get_float(),f.get_float())
		obstacles.append(Rect2(p-.5*size,size))
		heights.append(f.get_float())
		var radius=f.get_float() if revision>=0x4e573034 else .0
		if radius>.0:
			if radius*2.!=size.x or size.x!=size.y:return false
			circles[obstacles[-1]]=radius
			if radius>10. and heights[-1]>14.:rotunda=obstacles[-1]
		if minf(size.x,size.y)>7. and heights[-1]>8. and heights[-1]<32.:
			var oc=OccluderInstance3D.new()
			var volume=BoxOccluder3D.new()
			if radius>.0:size*=.608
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
			if n<=0 or c<=0 or n*48+c*4>f.get_length()-f.get_position():return false
			var a := []
			a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX] = f.get_buffer(n*12).to_vector3_array()
			a[Mesh.ARRAY_NORMAL] = f.get_buffer(n*12).to_vector3_array()
			a[Mesh.ARRAY_COLOR] = f.get_buffer(n*16).to_color_array()
			a[Mesh.ARRAY_TEX_UV] = f.get_buffer(n*8).to_vector2_array()
			if label=="fernblech":a[Mesh.ARRAY_TEX_UV2]=a[Mesh.ARRAY_TEX_UV]
			a[Mesh.ARRAY_INDEX] = f.get_buffer(c*4).to_int32_array()
			var attrs:=f.get_32()
			if attrs>3 or (attrs&2 and revision<0x4e573035):return false
			if attrs&1:
				if n*16>f.get_length()-f.get_position():return false
				a[Mesh.ARRAY_TANGENT]=f.get_buffer(n*16).to_float32_array()
			if attrs&2:
				if n*8>f.get_length()-f.get_position():return false
				a[Mesh.ARRAY_TEX_UV2]=f.get_buffer(n*8).to_vector2_array()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
			if label!="fernblech":mesh.surface_set_material(j,make_mat(label))
		meshes[key]=mesh
	if not flotte.load_cars(self) or not kiez.setup(self):return false
	for i in 5:
		var profile="profil"+str(i)
		if not profile in meshes:return false
		meshes[profile].surface_set_material(0,flotte.materials.fernlack)
	scatter(f)
	# Die Lage kommt aus dem gleichen C++-Aufruf wie die elf weißen Balken.
	if f.get_length()-f.get_position()>=4:
		var count=f.get_32()
		if count*16>f.get_length()-f.get_position():return false
		for i in count:
			var center=Vector2(f.get_float(),f.get_float())
			var size=Vector2(f.get_float(),f.get_float())
			crosswalks.append(Rect2(center-.5*size,size))
	kiez.finish_avenues(self)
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
	for label in ["foyer","foyernah"]:
		if label not in meshes:continue
		var hall=put(label)
		world_nodes[label]=hall
		hall.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hall.visibility_range_end=68. if label=="foyer" else 35.
	put("wachpult").visibility_range_end=38.
	put("flagge",Vector3(.93,9.97,6.217)).layers=33
	var glow:=put("laternen")
	glow.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lamps.append(glow)
	lamp(Vector3(5.41,3.376,14.61),Color("ffdaa7"),9.,1.62)
	lamp(Vector3(10.39,2.38,9.5),Color("ffe2b7"),5.349,1.1)
	lamp(Vector3(6.39,3.59,2.53),Color("fbdbb5"),7.,1.87)
	small_gate=put("fuss",Vector3(5.5,0,11.816))
	big_gate=put("zufahrt",Vector3(17.743,0,11.795))
	map_details()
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
	sun.directional_shadow_split_1=.133
	sun.shadow_normal_bias=1.38
	sun.shadow_bias=.179
	sun.light_angular_distance=0
	fluid.size=Vector2i(528,297)
	fluid.render_target_update_mode=SubViewport.UPDATE_DISABLED
	add_child(fluid)
	fluid.add_child(reflection)
	reflection.current=true
	reflection.cull_mask=36|256
	reflection.near=.145
	reflection.far=96.
	for mat in ["wasser","becken","teich"]:materials[mat].set_shader_parameter("bild",fluid.get_texture())
	facade.setup(self,"fenster",Vector3(7.,8.75,.04),Vector2(22.4,17.5),Vector2i(640,500),.337,false)
	booth.setup(self,"scheibe",Vector3(10.43,1.84,11.506),Vector2(6.4,2.),Vector2i(512,160),.081,true)
	add_child(wetter)
	wetter.build(self)
	set_time(0.0)
	return true

func reflect_water(cam:Camera3D,dt:float):
	var wet_frame=wetter.regen and wetter.timer<=dt
	var count=facade.shots
	facade.update(self,cam,dt,wet_frame)
	booth.update(self,cam,dt,wet_frame or count!=facade.shots)
	var eye=cam.global_position
	var gap=absf(eye.z-136.)
	var away=(136.-eye.z)*cam.global_basis.z.z
	var next_plane=-1
	if detail_level>0:
		if gap<53. and (gap<19. or away<gap*.76):next_plane=0
		else:
			var best=INF
			for i in range(1,WATER_PLANES.size()):
				var v=WATER_PLANES[i]-eye
				var d=v.length_squared()
				if d>1521. or d>=best:continue
				if d>156.25 and v.normalized().dot(cam.global_basis.z)>.15:continue
				best=d
				next_plane=i
	if next_plane!=active_water:
		if active_water>=0:materials[WATER_NAMES[active_water]].set_shader_parameter("real",0.)
		active_water=next_plane
		showing=active_water>=0
		if showing:materials[WATER_NAMES[active_water]].set_shader_parameter("real",1.)
		refresh=0.
	if not showing:return
	refresh-=dt
	if refresh>0.:return
	refresh=.122 if detail_level==1 else .054
	var mat=materials[WATER_NAMES[active_water]]
	mat.set_shader_parameter("spiegelblick",wetter.capture(cam,reflection,fluid,WATER_PLANES[active_water].y))

func car_image(parent,key:String):
	parent.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	car_shadow(parent,key)
	var clone=put("profil"+("0" if key=="dienst" else key),Vector3.ZERO,0.,parent)
	parent.set_meta("spiegelbild",clone)
	clone.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	clone.layers=32
	clone.visibility_range_end=73.

func map_details():
	for key in world_nodes:
		var shape=world_nodes[key]
		var distant="weit_"+key
		if distant in meshes:
			var aabb=shape.get_aabb()
			var radius=Vector2(aabb.size.x,aabb.size.z).length()*.5
			var far=put(distant)
			far.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			city_lod.append([shape,far,radius])
			shape.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			shadow_shape(self,distant,87.+radius)
			var image=put(distant)
			image.layers=32
			image.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			image.visibility_range_end=88.+radius
			mirror_blocks.append(image)
		elif "spiegel_"+key in meshes:
			var image=put("spiegel_"+key)
			var ground=key in ["strasse","hof","gruen"]
			if ground:shape.layers|=2048
			image.layers=64 if ground else 32
			image.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mirror_blocks.append(image)
	for gate in [small_gate,big_gate]:
		var image=put("spiegel_"+String(gate.name),Vector3.ZERO,0.,gate)
		image.layers=32
		image.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		image.visibility_range_end=65.
	set_buildings(detail_level)

func set_buildings(level:int):
	for pair in city_lod:
		var limit:float=[32.,55.,91.][level]+pair[2]
		pair[0].visibility_range_end=limit
		pair[1].visibility_range_begin=limit
		pair[1].visibility_range_end=[145.,192.,220.][level]+pair[2]
		pair[0].visibility_range_end_margin=0.
		pair[1].visibility_range_begin_margin=0.

func set_detail(level:int):
	for shadow in shadow_groups:shadow.visible=level>0
	detail_level=level
	kiez.detail(level)
	set_buildings(level)
	get_viewport().use_occlusion_culling=true
	booth.hide()
	booth.view.size=Vector2i(1024,320) if level==2 else Vector2i(416,130)
	facade.hide()
	facade.view.size=Vector2i(640,500) if level==2 else Vector2i(384,300)
	fluid.size=Vector2i(832,468) if level==2 else Vector2i(488,275)
	for models in close_cars:
		models[0].visibility_range_end=[14.,22.,32.][level]
		models[1].visibility_range_begin=models[0].visibility_range_end
		models[1].visibility_range_end=PROFILE_FROM[level]
		models[3].visibility_range_begin=PROFILE_FROM[level]
	for m in groups:
		if m.layers in [2,4]:continue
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
	if label.begins_with("spiegel"):
		var mat=ShaderMaterial.new()
		mat.shader=preload("res://code/Spiegel.gdshader")
		materials[label]=mat
		return mat
	if label=="tropfen":
		var water=ShaderMaterial.new()
		water.shader=preload("res://code/Regenglas.gdshader")
		water.render_priority=4
		materials[label]=water
		return water
	if label=="halm":
		var grass=ShaderMaterial.new()
		grass.shader=preload("res://code/Gras.gdshader")
		materials[label]=grass
		return grass
	if label=="ampel":
		var signal_mat=ShaderMaterial.new()
		signal_mat.shader=preload("res://code/Ampel.gdshader")
		materials[label]=signal_mat
		return signal_mat
	if label=="fahrbahnfarbe":
		var line=ShaderMaterial.new()
		line.shader=preload("res://code/Markierung.gdshader")
		line.set_shader_parameter("patina",patina)
		line.set_shader_parameter("licht",lichtplan)
		line.set_shader_parameter("dach",wetter.roofs)
		line.set_shader_parameter("laternen",lights_field)
		line.set_shader_parameter("splitt",preload("res://pbr/asphalt_04_Diffuse.jpg"))
		line.set_shader_parameter("relief",preload("res://pbr/asphalt_04_nor_gl.jpg"))
		materials[label]=line
		return line
	if label=="fernfarbe":
		var city=ShaderMaterial.new()
		city.shader=preload("res://code/Fernsicht.gdshader")
		materials[label]=city
		return city
	if label in ["handschuh","uniformstoff"]:
		var textile=ShaderMaterial.new()
		textile.shader=preload("res://code/Handstoff.gdshader")
		textile.render_priority=-127
		textile.set_shader_parameter("leder",preload("res://pbr/leather_white_nor_gl.jpg"))
		textile.set_shader_parameter("garn",preload("res://pbr/cotton_jersey_nor_gl.jpg"))
		textile.set_shader_parameter("gewebe",preload("res://pbr/cotton_jersey_Diffuse.jpg"))
		textile.set_shader_parameter("plan",lichtplan)
		textile.set_shader_parameter("aermel",label=="uniformstoff")
		materials[label]=textile
		return textile
	if label in ["velours","zierleiste","wurzelholz"]:
		var panel=ShaderMaterial.new()
		panel.shader=preload("res://code/Kabine.gdshader")
		panel.render_priority=-125
		panel.set_shader_parameter("koernung",load("res://pbr/leather_white_nor_gl.jpg"))
		panel.set_shader_parameter("metall",label=="zierleiste")
		panel.set_shader_parameter("holz",label=="wurzelholz")
		panel.set_shader_parameter("plan",lichtplan)
		materials[label]=panel
		return panel
	if label in ["instrumente","bordfunk"]:
		var monitor=ShaderMaterial.new()
		monitor.shader=preload("res://code/Tacho.gdshader")
		monitor.render_priority=-126
		monitor.set_shader_parameter("bild",load("res://art/"+label+".png"))
		monitor.set_shader_parameter("bord",label=="bordfunk")
		monitor.set_shader_parameter("gaenge",preload("res://art/fahrstufe.png"))
		materials[label]=monitor
		return monitor
	if label in ["holz","auflage"]:
		var veneer=ShaderMaterial.new()
		veneer.shader=preload("res://code/Furnier.gdshader")
		var source="wood_table_001" if label=="holz" else "leather_white"
		veneer.set_shader_parameter("farbe",load("res://pbr/"+source+"_Diffuse.jpg"))
		veneer.set_shader_parameter("relief",load("res://pbr/"+source+"_nor_gl.jpg"))
		veneer.set_shader_parameter("arm",load("res://pbr/"+source+"_arm.jpg"))
		veneer.set_shader_parameter("leder",label=="auflage")
		veneer.set_shader_parameter("umgebung",desk_ao)
		materials[label]=veneer
		return veneer
	if label=="scheibe":
		var clear=ShaderMaterial.new()
		clear.shader=preload("res://code/Schutzglas.gdshader")
		clear.set_shader_parameter("stadt",load("res://pbr/"+SPIEGEL[0]+".hdr"))
		clear.set_shader_parameter("abend",load("res://pbr/"+SPIEGEL[1]+".hdr"))
		materials[label]=clear
		return clear
	if label=="funkbild":
		var lcd=ShaderMaterial.new()
		lcd.shader=preload("res://code/Handfunk.gdshader")
		materials[label]=lcd
		return lcd
	if label=="bruenierung":
		var metall=ShaderMaterial.new()
		metall.shader=preload("res://code/Metall.gdshader")
		metall.set_shader_parameter("koernung",load("res://pbr/leather_white_nor_gl.jpg"))
		materials[label]=metall
		return metall
	if label=="strahl":
		var jet=ShaderMaterial.new()
		jet.shader=preload("res://code/Strahl.gdshader")
		materials[label]=jet
		return jet
	if label in ["glasbuero","altglas","wasser","becken","teich"]:
		var window=ShaderMaterial.new()
		if label in ["wasser","becken","teich"]:
			if label=="wasser":window.shader=preload("res://code/Wasser.gdshader")
			else:
				window.shader=preload("res://code/Becken.gdshader")
				window.set_shader_parameter("still",label=="teich")
			window.set_shader_parameter("welle",load("res://pbr/asphalt_04_nor_gl.jpg"))
		else:
			window.shader=preload("res://code/Fenster.gdshader")
			window.set_shader_parameter("modern",float(label=="glasbuero"))
			window.set_shader_parameter("raeume",rooms.atlas)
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
		# Licht auf dem Belag liegt hinter den Kontakt- und Reifenschatten.
		if label=="lichtkegel":lighting.render_priority=-121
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
	if label=="stahl":
		mat.metallic=.4
		mat.roughness=.42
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
		if label=="leser":
			mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	materials[label]=mat
	return mat

func set_time(t:float):
	night=t
	var towards:=Vector3(-.905,.803,.548).lerp(Vector3(.76,.193,.59),t).normalized()
	sun.look_at_from_position(towards*40.0,Vector3.ZERO)
	shadow_mat.set_shader_parameter("sonnenseite",towards)
	for shadow in shadow_groups:
		if shadow.has_meta("basis") and shadow.material_override!=shadow_mat:shadow.material_override.set_shader_parameter("sonnenseite",towards)
	for p in ["velours","zierleiste","uniformstoff","handschuh","wurzelholz"]:materials[p].set_shader_parameter("sonnenseite",towards)
	materials.fernfarbe.set_shader_parameter("sonnenseite",towards)
	materials.fernfarbe.set_shader_parameter("spaet",t)
	sun.light_color=Color("ffebce").lerp(Color("ffd3b3"),t)
	sun.light_energy=lerpf(.859,.418,t)
	environment.ambient_light_color=Color("b8cce4").lerp(Color("99afdd"),t)
	environment.ambient_light_energy=lerpf(.412,.31,t)
	environment.fog_light_color=Color("a7bbce").lerp(Color("867687"),t)
	sky_mat.set_shader_parameter("sonnenseite",towards)
	sky_mat.set_shader_parameter("spaet",t)
	for pool in ["wasser","becken","teich"]:materials[pool].set_shader_parameter("sonnenseite",towards)
	for key in ["halle","tropfen","fahrbahnfarbe","velours","zierleiste","uniformstoff","handschuh","wurzelholz","instrumente","bordfunk","fenster","scheibe","stern","autoglas","lack","glasbuero","altglas","wasser","laub","halm","becken","teich","strahl"]:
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
