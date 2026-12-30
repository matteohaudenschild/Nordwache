extends SceneTree
# Hauptkamera und Farbmarke springen in jedem Bild. Bei einer verspäteten
# Kamerakopie ist die Marke an der vorherigen Position oder gar nicht im Bild.
const LAYER=1<<17
var g
var camera
var marker=MeshInstance3D.new()
var mat=StandardMaterial3D.new()
var passed:=0
var failed:=0
func _initialize():call_deferred("go")
func check(v:bool,msg:String):
	if v:passed+=1
	else:
		print("FEHLER ",msg)
		failed+=1

func show(i:int,level:int,slot:int):
	var label="%d · Qualität %d · Raster %d"%[i,level,slot]
	g.quality=level
	g.performance.selected=slot
	g.apply_quality()
	var first=i%2==0
	var lens=lerpf(47.,89.,float(i%7)/6.)
	var center=Vector3(10.,0.,0.) if first else Vector3(-5.,.33,1.58)
	var from=center+Vector3(1.,.11,4.7) if first else center+Vector3(-3.2,.36,-2.14)
	camera.look_at_from_position(from,center)
	camera.fov=lens
	var point=center+camera.global_basis.x*(.864 if i%3==0 else -.56)+camera.global_basis.y*.292
	marker.global_position=point
	mat.albedo_color=Color.RED if first else Color.GREEN
	await RenderingServer.frame_post_draw
	var native=root.get_texture().get_image()
	var small=g.raster.get_texture().get_image()
	var output=native.get_size()
	var scaled=Vector2i((Vector2(output)*g.performance.scale()).round())
	var p:Vector2=camera.unproject_position(point)/root.get_visible_rect().size
	var q:Vector2=g.raster.copy.unproject_position(point)/Vector2(scaled)
	check(p.distance_to(q)<.002,label+" Positionsabgleich")
	check(g.raster.output_size()==output,label+" Anzeige in Fenstergröße")
	check(scaled==small.get_size(),label+" 3D-Auflösung")
	check(native.get_size()==output and g.raster.previous==output,label+" stabiles Fenster")
	check(g.raster.copy.global_transform.is_equal_approx(camera.global_transform),label+" Kameraposition")
	check(absf(g.raster.copy.fov-camera.fov)<.001,label+" Öffnungswinkel")
	for pic in [small,native]:
		var pixel=pic.get_pixelv(Vector2i(p*Vector2(pic.get_size())))
		check(pixel.r>.63 and pixel.g<.21 if first else pixel.g>.63 and pixel.r<.21,label+" Marke im selben Bild "+str(pixel))
		var off=pic.get_pixelv(pic.get_size()/2)
		check(absf(off.r-off.g)<.35,label+" freie Mitte")
	await process_frame

func go():
	g=load("res://code/Spiel.gd").new()
	g.test_only=true
	root.add_child(g)
	g.set_process(false)
	g.set_physics_process(false)
	g.ui.visible=false
	camera=g.b.camera
	camera.cull_mask=LAYER
	g.k.environment.fog_enabled=false
	marker.mesh=BoxMesh.new()
	marker.mesh.size=Vector3.ONE*.224
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	marker.material_override=mat
	marker.layers=LAYER
	marker.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(marker)
	var i=0
	for dims in [Vector2i.ZERO,Vector2i(1261,737),Vector2i(1920,1080),Vector2i(928,719)]:
		if dims!=Vector2i.ZERO:
			root.content_scale_mode=Window.CONTENT_SCALE_MODE_VIEWPORT
			root.content_scale_size=dims
			root.content_scale_aspect=Window.CONTENT_SCALE_ASPECT_KEEP
		for j in 3:await process_frame
		for slot in range(g.performance.RATIOS.size()+1):
			for level in [1,2,0]:
				await show(i,level,slot)
				i+=1
	g.queue_free()
	await process_frame
	await process_frame
	check(not root.disable_3d,"Hauptansicht freigegeben")
	print("Bildfläche ",passed," bestanden · ",failed," Fehler")
	quit(1 if failed>0 else 0)
