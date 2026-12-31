extends SceneTree
# Verformte Jacken im Koordinatensystem des Brustbeins prüfen.
# Der Aufdruck muss auch aus schräger Sicht und bei wechselndem LOD frei sein.
const ACTOR=preload("res://code/Darsteller.gd")
var errors:=0
var checks:=0
var depth:=INF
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
	for id in 6:
		var avatar=ACTOR.new()
		root.add_child(avatar)
		avatar.create(self,id)
		for lod in 3:
			avatar.set_tier(lod)
			var mesh=avatar.actor.mesh
			var skin=mesh.surface_get_arrays(0)
			var color:PackedColorArray=skin[Mesh.ARRAY_COLOR]
			var loc:PackedVector2Array=skin[Mesh.ARRAY_TEX_UV2]
			var face:PackedVector3Array=skin[Mesh.ARRAY_VERTEX]
			var eyes=[0,0]
			for i in loc.size():
				if color[i].b<.35:continue
				var p=loc[i]
				if p.y<7. or p.y>27. or absf(p.x)>60. or absf(p.x)<9.:continue
				if absf(p.x-1000.*face[i].x)>.12:continue
				eyes[int(p.x>.0)]+=1
			var label=str([id,lod])
			check(eyes[0]>1 and eyes[1]>1,label+" Brauen "+str(eyes))
			check(mesh.get_surface_count()==(6 if lod==0 else 5),label+" Flächen")
			check((id<4)==(avatar.badge!=null),label+" Ausstattung")
			var coat=mesh.surface_get_arrays(1)
			var region:PackedVector2Array=coat[Mesh.ARRAY_TEX_UV2]
			var tris:PackedInt32Array=coat[Mesh.ARRAY_INDEX]
			var leaks=0
			for j in range(0,tris.size(),3):
				var zone=region[tris[j]].x
				if zone!=region[tris[j+1]].x or zone!=region[tris[j+2]].x:leaks+=1
			check(leaks==0 and not tris.is_empty(),label+" Farbübergänge innerhalb einer Fläche "+str(leaks))
			if id>3:continue
			var garment=avatar.badge.get_child(0)
			var test=grid(garment)
			var areas=[]
			for step in 8:
				var u=TAU*step/8.
				avatar.animate(u,.84,u,float(step==2),float(step==6),.0,.0)
				var result=fit(avatar,coat,test)
				samples+=result.w
				areas.append(result.x)
				depth=minf(depth,result.x)
				check(result.x>.0002 and result.y<.024 and result.z<.012 and result.w>53,label+" Haltung "+str(step)+" "+str(result))
			print("Modell ",id," LOD ",lod," Abstand mm %.2f – %.2f"%[areas.min()*1000.,areas.max()*1000.])
		avatar.queue_free()
	print("Oberfläche ",samples," Punkte, min %.3f mm"%(depth*1000.))
	print("Anprobe ",checks-errors," bestanden · ",errors," Fehler")
	await process_frame
	await process_frame
	quit(0 if errors==0 else 1)

func grid(garment)->PackedVector3Array:
	var a=garment.mesh.surface_get_arrays(0)
	var pos:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
	var areas:PackedVector2Array=a[Mesh.ARRAY_TEX_UV2]
	var index:PackedInt32Array=a[Mesh.ARRAY_INDEX]
	var result=PackedVector3Array()
	for i in range(0,index.size(),3):
		if areas[index[i]].x>.5:continue
		var p=garment.transform*pos[index[i]]
		var q=garment.transform*pos[index[i+1]]
		var r=garment.transform*pos[index[i+2]]
		# Flächenmitte, Ecken und Kanten.
		for u in 5:
			for v in 5-u:result.append(p+(q-p)*(.25*u)+(r-p)*(.25*v))
	return result

func fit(avatar,coat,test:PackedVector3Array)->Vector4:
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
		if rest.y<.03 or rest.y>.26 or rest.z<-.018:continue
		var v=Vector3.ZERO
		for j in 4:
			var t=4*i+j
			if weights[t]>.0:v+=(tf[ids[t]]*pos[i])*weights[t]
		moved[i]=v
		if v.y>.067 and v.y<.23 and v.z>.05 and v.x*(1 if avatar.id==0 else -1.)>-.012:selected[i]=1
	var tris=PackedVector3Array()
	for j in range(0,ix.size(),3):
		if selected[ix[j]]+selected[ix[j+1]]+selected[ix[j+2]]==0:continue
		for k in 3:tris.append(moved[ix[j+k]])
	var lo=INF
	var hi=-INF
	var mean=.0
	var num=0
	for p in test:
		var orig=p+Vector3.BACK*.195
		var h=-INF
		for j in range(0,tris.size(),3):
			var q=Geometry3D.ray_intersects_triangle(orig,Vector3.FORWARD,tris[j],tris[j+1],tris[j+2])
			if q!=null:h=maxf(h,q.z)
		if not is_finite(h):continue
		var gap=p.z-h
		lo=minf(lo,gap)
		hi=maxf(hi,gap)
		num+=1
		mean+=gap
	return Vector4(lo,hi,mean/maxi(num,1),num)
