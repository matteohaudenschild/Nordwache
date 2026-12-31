extends SceneTree
# Bodenkontakt und die gerippte Oberfläche des Gaspedals prüfen,
# einschließlich der aus Blender geladenen Schuhsohlen und Pedale.
const FIT=preload("res://code/Fussraum.gd")
const RIDER=preload("res://code/Insasse.gd")
var passed=0
var failed=0
var count=0
var floor_error=.0
var gas_error=.0
var clearance=INF
var pedal=Vector3(0.,1.2,1.).normalized()
var ramps={}
var carpets={}
var closet=INF
var cleat=INF
var frame=[]
func _initialize():call_deferred("go")
func check(v:bool,msg:String):
	if v:passed+=1
	else:
		failed+=1
		if failed<16:print("FEHLER ",msg)

func geometry(mesh:Mesh,id:int)->TriangleMesh:
	var a=mesh.surface_get_arrays(0)
	var pos=a[Mesh.ARRAY_VERTEX]
	var ids=a[Mesh.ARRAY_INDEX]
	var uv=a[Mesh.ARRAY_TEX_UV2]
	var points=PackedVector3Array()
	var base=PackedVector3Array()
	var mats=0
	var rubber=0
	for i in range(0,ids.size(),3):
		var j=ids[i]
		var p:Vector3=pos[j]
		if uv[j].x==31. and absf(p.y-FIT.MAT[id])<.0002:
			mats+=1
			for r in 3:base.append(pos[ids[i+r]]*100.)
		if uv[j].x!=26. or p.x>-.11 or p.y<FIT.MAT[id]+.017 or p.y>FIT.MAT[id]+.152:continue
		var plane=(p.z+1.2*(p.y-FIT.MAT[id])-FIT.PEDAL[id])/sqrt(2.44)
		if absf(plane)>.0003 and absf(plane+.002)>.0003:continue
		var b:Vector3=pos[ids[i+1]]
		var c:Vector3=pos[ids[i+2]]
		if maxf(absf(pedal.dot(p-b)),absf(pedal.dot(p-c)))>.0004:continue
		points.append_array(PackedVector3Array([p*100.,b*100.,c*100.]))
		rubber+=1
	carpets[id]=TriangleMesh.new()
	if mats>0:carpets[id].create_from_faces(base)
	check((mats==4 if id!=4 else mats>4) and rubber==28,"Bauform "+str(id)+" Matten und Rippen "+str([mats,rubber]))
	var plates=TriangleMesh.new()
	if points.size()>0:plates.create_from_faces(points)
	return plates

func pose(person,passenger:bool,level:int,id:int):
	person.place(str(id))
	var actor=person.suit
	actor.set_tier(level)
	var key=str([person.signed_id,id,passenger,level])
	var low=[INF,INF]
	var pressure=INF
	var closest=INF
	for j in actor.get_bone_count():frame[j]=actor.transform*actor.get_bone_global_pose(j)*actor.get_bone_global_rest(j).affine_inverse()
	var a=actor.actor.mesh.surface_get_arrays(2)
	var vert=a[Mesh.ARRAY_VERTEX]
	var bone=a[Mesh.ARRAY_BONES]
	var w=a[Mesh.ARRAY_WEIGHTS]
	var left=-INF
	var right=INF
	var foot=Vector3.ZERO
	var heel=[Vector3.ZERO,Vector3.ZERO]
	var contact=Vector3.ZERO
	for i in vert.size():
		if vert[i].y>.147:continue
		var v=Vector3.ZERO
		for j in range(4*i,4*i+4):
			if w[j]>.0001:v+=frame[bone[j]]*vert[i]*w[j]
		var k=int(vert[i].x>.0)
		if id==4 and v.z< -1.175:
			closet=minf(closet,.512-absf(v.x))
			if k==1:left=maxf(left,v.x)
			else:right=minf(right,v.x)
		if low[k]>v.y:
			low[k]=v.y
			heel[k]=v
		count+=1
		if k>0 or passenger:continue
		var d=v.z+1.2*(v.y-FIT.MAT[id])-FIT.PEDAL[id]
		if d<pressure:
			pressure=d
			foot=v
		if d<.009:
			var hit=ramps[id].intersect_segment(100.*v+pedal*3.,100.*v-pedal*3.)
			if not hit.is_empty():
				var margin=absf(pedal.dot(v-.01*hit.position))
				if margin<closest:
					closest=margin
					contact=v
	for k in 2:
		var gap=absf(low[k]-FIT.MAT[id])
		floor_error=maxf(gap,floor_error)
		check(gap<.003,key+" Fuß "+str([k,gap,heel[k]]))
		var point=heel[k]*100.
		var hit=carpets[id].intersect_segment(point+Vector3.UP,point-Vector3.UP)
		check(not hit.is_empty(),key+" Sohle vollständig auf der Matte "+str([k,heel[k]]))
	if id==4:cleat=minf(cleat,right-left)
	if passenger:return
	gas_error=maxf(closest,gas_error)
	check(closest<.003 and pressure>-.003,key+" Gas "+str([pressure,foot,closest,contact]))
	var c=person.column
	var axis=Vector3(0.,c[2],sqrt(1.-c[2]*c[2]))
	for i in 2:
		var joint=9+6*i
		var p:Vector3=actor.transform*actor.get_bone_global_pose(joint).origin
		var lever=p-c[0]
		var axial=lever.dot(axis)
		var d=Vector2(axial,(lever-axial*axis).length()-c[1]).length()-.115
		clearance=minf(clearance,d)
		check(d>.0,key+" Knie "+str([i,p,d]))

func go():
	var g=load("res://code/Spiel.gd").new()
	g.test_only=true
	root.add_child(g)
	for i in 5:ramps[i]=geometry(g.k.meshes["verkehr"+str(i)],i)
	for model in 6:
		for passenger in [false,true]:
			var person=RIDER.new()
			root.add_child(person)
			person.create(g.k,model,false,passenger)
			frame.resize(person.suit.get_bone_count())
			for id in 5:
				for level in 3:pose(person,passenger,level,id)
			person.queue_free()
	print("Transporter · Abstand zum Radhaus ",snappedf(closet*1000.,.01)," mm, zwischen den Schuhen ",snappedf(cleat*1000.,.01)," mm")
	check(closet>.0006 and cleat>.0006,"Schuhe im Transporter")
	print(count," Punkte an Schuhen · Matte max. %.3f mm · Pedal max. %.3f mm · Kniefreiheit min. %.2f cm"%[1000.*floor_error,1000.*gas_error,100.*clearance])
	print("Fußraum ",passed," bestanden · ",failed," Fehler")
	g.queue_free()
	await process_frame
	await process_frame
	quit(1 if failed>0 else 0)
