extends SceneTree
# Unabhängige Messung an der sichtbaren Hinterachse. Die Fahrt wird bei
# verschiedenem Physiktakt und mit einem Halt im Hof wiederholt.
var b
var s
var t
var g
var truck
var passed:=0
var failed:=0
var total:=0
var longest:=.0
const SIDE=Vector2(14.638,14.14)
func _initialize():call_deferred("go")
func check(v:bool,msg:String):
	if v:passed+=1
	else:
		if failed<9:print("FEHLER ",msg)
		failed+=1
func stage():
	g.start()
	b.pos=SIDE
	t.enabled=true
	s.guest_at=s.HIDE
	s.change(5,"clear")
	s.tick_cargo(1./60.)
	s.sync_models()
	check(s.phase=="check" and s.van.visible,"Anmeldung")
	s.cargo_verified=true
	s.cargo_choice(0)
	s.toggle_big()
	s.big=1.
	truck=t.delivery
	check(truck.model.visible and truck.driver.visible and truck.driver.vitality==100.,"Fahrer an Bord")
func segment(rate:int,back:bool,block:bool)->float:
	var tag=("Rückfahrt" if back else "Einfahrt")+" %d Hz "%rate
	var dt=1./rate
	var direction=1. if back else -1.
	var old_z:float=s.van_z
	var previous=0.
	var maxacc=0.
	var peak=0.
	var spin_error=0.
	var body_error=0.
	var timing=.0
	var driver_seen=true
	var rear=truck.wheels[3]
	var pos:Vector3=rear.global_position
	var wheel=rear.global_basis.y
	var correct=true
	var blocked=false
	var closest=44.
	var time_in_view=.0
	var n=0
	var length=0.
	var dist=0.
	var stop_pos=Vector2(17.743,6.83 if not back else 12.52)
	t.interval=dt
	var pause=.0
	for j in rate*15:
		if block and j==int(rate*.79):
			b.pos=stop_pos
			pause=3.12
		if pause>.0:
			pause-=dt
			if pause<=.0:b.pos=SIDE
		s.tick_cargo(dt)
		s.sync_models()
		var v=(s.van_z-old_z)*rate
		var acc=(v-previous)*rate
		maxacc=maxf(maxacc,absf(acc))
		peak=maxf(peak,absf(v))
		if v*direction<-.00001:correct=false
		if pause>.0:
			closest=minf(closest,truck.distance(stop_pos))
			if pause<.86 and absf(v)<.003 and s.van_blocked:blocked=true
		var at:Vector3=rear.global_position
		var up:Vector3=rear.global_basis.y
		var roll=wheel.signed_angle_to(up,Vector3.RIGHT)*(g.k.flotte.hubs["4"][0].y-.006)
		wheel=up
		var displacement=at-pos
		length+=absf(roll)
		dist+=absf(v*dt)
		spin_error=maxf(spin_error,absf(displacement.z-roll)*rate)
		body_error=maxf(body_error,absf(truck.speed-absf(v)))
		if absf(v)>.08:
			time_in_view+=dt
			if not truck.driver.visible:driver_seen=false
		t.render_frame(.5)
		timing=maxf(timing,absf(rear.global_position.z-.5*(at.z+pos.z)))
		t.render_frame(1.)
		pos=at
		previous=v
		old_z=s.van_z
		n+=1
		if s.phase in ["close","unload"]:break
	maxacc=maxf(maxacc,absf(previous)*rate)
	total+=n
	var time=n*dt
	print(tag," Zeit %.3f V %.3f a %.3f Radfehler %.4f Tachofehler %.4f Zwischenbild %.3f mm"%[time,peak,maxacc,spin_error,body_error,timing*1000.])
	check(time<12. and time>4. and s.phase==("close" if back else "unload"),tag+"Ziel")
	check(peak<=3.17 and peak>2.42 and maxacc<(4.94 if block else 2.74),tag+"weiches Anfahren und Bremsen")
	check(correct and driver_seen and time_in_view>3.,tag+"Fahrtrichtung und Fahrer")
	check(spin_error<.0019 and absf(dist-length)<.00079,tag+"Radius und Drehweg")
	check(body_error<.00052,tag+"Geschwindigkeit")
	check(timing<.000063,tag+"Interpolation")
	if block:
		check(blocked and closest>.41 and closest<5.72,tag+"Halt mit Freiraum")
		check(pause<=.0 and b.pos==SIDE,tag+"Wiederanfahren")
	return time
func delivery(rate:int,blocked:bool):
	stage()
	var first=segment(rate,false,blocked)
	for i in rate*4:
		s.tick_cargo(1./rate)
		s.sync_models()
		if s.phase=="back":break
	var second=segment(rate,true,blocked)
	check(s.big_open and s.phase=="close" and not s.gate_occupied(true),"Zufahrt frei")
	s.toggle_big()
	s.big=.0
	s.tick_cargo(1./rate)
	s.sync_models()
	check(s.duty==6 and s.van.visible and truck.stationary,"Transporter bleibt nach Übergabe stehen")
	check(not truck.driver.visible and t.dismounted.size()==1,"Fahrer ausgestiegen")
	check(truck.pos.y+truck.extent<=17.64,"Fahrspur nicht blockiert")
	b.pos=truck.pos+Vector2(-1.61,.0)
	t.refresh(b.pos,true)
	check(t.nearby_car()==truck and s.prompt()[0]=="car","Weiterhin einsteigen")
	var driver=t.dismounted[0]
	check(driver.flat().distance_to(truck.pos)<2. and truck.distance(driver.flat())>.28,"Ausstieg an der Tür")
	b.pos=SIDE
	for j in rate*4:t.step_away(driver,b.pos,1./rate)
	check(not b.road(driver.flat(),-.06) and truck.distance(driver.flat())>.4,"Gehweg erreicht")
	return Vector2(first,second)

func old_stand():
	stage()
	var reference=s.snapshot().duplicate(true)
	reference.erase("bordstein")
	reference.erase("lenkung")
	for item in [["check",16.48],["enter",16.48],["enter",10.484],["enter",3.621],["unload",3.62],["back",11.87],["back",16.48],["close",16.59]]:
		var save=reference.duplicate(true)
		save.phase=item[0]
		save.van_z=item[1]
		if save.phase=="check":
			save.big_open=false
			save.big=.0
		check(s.resume(save) and s.van.visible and truck.driver.visible,"Alter Stand "+str(item))
		check(truck.pos.y<15.19 and absf(truck.pos.y-s.van_z)<.00001,"Gültige Bucht nach Laden")
		if s.phase=="check":
			s.cargo_choice(1)
			s.cargo_choice(0)
			s.toggle_big()
			s.big=1.
		var maxspeed=.0
		for i in 1200:
			s.tick_cargo(1./60.)
			s.sync_models()
			maxspeed=maxf(maxspeed,truck.speed)
			if s.phase=="close":break
		check(s.phase=="close" and maxspeed<=3.066 and not s.gate_occupied(true),"Geladene Fahrt "+str(item))
		s.toggle_big()
		s.big=.0
		s.tick_cargo(1./60.)
		s.sync_models()
		var done=s.snapshot().duplicate(true)
		check(done.duty==6 and s.resume(done) and s.van.visible and truck.stationary and not truck.driver.visible,"Schicht nach Übergabe")

func crash(rate:int):
	stage()
	for j in 5*rate:
		s.tick_cargo(1./rate)
		s.sync_models()
		if truck.pos.y<12.11:break
	var saved_z:float=s.van_z
	check(s.gate_occupied(true) and truck.speed>2.7,"Fahrt durch das geöffnete Tor")
	g.save_current()
	var before=g.savegame.duplicate(true)
	b.car_pos=truck.pos+Vector2(.234,truck.extent+b.motor.half_length+.112)
	b.car_angle=.0
	b.enter()
	b.speed=8.75
	t.refresh(b.car_pos,true)
	var touch=false
	s.snapshot_timer=11.4
	var elapsed=.0
	for j in 3*rate:
		g._physics_process(1./rate)
		elapsed+=1./rate
		if b.collided:touch=true
		if touch and truck.stopped() and elapsed>1.:break
	check(touch and s.free_mode and b.free_mode and truck.interrupted,"Schadensmeldung bei Auffahrunfall")
	check(g.savegame==before,"Gespeicherte Schicht bleibt erhalten")
	check(truck.model.visible and truck.driver.visible and truck.pos.y<saved_z-.29,"Transporter rollt aus")
	check(elapsed<1.84 and truck.stopped() and truck.braking and not truck.reverse,"Gebremst nach Stoß")
	# Ruhelage an den vier Radaufstandspunkten prüfen. Die Laderampe
	# liegt etwas höher als der Fahrstreifen, die Karosserie darf sich neigen.
	var hubs=g.k.flotte.hubs["4"]
	var ground=PackedFloat32Array()
	for hub in hubs:
		var pos=truck.pos+b.right(truck.yaw)*hub.x-truck.axis*hub.z
		ground.append(preload("res://code/Fahrgrund.gd").contact(pos))
	var pitch=(ground[0]+ground[2]-ground[1]-ground[3])/(2.*(hubs[1].z-hubs[0].z))
	var roll=(ground[2]+ground[3]-ground[1]-ground[0])/(2.*(hubs[2].x-hubs[0].x))
	var rest=(ground[0]+ground[1]+ground[2]+ground[3])*.25
	var delta=Vector3(truck.model.rotation.x-pitch,truck.model.position.y-rest,truck.model.rotation.z-roll)
	check(absf(delta.z)<.00041 and absf(delta.x)<.001 and absf(delta.y)<.0002,"Karosserie beruhigt sich "+str(delta))
	b.car_pos=b.STELLPLATZ
	b.car_angle=-PI*.5
	truck.align(Vector2(17.743,15.92),-.639)
	check(not s.gate_occupied(true),"Reale Position, frei trotz alter Lieferkoordinate")
	s.van_z=15.18
	truck.align(Vector2(17.743,12.554),.648)
	check(s.gate_occupied(true),"Schräg stehender Transporter blockiert")
	s.big_open=false
	g._physics_process(1./rate)
	check(s.big_open,"Zufahrt bleibt offen")
	g.resume_saved()
	check(s.duty==5 and s.phase=="enter" and not truck.interrupted and not s.free_mode,"Dienst wieder laden")
	check(absf(truck.pos.y-saved_z)<.0001 and truck.braking,"Letzte Position aus dem Dienststand")
	for j in 6*rate:
		g._physics_process(1./rate)
		if s.phase=="unload":break
	check(s.phase=="unload" and absf(truck.pos.y-s.ramp.RAMP)<.0001,"Laden und Abliefern nach Unfall")

func go():
	g=load("res://code/Spiel.gd").new()
	g.test_only=true
	root.add_child(g)
	seed(826)
	b=g.b
	s=g.s
	t=s.traffic
	b.test_commands=true
	for wet in [false,true]:
		g.k.wetter.regen=wet
		var reference=Vector2.ZERO
		for blocked in [false,true]:
			for rate in [30,60,90,120]:
				var timing=delivery(rate,blocked)
				if not blocked:
					if reference==Vector2.ZERO:reference=timing
					check(reference.distance_to(timing)<.055,"Taktunabhängig")
	old_stand()
	for rate in [30,60,120]:crash(rate)
	print("Anlieferung ",passed," bestanden · ",failed," Fehler · ",total," Zeitpunkte")
	g.queue_free()
	await process_frame
	await process_frame
	quit(0 if failed==0 and passed==452 else 1)
