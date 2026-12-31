extends SceneTree
# Nach jeder Aufbereitung alle Dichtprofile, den Dachhimmel und die
# vorderen Fußraumwände mit der Außenhaut in Originalgröße vergleichen.
var passed:=0
var failed:=0
var samples:=0
var fault:=0
var closest:=INF
func _initialize():call_deferred("go")
func check(v:bool,msg:String):
	if v:passed+=1
	else:
		print("FEHLER ",msg)
		failed+=1

func examine(label:String,mesh:Mesh,idx:int):
	var faces=PackedVector3Array()
	var seals=PackedVector3Array()
	var ceiling=PackedVector3Array()
	var well=PackedVector3Array()
	for surface in 2:
		var arrays=mesh.surface_get_arrays(surface)
		var pts:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		var uv:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV2]
		var col:PackedColorArray=arrays[Mesh.ARRAY_COLOR]
		var ids:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
		for f in range(0,ids.size(),3):
			var id=ids[f]
			var tag=roundi(uv[id].x)
			var rgb=col[id].to_rgba32()>>8
			var skin=tag in [1,4,5,9,11,12,27,28,29,30] or (tag==0 and rgb in [0x080a0c,0x202327,0x23292d])
			var arch=tag==0 and absf(uv[id].y-.872)<.001 and rgb in [0x495056,0x353b41,0x1b2024,0x15181c,0x2d3237,0x242931,0x141619,0x212329,0x282d31,0x30363c,0x474e54]
			var headliner=tag==26 and rgb in [0x444953,0x585860]
			var sidewall=tag==26 and rgb==0x222832
			if not (skin or arch or headliner or sidewall):continue
			for r in 3:
				var p=pts[ids[f+r]]*100.
				if skin:faces.append(p)
				if arch:seals.append(p)
				if headliner:ceiling.append(p)
				if sidewall:well.append(p)
	check(faces.size()>30000,label+" Karosserie, Fenster und Leisten")
	check(seals.size()>1440,label+" Dichtungen "+str(seals.size()))
	if idx!=2:check(ceiling.size()>200,label+" Himmel")
	if idx==4:check(well.size()>=72,label+" Spritzwände")
	var outside=TriangleMesh.new()
	outside.create_from_faces(faces)
	for set_id in 3:
		var field:PackedVector3Array=[seals,ceiling,well][set_id]
		if field.is_empty():continue
		var issue=0
		var lb=Vector3(10.,10.,10.)
		var ub=Vector3(-10.,-10.,-10.)
		var first=Vector3.ZERO
		var danger=Vector3.ZERO
		var distance:=INF
		var unique={}
		# Ecken, Kantenmitten und Drittelpunkte im Inneren der Flächen.
		for f in range(0,field.size(),3):
			var p=field[f]
			var q=field[f+1]
			var r=field[f+2]
			for v in [p,q,r,.5*(p+q),.5*(q+r),.5*(r+p),(p+q+r)/3.]:
				var key=Vector3i((v*1000.).round())
				if unique.has(key):continue
				unique[key]=true
				var side=Vector3(signf(v.x),0.,0.)
				for d in [Vector3.UP,side,Vector3.FORWARD]:
					if d==Vector3.ZERO:continue
					# A-Säule nach vorn, Dach und beide Pfosten von oben
					# und außen. Hinter der B-Säule liegt kein Frontglas.
					if set_id==0 and d==Vector3.FORWARD and v.z>(-91. if idx==4 else .0):continue
					# Vordere Dachkonsole des Transporters läuft unter den
					# schwarzen Blendstreifen, die Spritzwand hinter den Radlauf.
					if idx==4 and set_id==1 and v.z < -104. and d==Vector3.UP:continue
					if set_id==2 and (v.z> -152. or d==side or v.y<71.):continue
					if d!=Vector3.UP and set_id==1 and absf(v.x)<25.:continue
					var hit=outside.intersect_segment(v+d*480.,v+d*.012)
					samples+=1
					if hit.is_empty():
						if issue==0:
							first=v*.01
							danger=d
						issue+=1
						lb=lb.min(v.abs()*.01)
						ub=ub.max(v.abs()*.01)
					else:distance=minf(distance,v.distance_to(hit.position)*10.)
		check(issue==0,label+" Teil "+str(set_id)+" Durchstoß "+str([issue,first,danger,lb,ub]))
		check(distance>.24,label+" Mindestabstand "+str([set_id,distance]))
		fault+=issue
		closest=minf(closest,distance)

func go():
	var g=load("res://code/Spiel.gd").new()
	g.test_only=true
	root.add_child(g)
	for i in 6:
		var label="wagen" if i==5 else "verkehr"+str(i)
		var fine=g.k.meshes[label]
		examine(label,fine,i%5)
		examine(label+" verstärkt",g.k.flotte.split_shells[fine],i%5)
	print(samples," Hüllstrahlen · ",fault," Durchstöße · ",snappedf(closest,.001)," mm kleinster Abstand")
	print("Dachkante ",passed," bestanden · ",failed," Fehler")
	g.queue_free()
	await process_frame
	await process_frame
	quit(1 if failed>0 else 0)
