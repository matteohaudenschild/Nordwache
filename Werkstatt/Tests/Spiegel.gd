extends SceneTree
# Zwei verschiedenfarbige Prüfmarken außerhalb der Hauptkamera zeigen, ob
# die beiden Außenspiegel ihre eigene Straßenseite abbilden.
var score:=0
var problems:=0
var b
var label:=""
const CARS=["dienst","0","1","2","3","4"]
func _initialize():call_deferred("go")
func check(v:bool,msg:String):
	if v:score+=1
	else:
		print("FEHLER ",label," ",msg)
		problems+=1
func test_card(color:Color)->MeshInstance3D:
	var m=MeshInstance3D.new()
	var box=BoxMesh.new()
	box.size=Vector3(.66,.62,.65)
	m.mesh=box
	m.layers=b.flanks.LAYER
	m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color=color
	m.material_override=mat
	b.car.add_child(m)
	return m
func inspect(side:int):
	var f=b.flanks
	var cam=f.lenses[side]
	var view=f.views[side]
	var sign_x=-1. if side==0 else 1.
	var suffix=" links" if side==0 else " rechts"
	var glass=f.sides[side]
	check(glass.get_shader_parameter("eigene_kamera") and glass.get_shader_parameter("spiegelbild")==view.get_texture(),"eigene Textur"+suffix)
	check(b.car.to_local(cam.global_position).x*sign_x>b.motor.half_width,"außen montiert"+suffix)
	var forward=-b.car.global_basis.z
	check(-cam.global_basis.z.dot(forward)<-.8,"Blick nach hinten"+suffix)
	check((b.camera.cull_mask&f.LAYER)==0 and (cam.cull_mask&f.LAYER)!=0,"getrennte Ebenen"+suffix)
	var img=view.get_texture().get_image()
	var center=img.get_pixelv(img.get_size()/2)
	print(label,suffix," ",img.get_size()," ",center)
	check(center.r>.67 and center.g<.35 if side==0 else center.g>.67 and center.r<.35,"Marke im Bild"+suffix)
func go():
	var g=load("res://code/Spiel.gd").new()
	g.test_only=true
	root.add_child(g)
	seed(86)
	b=g.b
	b.test_commands=true
	b.commands=Vector2.ZERO
	g.start(true)
	g._physics_process(1./60.)
	g.set_process(false)
	g.set_physics_process(false)
	var red=test_card(Color.RED)
	var green=test_card(Color.GREEN)
	var f=b.flanks
	b.cockpit=true
	for i in CARS.size():
		var id=CARS[i]
		var depth=1.16 if id=="4" else 2.03
		b.select_car(id)
		b.car_pos=Vector2(-16.,19.08)
		b.car_angle=-PI*.5+.09*(i-2)
		b.enter()
		red.position=Vector3(-b.motor.half_width-1.,.72,depth)
		green.position=Vector3(b.motor.half_width+1.,.72,depth)
		for level in [1,2,0]:
			b.cabin_quality=level
			label=id+" Stufe "+str(level)
			b.update_visuals()
			b.update_view(0.)
			await process_frame
			await process_frame
			await RenderingServer.frame_post_draw
			if level==0:
				check(not f.enabled and not f.shell.visible,"keine zusätzliche Geometrie")
				for mat in f.sides:
					check(mat.get_shader_parameter("spiegelbild")==b.mirrors.get_texture(),"Panorama")
			else:
				check(f.enabled and f.shell.mesh==b.body.mesh and f.shell.visible,"passender Fahrzeugrand")
				check(f.views[0].size.x==(196 if level==1 else 288),"Auflösungswechsel")
				for j in 2:inspect(j)
	print("Spiegelsicht ",score," bestanden · ",problems," Fehler")
	g.queue_free()
	await process_frame
	await process_frame
	quit(0 if problems==0 and score==162 else 1)
