extends SceneTree
# Große und kleine Türfugen mit Subpixel-Schritten abtasten. Ein fester
# Himmelsausschnitt hinter der Karosserie macht Lichtlecks erkennbar.
var g
var k
var b
var fail:=0
var passed:=0
var report=""
var spans=[]
var zeros:=0
var checks:=0

func _initialize():call_deferred("go")
func check(v:bool,msg:String):
	if v:passed+=1
	else:
		print("FEHLER ",msg)
		fail+=1

func sedan():
	for name in ["verkehr2","kolonne2","parknah2","parkauto2"]:
		var car=k.meshes[name]
		var data=car.surface_get_arrays(0)
		var pos=data[Mesh.ARRAY_VERTEX]
		var type=data[Mesh.ARRAY_TEX_UV2]
		var ids=data[Mesh.ARRAY_INDEX]
		var rings=[0,0,0,0]
		var centers=k.flotte.hubs["2"]
		var corners=PackedVector3Array()
		corners.resize(ids.size())
		for j in ids.size():
			var index=ids[j]
			var v=pos[index]
			corners[j]=v*100.
			# Chrom ist auch an Türschweller, Griff und Scharnier verbaut.
			# Jeden der vier Radkästen um die gemessene Nabe abtasten.
			if type[index].x==4.:
				for w in 4:
					var v0:Vector3=v-centers[w]
					if absf(v0.x)<.17 and v0.y*v0.y+v0.z*v0.z<.31*.31:rings[w]+=1
		var parked=name in ["parknah2","parkauto2"]
		for w in 4:
			check(rings[w]>500 if parked else rings[w]==0,name+" Felgen und Bremsen an Nabe "+str(w)+" · "+str(rings))
		if parked:continue
		var tree=TriangleMesh.new()
		tree.create_from_faces(corners)
		for side in [-1,1]:
			for z in [.322,.3231,.3243,.3257]:
				var missing=0
				for i in 200:
					var height=lerpf(.334,.933,(float(i)+.33)/200.)
					var origin=Vector3(1.02*side,height,z)
					var found=tree.intersect_segment(origin*100.,Vector3(.794*side,height,z)*100.)
					if found.is_empty() or absf(found.position.x)<82.:missing+=1
				check(missing==0,name+" Dichtung "+str([side,z])+" offene Stellen "+str(missing))

func go():
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_VIEWPORT
	root.content_scale_size=Vector2i(1056,594)
	root.content_scale_aspect=Window.CONTENT_SCALE_ASPECT_KEEP
	g=load("res://code/Spiel.gd").new()
	g.test_only=true
	root.add_child(g)
	seed(90)
	b=g.b
	k=g.k
	g.quality=1
	g.apply_quality()
	g.start(true)
	g._physics_process(1./60.)
	g.set_process(false)
	g.set_physics_process(false)
	g.ui.visible=false
	g.handset.visible=false
	g.kit.visible=false
	sedan()
	for key in ["dienst","0","1","2","3","4"]:await sample(key)
	spans.sort()
	report+="Summe %d · Aussetzer %d · Schwankung %.3f Median %.3f Spitze %.3f\n"%[checks,zeros,spans.reduce(func(a,v):return a+v,0.)/spans.size(),spans[spans.size()/2],spans[-1]]
	print(report)
	print("Türfugen ",passed," bestanden · ",fail," Fehler")
	g.queue_free()
	await process_frame
	await process_frame
	quit(1 if fail>0 else 0)

func sample(key:String):
	var i=0 if key=="dienst" else int(key)
	var z=[.510,.581,.324,.496,-.594][i]
	var x=[.874,.857,.848,.862,.965][i]
	# Eigenes beleuchtetes Modell oberhalb des Viertels, ohne Fremdobjekte
	var sample_car=k.put("wagen" if key=="dienst" else "verkehr"+key)
	sample_car.position=Vector3(-21.26,47.,37.)
	sample_car.rotation.y=-PI*.5
	if key!="dienst":
		var color=k.flotte.paint(18,key)
		color.body.set_shader_parameter("lackfarbe",Color("d4d7d9"))
		sample_car.set_surface_override_material(0,color.body)
	var p=sample_car.position
	var inspect=Vector3(-z,.627 if i==4 else .502,-x)+p
	for dist in [3.3,5.6,7.8,11.,14.6,17.4]:
		var fov=56.
		var values=[]
		var total=[]
		var r=g.raster.output_size()
		var px=2.*(dist-x)*tan(deg_to_rad(fov*.5))/r.y
		var aim=inspect
		b.camera.fov=fov
		for j in 17:
			var offset=Vector3((float(j)/16.-.5)*px,0.,0.)
			b.camera.look_at_from_position(aim+offset+Vector3(0.,0.,x-dist),aim+offset)
			await process_frame
			await RenderingServer.frame_post_draw
			var pic=root.get_texture().get_image()
			var c=Vector2i(pic.get_size()/2)
			var integral=.0
			var peak=.0
			for ly in range(-2,3):
				var strip=[]
				for lx in range(-5,5):
					strip.append(pic.get_pixel(c.x+lx,c.y+ly).get_luminance())
				var white=(strip[0]+strip[1]+strip[8]+strip[9])*.25
				var shade=.0
				var dark=.0
				for l in range(2,8):
					var d=1.-strip[l]/maxf(.045,white)
					dark=maxf(dark,d)
					shade+=d
				integral+=shade*.2
				peak+=dark*.2
			values.append(peak)
			total.append(integral)
			if peak<.039:zeros+=1
			checks+=1
		var span=values.max()-values.min()
		spans.append(span)
		var label="Fahrzeug "+key+" bei "+str(dist)+" Metern"
		check(values.min()>.034,label+" durchgehende Kontur")
		check(span<.34,label+" ruhiger Verlauf")
		check(total.max()-total.min()<.54,label+" konstante Deckung")
		report+=("%s %.1f m %.4f-%0.4f · Fläche %0.3f-%0.3f · Ziel %.3f\n"%[key,dist,values.min(),values.max(),total.min(),total.max(),.0053/px])

	sample_car.queue_free()
