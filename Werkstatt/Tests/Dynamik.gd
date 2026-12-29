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
func advance(n:int,wish:Vector2,rate:float):
	b.commands=wish
	for j in n:
		b.step(1./rate)
func braking(wet:bool,rate:float)->float:
	var initial=Vector2(4.,20.85)
	stage(initial,-PI*.5,13.89,wet)
	# Betriebsbremse bis zum Stillstand. Vor dem Einlegen des Rückwärtsgangs lösen.
	for i in ceili(rate*2.7):
		advance(1,Vector2(0.,-1.),rate)
		if b.speed<=.001:break
	check(absf(b.speed)<.10,"Bremsung")
	var dist=initial.distance_to(b.car_pos)
	print("Bremsweg 50 km/h ",rate," Hz ",dist," m ",wet)
	return dist
func go():
	var scr=load("res://code/Spiel.gd")
	if scr==null or not scr.can_instantiate():
		quit(1)
		return
	g=scr.new()
	g.test_only=true
	root.add_child(g)
	seed(78)
	b=g.b
	s=g.s
	b.test_commands=true
	b.commands=Vector2.ZERO
	g.start(true)
	var dry=braking(false,60.)
	var rain=braking(true,60.)
	check(rain>dry*1.23 and dry>8. and dry<12.,"Haftung")
	for rate in [30.,45.,75.,90.,120.,144.]:
		check(absf(braking(false,rate)-dry)<.125,"Zeitschritt "+str(rate))
	# Eine Standardfahrt durch die Kreuzung, mit Beschleunigung und Spurwechsel.
	for rate in [30.,60.,120.]:
		stage(Vector2(-10.,20.9),-PI*.5)
		advance(int(rate*2.),Vector2(0.,1.),rate)
		advance(int(rate*.3),Vector2(.6,1.),rate)
		advance(int(rate*.3),Vector2(-1.,1.),rate)
		advance(int(rate*.5),Vector2(0.,1.),rate)
		print("Dynamik ",rate," Hz ",b.car_pos," ",b.car_angle," ",b.speed*3.6," km/h ",b.motor.rpm," U/min, ",b.motor.gear,". Gang")
		check(absf(b.car_pos.y-20.9)<1.9 and absf(b.speed)>8.,"Spurwechsel")
	# Volle Bremse und dann Rückwärtsgang erst nach der Haltezeit.
	stage(Vector2(0.,20.9),-PI*.5,3.8)
	advance(31,Vector2(0.,-1.),60.)
	check(b.speed>=-.026 and b.speed<.56,"Wechselpause")
	advance(37,Vector2(0.,-1.),60.)
	check(b.speed<-.6,"Rückwärts")
	# Front und Streifen am selben Hindernis.
	var limit=Rect2(11.,16.8,1.5,8.2)
	stage(Vector2(1.,20.6),-PI*.5,12.)
	b.dynamic_boxes.append(limit)
	advance(55,Vector2.ZERO,60.)
	print("Front ",b.car_pos," ",b.speed," m/s ",b.auto_stop)
	check(b.car_pos.x<9.01 and b.auto_stop>0. and abs(b.speed)<1.72,"Frontalkontakt")
	stage(Vector2(2.,21.9),-PI*.5+.132,12.)
	b.dynamic_boxes.append(Rect2(-8.,18.64,41.,1.4))
	advance(73,Vector2.ZERO,60.)
	print("Streifen ",b.car_pos," ",b.speed," m/s ",b.car_angle)
	check(b.speed>7.6 and b.car_pos.y>20.74 and b.car_pos.x>12.,"Streifkontakt")
	stage(Vector2(1.,16.31),-PI*.5,17.)
	var park=s.traffic.lots.filter(func(c):return c.pos.distance_to(Vector2(-10.23,16.33))<.1)[0]
	b.car_pos=Vector2(-20.62,16.33)
	b.pos=b.car_pos
	s.traffic.refresh(b.car_pos,true)
	advance(33,Vector2.ZERO,60.)
	print("Stehendes Auto ",b.car_pos," ",b.speed," m/s ",b.auto_stop)
	check(b.car_pos.x<park.pos.x-3.98 and b.auto_stop>0.,"Fahrzeugkontakt")
	stage(Vector2(8.,20.9),-PI*.5,12.)
	advance(68,Vector2(1.,1.),60.)
	print("Kurve ",b.car_pos," ",b.speed," ",b.car_angle," ",b.motor.roll)
	check(b.car_pos.y<26.18 and b.car_pos.y>22.,"Bordstein")
	for side in [-1,1]:
		# Laufrichtung entlang der Kante. Die beiden Räder an einer Seite federn ein.
		stage(Vector2(1.,25.86),side*PI*.5,1.8)
		advance(26,Vector2.ZERO,60.)
		print("Rand ",side," ",b.motor.lift," / ",b.motor.roll)
		check(b.motor.lift[2 if side<0 else 0]>.008 and signf(b.motor.roll)==-side,"Reifen an Kante")
		check(absf(b.motor.lift[0]-b.motor.lift[1])<.001,"Parallel")
	# Beim geraden Auffahren auf den Rand müssen beide Vorderräder gleich anheben.
	stage(Vector2(6.,22.9),PI,3.8)
	advance(69,Vector2.ZERO,60.)
	print("Gerade zum Rand ",b.car_pos," ",b.motor.lift," / ",b.motor.heave," ",b.motor.pitch)
	check(absf(b.car_pos.x-6.)<.08 and b.motor.pitch>.002,"Aufnicken")
	check(b.motor.lift[0]>.022 and b.motor.lift[1]<.002,"vordere Reifen")
	check(b.car_pos.y<25.89 and absf(b.speed)<.2,"Rand gesichert")
	# Dicht an der Kante bleiben Antrieb und Rückwärtsgang nutzbar.
	advance(92,Vector2(0.,-1.),60.)
	check(b.car_pos.y<24. and b.motor.lift[0]<.001,"Rückwärts vom Rand")
	stage(Vector2(1.,21.12),-PI*.5,4.)
	advance(26,Vector2(.8,.3),60.)
	check(absf(b.motor.wheel_yaw(2))>absf(b.motor.wheel_yaw(0)),"Ackermann")
	check(absf(angle_difference(b.motor.spin[1],b.motor.spin[3]))>.04,"Abrollweg")
	for wet in [false,true]:
		stage(Vector2(-4.,20.9),-PI*.5,12.,wet)
		b.walkers.append(Vector2(15.,20.9))
		advance(210,Vector2(0.,1.),60.)
		print("Vorrang ",wet," ",b.car_pos," ",b.speed)
		check(b.car_pos.x<12.67 and b.car_pos.x>6. and absf(b.speed)<.28 and not b.collided,"Vor Personen stoppen")
		advance(74,Vector2(0.,-1.),60.)
		check(b.speed<-.3,"Zurücksetzen")
		b.walkers.clear()
		advance(89,Vector2(0.,1.),60.)
		check(b.speed>1.3,"Anfahren")
	stage(Vector2(4.,20.88),-PI*.5,3.8)
	g.key_press(KEY_2)
	advance(7,Vector2(.6,.0),60.)
	check(b.indicators.active==1 and b.indicators.outside(b)==3,"Blinker rechts")
	check(b.k.materials.instrumente.get_shader_parameter("anzeige")==1.,"Tacho synchron")
	check(b.traffic.active.finish.body.get_shader_parameter("blinker")==3.,"Leuchten synchron")
	advance(17,Vector2(.82,.0),60.)
	check(b.indicators.active==0 and b.indicators.selection==1,"Blinkpause")
	advance(22,Vector2.ZERO,60.)
	check(b.indicators.selection==0,"Rückstellung")
	g.key_press(KEY_3)
	advance(58,Vector2.ZERO,60.)
	check(b.indicators.active==2,"Warnblinker")
	g.key_press(KEY_3)
	advance(6,Vector2.ZERO,60.)
	check(b.indicators.active==0,"Warnblinker aus")
	s.traffic.run(1./60.)
	var car=s.traffic.cars[0]
	car.align(b.car_pos-b.forward(b.car_angle)*2.1-b.right(b.car_angle)*3.42,b.car_angle)
	car.model.visible=true
	s.traffic.refresh(b.car_pos,true)
	g.key_press(KEY_1)
	b.indicators.mirror(b)
	check(b.indicators.blind==1 and b.k.materials.spiegel_l.get_shader_parameter("toter_winkel")==2.,"Spurwechselwarnung")
	car.align(b.car_pos+b.right(b.car_angle)*2.93,b.car_angle)
	b.indicators.mirror(b)
	check(b.indicators.blind==2 and b.k.materials.spiegel_r.get_shader_parameter("toter_winkel")==1.,"Spur nebenan")
	stage(Vector2(-4.,20.9),-PI*.5)
	var rig=b.k.materials.bordfunk
	var ahead:Vector2=b.forward(b.car_angle)
	var center:Vector2=b.car_pos-ahead*(b.motor.half_length+2.142)
	b.motor.gear=-1
	var rear:Vector3
	for lane in [-1,0,1]:
		b.walkers.clear()
		b.walkers.append(center+b.right(b.car_angle)*.78*lane*b.motor.half_width)
		b.optics.update(b,.1)
		rear=rig.get_shader_parameter("abstand")
		check(absf(rear[lane+1]-1.908)<.025,"Fußgänger im Rückblick "+str(lane))
		check(rear[(lane+2)%3]>3.5,"Sensoren getrennt "+str(lane))
	check(rig.get_shader_parameter("zurueck"),"Rückfahrkamera aktiv")
	var dims:Vector3=rig.get_shader_parameter("abmessungen")
	check(absf(b.motor.half_width-dims.x)<.001 and absf(b.motor.wheelbase-dims.y)<.001,"Leitlinien passend zum Auto")
	b.walkers.clear()
	b.optics.update(b,.1)
	check(b.optics.closest>3.5,"Einparkhilfe frei")
	b.motor.gear=1
	b.optics.update(b,.1)
	check(not rig.get_shader_parameter("zurueck"),"Fahrt voraus")
	var field=Rect2(-.5,2.,1.,.51)
	check(absf(b.optics.measure(Vector2.ZERO,Vector2.DOWN,.3,field,5.)-2.)<.003,"Stoßstange statt Kamerastand")
	check(b.optics.measure(Vector2.ZERO,Vector2.UP,.3,field,5.)==5.,"Richtung der Sensoren")
	check(b.optics.measure(Vector2(.82,0.),Vector2.DOWN,.3,field,5.)==5.,"Seitlicher Abstand")
	check(absf(b.optics.measure(Vector2.ZERO,Vector2.ONE.normalized(),.32,Rect2(1.,1.,3.,1.),5.)-sqrt(2.))<.003,"Schräger Messwinkel")
	check(b.optics.measure(Vector2(0.,2.2),Vector2.DOWN,.3,field,5.)==0.,"Kontakt direkt am Sensor")
	print("Physik ",passes," bestanden · ",fails," Fehler")
	await process_frame
	quit(0 if fails==0 else 1)
