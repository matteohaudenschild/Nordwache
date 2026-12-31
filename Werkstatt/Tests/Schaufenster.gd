extends SceneTree
# Prüft die zwei menschlich sichtbaren Ebenen getrennt von der Zuordnung
# im Stadtmodell. Ein roter Streifen hinten und ein blauer in der Auslage
# liefern auf beiden Renderern ausmessbare Tiefen ohne Referenzbild.
var checks=0
var errors=0
func check(ok:bool,msg:String):
	checks+=1
	if not ok:
		errors+=1
		print("FEHLER ",msg)
func _initialize():
	call_deferred("go")
func catalogue():
	var f=FileAccess.open("res://art/zimmer.nord",FileAccess.READ)
	check(f and f.get_32()==0x534e5731 and f.get_32()==24 and f.get_32()==512,"Katalog")
	var fingerprints={}
	for i in 48:
		var encoded=f.get_buffer(f.get_32())
		var image=Image.new()
		check(image.load_png_from_buffer(encoded)==OK and image.get_size()==Vector2i(512,512),"Ebene "+str(i))
		var hash_ctx=HashingContext.new()
		hash_ctx.start(HashingContext.HASH_SHA256)
		hash_ctx.update(image.get_data())
		var key=hash_ctx.finish().hex_encode()
		check(not key in fingerprints,"Doppelte Ebene "+str(i))
		fingerprints[key]=i
		if i<24:continue
		image.convert(Image.FORMAT_RGBA8)
		var data=image.get_data()
		var shown=0
		for j in range(3,data.size(),4):
			if data[j]>160:shown+=1
		check(shown>900 and shown<217000,"Freistellung %d, %d Pixel"%[i,shown])
	check(f.get_position()==f.get_length(),"Datenende")
func sample_at(field:PackedByteArray,p:Vector3)->Vector2:
	var x=floori(4.*(p.x+256.))
	var z=floori(4.*(p.z+231.))
	if x<0 or x>=2048 or z<0 or z>=2048:return Vector2.ZERO
	var i=(z*2048+x)*2
	var f=Vector2(field[i],field[i+1])/255.
	return f*f
func topology(k):
	var field=FileAccess.get_file_as_bytes("res://art/auslagen.nord")
	check(field.size()==8388608,"Lichtplan")
	var count=0
	var different={}
	var entrances={}
	var width_error=.0
	var lamps=0
	var inside=0
	var ok=0
	var good=0
	var low=0
	for key in k.meshes:
		var mesh=k.meshes[key]
		for part in mesh.get_surface_count():
			var m=mesh.surface_get_material(part)
			if not m in [k.materials.glasbuero,k.materials.altglas]:continue
			var a=mesh.surface_get_arrays(part)
			var points=a[Mesh.ARRAY_VERTEX]
			var normals=a[Mesh.ARRAY_NORMAL]
			var colors=a[Mesh.ARRAY_COLOR]
			for i in range(0,points.size(),4):
				var tag=roundi(colors[i].a*255.)
				var id=tag%32
				different[id]=true
				if tag>=32:entrances[id]=true
				count+=1
				# Nach dem Import kann die zweite Ecke schon die Diagonale
				# sein. Beide Abmessungen unabhängig von der Folge lesen.
				var lo=points[i]
				var hi=lo
				for j in range(i+1,i+4):
					lo=lo.min(points[j])
					hi=hi.max(points[j])
				var size=hi-lo
				var w=Vector2(size.x,size.z).length()
				var h=size.y
				width_error=maxf(width_error,maxf(absf(colors[i].r*5.-w),absf(colors[i].g*5.-h)))
				if id>=16:continue
				lamps+=1
				var p=(lo+hi)*.5
				var n=normals[i]
				var q=p+n
				if absf(q.x)>255.7 or absf(q.z-25.)>255.7:continue
				inside+=1
				var lux=sample_at(field,q)
				var tint=lux.y/maxf(lux.x+lux.y,.0001)
				if lux.x+lux.y>.098:ok+=1
				if absf(tint-[.06,.22,.52,.953,.33,.495,.645,.084][id%8])<.089:good+=1
				if sample_at(field,p-n).length()<lux.length()*.13:low+=1
	print("%d Scheiben, davon %d Auslagen, %d im Lichtplan, %d hell, %d Farbtemperaturen, %d Schatten"%[count,lamps,inside,ok,good,low])
	print(different.size()," Motive, ",entrances.size()," Türen, Maßfehler bis %.2f mm"%(width_error*1000.))
	check(count>14400 and different.size()==24 and entrances.size()>=16,"Verteilung")
	check(width_error<.0201,"Fenstergrößen")
	check(inside>430 and ok>=inside*.992,"Auslagenlicht vor dem Haus")
	check(good>=inside*.98 and low>=inside*.982,"Farbe und Richtung")
	check(k.materials.altglas.get_shader_parameter("raeume")==k.rooms.atlas and k.materials.glasbuero.get_shader_parameter("raeume")==k.rooms.atlas,"Gemeinsamer Katalog")
	check(k.materials.pflaster.get_shader_parameter("auslagen")==k.window_plan,"Beleuchtung am Gehweg")

func test_panel(k):
	var data=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=PackedVector3Array([Vector3(-1.5,-1.5,0),Vector3(1.5,-1.5,0),Vector3(1.5,1.5,0),Vector3(-1.5,1.5,0)])
	data[Mesh.ARRAY_NORMAL]=PackedVector3Array([Vector3.BACK,Vector3.BACK,Vector3.BACK,Vector3.BACK])
	var size=Color(.6,.6,.5,.0)
	data[Mesh.ARRAY_COLOR]=PackedColorArray([size,size,size,size])
	data[Mesh.ARRAY_TEX_UV]=PackedVector2Array([Vector2(0,1),Vector2.ONE,Vector2(1,0),Vector2.ZERO])
	data[Mesh.ARRAY_INDEX]=PackedInt32Array([0,2,1,0,3,2])
	var panel=MeshInstance3D.new()
	panel.mesh=ArrayMesh.new()
	panel.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	panel.layers=512
	panel.position=Vector3(0.,77.,0.)
	var mat=k.materials.altglas.duplicate()
	var back=Image.create_empty(256,256,false,Image.FORMAT_RGBA8)
	back.fill(Color.BLACK)
	back.fill_rect(Rect2i(121,36,14,92),Color.RED)
	var front=Image.create_empty(256,256,false,Image.FORMAT_RGBA8)
	front.fill(Color.TRANSPARENT)
	front.fill_rect(Rect2i(121,140,14,100),Color.BLUE)
	back.generate_mipmaps()
	front.generate_mipmaps()
	var pages:Array[Image]=[]
	for i in 48:pages.append(front if i>=24 else back)
	var atlas=Texture2DArray.new()
	check(atlas.create_from_images(pages)==OK,"Messtextur")
	mat.set_shader_parameter("raeume",atlas)
	mat.set_shader_parameter("spaet",1.)
	panel.material_override=mat
	k.add_child(panel)
	return panel
func centroid(pic:Image)->Vector2:
	pic.resize(272,154,Image.INTERPOLATE_BILINEAR)
	pic.convert(Image.FORMAT_RGBA8)
	var pixels=pic.get_data()
	var total=Vector2.ZERO
	var sums=Vector2.ZERO
	for y in range(39,118,2):
		for x in range(48,224):
			var i=4*(y*272+x)
			var r=pixels[i]
			var g=pixels[i+1]
			var b=pixels[i+2]
			var weight=Vector2(maxi(0,r-maxi(g,b)-27),maxi(0,b-maxi(g,r)-27))
			total+=weight
			sums+=weight*(x+.5)
	if total.x<50 or total.y<50:return Vector2(-1,-1)
	return sums/total
func parallax(k,eye,panel):
	eye.cull_mask=512
	eye.fov=47.
	eye.near=.1
	k.environment.fog_enabled=false
	k.environment.background_mode=Environment.BG_COLOR
	k.environment.background_color=Color.BLACK
	k.environment.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
	var movement=[]
	var error=.0
	var valid=true
	var sharp=.0
	var jitter=.0
	var previous=Vector2.ZERO
	# Die Messung skaliert das Bild auf 272 × 154. Das Fenster kann
	# abweichen. Maßstab aus echtem Seitenverhältnis und vertikalem
	# Öffnungswinkel berechnen, unabhängig vom getesteten Shader.
	var ratio=0.
	for frame in range(-19,20):
		var slide=.048*frame
		var point=panel.position+Vector3(slide,.0,3.8)
		eye.look_at_from_position(point,point+Vector3.FORWARD)
		if frame==-19:
			for i in 5:await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		var pic=root.get_texture().get_image()
		if frame==-19:
			ratio=136.*pic.get_height()/(pic.get_width()*tan(deg_to_rad(eye.fov)*.5))
			print("Messraster ",pic.get_size())
		var x=centroid(pic)
		var target=Vector2.ONE*136.-Vector2.ONE*(ratio*slide)/Vector2(3.8+2.39,3.8+2.39*.149)
		if x.x<0:valid=false
		error=maxf(error,x.distance_to(target))
		if frame>-19:
			var step=Vector2.ONE*(.048*ratio)/Vector2(3.8+2.39,3.8+2.39*.149)
			sharp=maxf(sharp,(x-previous).length())
			jitter=maxf(jitter,(x-previous+step).length())
		movement.append(x)
		previous=x
	var shift=movement[0]-movement[-1]
	print("39 Bilder, Weg der Rückwand %.2f px, Auslage %.2f px, Abweichung %.3f, größter Bildschritt %.3f px, Schrittfehler %.3f px"%[shift.x,shift.y,error,sharp,jitter])
	check(valid,"Beide Ebenen im Bild")
	check(shift.x>20. and shift.y>1.41*shift.x and shift.y<1.57*shift.x,"Tiefenstaffelung")
	check(error<1.45 and jitter<1.18,"Gleichmäßiger Kameraschwenk")
func go():
	catalogue()
	var game=load("res://code/Spiel.gd").new()
	game.test_only=true
	root.add_child(game)
	game.quality=2
	game.apply_quality()
	game.start(true)
	game.set_process(false)
	game.set_physics_process(false)
	game.ui.visible=false
	game.handset.visible=false
	game.kit.visible=false
	game.view_hand=false
	game.raster.set_detail(2,1.)
	topology(game.k)
	var panel=test_panel(game.k)
	for dims in [Vector2i.ZERO,Vector2i(1280,720),Vector2i(1024,768),Vector2i(1680,720)]:
		if dims!=Vector2i.ZERO:
			root.content_scale_mode=Window.CONTENT_SCALE_MODE_VIEWPORT
			root.content_scale_aspect=Window.CONTENT_SCALE_ASPECT_KEEP
			root.content_scale_size=dims
			await process_frame
			game.raster.set_detail(2,1.)
		await parallax(game.k,game.b.camera,panel)
	game.queue_free()
	await process_frame
	await process_frame
	print("Schaufenster ",checks-errors," bestanden · ",errors," Fehler")
	quit(0 if errors==0 else 1)
