extends SceneTree
# Heranwinken und Weiterfahrt. Die Tests lesen die endgültigen Seitenscheiben
# aus den importierten Fahrzeugen und prüfen sie beidseitig gegen die Kollision.
const GLASS=preload("res://code/Scheibenkontakt.gd")
var g
var b
var k
var s
var t
var checked:=0
var failed:=0
var samples:=0

func _initialize():call_deferred("go")
func check(result:bool,label:String):
	checked+=1
	if not result:
		if failed<16:print("FEHLER ",label)
		failed+=1

func sheet(key:String,name:String,car):
	var mesh=k.meshes[name]
	var pane=mesh.surface_get_arrays(1)
	var glass=GLASS.new(pane)
	var paint=car.finish
	var ids:PackedInt32Array=pane[Mesh.ARRAY_INDEX]
	var kind:PackedVector2Array=pane[Mesh.ARRAY_TEX_UV2]
	var field:PackedVector2Array=pane[Mesh.ARRAY_TEX_UV]
	var pos:PackedVector3Array=pane[Mesh.ARRAY_VERTEX]
	var left=0
	var right=0
	var stable=true
	var half=0
	var mismatches=0
	for i in range(0,ids.size(),3):
		var ia=ids[i]
		var ib=ids[i+1]
		var ic=ids[i+2]
		if kind[ia].x!=27.:continue
		if kind[ib].x!=27. or kind[ic].x!=27.:stable=false
		var point=(pos[ia]+pos[ib]+pos[ic])/3.
		var v=(field[ia]+field[ib]+field[ic])/3.
		if point.x<0.:left+=1
		else:right+=1
		if v.y<.24 or v.y>.69 or v.x<.0002 or v.x>v.y:stable=false
		var normal=(pos[ib]-pos[ia]).cross(pos[ic]-pos[ia]).normalized()
		for value in [Vector2.ZERO,Vector2(.16,.83),Vector2(.5,.5),Vector2(.79,.16),Vector2.ONE]:
			paint.lower(value)
			var q=glass.probe(Transform3D.IDENTITY,point+.0011*normal,point-.0011*normal,paint)
			var ratio=value[0] if point.x<.0 else value[1]
			var visible=v.x>=ratio*v.y
			if ratio==.5 and visible:half+=1
			if q.has("heber")!=visible:mismatches+=1
			samples+=1
	check(left>4 and left==right and stable,name+" Fensterführung")
	check(half>1 and half<left+right-1,name+" halber Hub")
	check(mismatches==0,name+" "+str(mismatches)+" Abweichungen")
	paint.lower(Vector2.ZERO)
	var shell=mesh.surface_get_arrays(0)
	var hub:PackedVector2Array=shell[Mesh.ARRAY_TEX_UV2]
	var p:PackedVector3Array=shell[Mesh.ARRAY_VERTEX]
	var row=preload("res://code/Lenksaeule.gd").COLUMN[key]
	var center:Vector3=row[0]
	var axis=Vector3(.0,row[2],sqrt(1.-row[2]*row[2]))
	var grip=0
	var spokes=0
	var shift=.0
	var reach=.0
	var wheel=0.
	for j in hub.size():
		if hub[j].x<32.:continue
		if hub[j].x==42.:grip+=1
		else:spokes+=1
		var radius=p[j]-center
		wheel=maxf(wheel,radius.length())
		var turned=radius.rotated(axis,-PI)
		reach=maxf(reach,turned.distance_to(radius))
		shift=maxf(shift,absf(turned.dot(axis)-radius.dot(axis)))
	check(grip>60 and spokes>20 and wheel<.24 and wheel>.16,name+" Kranz, Speichen und Nabe")
	check(reach>.29 and shift<.000002,name+" Drehachse im Modell")

func control(key:String,side:float,rate:int):
	g.start()
	t.enabled=true
	t.visible=true
	var car=t.cars.filter(func(c):return c.key==key and c.guest_id>0)[0]
	var tag=key+" "+str(side)+" "+str(rate)
	car.align(Vector2(-19.316,19.04),-PI*.5)
	car.model.visible=true
	b.pos=car.pos+b.right(car.yaw)*side*1.656
	b.yaw=atan2(b.pos.x-car.pos.x,b.pos.y-car.pos.y)
	b.pitch=-.137
	b.street_cars=[car]
	b.update_view(.0)
	var dt=1./rate
	car.speed=3.12
	t.detail_for(car,3.,dt)
	g.key_press(KEY_E)
	check(car.yielding>0. and not b.driving,tag+" Haltzeichen")
	for j in rate:t.window_tick(car,dt)
	check(car.finish.open==Vector2.ZERO and car.driver.acknowledge==.0,tag+" Während der Fahrt geschlossen")
	car.speed=.0
	var slot=0 if side<.0 else 1
	var before=.0
	var maxstep=.0
	var continuity=true
	var shown=false
	var end=.0
	for j in 2*rate:
		t.window_tick(car,dt)
		t.detail_for(car,3.,dt)
		var stage:Vector2=car.finish.window.get_shader_parameter("oeffnung") if car.finish.open!=Vector2.ZERO else Vector2.ZERO
		if stage[1-slot]>.0 or stage[slot]<before:continuity=false
		if stage[slot]>.14 and stage[slot]<.79:shown=true
		maxstep=maxf(maxstep,stage[slot]-before)
		before=stage[slot]
		if end==.0 and stage[slot]>.995:end=(j+1)*dt
	check(before>.999 and shown and continuity and maxstep*rate<1.28,tag+" gleichmäßiges Öffnen")
	check(end>1.21 and end<1.81 and car.driver.acknowledge>1.,tag+" Reaktionszeit")
	check(s.prompt().size()==4 and s.prompt()[3]=="release",tag+" Freigabe am Fahrzeug")
	var h=g.kit.hit
	var actor=car.driver if side<0. else car.passenger
	var center:Vector3=actor.suit.global_transform*actor.suit.get_bone_global_pose(4).origin
	var from=center+Vector3(.12,.173,2.38*side)
	var ray=center-from
	var opened=h.cast(from,ray,7.)
	check(opened.get("person")==actor and not opened.has("fenster"),tag+" Sichtweg offen")
	g.key_press(KEY_T)
	check(car.yielding==.0 and car.release_time>.4 and not b.driving and not s.free_mode and s.duty==0,tag+" Freigabe ohne Schichtwechsel")
	for j in 2*rate:
		t.window_tick(car,dt)
		t.detail_for(car,3.,dt)
	check(car.finish.open==Vector2.ZERO and car.release_time==.0 and car.driver.attention.length()<.05,tag+" Schließen und Weiterfahrt")
	center=actor.suit.global_transform*actor.suit.get_bone_global_pose(4).origin
	from=center+Vector3(.12,.173,2.38*side)
	ray=center-from
	var sealed=h.cast(from,ray,7.)
	check(sealed.get("person")==actor and sealed.has("fenster"),tag+" Sichtweg geschlossen")
	if sealed.has("fenster"):
		var layer=sealed.fenster
		h.chip(layer[0],layer[1],layer[2],true,layer[3])
		var decal=h.marks.back()
		var high=decal.position
		car.finish.lower(Vector2.ONE*.11)
		h.move_glass()
		check(decal.position.y<high.y-.03 and decal.visible,tag+" Glasmacke bewegt sich")
		car.finish.lower(Vector2.ONE)
		h.move_glass()
		check(not decal.visible,tag+" Glasmacke in der Tür")
		car.finish.lower(Vector2.ZERO)
		h.move_glass()
		check(decal.visible and decal.position.distance_to(high)<.00001,tag+" Glasmacke folgt nach oben")
	car.steering=.25
	t.detail_for(car,2.,dt)
	check(absf(car.finish.body.get_shader_parameter("drehwinkel")+.25*preload("res://code/Lenksaeule.gd").RATIOS[key])<.00001,tag+" Lenkübersetzung")
	car.yielding=14.
	for j in 2*rate:t.window_tick(car,dt)
	g.key_press(KEY_E)
	check(b.driving and t.active==car and s.free_mode and t.dismounted.size()==2,tag+" Fahrzeugübernahme")
	for j in 2*rate:t.window_tick(car,dt)
	check(car.finish.open==Vector2.ZERO and car.yielding==.0,tag+" Eigener Wagen")
	g.key_press(KEY_E)

func go():
	g=load("res://code/Spiel.gd").new()
	g.test_only=true
	root.add_child(g)
	seed(821)
	b=g.b
	k=g.k
	s=g.s
	t=s.traffic
	b.test_commands=true
	b.commands=Vector2.ZERO
	g.start()
	sheet("dienst","wagen",t.active)
	for i in 5:
		var key=str(i)
		var car=t.cars.filter(func(c):return c.key==key)[0]
		sheet(key,"verkehr"+key,car)
		sheet(key,"kolonne"+key,car)
		for rate in [30,60,120]:
			for side in [-1.,1.]:control(key,side,rate)
	print("Haltezeichen ",checked-failed," bestanden · ",failed," Fehler · ",samples," Glasproben")
	g.queue_free()
	await process_frame
	await process_frame
	quit(0 if failed==0 and checked==505 else 1)
