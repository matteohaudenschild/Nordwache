extends SceneTree
# Eine Prüfmarke ist nur für die Spiegelkamera sichtbar. Der Kegel
# soll auch aus schrägen Winkeln genau die Fläche im Hauptbild treffen.
var g
var b
var k
var marker
var material
var passed:=0
var failed:=0
func _initialize():call_deferred("go")
func check(v:bool,msg:String):
	if v:passed+=1
	else:
		print("FEHLER ",msg)
		failed+=1
func present():
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
func inspect(plane,point:Vector3,offset:Vector3):
	var eye=point+offset
	b.camera.look_at_from_position(eye,point)
	b.camera.fov=49.
	var mirrored=Vector3(eye.x,eye.y,2.*point.z-eye.z)
	marker.layers=256 if plane.moving else 32
	marker.global_position=point+(point-mirrored)*.64
	marker.scale=Vector3.ONE*(.36 if plane.moving else 1.46)
	var title=("Wachraum" if plane.moving else "Büros")+" "+str(k.detail_level)+" "+str(offset)
	var read=[]
	for col in [Color.RED,Color.GREEN]:
		material.albedo_color=col
		k.reflect_water(b.camera,.55)
		await present()
		check(plane.strength>.83 and absf(plane.material.get_shader_parameter("spiegelung")-plane.strength)<.001,title+" aktiv")
		var pos=plane.rear.unproject_position(point)
		var center=plane.rear.unproject_position(plane.center)
		var capture=plane.view.get_texture().get_image()
		check(center.distance_to(Vector2(capture.get_size())*.5)<.004,title+" Bildmitte auf Wand")
		check(pos.distance_to(plane.rear.unproject_position(marker.global_position))<.003,title+" Strahl")
		var pixel=capture.get_pixelv(Vector2i(pos))
		check(pixel.r>.63 and pixel.g<.36 if col==Color.RED else pixel.g>.63 and pixel.r<.36,title+" Marke im Spiegel")
		var screen=root.get_texture().get_image()
		read.append(screen.get_pixelv(screen.get_size()/2))
	print(title," ",read[0]," → ",read[1])
	check(read[0].r-read[1].r>.057 and read[1].g-read[0].g>.057,title+" Marke im Hauptbild")
	var calls=plane.shots
	for j in 3:k.reflect_water(b.camera,.009)
	check(plane.shots==calls,title+" verzögerte Wiederholung")
	b.camera.look_at(eye+Vector3.BACK)
	k.reflect_water(b.camera,.46)
	check(plane.shots==calls and plane.strength==.0,title+" abgewandt")
func go():
	g=load("res://code/Spiel.gd").new()
	g.test_only=true
	root.add_child(g)
	seed(86)
	b=g.b
	k=g.k
	b.test_commands=true
	b.commands=Vector2.ZERO
	g.start(true)
	g._physics_process(1./60.)
	g.set_process(false)
	g.set_physics_process(false)
	g.ui.visible=false
	g.handset.visible=false
	g.kit.visible=false
	marker=MeshInstance3D.new()
	marker.mesh=BoxMesh.new()
	material=StandardMaterial3D.new()
	material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	marker.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	marker.material_override=material
	k.add_child(marker)
	b.car_pos=Vector2(-13.,21.)
	b.update_visuals()
	for level in [1,2]:
		g.configure_view(level)
		for a in [-1.,0.,1.]:
			await inspect(k.facade,Vector3(9.47,8.52,.04),Vector3(3.12*a,-6.84,8.13))
			await inspect(k.booth,Vector3(9.72,1.61,11.506),Vector3(1.032*a,.07,2.104))
		marker.visible=false
		var desk=k.booth
		b.camera.look_at_from_position(Vector3(10.,1.68,9.78),desk.center)
		k.reflect_water(b.camera,.5)
		check(desk.strength==.0,"klarer Blick von innen")
		b.camera.look_at_from_position(Vector3(10.,1.68,16.),desk.center)
		k.reflect_water(b.camera,.5)
		var calls=desk.shots
		k.set_time(1.-k.night)
		k.reflect_water(b.camera,.001)
		check(desk.shots==calls+1,"neue Lichtstimmung sofort")
		check((desk.rear.cull_mask & b.body.layers)!=0,"Dienstwagen bei Außenansicht erfasst")
		check((k.wetter.reflected.cull_mask & b.wheels[0].layers)!=0,"Reifen auf nassem Boden")
		marker.visible=true
	g.configure_view(0)
	var total=k.booth.shots+k.facade.shots
	k.reflect_water(b.camera,.8)
	check(k.booth.strength==.0 and k.facade.strength==.0 and total==k.booth.shots+k.facade.shots,"schnelle Grafikstufe")
	print("Fenster ",passed," bestanden · ",failed," Fehler")
	g.queue_free()
	await process_frame
	await process_frame
	quit(0 if failed==0 and passed==141 else 1)
