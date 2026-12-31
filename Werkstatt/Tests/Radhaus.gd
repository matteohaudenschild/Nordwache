extends SceneTree
# Reifenhülle gegen die tatsächlich eingebauten Radkästen prüfen.
# Dieselbe Karosserie wird bei wechselndem Lenkeinschlag, Wanken,
# Bremsnicken und den beiden Endlagen der Federung abgetastet.
const SPRING=preload("res://code/Federweg.gd")
const ENGINE=preload("res://code/Fahrwerk.gd")
const ROAD=preload("res://code/Fahrgrund.gd")
var passes:=0
var faults:=0
var samples:=0
var min_gap:=INF
var k
func _initialize():call_deferred("go")
func check(v:bool,msg:String):
	if v:passes+=1
	else:
		print("FEHLER ",msg)
		faults+=1

# Den Meridian aus der Reifenflanke und dem Laufstreifen gewinnen,
# so dass die gerundete Schulter mit geprüft wird.
func shape(mesh:Mesh,key:String,radius:float)->PackedVector3Array:
	var surface=mesh.surface_get_arrays(0)
	var positions:PackedVector3Array=surface[Mesh.ARRAY_VERTEX]
	var tags:PackedVector2Array=surface[Mesh.ARRAY_TEX_UV2]
	var cuts={}
	var breadth=.0
	for j in positions.size():
		if roundi(tags[j].x) not in [3,21]:continue
		var point=positions[j]
		var width=roundi(absf(point.x)*100000.)
		breadth=maxf(breadth,absf(point.x))
		cuts[width]=maxf(cuts.get(width,.0),Vector2(point.z,point.y).length())
	check(breadth>.09 and absf(2.*breadth-ROAD.width(key))<.001,key+" Laufflächenbreite "+str(breadth))
	var rings=PackedVector3Array()
	var widths=cuts.keys()
	widths.sort()
	var last=-.25
	var high=.0
	for width in widths:
		var x:float=width*.00001
		var r:float=cuts[width]
		if x<.78*breadth and x-last<.029 and r<radius-.0001:continue
		if x-last<.0053 and breadth-x>.0001:continue
		if r<.74*radius and breadth-x>.0001:continue
		if r<radius-.005 and x<.73*breadth:continue
		last=x
		high=maxf(r,high)
		for s in ([1.] if x<.0001 else [-1.,1.]):
			for j in 112:
				var a=TAU*j/112.
				# Nahe am unteren Radlauf engere Abstände wählen.
				if j%4!=0 and (cos(a)>.0 or cos(a)<-.58):continue
				rings.append(Vector3(s*x,r*cos(a),r*sin(a)))
	check(absf(high-radius)<.001 and rings.size()>=196,key+" Schulter und Scheitel "+str([high,radius,rings.size()]))
	return rings

func examine(label:String,key:String,tyre:String):
	var mesh=k.meshes[label]
	var faces=PackedVector3Array()
	var m=ENGINE.new()
	var hubs=k.flotte.hubs[key]
	m.setup(key,hubs)
	for j in mesh.get_surface_count():
		var a=mesh.surface_get_arrays(j)
		var pts:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
		var ids:PackedInt32Array=a[Mesh.ARRAY_INDEX]
		for f in range(0,ids.size(),3):
			var p=pts[ids[f]]
			var q=pts[ids[f+1]]
			var r=pts[ids[f+2]]
			if minf(p.y,minf(q.y,r.y))>.91:continue
			if maxf(absf(p.x),maxf(absf(q.x),absf(r.x)))<.31:continue
			if maxf(absf(p.z),maxf(absf(q.z),absf(r.z)))<.56:continue
			faces.append(p*100.)
			faces.append(q*100.)
			faces.append(r*100.)
	var shell=TriangleMesh.new()
	check(shell.create_from_faces(faces),label+" Radhausschale")
	var rays=shape(k.meshes[tyre],key,m.radius)
	var limit:float=SPRING.COMPRESSION[key]
	var poses=[Vector3.ZERO,Vector3(.0,-m.stopper.droop,.0),Vector3(.0,limit,.0)]
	for side in [-1.,1.]:
		poses.append(Vector3(.0,limit,.077*side))
		poses.append(Vector3(.049*side,limit,.0))
		for sign_d in [-1.,1.]:
			poses.append(Vector3(.021*side,limit,.077*sign_d))
			poses.append(Vector3(.049*side,limit,.026*sign_d))
	for p in poses.duplicate():
		if p.y>.0 and absf(p.x)+absf(p.z)>.0001:poses.append(Vector3(p.x,-m.stopper.droop,p.z))
	var nearest=INF
	var initial=samples
	for w in 4:
		var hub:Vector3=hubs[w]
		var count=0
		var first=[]
		var small=INF
		for pose in poses:
			var rot=Basis.from_euler(Vector3(pose.x,0.,pose.z))
			var origin=SPRING.offset(rot,.0,hubs[0].y)
			var delta=pose.y-hub.z*pose.x+hub.x*pose.z
			var inv=rot.transposed()
			var center=inv*(hub+Vector3.UP*delta-origin)*100.
			for n in (range(-5,6) if w%2==0 else [0]):
				var yaw=m.wheel_yaw(w,m.max_lock*n/5.)
				var basis=inv*Basis(Vector3.UP,yaw)
				for ray in rays:
					var v=basis*ray*100.
					var hit=shell.intersect_segment(center,center+v*1.149)
					samples+=1
					if hit.is_empty():continue
					var gap=(center.distance_to(hit.position)-v.length())*10.
					if gap<small:
						first=[pose,snappedf(yaw,.0001),hit.position*.01,ray]
						small=gap
					if gap<1.:count+=1
		check(count==0 and small<130.,label+" Rad "+str(w)+" Durchstöße "+str([count,small,first]))
		nearest=minf(nearest,small)
	min_gap=minf(min_gap,nearest)
	print(label,"   ",samples-initial," Strahlen · engster Abstand %.3f mm"%nearest)

func go():
	var g=load("res://code/Spiel.gd").new()
	g.test_only=true
	root.add_child(g)
	k=g.k
	examine("wagen","dienst","rad")
	for key in ["0","1","2","3","4"]:
		examine("verkehr"+key,key,"rad"+key)
		examine("kolonne"+key,key,"rollen"+key)
	print(samples," Hüllstrahlen · mindestens %.3f mm"%min_gap)
	print("Radhaus ",passes," bestanden · ",faults," Fehler")
	g.queue_free()
	await process_frame
	await process_frame
	quit(1 if faults else 0)
