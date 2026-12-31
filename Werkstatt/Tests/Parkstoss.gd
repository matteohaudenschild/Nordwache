extends SceneTree
# Frontaler Stoß mit und ohne Bodenkräfte. Der gleiche Kontakt läuft
# einmal über den steuerbaren Wagen und einmal über die Folgekontakte.
const F=preload("res://code/Fahrwerk.gd")
const C=preload("res://code/Kontakt.gd")
const T=preload("res://code/Verkehr.gd")
const ORIGIN=Vector2(-6.3,20.87)
var traffic=T.new()
var car_pos:=Vector2.ZERO
var collision_timer:=1.
var g
var b
var t
var car
var passed:=0
var failed:=0
var pairs:=0
var step_count:=0
var worst:=.0
var error:=.0
var gap:=.0
var spread:=.0
var creep:=.0

func _initialize():call_deferred("go")
func check(v:bool,msg:String):
	if v:passed+=1
	else:
		if failed<10:print("FEHLER ",msg)
		failed+=1

func go():
	for first in F.MODES:
		for second in F.MODES:pair_test(first,second)
	traffic.free()
	print(pairs," Paare · größter Schritt ",worst," · Abweichung ",error," m/s")
	g=load("res://code/Spiel.gd").new()
	g.test_only=true
	root.add_child(g)
	seed(78)
	g.start(true)
	b=g.b
	t=g.s.traffic
	car=t.lots[8]
	b.test_commands=true
	b.commands=Vector2.ZERO
	b.walkers.clear()
	b.guest_pos=Vector2(490.,490.)
	b.free_mode=true
	var ranges=[]
	for rate in [30.,60.,120.,144.,165.,240.]:
		var positions=[]
		var prev=.0
		for v in [.2,.7,.714,.724,.86,1.,1.29,1.31,1.377,1.383,1.59,1.61,2.,4.]:
			var shift=test(v,.0,false,rate)
			check(shift>prev,str(rate)+" Hz · Weg muss steigen "+str(v))
			if v in [.724,1.31,1.383,1.61]:check(shift-prev<.0026,"stetige Wegänderung "+str([rate,v,shift-prev]))
			prev=shift
			positions.append(shift)
		ranges.append(positions)
		for power in [.16,1.]:
			for wet in [false,true]:test(.0,power,wet,rate)
	for i in ranges[0].size():
		var extent=[]
		for group in ranges:extent.append(group[i])
		spread=maxf(spread,extent.max()-extent.min())
	check(spread<.006,"Auslaufweg 30–240 Hz "+str(spread))
	print(step_count," Schritte · Abstandsfehler ",gap*1000.," mm · Takt ",spread*1000.," mm · Kriechen ",creep*1000.," mm")
	print("Parkstoß ",passed," bestanden · ",failed," Fehler")
	g.queue_free()
	await process_frame
	await process_frame
	quit(0 if failed==0 else 1)

func pair_test(first:String,second:String):
	var m=F.new()
	var a=T.Wagen.new()
	var other=T.Wagen.new()
	a.key=first
	other.key=second
	for c in [a,other]:
		c.bounds()
		c.stationary=true
		c.axis=Vector2.UP
	m.half_width=a.width
	m.half_length=a.extent
	m.mass=a.mass
	m.radii=a.radii
	m.inertia=a.moment
	var previous=.0
	var change=.0
	var diff=.0
	var energy=.0
	for tick in range(1,1301):
		var v=tick*.002
		var expected=(1.+C.rebound(v))*v*a.mass/(a.mass+other.mass)
		m.motion=Vector2.UP*v
		m.angular=.0
		car_pos=Vector2.DOWN*(other.extent+a.extent-.001)
		other.drift=Vector2.ZERO
		other.spin=.0
		m.bounce(self,Vector2.DOWN,.001,Vector2.ZERO,other)
		var primary=-other.drift.y
		var conserved=-m.motion.y+primary*other.mass/a.mass
		energy=maxf(energy,m.motion.length_squared()+primary*primary*other.mass/a.mass-v*v)
		other.drift=Vector2.ZERO
		other.spin=.0
		a.drift=Vector2.UP*v
		a.spin=.0
		traffic.contact.transfer(a,other,Vector2.DOWN*(other.extent+a.extent-.001),a.axis,Vector2.RIGHT)
		diff=maxf(diff,maxf(absf(conserved-v),maxf(absf(primary-expected),absf(primary+other.drift.y))))
		change=maxf(change,absf(primary-previous))
		previous=primary
		pairs+=1
	worst=maxf(worst,change)
	error=maxf(error,diff)
	var name=first+" / "+second
	check(change<.0019,name+" Stetigkeit")
	check(diff<.000003,name+" Impuls und Fahrzeugrollen")
	check(energy<.000002,name+" Energie")

func test(v:float,push:float,wet:bool,rate:float)->float:
	b.k.wetter.regen=wet
	t.contact.reset()
	car.align(ORIGIN,-PI*.5)
	car.reset_motion()
	b.car_pos=ORIGIN-Vector2.RIGHT*(car.extent+b.motor.half_length+.00004)
	b.car_angle=-PI*.5
	b.enter()
	b.handbrake=false
	b.speed=v
	t.rebuild()
	t.refresh(b.car_pos,true)
	var depth=.0
	var hold=.0
	var drift=.0
	for i in roundi((1. if push==0. else 4.)*rate):
		b.motor.drive(b,Vector2(.0,push),1./rate)
		depth=maxf(depth,b.car_pos.x+car.extent+b.motor.half_length-car.pos.x)
		drift=maxf(drift,car.pos.distance_to(ORIGIN))
		if i>=.7*rate:hold=maxf(hold,absf(b.speed))
		step_count+=1
	gap=maxf(gap,depth)
	check(depth<.0002,"Überdeckung "+str([v,push,wet,rate]))
	if push>.0:
		creep=maxf(creep,drift)
		check(hold<.011 and drift<.0004,"Druck gegen geparkten Wagen "+str([rate,push,wet,drift,hold]))
	else:check(car.stopped(),"Stillstand "+str([v,rate]))
	return car.pos.x-ORIGIN.x
