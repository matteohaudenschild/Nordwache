extends SceneTree
# Zwei unbeleuchtete Wände mit derselben Farbe. Nur die räumliche
# Nähe darf einen Unterschied machen, weder die Sonne noch die Uhrzeit.
const LAYER=1<<17
var g
var camera
var passed:=0
var failed:=0
var stand=Node3D.new()

func _initialize():call_deferred("go")
func check(v:bool,msg:String):
	if v:passed+=1
	else:
		print("FEHLER ",msg)
		failed+=1

func wall(pos:Vector3,size:Vector3):
	var m=MeshInstance3D.new()
	m.mesh=BoxMesh.new()
	m.mesh.size=size
	m.layers=LAYER
	m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.position=pos
	var mat=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color=Color(.734,.734,.734)
	m.material_override=mat
	stand.add_child(m)

func probe(x:float,img:Image)->float:
	var target=stand.global_position+Vector3(x,0.,0.)
	var p=Vector2i(camera.unproject_position(target)*Vector2(img.get_size())/root.get_visible_rect().size)
	var result:=.0
	for dy in range(-23,24):
		for dx in range(-1,2):
			result+=img.get_pixel(p.x+dx,p.y+dy).g
	return result/141.

func read(use_light:bool,offset:float):
	g.ambient.visible=use_light
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var img=root.get_texture().get_image()
	return Vector2(probe(-offset,img),probe(-offset*22.,img))

func run(d:float,fov:float,pitch:float):
	var msg="d %.1f fov %.1f pitch %.1f"%[d,fov,pitch]
	stand.position=Vector3(0.,0.,-d)
	camera.position=Vector3(-d*.156,pitch*d,0.)
	camera.look_at(stand.position)
	camera.fov=fov
	var near=.0105*(d+.87)
	var flat=await read(false,near)
	var real=await read(true,near)
	print(msg," vorher ",flat," nachher ",real)
	check(flat.x>.56 and absf(flat.x-flat.y)<.019,msg+" gleichmäßige Referenz")
	check(absf(flat.y-real.y)<.014,msg+" Wand bleibt hell")
	if d<40.:
		check(real.x>=flat.x*.48 and flat.x-real.x>.014,msg+" Schatten in der Ecke")
	else:check(absf(real.x-flat.x)<.009,msg+" Abstand")
	if d<2.:
		var repeat=await read(true,near)
		check(repeat.distance_to(real)<.002,msg+" stabiler Winkelversatz")

func go():
	g=load("res://code/Spiel.gd").new()
	g.test_only=true
	root.add_child(g)
	g.set_process(false)
	g.set_physics_process(false)
	g.ui.visible=false
	camera=g.b.camera
	check((camera.cull_mask & g.ambient.LAYER)!=0,"Hauptansicht")
	for other in [g.b.rear_cam,g.k.booth.rear,g.k.facade.rear,g.k.wetter.reflected]+g.monitors.cameras:
		check((other.cull_mask & g.ambient.LAYER)==0,"Nebenkamera "+str(other.name))
	for i in [1,0,2,1,2]:
		g.configure_view(i)
		check(g.ambient.visible==(i==2),"Qualität "+str(i))
	g.objective.set_shader_parameter("direkt",true)
	g.k.environment.fog_enabled=false
	camera.cull_mask=LAYER|g.ambient.LAYER
	g.add_child(stand)
	wall(Vector3(0.,0.,-.5),Vector3(126.,92.,1.))
	wall(Vector3(.5,0.,.39),Vector3(1.,92.,.78))
	for d in [1.124,3.8,11.,57.]:
		for fov in [44.,77.]:
			for pitch in [-.123,.0,.27]:await run(d,fov,pitch)
	print("Nahlicht ",passed," bestanden · ",failed," Fehler")
	g.queue_free()
	await process_frame
	await process_frame
	quit(1 if failed>0 else 0)
