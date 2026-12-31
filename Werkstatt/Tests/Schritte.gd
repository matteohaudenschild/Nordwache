extends SceneTree

const PERSON=preload("res://code/Darsteller.gd")
const SAMPLES=104
const GAIT=preload("res://code/Schritt.gd")
var checks:=0
var bad:=0

func _initialize():
	call_deferred("go")
func read_name(f:FileAccess)->String:
	return f.get_buffer(f.get_32()).get_string_from_utf8()
func check(ok:bool,msg:String):
	checks+=1
	if not ok:
		bad+=1
		if bad<6:print("FEHLER ",msg)
func go():
	check(GAIT.ROAD.prepare(),"Raster")
	for id in 6:
		var parent=Node3D.new()
		root.add_child(parent)
		if id%2==1:parent.scale=Vector3(.874,.944,.941)
		elif id==2:parent.scale=Vector3(1.03,1.007,1.021)
		var rig=PERSON.new()
		parent.add_child(rig)
		rig.create(self,id)
		for mode in 3:
			rig.grounding=mode!=0
			measure(rig,false,mode)
			if mode<2:measure(rig,true,mode)
		parent.queue_free()
	await process_frame
	await process_frame
	print("Schritte ",checks-bad," bestanden · ",bad," Fehler")
	quit(0 if bad==0 else 1)

func measure(rig,run:bool,mode:int):
	var shoe=rig.actor.mesh.surface_get_arrays(2)
	var pts:PackedVector3Array=shoe[Mesh.ARRAY_VERTEX]
	var joints:PackedInt32Array=shoe[Mesh.ARRAY_BONES]
	var weights:PackedFloat32Array=shoe[Mesh.ARRAY_WEIGHTS]
	var bottom=[[],[]]
	for i in pts.size():
		if pts[i].y<.059:bottom[int(pts[i].x>.0)].append(i)
	var last=[-1,-1]
	var prev=[Vector3.ZERO,Vector3.ZERO]
	var penetration:=.0
	var max_high:=.0
	var drift:=.0
	var total:=.0
	var steps:=0
	var jump:=.0
	var clear=[.0,.0]
	var root_y:=.0
	var scale=rig.get_parent().scale
	var parent=rig.get_parent()
	var dist=(GAIT.RUN if run else GAIT.WALK)*GAIT.SCALE[rig.id]*scale.z
	var stationary=mode==2
	if stationary:parent.rotation.y=1.391
	for i in (9 if stationary else SAMPLES+1):
		var phase=TAU*i/SAMPLES
		var where=Vector2(7.43,15.211+(float(i)/SAMPLES-.524)*dist)
		if stationary:where=Vector2(7.43,15.211)
		parent.position=Vector3(where.x,GAIT.ROAD.level(where) if mode else .0,where.y)
		rig.animate(phase,.0 if stationary else 1.,phase*.367,.0,float(run),.0,.0)
		var pelvis=(rig.global_transform*rig.get_bone_global_pose(0).origin).y
		if i>0:jump=maxf(jump,absf(root_y-pelvis))
		root_y=pelvis
		var bones:Array[Transform3D]=[]
		for j in 17:
			bones.append(rig.get_bone_global_pose(j)*rig.get_bone_global_rest(j).affine_inverse())
		var low=INF
		for leg in 2:
			var at=Vector3(0.,2.,0.)
			var idx=-1
			var contact=Vector3.ZERO
			for r in bottom[leg]:
				var p=Vector3.ZERO
				for z in 4:
					var wi=4*r+z
					if weights[wi]>.0:p+=(bones[joints[wi]]*pts[r])*weights[wi]
				p=rig.global_transform*p
				if rig.grounding:p.y-=GAIT.ROAD.level(Vector2(p.x,p.z))
				if r==last[leg]:contact=p
				if p.y<at.y:
					at=p
					idx=r
			low=minf(low,at.y)
			clear[leg]=maxf(clear[leg],at.y)
			if i>0 and at.y<.004 and prev[leg].y<.004:
				var slip=Vector2(contact.x-prev[leg].x,contact.z-prev[leg].z).length()
				drift=maxf(drift,slip)
				total+=slip
				steps+=1
			last[leg]=idx
			prev[leg]=at
		penetration=minf(penetration,low)
		max_high=maxf(max_high,low)
	var avg=total/maxi(steps,1)
	if stationary:
		check(maxf(clear[0],clear[1])<.002 and penetration>-.002 and jump<.001 and drift<.0004,
			"Stand am Absatz %d / %s / %.3f mm"%[rig.id,clear,penetration*1000])
		return
	var line=("Stufe " if mode==1 else "Ebene ")+("Lauf " if run else "Gang ")+"%d min %.2f frei %.2f Rutschen Ø %.2f max %.2f Abstand %.2f %.2f vertikal %.2f mm %d"%[rig.id,1000*penetration,1000*max_high,1000*avg,1000*drift,1000*clear[0],1000*clear[1],1000*jump,steps]
	print(line)
	check(penetration>-.002 and max_high<(.042 if run else .003),"Bodenkontakt "+line)
	check(steps>(65 if run else 99) and steps<(92 if run else 145) and avg<.00010 and drift<.00098,"Gleiten "+line)
	check(jump<.011,"Becken "+line)
	check(clear[0]>.03 and clear[1]>.03,"Abheben "+line)
