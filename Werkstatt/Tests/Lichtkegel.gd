extends SceneTree
# Das originale Lichtvolumen über einer neutralen Messfläche. Positionen
# werden vom Kameramodell auf das ausgelesene Farbbild projiziert.
const LIGHT=preload("res://code/Fahrlicht.gd")
const FLEET=preload("res://code/Fuhrpark.gd")
var stage=SubViewport.new()
var lens=Camera3D.new()
var light=LIGHT.new()
var ground=MeshInstance3D.new()
var checks=0
var failures=0
var shots=0
var minimum=255
var maximum=0
var rays=0

func _initialize():call_deferred("go")
func check(v:bool,msg:String):
	checks+=1
	if not v:
		failures+=1
		if failures<=9:print("FEHLER ",msg)

func go():
	stage.size=Vector2i(516,900)
	stage.own_world_3d=true
	stage.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(stage)
	stage.add_child(lens)
	lens.near=.35
	lens.far=32.
	lens.fov=65.
	lens.current=true
	lens.look_at_from_position(Vector3(.0,20.,-6.),Vector3(.0,.0,-6.),Vector3.FORWARD)
	ground.mesh=BoxMesh.new()
	ground.mesh.size=Vector3(26.,.06,29.)
	ground.position=Vector3(.0,-.049,-6.)
	var plain=StandardMaterial3D.new()
	plain.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	plain.albedo_color=Color.BLACK
	ground.material_override=plain
	stage.add_child(ground)
	var pores=Image.create(8,8,false,Image.FORMAT_RGBA8)
	pores.fill(Color(.5,.23,.5,.5))
	var k={"flotte":FLEET.new(),"patina":ImageTexture.create_from_image(pores)}
	light.build(k,stage,"dienst",true)
	light.visible=true
	await process_frame
	for id in ["dienst","0","1","2","3","4"]:
		light.fit(k,id)
		await test(id)
	print("%d Lichtproben · Mitte %d…%d · %d Bilder"%[rays,minimum,maximum,shots])
	print("Lichtkegel ",checks-failures," bestanden · ",failures," Fehler")
	stage.queue_free()
	await process_frame
	await process_frame
	quit(1 if failures>0 else 0)

func shot(value:Vector4,reach:=19.,wet:=.0,tail:=.0)->Image:
	light.mat.set_shader_parameter("zustand",value)
	light.mat.set_shader_parameter("frei",Vector3.ONE*reach)
	light.mat.set_shader_parameter("licht",Vector4(1.,wet,1.,tail))
	await process_frame
	await RenderingServer.frame_post_draw
	var pic=stage.get_texture().get_image()
	pic.convert(Image.FORMAT_RGBA8)
	shots+=1
	return pic

func read(pic:Image,x:float,z:float)->int:
	var p=Vector2i(lens.unproject_position(Vector3(x,ground.position.y+.03,-z)))
	rays+=1
	return pic.get_pixelv(p).r8

func test(id:String):
	var full=await shot(Vector4.ONE)
	var barrier=await shot(Vector4.ONE,7.)
	var left=await shot(Vector4(1.,0.,1.,1.))
	var right=await shot(Vector4(.0,1.,1.,1.))
	var off=await shot(Vector4.ZERO)
	var brake=await shot(Vector4.ONE,19.,1.,1.)
	var rear=await shot(Vector4(1.,1.,.0,1.),19.,1.,1.)
	ground.position.y=.05
	var raised=await shot(Vector4.ONE)
	ground.position.y=-.049
	var center=read(full,.0,7.63)
	minimum=mini(minimum,center)
	maximum=maxi(maximum,center)
	check(center>36 and read(full,.0,1.58)==0,id+" Licht vor der Haube "+str(center))
	check(read(full,1.27,12.)>read(full,-1.27,12.)+4,id+" asymmetrische Ausleuchtung")
	check(read(left,-.67,6.)>read(left,.67,6.)+12,id+" linker Brennpunkt")
	check(read(right,.93,6.)>read(right,-.93,6.)+12,id+" rechter Brennpunkt")
	check(read(left,.0,6.)>9 and read(right,.0,6.)>9,id+" Überlappung")
	check(read(barrier,.71,5.18)>29,id+" vor dem Hindernis")
	check(read(brake,-.64,-3.)>read(full,-.64,-3.)+13,id+" Stopplicht")
	check(read(rear,.65,-3.)>read(rear,-.65,-3.)+17,id+" Ausfall hinten")
	var passed=true
	var behind=0
	for i in 27:
		for j in 121:
			var x=(i-13)*.167
			var z=j*.165-3.98
			if read(raised,x,z)>0 or read(off,x,z)>0:passed=false
			if z>7.23:behind=maxi(behind,read(barrier,x,z))
	check(passed,id+" erhöhte Fläche und beschädigte Lampen")
	check(behind==0,id+" kein Leuchten hinter der Schranke "+str(behind))
