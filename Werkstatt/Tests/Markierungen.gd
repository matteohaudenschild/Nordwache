extends SceneTree
# Aus den gebauten Dreiecken die tatsächlichen Markierungen auslesen.
# So fallen auch Änderungen im C++-Generator und falsche Exportdateien auf.
var g
var k
var t
var errors=0
var checks=0
var zebra:Array[Rect2]=[]
var thin:Array[Rect2]=[]

func _initialize():
	call_deferred("go")

func check(ok:bool,what:String):
	checks+=1
	if ok:return
	if errors<16:print("FEHLER ",what)
	errors+=1

func paint(mesh:Mesh,surface:int):
	var faces=mesh.surface_get_arrays(surface)
	var vertices:PackedVector3Array=faces[Mesh.ARRAY_VERTEX]
	var coords:PackedVector2Array=faces[Mesh.ARRAY_TEX_UV]
	var index:PackedInt32Array=faces[Mesh.ARRAY_INDEX]
	var broken=0
	var count=18
	for j in range(0,index.size(),count):
		var a=vertices[index[j]]
		var rect=Rect2(Vector2(a.x,a.z),Vector2.ZERO)
		for i in count:
			var p=vertices[index[j+i]]
			rect=rect.expand(Vector2(p.x,p.z))
		var short=minf(rect.size.x,rect.size.y)
		if short>.32:zebra.append(rect)
		else:thin.append(rect)
		for i in count:
			var p=vertices[index[j+i]]
			var uv=coords[index[j+i]]
			var rim=rect.size*.5-(Vector2(p.x,p.z)-rect.get_center()).abs()
			var expected=minf(rim.x,rim.y)
			if absf(uv.x-expected)>.0001 or absf(uv.y-short*.5)>.0001:broken+=1
	check(broken==0,"Abstand zur Lackkante %d"%(broken))

func check_crossings():
	var used=[]
	var min_gap=100.
	var nearest=null
	var on_paint=0
	var touches=0
	for r in zebra:
		if r in used:continue
		var vertical=r.size.x>r.size.y
		var full=r
		var n=0
		for other in zebra:
			var d=(other.get_center()-r.get_center()).abs()
			if (other.size.x>other.size.y)!=vertical or (d.x if vertical else d.y)>.01 or d.length()>10.1:continue
			full=full.merge(other)
			n+=1
			used.append(other)
		check(n==11,"Streifen %s · %d"%[full,n])
		var matched=0
		for meta in k.crosswalks:
			if meta.position.distance_to(full.position)<.001 and meta.end.distance_to(full.end)<.001:matched+=1
		check(matched==1,"Markierung und Verkehr bei %s"%full)
		for stroke in thin:
			if full.grow(.02).intersects(stroke):touches+=1
		for car in t.lots:
			var extent=car.axis.abs()*car.extent+car.axis.orthogonal().abs()*car.width
			var overlap=(car.pos-full.get_center()).abs()-extent-full.size*.5
			var gap=maxf(overlap.x,overlap.y)
			if gap<min_gap:
				min_gap=gap
				nearest=car.pos
			if gap<0.:on_paint+=1
	check(used.size()==zebra.size() and zebra.size()==57*11,"57 komplette Übergänge")
	check(touches==0,"Fremde Striche auf den Übergängen %d"%touches)
	check(on_paint==0 and min_gap>.18,"Parkplätze im Überweg %d · minimale Luft %.3f m bei %s"%[on_paint,min_gap,nearest])
	print("Zebrastreifen %d · Nebenlinien %d · Kreuzungen %d · parkende Wagen %d · kleinster Abstand %.3f m"%[zebra.size()/11,thin.size(),touches,on_paint,min_gap])

func signs():
	var mesh=k.meshes.strasse
	for j in mesh.get_surface_count():
		var mat=mesh.surface_get_material(j)
		var data=mesh.surface_get_arrays(j)
		if mat==k.materials.tempo:
			var verts=data[Mesh.ARRAY_VERTEX]
			var uv=data[Mesh.ARRAY_TEX_UV]
			var centers=[]
			for i in verts.size():
				if uv[i].distance_to(Vector2(.5,.5))<.002:centers.append(verts[i])
			check(centers.size()==2,"Zwei runde Tempotafeln")
			for center in centers:
				var count=0
				for p in verts:
					var d=center.distance_to(p)
					if d>.01 and d<.5:
						check(absf(d-.3)<.00025,"Unrunde Kante %f m"%d)
						count+=1
				check(count>=48,"Auflösung des Kreisbogens")
		if mat==k.materials.get("ueberweg"):
			var verts=data[Mesh.ARRAY_VERTEX]
			var uv=data[Mesh.ARRAY_TEX_UV]
			var normals=data[Mesh.ARRAY_NORMAL]
			var sides=[]
			for i in verts.size():
				if uv[i].distance_to(Vector2(.5,.5))<.002:sides.append([verts[i],normals[i]])
			check(sides.size()==8,"Beschilderung auf beiden Seiten")
			for path in g.s.paths.slice(g.s.crossing_start):
				var center=(path[0]+path[1])*.5
				var across=(path[0]-path[1]).normalized().orthogonal()
				for s in [-1,1]:
					var found=0
					for sign in sides:
						var d=g.b.plane(sign[0])-center
						if absf(d.cross(across))<7. and absf(d.dot(across)-s*1.86)<.42 and g.b.plane(sign[1]).dot(across*s)>.999:found+=1
					check(found==1,"Schild in Fahrtrichtung bei %s"%center)
	check(k.materials.has("ueberweg"),"Übergangstafel")
	g.k.wetter.regen=true
	k.detail_level=1
	k.wetter.apply()
	for mat in [k.materials.asphalt,k.materials.fahrbahnfarbe]:
		check(mat.get_shader_parameter("nassbild")==k.wetter.glass.get_texture(),"Gemeinsames Spiegelbild")
		check(mat.get_shader_parameter("spiegel")==1.,"Spiegelung bei Regen")
	k.wetter.regen=false
	k.wetter.apply()
	check(k.materials.fahrbahnfarbe.get_shader_parameter("spiegel")==.0,"Trockene Farbe")

func go():
	var scr=load("res://code/Spiel.gd")
	if scr==null or not scr.can_instantiate():
		quit(1)
		return
	g=scr.new()
	g.test_only=true
	root.add_child(g)
	g.start(true)
	g._physics_process(1./60.)
	k=g.k
	t=g.s.traffic
	for mesh in k.meshes.values():
		for j in mesh.get_surface_count():
			if mesh.surface_get_material(j)==k.materials.fahrbahnfarbe:paint(mesh,j)
	check_crossings()
	signs()
	print("Fahrbahn und Schilder · %d Prüfungen · %d Fehler"%[checks,errors])
	g.queue_free()
	await process_frame
	await process_frame
	quit(0 if not errors else 1)
