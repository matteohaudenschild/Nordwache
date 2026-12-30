extends SceneTree
# Pro geeigneter Strecke die echte Fahrberechnung für ein Fahrzeug.
# Rote Ampeln und Vordermänner würden einen falschen Halt vortäuschen.
var g
var b
var k
var t
var checks:=0
var errors:=0
var lines:=0
var peak:=0.
var stopped:=0
var close:=INF
var close_to_car:=INF
var max_speed_loss:=0.
var poses:=0
var reference=0.

func _initialize():
	call_deferred("go")

func check(pass_test:bool,what:String):
	checks+=1
	if pass_test:return
	if errors<10:print("FEHLER ",what)
	errors+=1

func trial(car,zone:Rect2,at:float,dir:Vector2,mode:int,wet:bool,hz:int):
	var label="Wagen %d · %d Hz · %s · Probe %d"%[car.serial,hz,"nass" if wet else "trocken",mode]
	var across=dir.orthogonal()
	if mode==3:across=-across
	var center=zone.get_center()
	var half=minf(zone.size.x,zone.size.y)*.5
	var dt=1./hz
	var before=24.38
	car.stationary=false
	car.at=fposmod(at-before,car.length)
	car.speed=car.requested
	car.reset_motion()
	car.track.reset()
	t.sample(car)
	t.junctions.reset([car])
	k.wetter.regen=wet
	b.car_pos=Vector2(720.,333.)
	b.driving=false
	b.velocity=Vector2.ZERO
	b.pos=center+across*6.37
	b.yaw=atan2(across.x,across.y)
	var initial:float=car.speed
	var previous=initial
	var limit=INF
	var started=false
	var lowest=initial
	var resume:=0.
	var gap_min:=INF
	var max_brake:=0.
	var seen=false
	var near_edge=6.06
	for i in range(10*hz):
		var now=i*dt
		if mode<=0: # gehen auf dem Bürgersteig, daneben weiterlaufen
			b.pos=center+across*(6.374 if mode==0 else 10.74)+dir*(2.88*now-4.)
			b.velocity=dir*2.88
		else:
			var width=near_edge
			if mode>=2:width=clampf(6.76-(now-.315)*(b.SCHRITT if mode==2 else 1.68),-7.8,6.76)
			elif now>=5.1:width=7.81
			b.velocity=-across*(b.SCHRITT if mode==2 else 1.68) if mode>=2 and width>-7.8 and width<6.76 else Vector2.ZERO
			b.pos=center+across*width
		var distance:float=car.pos.distance_squared_to(b.pos)
		car.elapsed=dt
		t.zebra.watch(b)
		t.simulate(car,distance,dt)
		var gap:float=(center-car.pos).dot(dir)-car.extent-half
		var place:float=(b.pos-center).dot(across)
		if mode>0 and place>-5.37 and place<=6.48:
			gap_min=minf(gap_min,gap)
			limit=minf(limit,car.distance(b.pos))
			if car.speed<.07:seen=true
			if seen and car.speed>.3:started=true
		elif gap<0.:resume=maxf(resume,car.speed)
		if gap>1.5:lowest=minf(lowest,car.speed)
		max_brake=maxf(max_brake,(previous-car.speed)*hz)
		previous=car.speed
		poses+=1
		if gap< -3.:break
	if mode<0:reference=lowest
	elif mode==0:
		check(resume>2. and absf(reference-lowest)<.023,label+" Gehweg frei %.2f – %.2f m/s"%[reference,lowest])
		max_speed_loss=maxf(max_speed_loss,absf(reference-lowest))
	else:
		close=minf(close,gap_min)
		close_to_car=minf(close_to_car,limit)
		peak=maxf(peak,max_brake)
		if seen:stopped+=1
		check(gap_min>.34 and limit>.73 and not started,label+" Abstand %.2f m Person %.2f m"%[gap_min,limit])
		check(max_brake<4.2,label+" Verzögerung %.3f"%max_brake)
		if mode==1:
			check(seen,label+" Halt am Bordstein")
			check(resume>.71,label+" Wiederanfahren")
	car.stationary=true

func go():
	var scr=load("res://code/Spiel.gd")
	if scr==null or not scr.can_instantiate():
		quit(1)
		return
	g=scr.new()
	g.test_only=true
	root.add_child(g)
	g.start(true)
	g._physics_process(1./60.)
	b=g.b
	k=g.k
	t=g.s.traffic
	g.s.reserved.clear()
	var map={}
	for car in t.cars:
		car.stationary=true
		t.lights.stops[car.route]=[]
		if not map.has(car.route):map[car.route]=car
	for route in map:
		var car=map[route]
		for zone in k.crosswalks:
			var center=zone.get_center()
			var at=route.get_closest_offset(center)
			var p=route.sample_baked(at)
			if not zone.has_point(p):continue
			var dir=route.sample_baked(fposmod(at-.5,car.length)).direction_to(p)
			var tangent=Vector2.RIGHT if zone.size.x<zone.size.y else Vector2.DOWN
			if absf(dir.dot(tangent))<.999:continue
			var back=route.sample_baked(fposmod(at-28.,car.length))
			if back.distance_to(p-dir*28.)>.04:continue
			lines+=1
			for wet in [false,true]:
				for hz in [30,60,120]:
					for mode in range(-1,4):trial(car,zone,at,dir,mode,wet,hz)
			break
	check(k.crosswalks.size()==57,"Alle Übergänge erfasst")
	check(lines>=5,"Genügend unabhängige Anfahrten")
	print("Anfahrten ",lines," · Positionen ",poses," · Stillstand ",stopped," · min. Lack %.3f m · min. Fußgänger %.3f m · Verzögerung %.3f m/s² · Verlust parallel %.3f m/s"%[close,close_to_car,peak,max_speed_loss])
	print("Vorrang zu Fuß · %d Prüfungen · %d Fehler"%[checks,errors])
	g.queue_free()
	await process_frame
	await process_frame
	quit(0 if not errors else 1)
