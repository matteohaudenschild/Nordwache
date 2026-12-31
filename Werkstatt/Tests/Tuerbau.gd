extends SceneTree
# Originale und verstärkte Bleche in beiden Richtungen prüfen.
# Der Strahl endet vor dem Sitz. Im geschlossenen Zustand muss er
# auf die Tür treffen, bei geöffneter Tür in den freien Innenraum.
var passed:=0
var failed:=0
var rays:=0
var hits:=0
func _initialize():call_deferred("go")
func check(v:bool,msg:String):
	if v:passed+=1
	else:
		print("FEHLER ",msg)
		failed+=1

func gate(mesh,idx:int,label:String):
	var joint=preload("res://code/Fuhrpark.gd").HINGE[idx]
	var skin=mesh.surface_get_arrays(0)
	var glass=mesh.surface_get_arrays(1)
	var window=glass[Mesh.ARRAY_TEX_UV2]
	var vert=glass[Mesh.ARRAY_VERTEX]
	var panes=[0,0]
	var top=.0
	var bottom=INF
	for j in window.size():
		if window[j].x==27.:
			panes[int(vert[j].x>.0)]+=1
			top=maxf(top,vert[j].y)
			bottom=minf(bottom,vert[j].y)
	check(panes.min()>12 and top-bottom>.237,label+" Scheiben")
	var ids=skin[Mesh.ARRAY_INDEX]
	var xy=skin[Mesh.ARRAY_TEX_UV2]
	var pos=skin[Mesh.ARRAY_VERTEX]
	var total=[0,0]
	var lens=[0,0]
	var handles=[0,0]
	var torn=0
	var open=PackedVector3Array()
	var shut=PackedVector3Array()
	for f in range(0,ids.size(),3):
		var first=ids[f]
		var side=signf(pos[first].x)
		var chosen=int(side>.0)
		var part=xy[first].y>2.5
		var point:Vector3=pos[first]
		if absf(point.x)<.486 or point.z<joint.y-.44 or point.z>.906:continue
		if part:
			total[chosen]+=1
			if point.x*side>.985:lens[chosen]+=1
			if absf(point.x)>.824 and xy[first].x in [22.,23.] and point.y>.766:handles[chosen]+=1
		var origin=Vector3(joint.x*side,.0,joint.y)
		for j in 3:
			var id=ids[f+j]
			var v:Vector3=pos[id]
			if (xy[id].y>2.5)!=part or (part and signf(v.x)!=side):torn+=1
			if part:
				shut.append(v*100.)
				open.append((origin+(v-origin).rotated(Vector3.UP,side*1.123))*100.)
			else:open.append(v*100.)
	check(torn==0,label+" Naht mit zwei Bewegungen "+str(torn))
	check(total.min()>840 and lens.min()>5,label+" Teile und Rückspiegel "+str([total,lens]))
	if idx!=2:check(handles.min()>99,label+" Türgriff")
	var points=[
		[-.274,.31,.378,.904,1.272,.714,.043],
		[-.245,.361,.371,.884,1.235,.701,.083],
		[-.211,.184,.372,.877,1.219,.708,.07],
		[-.264,.274,.51,.957,1.372,.689,.048],
		[-1.031,-.716,.612,1.046,1.708,.869,-.96]][idx]
	var a=TriangleMesh.new()
	a.create_from_faces(shut)
	var b=TriangleMesh.new()
	b.create_from_faces(open)
	for sign_x in [-1.,1.]:
		var holes=0
		var stuck=0
		var first=Vector3.ZERO
		for i in 45:
			for j in 82:
				var y=lerpf(points[2],points[4],(j+.47)/82.)
				# Unten reicht der Fußraum nach vorne. Weiter oben
				# verläuft die vordere Kante entlang der schrägen A-Säule.
				var roof=smoothstep(points[3]-.141,points[4],y)
				var z=lerpf(lerpf(points[0],points[6],roof),points[1],(i+.42)/45.)
				var p=Vector3(1.175*sign_x,y,z)*100.
				var q=Vector3(points[5]*sign_x,y,z)*100.
				if y<points[3]:
					rays+=1
					if a.intersect_segment(p,q).is_empty():holes+=1
				var found=b.intersect_segment(p,q)
				rays+=1
				if not found.is_empty():
					if stuck==0:first=found.position*.01
					stuck+=1
		check(holes==0,label+" geschlossene Fläche "+str([sign_x,holes]))
		check(stuck==0,label+" Öffnung "+str([sign_x,stuck,first]))
		hits+=holes+stuck

func go():
	var g=load("res://code/Spiel.gd").new()
	g.test_only=true
	root.add_child(g)
	var k=g.k
	for i in 6:
		var name="wagen" if i==5 else "verkehr"+str(i)
		var fine=k.meshes[name]
		gate(fine,i%5,name)
		gate(k.flotte.split_shells[fine],i%5,name+" nach Anstoß")
	print(rays," Proben · ",hits," Restflächen oder Löcher")
	print("Türblätter ",passed," bestanden · ",failed," Fehler")
	g.queue_free()
	await process_frame
	await process_frame
	quit(1 if failed>0 else 0)
