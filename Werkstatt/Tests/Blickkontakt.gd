extends SceneTree

var g
var b
var k
var t
var tests:=0
var errors:=0

func _initialize():
	call_deferred("go")
func check(result:bool,label:String):
	tests+=1
	if not result:
		errors+=1
		print("FEHLER ",label)
func go():
	g=load("res://code/Spiel.gd").new()
	g.test_only=true
	root.add_child(g)
	seed(64)
	b=g.b
	t=g.s.traffic
	k=g.k
	g.start(true)
	for freq in [30.,60.,120.]:duck_walk(freq)
	controller()
	for id in 6:eyes(id)
	for key in ["0","1","2","3","4"]:conversation(key)
	print("Blickkontakt ",tests-errors," bestanden · ",errors," Fehler")
	g.queue_free()
	await process_frame
	await process_frame
	quit(0 if errors==0 else 1)

func ctrl(active:bool):
	var e=InputEventKey.new()
	e.keycode=KEY_CTRL
	e.physical_keycode=KEY_CTRL
	e.pressed=active
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func duck_walk(rate:float):
	b.reset()
	b.test_commands=true
	b.commands=Vector2.ZERO
	b.pos=Vector2(4.,20.87)
	b.altitude=b.support(b.pos,.282)
	var pavement=b.altitude
	b.yaw=0.
	b.pitch=0.
	b.update_view(.0)
	var start:float=b.camera.global_position.y
	var label=str(rate)+" Hz "
	var y=start
	var lead=.0
	var clean=true
	b.duck_held=true
	for j in roundi(rate*.43):
		b.step(1./rate)
		b.update_view(1./rate,.5)
		var half:float=b.camera.global_position.y
		b.update_view(1./rate)
		var cur:float=b.camera.global_position.y
		if cur>y+.0001 or absf(half-(cur+y)*.5)>.0005:clean=false
		lead=maxf(lead,(y-cur)*rate)
		y=cur
	check(clean and lead<2.94,label+"weiches Absenken")
	check(absf(start-pavement-1.68)<.002 and absf(y-pavement-1.139)<.004 and b.grounded,label+"Fensterhöhe")
	var at=b.pos
	b.commands=Vector2(1.,.0)
	for j in roundi(rate*.36):b.step(1./rate)
	check(b.pos.distance_to(at)>.29 and b.pos.distance_to(at)<.53,label+"langsames Gehen")
	b.run_held=true
	for j in roundi(rate*.36):b.step(1./rate)
	check(b.duck<.002 and b.run_amount>.92,label+"Sprint richtet auf")
	b.run_held=false
	b.commands=Vector2.ZERO
	for j in roundi(rate*.36):b.step(1./rate)
	b.jump()
	for j in roundi(rate*.22):b.step(1./rate)
	check(b.duck<.01 and not b.grounded and b.altitude>.26,label+"Sprung")
	b.duck_held=false
	for j in roundi(rate*1.1):b.step(1./rate)
	check(b.grounded and b.duck<.001 and absf(b.camera.global_position.y-b.support(b.pos,.282)-1.68)<.007,label+"Landung")

func controller():
	b.reset()
	b.test_commands=false
	ctrl(true)
	for i in 23:b.step(1./60.)
	check(b.duck>.99,"Strg halten")
	ctrl(false)
	for i in 23:b.step(1./60.)
	check(b.duck<.01,"Strg lösen")
	var e=InputEventJoypadButton.new()
	e.device=17
	e.button_index=JOY_BUTTON_RIGHT_STICK
	e.pressed=true
	g._input(e)
	for j in 23:b.step(1./60.)
	check(b.pad.crouched and b.duck>.99,"RS umschalten")
	b.enter()
	check(not b.pad.crouched and b.duck<.001 and b.driving,"Einstieg")
	b.car_look=.7
	g._input(e)
	check(absf(b.car_look)<.00001 and not b.pad.crouched,"Blick gerade im Cockpit")
	b.reset()
	b.test_commands=true
	b.commands=Vector2.ZERO

func eyes(id:int):
	var suit=load("res://code/Darsteller.gd").new()
	g.add_child(suit)
	suit.create(k,id)
	check(suit.get_bone_count()==31 and suit.get_bone_parent(19)==4 and suit.get_bone_parent(30)==4,"Gelenkkette "+str(id))
	var original=suit.get_bone_pose_position(19)
	var right=suit.get_bone_pose_position(18)
	suit.expression(1.,Vector2.ZERO)
	check(original.y-suit.get_bone_pose_position(19).y>.005,"Oberlid "+str(id))
	check(suit.get_bone_pose_position(20).y>original.y+.001,"Unterlid "+str(id))
	suit.expression(.0,Vector2(.14,-.037))
	check(suit.get_bone_pose_position(19).is_equal_approx(original) and suit.get_bone_pose_position(18).is_equal_approx(right),"Ruhestellung "+str(id))
	var direction=suit.get_bone_pose_rotation(18)*Vector3.BACK
	check(direction.x>.118 and direction.y<-.028,"Blickachse "+str(id))
	var a=suit.actor.mesh.surface_get_arrays(0)
	var ids:PackedInt32Array=a[Mesh.ARRAY_BONES]
	var w:PackedFloat32Array=a[Mesh.ARRAY_WEIGHTS]
	var upper=0
	var lower=0
	var good=true
	for i in range(0,ids.size(),4):
		if ids[i+1]==19:upper+=1
		if ids[i+1]==20:lower+=1
		if absf(w[i]+w[i+1]+w[i+2]+w[i+3]-1.)>.003:good=false
	check(good and upper>45 and lower>45,"Hautgewichte "+str(id)+" "+str([upper,lower]))
	var duration:=0
	var closed:=false
	var count:=0
	for i in 1062:
		var amount=suit.LOOK.blink(i/60.)
		if amount>.94:
			if not closed:count+=1
			duration+=1
		closed=amount>.94
	check(count==5 and duration>11 and duration<27,"Takt "+str(id)+" "+str([count,duration]))
	suit.queue_free()

func conversation(key:String):
	var passengers=t.cars.filter(func(c):return c.guest_id>0 and c.key==key)
	var car=passengers[0]
	t.visible=true
	t.enabled=true
	car.align(Vector2(1.02,19.37),-PI*.5)
	car.model.visible=true
	car.yielding=14.
	car.speed=0.
	for side in [-1,1]:
		var at=car.model.position+Vector3(.66 if key=="4" else .18,1.139,1.45*side)
		b.camera.global_position=at
		for j in 60:t.detail_for(car,4.,1./60.)
		var label=key+" "+str(side)+" "
		for person in [car.driver,car.passenger]:
			check(-side*person.attention.x>.82,label+"Zuwendung")
			var pose:Transform3D=person.suit.global_transform*person.suit.get_bone_global_pose(4)
			var target=pose.origin.direction_to(at)
			check(pose.basis.z.normalized().dot(target)>.69,label+"Kopfrichtung")
		for signum in [-1.,1.]:
			var palm=car.driver.suit.transform*car.driver.suit.get_bone_global_pose(7 if signum>0. else 13)*car.driver.palm_offset(signum)
			check(palm.distance_to(car.driver.grip(signum,car.steering))<.035,label+"Hand am Lenkrad")
	car.speed=6.9
	for j in 60:t.detail_for(car,4.,1./60.)
	check(car.driver.attention.length()<.006 and car.passenger.attention.length()<.006,key+" Rückkehr zum Verkehr")
	car.model.visible=false
