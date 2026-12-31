extends SceneTree
# Die Messung betrachtet Materialpunkte der Haut. Ein errechneter Anker
# am Lenkrad allein belegt den Kontakt zum Kranz noch nicht.
const DRIVER=preload("res://code/Insasse.gd")
var night:=.0
var wetter
func read_name(f:FileAccess)->String:
	return f.get_buffer(f.get_32()).get_string_from_utf8()
var errors=0
var checks=0
func _initialize():
	call_deferred("go")
func check(result:bool,label:String):
	checks+=1
	if not result:
		errors+=1
		if errors<=8:print("FEHLER ",label)
func go():
	for id in 6:
		var rider=DRIVER.new()
		root.add_child(rider)
		rider.create(self,id)
		rider.suit.set_tier(0)
		var actor=rider.suit
		var grid=actor.actor.mesh.surface_get_arrays(0)
		var vertex:PackedVector3Array=grid[Mesh.ARRAY_VERTEX]
		var bone:PackedInt32Array=grid[Mesh.ARRAY_BONES]
		var w:PackedFloat32Array=grid[Mesh.ARRAY_WEIGHTS]
		var palm=[[],[]]
		for i in vertex.size():
			var joint=bone[i*4]
			if joint in [7,13] or joint in range(21,29):
				var k=int(vertex[i].x>.0)
				var buck=i*4
				var next=bone[buck+1]
				if w[buck]>.99 or next>=21:palm[k].append(i)
		var driver_base:Transform3D
		var rest=[]
		for j in actor.get_bone_count():rest.append(actor.get_bone_global_rest(j).affine_inverse())
		var axle=Vector3.ZERO
		var dmin=INF
		var dmax=0.
		var mean=.0
		var scored=0
		var sampled=0
		var models=["dienst"] if id==0 else ["0","1","2","3","4"]
		for key in models:
			rider.place(key)
			driver_base=actor.transform
			var z:float=rider.column[2]
			axle=Vector3(0,z,sqrt(1.-z*z))
			for h in range(-8,9):
				var heading=h*.079
				rider.inertia=Vector2(.09*sin(h*1.16),.071*cos(h*.81))
				rider.pose(heading)
				var mat=[]
				for j in rest.size():mat.append(driver_base*actor.get_bone_global_pose(j)*rest[j])
				for k in 2:
					var side=1.-k*2.
					var grip:Vector3=rider.grip(side,heading)
					var m=INF
					var scored_here=0
					var thumb=INF
					var fingers=INF
					for i in palm[k]:
						var j=4*i
						var p=mat[bone[j]]*vertex[i]*w[j]
						if w[j+1]>.0001:p+=(mat[bone[j+1]]*vertex[i])*w[j+1]
						if p.distance_squared_to(grip)>.00763:continue
						var radius=p-rider.column[0]
						var a=axle.dot(radius)
						var r=(radius-axle*a).length()-rider.column[1]
						var d=Vector2(a,r).length()
						if d<.021:scored_here+=1
						m=minf(m,d)
						if bone[j+1]==24+4*k:thumb=minf(thumb,d)
						else:fingers=minf(fingers,d)
						sampled+=1
					dmin=minf(dmin,m)
					dmax=maxf(dmax,m)
					mean+=m
					scored+=scored_here
					check(.011<m and maxf(thumb,fingers)<.021 and scored_here>22,
						key+" Hand "+str([actor.id,k,h,snappedf(thumb*1000.,.1),snappedf(fingers*1000.,.1),scored_here]))
		print("Figur ",id," Kranzabstand min %.2f Ø %.2f max %.2f mm, Kontakt %.2f %%"%[dmin*1e3,mean*1e3/(34.*models.size()),dmax*1e3,scored*100./maxi(1,sampled)])
		rider.queue_free()
	print("Griff ",checks-errors," bestanden · ",errors," Fehler")
	await process_frame
	await process_frame
	quit(0 if errors==0 else 1)
