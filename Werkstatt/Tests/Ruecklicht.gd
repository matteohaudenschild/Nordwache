extends SceneTree
# Reale Aufnahmen der Heckleuchten mit jedem Lichtzustand.
# Die Zellen hinter der äußeren Abdeckung müssen getrennt reagieren.
var g
var b
var k
var fail:=0
var passed:=0
var frames:=0
var visor:=0
var count:=0
var min_delta=Vector4(1.,1.,1.,1.)
var max_fail:=.0

func _initialize():call_deferred("go")
func check(v:bool,msg:String):
	if v:passed+=1
	else:
		print("FEHLER ",msg)
		fail+=1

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
	g.day=1
	g.start(true)
	g._physics_process(1./60.)
	g.set_process(false)
	g.set_physics_process(false)
	g.ui.visible=false
	g.handset.visible=false
	g.kit.visible=false
	k.wetter.regen=false
	k.set_time(1.)
	# Bei der Schaltprobe dürfen sich der Himmel und die nachträgliche
	# Kantenglättung zwischen zwei Aufnahmen nicht ändern.
	k.environment.background_mode=Environment.BG_COLOR
	k.environment.background_color=Color(.197,.201,.208,1.)
	k.environment.reflected_light_source=Environment.REFLECTION_SOURCE_DISABLED
	g.objective.set_shader_parameter("glaetten",false)
	for t in [1.,.0]:
		k.set_time(t)
		# Seitliche Schatten des Scheibenrahmens außerhalb der Messfläche ausblenden.
		k.sun.shadow_enabled=false
		for j in 16:await RenderingServer.frame_post_draw
		for key in ["dienst","0","1","2","3","4"]:await sample(key,t)
	print(visor," Glaspunkte · ",frames," Aufnahmen · ",count," Bildproben · min. Änderung ",min_delta," · Restlicht ",max_fail)
	print("Rücklicht ",passed," bestanden · ",fail," Fehler")
	g.queue_free()
	await process_frame
	await process_frame
	quit(1 if fail>0 else 0)

func shell(key:String,car,i:int):
	var glass=car.mesh.surface_get_arrays(1)
	var uv=glass[Mesh.ARRAY_TEX_UV]
	var labels=glass[Mesh.ARRAY_TEX_UV2]
	var pts=glass[Mesh.ARRAY_VERTEX]
	var stamp=k.flotte.REAR[i]
	var sides=Vector2i.ZERO
	var low=Vector2.ONE
	var high=Vector2.ZERO
	var wrong=0
	for j in labels.size():
		if labels[j].x!=31.:continue
		sides[int(pts[j].x>.0)]+=1
		visor+=1
		var art:Vector2=uv[j]
		var pt:Vector3=pts[j]
		var lens=Vector2(art.y,art.x) if i==4 else art
		var base=Vector2(stamp.x+stamp.z*lens.x,stamp.y+stamp.w*(1.-lens.y))
		var delta=Vector2(absf(pt.x),pt.y)-base
		if labels[j].y!=-3. or pt.z<1.817 or delta.x<.0005 or delta.x>.0021 or delta.y<.0001 or delta.y>.00043:wrong+=1
		low=low.min(lens)
		high=high.max(lens)
	check(sides.x>26 and sides.y>26 and wrong==0,key+" Lage "+str([sides,wrong]))
	check(low.x<.17 and low.y<.17 and high.x>.835 and high.y>.83,key+" Abdeckung "+str([low,high]))

func capture(p,mode:int):
	p.state(true,mode>0,mode==2,4 if mode==3 else 0,mode==4)
	await process_frame
	await RenderingServer.frame_post_draw
	frames+=1
	var im=root.get_texture().get_image()
	im.convert(Image.FORMAT_RGBA8)
	return im.get_data()

func compare(reference,pose,size:Vector2i,step:int=5):
	var peak=Vector3.ZERO
	var visible_area=Vector3.ZERO
	var cells=.0
	for y in range(size.y/8,size.y*7/8,step):
		for x in range(size.x/6,size.x*5/6,step):
			var id=(y*size.x+x)*4
			var inc=Vector3(pose[id]-reference[id],pose[id+1]-reference[id+1],pose[id+2]-reference[id+2])/255.
			peak=peak.max(inc)
			visible_area+=Vector3(float(inc.x>.125),float(inc.y>.133),float(inc.z>.17))
			count+=1
			cells+=1.
	return [peak,visible_area/cells]

# Direkt am beschädigten Modell die Leuchten mit beiden Scheiben
# und allen zugehörigen Facetten entnehmen. So zählen weder Licht vom
# Kennzeichen und Spiegelblinker noch Reflexe am Fensterrahmen mit.
func extract(source:Mesh,i:int):
	var out=ArrayMesh.new()
	for layer in 2:
		var data=source.surface_get_arrays(layer)
		var indices:PackedInt32Array=data[Mesh.ARRAY_INDEX]
		var pos:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
		var id:PackedVector2Array=data[Mesh.ARRAY_TEX_UV2]
		var use=PackedInt32Array()
		for j in range(0,indices.size(),3):
			var at=indices[j]
			if pos[at].z<1.78:continue
			var mat=roundi(id[at].x)
			if layer==1:
				if mat!=31:continue
			elif mat!=6 and mat!=7:
				if i!=4 or mat not in [4,8] or absf(pos[at].x)<.81 or pos[at].z<2.212 or pos[at].y<.631 or pos[at].y>1.38:continue
			use.append(at)
			use.append(indices[j+1])
			use.append(indices[j+2])
		check(use.size()>90,"Lichtträger "+str([i,layer,use.size()]))
		data[Mesh.ARRAY_INDEX]=use
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return out

func sample(key:String,t:float):
	var i=0 if key=="dienst" else int(key)
	var car=k.put("wagen" if key=="dienst" else "verkehr"+key)
	car.position=Vector3(-21.26,47.,37.)
	car.layers=1<<18
	b.camera.cull_mask=car.layers
	car.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var p=k.flotte.paint(18,key)
	car.set_surface_override_material(0,p.body)
	k.flotte.windshield(p,car)
	p.views.append(car)
	if t==1.:shell(key,car,i)
	var rear=k.flotte.REAR[i]
	var size=Vector2i(root.get_texture().get_size())
	var note=key+" · "+("abends " if t>.5 else "tagsüber ")
	for side in [-1.,1.]:
		var aim=Vector3(side*(rear.x+.5*rear.z),rear.y+.5*rear.w,[1.945,2.095,2.091,2.058,2.248][i])+car.position
		b.camera.fov=27.
		var dir=Vector3(side*.176,.079,.70) if i!=4 else Vector3(side*.292,.093,1.724)
		b.camera.look_at_from_position(aim+dir,aim)
		p.reset()
		await capture(p,0)
		var off=await capture(p,0)
		var on=await capture(p,1)
		var glow=compare(off,on,size)
		var braking=compare(on,await capture(p,2),size)
		var turn=compare(on,await capture(p,3),size)
		var reverse=compare(on,await capture(p,4),size)
		var change=Vector4(glow[0].x,braking[0].y,turn[0].y,reverse[0].z)
		for j in 4:min_delta[j]=minf(min_delta[j],change[j])
		var area=Vector4(glow[1].x,braking[1].y,turn[1].y,reverse[1].z)
		check(change.x>.22 and change.y>.131 and change.z>.384 and change.w>.334,note+"Kontrast "+str(change))
		check(area.x>.013 and area.y>.003 and area.z>.003 and area.w>.0013,note+"Flächen "+str(area))
		check(turn[1].z<turn[1].y*.083 and reverse[1].z>turn[1].z,note+"Blinker bernstein und Rückfahrlicht weiß "+str([turn,reverse]))
		p.impact(Vector2(-side*p.rear.x,p.rear.y),Vector2.UP,12.,.0)
		var o=await capture(p,1)
		var untouched=compare(o,await capture(p,2),size)
		check(untouched[0].y>=braking[0].y-.085,note+"Gegenseite weiter an "+str(untouched[0]))
		p.impact(Vector2(side*p.rear.x,p.rear.y),Vector2.UP,12.,.0)
		check(p.condition==Vector4(1.,1.,0.,0.),note+"Defekt hinten")
		var original=car.mesh
		car.mesh=extract(original,i)
		car.set_surface_override_material(0,p.body)
		car.set_surface_override_material(1,p.window)
		# Auf das frisch erzeugte Teilmodell wechselt der Treiber
		# asynchron. Erst zwei unveränderte Referenzbilder erlauben,
		# die folgenden Lampenzustände gegeneinander zu messen.
		p.state(true,true,false,0,false)
		for j in 6:await RenderingServer.frame_post_draw
		var previous=await capture(p,1)
		var base=await capture(p,1)
		# Auf der gleichen Stichprobe wie die Schaltprüfung messen.
		# Die Rundung des Bildschirmpixels darf sich um eine Stufe ändern.
		var steady=.0
		for j in 6:
			steady=.0
			for pair in [[previous,base],[base,previous]]:
				var difference=compare(pair[0],pair[1],size)[0]
				steady=maxf(steady,difference[difference.max_axis_index()])
			if steady<.004 or j==5:break
			previous=base
			base=await capture(p,1)
		check(steady<.004,note+"stabile Aufnahme "+str(steady))
		var residual=.0
		for mode in [0,2,3,4]:
			var failed=compare(base,await capture(p,mode),size)
			residual=maxf(residual,failed[0][failed[0].max_axis_index()])
			if residual>.017:print("Kanal ",mode," ",failed[0]," ",failed[1])
		max_fail=maxf(max_fail,residual)
		check(residual<.017,note+"Ausfall "+str(residual))
		car.mesh=original
		p.reset()
		var repair=compare(off,await capture(p,1),size)
		check(absf(repair[1].x-glow[1].x)<.008,note+"Reparatur "+str([glow,repair]))
		print(note,side," ",change," · ",area," Rest ",residual)
	p.reset()
	car.visible=false
	car.queue_free()
