extends SceneTree
# Auge, Haut und Wimpern in verformter Lage prüfen. Die Messung
# arbeitet in Millimetern, auch bei halb geschlossenem Oberlid.
const ACTOR=preload("res://code/Darsteller.gd")
const LASH=preload("res://code/Wimpern.gd")
var passed=0
var failed=0
var ties=0
var rays=0
var maximum=.0
var leaks=0
func _initialize():call_deferred("go")
func read_name(f:FileAccess)->String:
	return f.get_buffer(f.get_32()).get_string_from_utf8()
func check(test:bool,label:String):
	if test:passed+=1
	else:
		failed+=1
		if failed<30:print("FEHLER ",label)

func deform(mesh:Array,tf:Array)->PackedVector3Array:
	var vertices:PackedVector3Array=mesh[Mesh.ARRAY_VERTEX]
	var bones:PackedInt32Array=mesh[Mesh.ARRAY_BONES]
	var weights:PackedFloat32Array=mesh[Mesh.ARRAY_WEIGHTS]
	var points=PackedVector3Array()
	points.resize(vertices.size())
	for i in vertices.size():
		var p=vertices[i]
		var sum=Vector3.ZERO
		if p.y<1.553:continue
		for j in 4:
			var u=i*4+j
			if weights[u]>.00001:sum+=(tf[bones[u]]*p)*weights[u]
		points[i]=sum*1000.
	return points

func patch(data:Array,points:PackedVector3Array,p:Vector3)->TriangleMesh:
	var ix:PackedInt32Array=data[Mesh.ARRAY_INDEX]
	var tri=PackedVector3Array()
	for i in range(0,ix.size(),3):
		if points[ix[i]].distance_squared_to(p)>40.*40.:continue
		for j in 3:tri.append(points[ix[i+j]]-p)
	var t=TriangleMesh.new()
	t.create_from_faces(tri)
	return t

func visible_area(front:TriangleMesh,eye:TriangleMesh)->int:
	var count=0
	for ix in 65:
		for iy in 42:
			var p=Vector3(float(ix)*.49-15.79,float(iy)*.397-9.17,31.)
			var q=p+Vector3.FORWARD*53.
			var e=eye.intersect_segment(p,q)
			rays+=1
			if e.is_empty():continue
			var h=front.intersect_segment(p,q)
			if not h.is_empty() and h.position.z>e.position.z:continue
			count+=1
	return count

func examine(person,ids,ratios):
	var id=person.id
	var mesh=person.actor.mesh
	var skin=mesh.surface_get_arrays(0)
	var eyes=mesh.surface_get_arrays(4)
	var lashes=mesh.surface_get_arrays(5)
	var points:PackedVector3Array=lashes[Mesh.ARRAY_VERTEX]
	check(points.size()==250 and lashes[Mesh.ARRAY_INDEX].size()==1104,"Wimpern "+str(id))
	var table=[]
	var old=[1000.,1000.]
	for stage in 5:
		var close=stage*.25
		person.expression(close,Vector2(.031,-.007)*(1.-close*.741))
		var tf=[]
		for j in person.get_bone_count():tf.append(person.get_bone_global_pose(j)*person.get_bone_global_rest(j).affine_inverse())
		var bed=deform(skin,tf)
		var eye=deform(eyes,tf)
		var lash=deform(lashes,tf)
		var label="Figur "+str(id)+" Schritt "+str(stage)
		var gap=.0
		for i in LASH.LINES:
			var p=Vector3.ZERO
			for c in 3:p+=bed[ids[i*3+c]]*ratios[i*3+c]
			gap=maxf(gap,p.distance_to(lash[i*LASH.ROWS]))
			ties+=1
		maximum=maxf(maximum,gap)
		check(gap<.103,label+" Haaransatz "+str(gap))
		for k in 2:
			var center:Vector3=person.LOOK.SOCKET[id]*1000.
			center.x*=2*k-1
			var amount=visible_area(patch(skin,bed,center),patch(eyes,eye,center))
			var area=amount*.49*.397
			table.append(snappedf(area,.1))
			check(area<old[k],label+" gleichmäßiges Schließen "+str([k,old[k],area]))
			old[k]=area
			if stage==0:check(area>90. and area<225.,label+" geöffnet "+str(area))
			if stage==4:
				leaks+=amount
				check(amount==0,label+" geschlossen "+str(amount))
	if person.mood==.0:print("Lidfläche ",id," mm² ",table)

func expressions(person):
	var a=person.actor.mesh.surface_get_arrays(0)
	var pos:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
	var hands:PackedInt32Array=a[Mesh.ARRAY_BONES]
	var weights:PackedFloat32Array=a[Mesh.ARRAY_WEIGHTS]
	var origin:Vector3=person.LOOK.SOCKET[person.id]
	var target:Vector2=person.MOUTH.MOUTH[person.id]
	var attached=[0,0]
	var wrong=0
	var max_lip=.0
	var min_contact=1.
	for i in pos.size():
		var w=weights[i*4+1]
		if hands[i*4+1]<person.MOUTH.FIRST or w<.0001:continue
		var point=Vector2(pos[i].x,pos[i].y-origin.y)*1000.
		var side=hands[i*4+1]-person.MOUTH.FIRST
		attached[side]+=1
		if point.y>-12.9 or point.y< -128.1 or point.x*(side*2-1)<-.001:wrong+=1
		if absf(point.x)<3. and absf(point.y-target.x)<4.:max_lip=maxf(max_lip,w)
		min_contact=minf(min_contact,a[Mesh.ARRAY_COLOR][i].a)
	var label="Gesicht "+str(person.id)+" "
	check(wrong==0 and attached[0]>48 and attached[1]>48,label+"Bindung "+str(attached))
	check(max_lip<.201,label+"Lippenschluss "+str(max_lip))
	check(min_contact<.73,label+"Schattierung "+str(min_contact))
	var quiet=person.MOUTH.expression(1.,person.id,.0,.0,.0,.0,.0)
	var greet=person.MOUTH.expression(1.,person.id,.93,.6,.0,.0,.0)
	check(greet>quiet+.472,label+"Gruß")
	check(person.MOUTH.expression(1.,person.id,.93,.6,1.,.0,.0)<.0,label+"Stress")
	check(person.MOUTH.expression(1.,person.id,.93,.6,1.,1.,1.)==.0,label+"Entspannung")
	for side in 2:
		var j=person.MOUTH.FIRST+side
		var rest=person.get_bone_rest(j).origin
		person.mood=greet
		person.expression(.083,Vector2(.016,.047))
		var movement=person.get_bone_pose_position(j)-rest
		check(movement.y>.002 and movement.y<.006 and movement.x*(side*2-1)>.001,label+"Mundwinkel")
		person.mood=.0
		person.expression(.0,Vector2.ZERO)
		check(person.get_bone_pose_position(j).distance_to(rest)<.00001,label+"Ruhelage")

func go():
	var file=FileAccess.open("res://personen/wimpern.nord",FileAccess.READ)
	file.seek(12)
	for i in 2:
		file.get_32()
		file.get_32()
		var length=file.get_32()
		file.seek(file.get_position()+length)
	for id in 6:
		var person=ACTOR.new()
		root.add_child(person)
		person.create(self,id)
		check(file.get_32()==id,"Reihenfolge "+str(id))
		file.get_32()
		file.get_32()
		var ids=file.get_buffer(12*LASH.LINES).to_int32_array()
		var ratios=file.get_buffer(12*LASH.LINES).to_float32_array()
		for pose in [-.907,.0,.861]:
			person.mood=pose
			examine(person,ids,ratios)
		expressions(person)
		file.seek(file.get_position()+20*LASH.N+12*LASH.TRIANGLES)
		person.queue_free()
	check(file.get_position()==file.get_length(),"Datenende")
	print(ties," Ansatzpunkte · Abweichung %.3f mm · "%maximum,rays," Sichtproben · ",leaks," Lichtlecks")
	print("Lidschlag ",passed," bestanden · ",failed," Fehler")
	await process_frame
	await process_frame
	quit(1 if failed>0 else 0)
