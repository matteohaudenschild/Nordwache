extends SceneTree
var g
var b
var s
var fails:int=0
var passes:int=0
func _initialize():
	call_deferred("go")
func check(v:bool,msg:String):
	if v:passes+=1
	else:
		print("FEHLER ",msg)
		fails+=1
func stage(pos:Vector2,angle:float,mps:=0.,wet:=false):
	b.reset()
	b.free_mode=true
	b.k.wetter.regen=wet
	b.car_pos=pos
	b.car_angle=angle
	b.enter()
	b.handbrake=false
	b.commands=Vector2.ZERO
	b.speed=mps
	s.traffic.refresh(b.car_pos,true)
var t
func go():
	g=load("res://code/Spiel.gd").new()
	g.test_only=true
	root.add_child(g)
	seed(78)
	b=g.b
	s=g.s
	t=s.traffic
	b.test_commands=true
	b.commands=Vector2.ZERO
	for key in ["dienst","0","1","2","3","4"]:
		check_car(key)
	g.start(true)
	check_loose()
	print("Bildlauf ",passes," bestanden · ",fails," Fehler")
	g.queue_free()
	await process_frame
	await process_frame
	quit(0 if fails==0 else 1)

func check_car(key:String):
	g.start(true)
	stage(Vector2(-4.,20.87),PI-.00035,7.,true)
	b.select_car(key)
	b.speed=7.
	b.cockpit=false
	b.chase_angle=PI-.00035
	b.car_angle=PI-.00035
	b.motor.lock=-.24
	b.steer=-.68
	b.motor.angular=-.61
	b.motor.lateral=-.522
	b.motor.spin[1]=-PI+.021
	b.commands=Vector2(-1.,1.)
	b.step(1./60.)
	var m=b.motor
	var start=b.last_place
	var delta=b.car_pos-start
	var rotate=angle_difference(b.previous_chase,b.chase_angle)
	var error=.0
	var spin_error=.0
	for i in 12:
		var u=i/12.
		b.update_view(.001,u)
		var heading=atan2(b.camera.global_basis.z.x,b.camera.global_basis.z.z)
		error=maxf(error,absf(angle_difference(heading,b.previous_chase+rotate*u)))
		var rot=lerp_angle(b.previous_spin[1],m.spin[1],u)
		var ref=Basis.from_euler(Vector3(-rot,PI,0.))
		spin_error=maxf(spin_error,1.-b.wheels[1].basis.z.dot(ref.z))
	check(b.car_angle< -3.1 and absf(rotate)>.0001 and error<.00003,"Außenkamera am Winkelübergang "+key)
	check(spin_error<.00001,"Abrollwinkel am Sprung über Pi "+key)
	check(b.plane(b.car.position).distance_to(start+delta*(11./12.))<.00001,"Fahrzeugposition "+key)
	b.cockpit=true
	b.sweep=.998
	b.step(1./60.)
	var end_wipe=b.sweep
	var changed=b.previous_lock-m.lock
	var old=[m.pitch,m.roll,m.lock,m.heave,m.rpm,b.speed,b.car_pos,b.car_angle,m.spin.duplicate()]
	b.update_view(.002,.5)
	check(end_wipe<.04 and minf(b.last_drop,1.-b.last_drop)<.024,"Wischer läuft durch "+key)
	check(absf(changed)>.0001 and absf(b.last_grip+(m.lock+changed*.5)*preload("res://code/Lenksaeule.gd").RATIOS[key])<.00051,"Lenkrad folgt "+key)
	var axle=m.axle_height[0]
	var axis:Vector3=b.body_shell.transform*(Vector3.UP*axle)
	var target=Vector3.UP*(axle+.5*(b.previous_tilt.y+m.heave))
	check(axis.distance_to(target)<.000001,"Einfedern um die Nabenhöhe "+key)
	check(absf(b.body_shell.rotation.z-.5*(b.previous_tilt.z+m.roll))<.000001,"Neigung "+key)
	check(old==[m.pitch,m.roll,m.lock,m.heave,m.rpm,b.speed,b.car_pos,b.car_angle,m.spin.duplicate()],"Keine Rückwirkung auf Physik "+key)
	print("Blickfehler ",key," ",error," Winkel ",rotate," Rad ",spin_error)

func check_loose():
	stage(Vector2(-4.,20.87),-PI*.5)
	var a=t.lots[8]
	a.align(Vector2(-10.,20.87),-PI*.5)
	t.enabled=true
	t.rebuild()
	t.refresh(b.car_pos,true)
	var old=a.pos
	var initial=a.yaw
	t.contact.shove(a,Vector2(7.,0.),.65)
	b.step(1./60.)
	t.render_frame(.25)
	check(old.distance_to(a.pos)>.06,"Rutschbewegung vorhanden")
	var center:Vector3=a.model.to_global(Vector3.UP*g.k.flotte.hubs[a.key][0].y)
	check(b.plane(center).distance_to(old.lerp(a.pos,.25))<.0001,"Rutschen über beide Teilschritte")
	var model=a.model.transform
	for j in 15:t.render_frame(.25)
	check(model.is_equal_approx(a.model.transform),"Kein Versatz bei wiederholter Darstellung")
	check(absf(angle_difference(a.model.rotation.y,lerp_angle(initial,a.yaw,.25)))<.0001,"Drehung über beide Teilschritte")
