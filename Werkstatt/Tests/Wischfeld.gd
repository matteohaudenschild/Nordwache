extends SceneTree

var g
var b
var k
var t
var tests:=0
var errors:=0
var samples:=0

func _initialize():
	call_deferred("go")

func check(result:bool,label:String):
	tests+=1
	if not result:
		errors+=1
		print("FEHLER ",label)

func go():
	g=load("res://code/Spiel.gd").new()
	g.test_only=true
	root.add_child(g)
	seed(32)
	b=g.b
	t=g.s.traffic
	k=g.k
	b.test_commands=true
	b.commands=Vector2.ZERO
	g.start(true)
	k.wetter.regen=true
	k.detail_level=1
	geometry("wagen",0)
	for i in 5:
		var key=str(i)
		geometry("verkehr"+key,i)
		geometry("kolonne"+key,i)
		var car=t.cars.filter(func(c):return c.key==key)[0]
		t.played+=.519
		t.detail_for(car,4.,.016)
		var p=car.finish
		check(p.window!=k.flotte.materials.getoent and p.window==car.model.get_surface_override_material(1),key+" eigenes Glas")
		check(p.last_hub>=0.,key+" eigene Wischphase")
		for phase in [-1.,.0,.07,.19,.25,.49,.5,.75,.93,.997]:
			p.wipe(phase)
			var wanted:float=1.515*(.5-.5*cos(phase*TAU)) if phase>.0 else .0
			check(absf(p.body.get_shader_parameter("hub")-wanted)<.00001,key+" Winkel")
			check(p.window.get_shader_parameter("wischzeit")==phase,key+" Freiwischen")
		p.reset()
		check(p.window.get_shader_parameter("wischzeit")==-1.,key+" Stand")
		t.detail_for(car,120.*120.,.016)
		t.detail_for(car,12.*12.,.016)
		check(car.model.get_surface_override_material(1)==p.window,key+" Glas nach Stufenwechsel")
	b.enter()
	b.cockpit=false
	for phase in [.02,.18,.51,.926]:
		b.sweep=phase
		b.update_visuals()
		check(t.active.finish.window.get_shader_parameter("wischzeit")==phase,"Außenansicht")
		b.cockpit=true
		b.update_visuals()
		check(k.materials.tropfen.get_shader_parameter("hub")==phase,"Cockpit")
		b.cockpit=false
	print("Wischfeld ",tests-errors," bestanden · ",samples," Glasabstände · ",errors," Fehler")
	g.queue_free()
	await process_frame
	await process_frame
	quit(0 if errors==0 else 1)

func shape(q:Array,x:float,h:float)->float:
	return h*(q[1]+h*(q[2]+h*q[3]))+x*x*(q[4]+h*q[5]+x*x*q[6])

func geometry(name:String,model:int):
	var mesh:ArrayMesh=k.meshes[name]
	var coat=mesh.surface_get_arrays(0)
	var pos:PackedVector3Array=coat[Mesh.ARRAY_VERTEX]
	var ids:PackedVector2Array=coat[Mesh.ARRAY_TEX_UV2]
	var colors:PackedColorArray=coat[Mesh.ARRAY_COLOR]
	var sweep:PackedVector2Array=coat[Mesh.ARRAY_TEX_UV]
	var glass=mesh.surface_get_arrays(1)
	var screen:PackedVector3Array=glass[Mesh.ARRAY_VERTEX]
	var field:PackedVector2Array=glass[Mesh.ARRAY_TEX_UV2]
	var indices:PackedInt32Array=glass[Mesh.ARRAY_INDEX]
	var triangles=PackedVector3Array()
	for j in indices:
		if field[j].y>0.:triangles.append(screen[j])
	var surface:=TriangleMesh.new()
	check(not triangles.is_empty() and surface.create_from_faces(triangles),name+" Frontscheibe")
	if triangles.is_empty():return
	var row:Array=k.flotte.curves[model]
	var holds:=0
	var markers:=0
	var moves:=0
	var outside:=0
	var low:=1.e7
	var high:=.0
	var pivots:={}
	for i in pos.size():
		var kind=roundi(ids[i].x)
		if kind==23:holds+=1
		if kind==24:markers+=1
		if kind!=25 or colors[i].r>.155 or pos[i].z>0.:continue
		var start:=Vector2(pos[i].x-sweep[i].x,sweep[i].y)
		var prior:=shape(row,pos[i].x,pos[i].y-row[0])
		pivots[sweep[i].x]=true
		moves+=1
		for step in 37:
			var p:=pos[i]
			var offset:=start.rotated(1.515*step/36.)-start
			p.x+=offset.x
			p.y+=offset.y*row[7]
			p.z+=prior-shape(row,p.x,p.y-row[0])
			var hit=surface.intersect_ray(p+Vector3.FORWARD*.1,Vector3.BACK)
			samples+=1
			if hit.is_empty():
				outside+=1
				continue
			var gap:float=hit.position.z-p.z
			low=minf(low,gap)
			high=maxf(high,gap)
	check(pivots.size()==2 and moves>=50,name+" zwei Wischer")
	check(outside==0,name+" auf der Frontscheibe")
	check(low>.00025 and high<.047,name+" Abstand")
	if model!=2:
		check(markers>16,name+" Spiegelblinker")
		if model!=4:check(holds>100,name+" Türgriffe")
	print(name," · ",moves*37," Messungen · außerhalb ",outside," · Minimum %.2f mm · Maximum %.2f mm" % [1000.*low,1000.*high])
