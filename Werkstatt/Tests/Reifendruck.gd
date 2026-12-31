extends SceneTree
# Vom Ort am realen Blender-Rad bis zur Einfederung, Fahrtrichtung,
# Anzeige, Fahrzeugübernahme und Wiederaufnahme der Schicht.
const T=preload("res://code/Reifendruck.gd")
const R=preload("res://code/Fahrgrund.gd")
var g
var b
var s
var t
var checks=0
var failed=0
var wheels=0
var steps=0
var minimum=1.
var maximum=.0
var delta=.0
var extra=.0
var peak=.0
var pressure=.0
var drift=.0

func _initialize():call_deferred("go")
func check(v:bool,msg:String):
	checks+=1
	if not v:
		failed+=1
		if failed<23:print("FEHLER ",msg)
func go():
	g=load("res://code/Spiel.gd").new()
	g.test_only=true
	root.add_child(g)
	seed(78)
	g.start(true)
	b=g.b
	s=g.s
	t=s.traffic
	b.test_commands=true
	b.commands=Vector2.ZERO
	b.walkers.clear()
	b.guest_pos=Vector2(490.,490.)
	b.street_cars.clear()
	for key in T.NORMAL:
		b.select_car(key)
		var hubs=g.k.flotte.hubs[key]
		for i in 4:
			puncture(key,hubs,i)
			shape(key,i)
		edge(key)
		for rain in [false,true]:
			var normal=road(-1,60,rain)
			var left=road(0,60,rain)
			var right=road(2,60,rain)
			var label=key+(" nass" if rain else " trocken")
			minimum=minf(minimum,minf(-left.y,right.y))
			maximum=maxf(maximum,maxf(-left.y,right.y))
			extra=maxf(extra,normal.x-right.x)
			check(left.x<normal.x-.06 and right.x<normal.x-.06,label+" Widerstand "+str([normal,left,right]))
			check(left.y<normal.y-.0013 and right.y>normal.y+.0013,label+" Zugseite "+str([normal,left,right]))
			check(left.z>normal.z+.038 and right.z<normal.z-.038,label+" Radumfang "+str([normal,left,right]))
			for hz in [30,144]:
				var next=road(0,hz,rain)
				drift=maxf(drift,absf(next.y-left.y))
				check(next.distance_to(left)<.022,label+" andere Schrittweite "+str([next,left]))
	swap()
	restore()
	print("Räder ",wheels," / Schritte ",steps," Aufstand ",delta*1000.," mm · Verlust ",extra," m/s · Gieren ",minimum,"…",maximum," rad · Abweichung ",drift," rad · Feder ",peak," Druck ",pressure)
	print("Reifendruck ",checks-failed," bestanden · ",failed," Fehler")
	g.queue_free()
	await process_frame
	await process_frame
	quit(1 if failed>0 else 0)

func puncture(key,hubs,i):
	var tag=key+" "+T.POSITION[i]
	var p=T.new()
	p.setup(key,hubs)
	var point=Vector2(hubs[i].x,hubs[i].z)
	var n=Vector2.RIGHT*signf(-point.x)
	p.impact(point,n,5.1)
	p.impact(point+Vector2.UP*.634,n,24.)
	p.impact(point,-n,24.)
	p.impact(Vector2(.0,point.y),n,24.)
	check(not p.active,tag+" harmlos")
	p.impact(point,n,12.4)
	check(p.broken()==1 and p.worst()==i and p.active and p.leaking,tag+" Zuordnung")
	var damage=p.damage
	for j in 17:p.impact(point,n,8.6)
	check(damage==p.damage,tag+" Mehrfachkontakt")
	var pressures=[]
	for rate in [30,60,144]:
		p.clear()
		p.pinch(i,12.4)
		var before=p.bar(i)
		for j in int(rate*4):
			p.tick(1./rate)
			if p.bar(i)>before or p.bar(i)<.0:check(false,tag+" Luftmenge")
			before=p.bar(i)
			if j+1==rate:pressures.append(p.loss[i])
			steps+=1
		check(p.active and not p.leaking and p.alarm and p.bar(i)<.7 and p.sink[i]>.03,tag+" Zieldruck "+str(p.bar(i)))
	check(pressures.max()-pressures.min()<.000003,tag+" Uhr "+str(pressures))
	for bad in [null,[damage],[damage,Vector4(INF,.0,.0,.0)],["x",damage],[damage,Vector4.ONE],[Vector4.ONE*2.,damage]]:
		p.restore(bad)
		check(not p.active and not p.alarm,tag+" ungültige Daten")

func shape(key,i):
	b.car_pos=Vector2(-16.,20.88)
	b.car_angle=-PI*.5
	b.enter()
	var m=b.motor
	m.tyres.clear()
	m.tyres.pinch(i,15.)
	m.tyres.tick(4.)
	m.settle_at(b)
	b.update_visuals()
	b.update_view(.0)
	for j in 4:
		var wheel=b.wheels[j]
		var axle=wheel.get_instance_shader_parameter("achse")
		var h=g.k.flotte.hubs[key][j]
		var point=b.car_pos+b.right(b.car_angle)*h.x-b.forward(b.car_angle)*h.z
		var bottom=wheel.global_position.y-m.radius+axle.y
		var gap=absf(bottom-R.level(point))
		delta=maxf(delta,gap)
		pressure=maxf(pressure,axle.y)
		wheels+=1
		check(gap<.00014,key+" Reifen "+str([i,j,gap]))
		check(axle.y>.04 if j==i else axle.y<.01,key+" Verformung "+str([i,j,axle]))
	check(g.k.materials.instrumente.get_shader_parameter("reifen"),key+" Warnlampe")
	m.tyres.clear()

func edge(key):
	var m=b.motor
	b.car_angle=.0
	b.enter()
	m.right=Vector2.RIGHT
	m.forward=Vector2.UP
	var arm=Vector2(m.axle_pos[0].x,-m.axle_pos[0].y)
	for speed in [4.3,10.6]:
		m.tyres.clear()
		m.motion=m.forward*speed
		m.angular=.0
		b.car_pos=Vector2(-14.,20.88-6.005-arm.y)
		m.tread(b,arm,0)
		if speed<5.4:check(not m.tyres.active,key+" Langsam am Bordstein")
		else:check(m.tyres.damage.x>0. and m.tyres.damage.z>0. and m.tyres.broken()==2,key+" Frontal am Bordstein "+str(m.tyres.damage))
	m.tyres.clear()

func road(i:int,rate:int,wet:bool)->Vector3:
	var m=b.motor
	m.tyres.clear()
	if i>=0:
		m.tyres.pinch(i,15.)
		m.tyres.tick(4.)
	b.k.wetter.regen=wet
	b.car_pos=Vector2(-18.87,20.88)
	b.car_angle=-PI*.5
	b.enter()
	b.speed=11.4
	var rotation=Vector2.ZERO
	for j in rate:
		var before=Vector2(m.spin[0],m.spin[2])
		m.drive(b,Vector2.ZERO,1./rate)
		rotation-=Vector2(angle_difference(before.x,m.spin[0]),angle_difference(before.y,m.spin[2]))
		peak=maxf(peak,m.stopper.peak)
		steps+=1
	m.tyres.clear()
	return Vector3(b.speed,-PI*.5-b.car_angle,rotation.x-rotation.y)

func swap():
	g.start(true)
	var own=t.active
	var other=t.lots[2]
	var p=own.tyres
	b.enter()
	check(b.motor.tyres==p,"Dienstwagen gekoppelt")
	p.pinch(2,12.4)
	for j in 18:b.step(1./60.)
	var loss=p.loss.z
	check(b.leave()=="","Platz zum Aussteigen")
	for j in 31:b.step(1./60.)
	check(p.loss.z>loss and p.leaking,"Druckverlust neben dem Wagen")
	check(t.switch_to(other),"Zweitwagen wählen")
	b.enter()
	check(not b.motor.tyres.active and b.motor.tyres==other.tyres,"kein Übertrag auf zweiten Wagen")
	b.motor.tyres.pinch(3,8.7)
	b.motor.tyres.tick(3.)
	b.leave()
	check(t.switch_to(own),"Dienstwagen wieder wählen")
	b.enter(true)
	check(b.motor.tyres==p and p.broken()==1 and p.worst()==2 and other.tyres.worst()==3,"Zwei getrennte Schäden")
	g.start(true)
	check(not own.tyres.active and not other.tyres.active,"Neue Runde")

func restore():
	g.start()
	b.enter()
	var m=b.motor
	m.forward=b.forward(b.car_angle)
	m.right=b.right(b.car_angle)
	m.motion=-m.right*11.3
	m.bounce(b,m.right,.008,m.forward*m.axle_pos[0].y)
	check(m.tyres.broken()==1 and m.tyres.worst()==0,"Direkter Seitentreffer")
	m.tyres.tick(.7)
	var data=s.snapshot().duplicate(true)
	var state=m.tyres.snapshot()
	check(s.resume(data),"Laden")
	check(m.tyres.snapshot()==state and m.tyres.leaking,"Verlust fortsetzen")
	m.tyres.tick(4.)
	check(m.tyres.alarm and m.tyres.loss.x>state[1].x,"Druck sinkt weiter")
	data.erase("reifen")
	check(s.resume(data) and not m.tyres.active,"Alter Spielstand")
