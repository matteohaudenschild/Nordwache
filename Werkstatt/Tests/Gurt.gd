extends SceneTree
# Nachlauf bei Bremsen, Front-, Heck- und Seitenkontakt. Die Position
# des Kopfes kommt aus dem echten Skelett, die der Kamera von der Fahrersicht.
const H=preload("res://code/Gurt.gd")
const F=preload("res://code/Fahrwerk.gd")
const P=preload("res://code/Insasse.gd")
var g
var b
var ok:=0
var fail:=0
var samples:=0
var worst:=.0
var min_front:=1.
var max_front:=.0
var min_side:=1.
var max_back:=.0
var highest:=.0
var viewed:=.0

func _initialize():call_deferred("go")
func check(v:bool,msg:String):
	if v:ok+=1
	else:
		if fail<10:print("FEHLER ",msg)
		fail+=1

func go():
	for key in F.MODES:time_course(key)
	g=load("res://code/Spiel.gd").new()
	g.test_only=true
	root.add_child(g)
	seed(78)
	g.start(true)
	b=g.b
	b.test_commands=true
	b.commands=Vector2.ZERO
	for key in F.MODES:
		var car=g.s.traffic.cars.filter(func(c):return c.guest_id>0 and c.key==("0" if key=="dienst" else key))
		car=car[0] if not car.is_empty() else g.s.traffic.cars.filter(func(c):return c.guest_id>0)[0]
		g.s.traffic.detail_for(car,2.,.016)
		for a in [car.driver,car.passenger]:
			if not a:continue
			a.place(key)
			trial(a,key)
		crew(car,key)
		view(key)
	print("%d Takte · Zeitfehler %.6f mrad · Kopf vor %.1f…%.1f, seitlich %.1f, zurück %.1f mm · Kamera %.1f mm · Griff %.2f mm"%[samples,worst*1000.,min_front*1000.,max_front*1000.,min_side*1000.,max_back*1000.,viewed*1000.,highest*1000.])
	print("Gurt ",ok," bestanden · ",fail," Fehler")
	g.queue_free()
	await process_frame
	await process_frame
	quit(1 if fail else 0)

func time_course(key:String):
	for impulse in [Vector2(-12.,.0),Vector2(.0,7.),Vector2(7.,.0),Vector2(-3.,-4.)]:
		var states=[]
		for rate in [30,60,120,144,240]:
			var h=H.new()
			h.tug(H.SEATS[key],impulse,.35)
			var values=[]
			for i in int(rate*1.5):
				h.follow(1./rate,0.,0.)
				if (i+1)%(rate/6)==0:values.append(h.tilt)
				samples+=1
			check(h.tilt.is_zero_approx() and h.alert==0.,key+" abgeklungen")
			states.append(values)
		for state in states:
			for i in 9:worst=maxf(worst,state[i].distance_to(states[0][i]))
	check(worst<.000015,key+" Frequenz "+str(worst))

func head(a)->Vector3:
	return a.suit.transform*(a.suit.get_bone_global_pose(4)*Vector3(.0,.118,.043))

func trial(a,key:String):
	var rest:Vector3
	for delta in [Vector2(-10.,.0),Vector2(10.,.0),Vector2(.0,8.),Vector2(.0,-8.)]:
		a.place(key)
		a.phase=1.145
		a.pose(.0)
		rest=head(a)
		a.tug(delta,.0)
		var pulse=.0
		var distance=.0
		var grip=.0
		for i in 60:
			a.brace(1./240.,.0,.0)
			a.pose(.0)
			var difference=head(a)-rest
			var motion=Vector2(-difference.z,difference.x)
			var extent=motion.dot(-delta.normalized())
			if extent>distance:
				distance=extent
				pulse=(i+1)/240.
			if not a.passenger:
				for j in 2:
					var side=1.-float(2*j)
					var palm=a.suit.transform*(a.suit.get_bone_global_pose(7+j*6)*a.palm_offset(side))
					grip=maxf(grip,palm.distance_to(a.grip(side,.0)))
			samples+=1
		var label=key+" "+str(a.passenger)+" "+str(delta)
		if delta.x<0.:
			max_front=maxf(max_front,distance)
			min_front=minf(min_front,distance)
		elif delta.x>0.:max_back=maxf(max_back,distance)
		else:min_side=minf(min_side,distance)
		highest=maxf(highest,grip)
		check(distance>.009 and distance<.143,label+" Kopf "+str(distance))
		check(pulse>=.033 and pulse<=.116,label+" Zeit "+str(pulse))
		check(grip<.012,label+" Griff "+str(grip))
		a.reset()
		check(a.inertia.is_zero_approx() and a.harness.speed.is_zero_approx(),label+" Wechsel")

func crew(c,key:String):
	c.driver.place(key)
	c.passenger.place(key)
	c.jolt(-c.axis*6.,1.7)
	check(c.driver.harness.speed.x>0. and c.passenger.harness.speed.x>c.driver.harness.speed.x,key+" Drehung unterscheidet Sitzplätze")
	c.driver.place(c.key)
	c.passenger.place(c.key)

func view(key:String):
	b.select_car(key)
	b.enter()
	b.cockpit=true
	var m=b.motor
	m.forward=b.forward(b.car_angle)
	m.right=b.right(b.car_angle)
	m.motion=m.forward*9.
	b.shake=0
	b.update_visuals()
	b.update_view(.0)
	var still=b.car.to_local(b.camera.position)
	var level=b.camera.rotation
	b.shake=2
	b.update_view(.0)
	var rest=b.car.to_local(b.camera.position)
	m.bounce(b,-m.forward,.001,Vector2.ZERO)
	var peak=.0
	check(m.nudge==Vector2.ZERO,key+" kein Blicksprung")
	for i in 100:
		m.suspension(1./120.,.0)
		b.update_view(.0)
		var offset=b.car.to_local(b.camera.position)-rest
		peak=maxf(peak,-offset.z)
		b.shake=0
		b.update_view(.0)
		check(still.distance_to(b.car.to_local(b.camera.position))<.00002 and b.camera.rotation.distance_to(level)<.00001,key+" Bewegung aus")
		b.shake=2
	viewed=maxf(viewed,peak)
	check(peak>.023 and peak<.069,key+" Kamera "+str(peak))
	check(m.nudge.length()<.001,key+" Kamera beruhigt")
