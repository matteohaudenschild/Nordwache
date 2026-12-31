extends SceneTree
# Originale C++-Scheibe mit den beiden Reglern der Gummilippen. Die
# Messkamera prüft dasselbe Material bei allen drei Qualitätsstufen.
const WIPE=preload("res://art/wischfeld.png")
const drops=preload("res://art/glasregen.png")
const ORIGIN=Vector3(0.,1.182,-.6355)
const NORMAL=Vector3(.0,-.82892,.55937)
var g
var b
var k
var pane=SubViewport.new()
var observer=Camera3D.new()
var cover=MeshInstance3D.new()
var checks=0
var failures=0
var frames=0
var probes=0

func _initialize():call_deferred("go")
func check(v:bool,msg:String):
	checks+=1
	if not v:
		failures+=1
		if failures<=9:print("FEHLER ",msg)

func go():
	g=load("res://code/Spiel.gd").new()
	g.test_only=true
	root.add_child(g)
	seed(86)
	g.start(true)
	g.set_physics_process(false)
	g.set_process(false)
	b=g.b
	k=g.k
	g.visible=false
	b.test_commands=true
	b.commands=Vector2.ZERO
	b.walkers.clear()
	b.guest_pos=Vector2(490.,490.)
	b.street_cars.clear()
	k.wetter.regen=true
	k.set_time(.0)
	b.car_pos=Vector2(-16.,20.92)
	b.car_angle=-PI*.5
	b.enter()
	b.cockpit=true
	b.speed=14.32
	for i in 45:b.step(1./60.)
	calibrate()
	shelter()
	verify_tick()
	setup()
	await process_frame
	for i in [0,1,2]:await test(i)
	print("Glasregen ",checks-failures," bestanden · ",failures," Fehler · ",frames," Bilder · ",probes," Geometrieproben")
	plane_end()
	await process_frame
	await process_frame
	quit(1 if failures>0 else 0)

func calibrate():
	var ref=WIPE.get_image()
	var worst=.0
	var outside=0
	var total=0
	var area=Vector2(ref.get_size())
	for j in 2:
		var origin=Vector2(b.wipers[j].position.x,.0)
		for step in range(3,218):
			var angle=.021+1.515*step/220.
			for i in range(1,107):
				var u=.079+.602*i/107.
				var p=origin+Vector2(u,.044).rotated(angle)
				var px=Vector2i(((p/Vector2(1.632,.991))+Vector2(.5,.0))*area)
				var stamp=ref.get_pixelv(px)
				var byte=stamp.r8 if j==0 else stamp.g8
				if byte>252:outside+=1
				var a=.021+1.515*(.5-.5*cos(TAU*byte/504.))
				var delta=absf(sin(a-angle))*u
				worst=maxf(worst,delta)
				total+=1
	probes+=total
	print("Wischer ",total," · Kantenfehler ",worst*1000.," mm · Fehlstellen ",outside)
	check(outside==0 and worst<.0044,"Besen deckt Freiwischfeld")
	check(drops.get_image().has_mipmaps(),"Tropfen in der Ferne")

func shelter():
	var glass=TriangleMesh.new()
	check(glass.create_from_faces(k.meshes["frontscheibe"].get_faces()),"Glasfläche")
	var miss=0
	var eye=Vector3(-.373,1.143,.138)
	var canopy=TriangleMesh.new()
	check(canopy.create_from_faces(k.meshes["cockpit"].get_faces()),"Dach")
	for sign in [-1.,1.]:
		for i in 43:
			for j in 37:
				var p=Vector3(sign*.843,.962+.351*j/36.,-.233+.481*i/42.)
				if glass.intersect_segment(eye,p+(p-eye).normalized()*.13).is_empty():miss+=1
				probes+=1
	check(miss==0,"Seitenglas "+str(miss))
	miss=0
	for i in 83:
		for j in 51:
			var p=Vector3(-.561+1.122*i/82.,1.388+j*.002,-.224)
			var q=p+(p-eye).normalized()*.27
			if glass.intersect_segment(eye,q).is_empty() and canopy.intersect_segment(eye,q).is_empty():miss+=1
			probes+=1
	check(miss==0,"Dachkante "+str(miss))

func verify_tick():
	var initial=b.rain_flow
	check(initial.z>.01 and initial.w>.0,"Fahrtwind")
	b.rain_time=1079.991
	b.rain_flow.x=.00001
	b.rain_flow.z=.00001
	b.step(1./60.)
	b.interpolate_car(.5,Vector3.ZERO)
	var actual:Vector4=k.materials.tropfen.get_shader_parameter("lauf")
	var time:float=k.materials.tropfen.get_shader_parameter("offset")
	check(actual.distance_to(b.rain_flow-.5*b.rain_delta)<.00001,"Zwischenbild")
	check(absf(time+.00066667)<.0001,"Zeitüberlauf "+str(time))
	b.speed=-4.23
	b.motor.gear=-1
	b.step(1./60.)
	check(b.rain_delta.z>.0 and b.rain_delta.y>.0,"Rückwärtsfahrt")
	k.wetter.regen=false
	var stop=b.rain_flow
	for i in 9:b.step(1./60.)
	check(b.rain_flow==stop,"Regenende")
	k.wetter.regen=true

func setup():
	pane.size=Vector2i(1264,768)
	pane.own_world_3d=true
	pane.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(pane)
	pane.add_child(observer)
	observer.current=true
	observer.environment=Environment.new()
	observer.environment.background_mode=Environment.BG_COLOR
	observer.environment.background_color=Color.BLACK
	observer.near=.04
	observer.far=7.
	observer.projection=Camera3D.PROJECTION_ORTHOGONAL
	observer.size=.991
	observer.look_at_from_position(ORIGIN+NORMAL*.71,ORIGIN)
	cover.mesh=k.meshes["frontscheibe"]
	cover.material_override=k.materials.tropfen
	pane.add_child(cover)

func plane_end():
	pane.queue_free()

func shot(t:float,wet:=true,side:=false,flow:=.0)->Image:
	if side:
		var p=Vector3(-.749,1.166,-.089)
		observer.look_at_from_position(p+Vector3(.434,-.124,.0),p)
	else:
		observer.look_at_from_position(ORIGIN+NORMAL*.71,ORIGIN)
	var mat=k.materials.tropfen
	mat.set_shader_parameter("hub",t)
	mat.set_shader_parameter("nass",wet)
	mat.set_shader_parameter("offset",.465)
	mat.set_shader_parameter("lauf",Vector4(.0,.017,flow,.476))
	await process_frame
	await RenderingServer.frame_post_draw
	var pic=pane.get_texture().get_image()
	pic.convert(Image.FORMAT_RGBA8)
	frames+=1
	return pic

func box(pic:Image,id:int)->PackedByteArray:
	var rect=[Rect2i(296,367,101,107),Rect2i(838,367,101,107),Rect2i(325,110,239,78),Rect2i(413,295,407,171)][id]
	var tile=pic.get_region(rect)
	tile.convert(Image.FORMAT_L8)
	return tile.get_data()

func diff(a:Image,bm:Image,id:int)->Vector2:
	var pixels=box(a,id)
	var src=box(bm,id)
	var sum=0.
	var bright=0.
	for i in pixels.size():
		var change=absi(int(pixels[i])-int(src[i]))
		sum+=change
		if change>46:bright+=1.
	return Vector2(sum/pixels.size(),bright/pixels.size())

func test(level:int):
	k.set_detail(level)
	k.wetter.apply()
	var prefix="Stufe "+str(level)
	var plain=await shot(.0,false)
	var fresh=await shot(.321)
	var late=await shot(.672)
	var far=await shot(.0,false,true)
	var bead=await shot(.0,true,true)
	var slide=await shot(.0,true,true,.256)
	for i in 2:
		var a=diff(plain,fresh,i)
		var d=diff(plain,late,i)
		print(prefix," Feld ",i," · frisch ",a," · neu ",d)
		check(a.y<d.y*.6 and d.y>.005,prefix+" Freiwischen "+str(i))
	var over=diff(fresh,late,2)
	var salt=diff(plain,late,2)
	check(over.x<.067 and salt.x>1.3,prefix+" Oberkante "+str([over,salt]))
	var side=diff(bead,far,3)
	var flow=diff(bead,slide,3)
	print(prefix," Seite ",side," · Fluss ",flow)
	check(side.y>.003,prefix+" Seitenansicht")
	check((flow.x<.001 if level==0 else flow.x>.28),prefix+" Wasserlauf")
