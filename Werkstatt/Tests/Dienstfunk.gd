extends SceneTree
# Funkgerät auf der Jacke, Kabel und Klemme. Anschließend den
# tatsächlichen Dialog am Arbeitsplatz mit drei Bildraten aufrufen.
const ACTOR=preload("res://code/Darsteller.gd")
var errors:=0
var checks:=0
var samples:=0

func _initialize():
	call_deferred("go")

func check(ok:bool,what:String):
	checks+=1
	if not ok:
		errors+=1
		if errors<16:print("FEHLER ",what)

func read_name(f:FileAccess)->String:
	return f.get_buffer(f.get_32()).get_string_from_utf8()

func go():
	var person=ACTOR.new()
	root.add_child(person)
	person.create(self,0)
	var item=person.badge.get_child(1)
	var data=item.mesh.surface_get_arrays(0)
	var shell:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
	var part:PackedVector2Array=data[Mesh.ARRAY_TEX_UV2]
	var peak=INF
	var lowest=INF
	var high=.0
	var last=.0
	var missed=0
	var laps=0
	for level in [0,1,2]:
		person.set_tier(level)
		for st in 8:
			var u=TAU*st/8.
			person.animate(u,.84,u,float(st==2),float(st==6),.0,.0)
			var coat=person.actor.mesh.surface_get_arrays(1)
			var pts=frames(person,coat)
			var shape=TriangleMesh.new()
			shape.create_from_faces(pts)
			var lo=[INF,INF,INF,INF]
			var hi=[-INF,-INF,-INF,-INF]
			for i in shell.size():
				var p=shell[i]*1000.
				var zone=int(part[i].y)
				var hit=shape.intersect_segment(Vector3(p.x,p.y,338.),Vector3(p.x,p.y,.0))
				samples+=1
				if hit.is_empty():
					missed+=1
					continue
				var gap=p.z-hit.position.z
				if zone==3 and p.x>-25.:
					last=minf(last,gap)
					continue
				lo[zone]=minf(lo[zone],gap)
				hi[zone]=maxf(hi[zone],gap)
			var label=str([level,st])
			check(lo[0]>2. and hi[0]<57.,label+" Gehäuse")
			check(lo[1]<-.6 and hi[1]>.6,label+" Kontakt der Klemme")
			check(lo[2]>5. and lo[3]>5.,label+" Kabel")
			check(hi[3]<59.,label+" Länge der Spirale")
			peak=minf(peak,lo[0])
			lowest=minf(lowest,minf(lo[2],lo[3]))
			high=maxf(high,hi[3])
			if lo[1]<.0 and hi[1]>.0:laps+=1
	check(last<-.5 and laps==24 and missed==0,"Kabelende und Abdeckung")
	print(samples," Punkte, min %.2f mm · Kabel %.2f bis %.2f mm · Klemme "%[peak,lowest,high],laps," · Lücken ",missed)
	person.queue_free()
	await process_frame
	await process_frame
	var g=load("res://code/Spiel.gd").new()
	g.test_only=true
	root.add_child(g)
	g.set_process(false)
	g.set_physics_process(false)
	for rate in [30.,60.,144.]:
		g.start()
		var p=g.s.colleague
		g.b.pos=g.b.PHILIPP+Vector2(-.522,.782)
		p.lod(g.b.pos)
		var question=g.s.prompt()
		check(question.size()>=2 and question[0]=="talk","Im Wachraum")
		var mic=p.outfit.mic
		check(mic!=null and p.reply==.0 and mic.get_shader_parameter("sende")!=1.,"Bereit")
		g.key_press(KEY_E)
		check(p.reply==p.ANSWER and mic.get_shader_parameter("sende")==1.,"Anzeige")
		var gesture=.0
		var clock=0.
		while clock<2.1:
			var dt=1./rate
			p.update(dt)
			clock+=dt
			var pose=p.outfit.get_bone_pose_rotation(4).get_euler()
			gesture=maxf(gesture,pose.x)
			if absf(clock-p.ANSWER)>.002:
				check((mic.get_shader_parameter("sende")==1.)==(clock<p.ANSWER),"Dauer "+str(rate))
		check(gesture>.097 and gesture<.213,"Nicken "+str(gesture))
		g.key_press(KEY_E)
		p.restore()
		check(p.reply==.0 and mic.get_shader_parameter("sende")==.0,"Unterbrechung")
	g.queue_free()
	await process_frame
	await process_frame
	print("Dienstfunk ",checks-errors," bestanden · ",errors," Fehler")
	quit(0 if errors==0 else 1)

func frames(avatar,coat)->PackedVector3Array:
	var pos:PackedVector3Array=coat[Mesh.ARRAY_VERTEX]
	var ids:PackedInt32Array=coat[Mesh.ARRAY_BONES]
	var weights:PackedFloat32Array=coat[Mesh.ARRAY_WEIGHTS]
	var ix:PackedInt32Array=coat[Mesh.ARRAY_INDEX]
	var torso=avatar.get_bone_global_pose(2).affine_inverse()
	var tf:Array[Transform3D]=[]
	for j in avatar.get_bone_count():
		tf.append(torso*avatar.get_bone_global_pose(j)*avatar.get_bone_global_rest(j).affine_inverse())
	var moved=PackedVector3Array()
	moved.resize(pos.size())
	var selected=PackedByteArray()
	selected.resize(pos.size())
	for i in pos.size():
		var rest:Vector3=pos[i]-avatar.heights[2]
		if rest.y<-.151 or rest.y>.377 or rest.z<-.019:continue
		var v=Vector3.ZERO
		for j in 4:
			var t=4*i+j
			if weights[t]>.0:v+=(tf[ids[t]]*pos[i])*weights[t]
		moved[i]=v
		if v.y>-.136 and v.y<.285 and v.z>.003 and v.x<.082:selected[i]=1
	var tris=PackedVector3Array()
	for j in range(0,ix.size(),3):
		if selected[ix[j]]+selected[ix[j+1]]+selected[ix[j+2]]==0:continue
		for k in 3:tris.append(moved[ix[j+k]]*1000.)
	return tris
