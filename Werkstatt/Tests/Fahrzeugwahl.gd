extends SceneTree
# Zwei erreichbare Türen links und rechts. Die Blickrichtung entscheidet.
var g
var b
var k
var s
var t
var checks:=0
var problems:=0
const AT=Vector2(-78.,249.84)
func _initialize():call_deferred("go")
func check(v:bool,msg:String):
	checks+=1
	if not v:
		if problems<8:print("FEHLER ",msg)
		problems+=1
func look(p:Vector2):
	b.yaw=atan2(b.pos.x-p.x,b.pos.y-p.y)
	b.pitch=-atan2(.681,b.pos.distance_to(p))
	b.update_view(.0)

func pair(code:String,side:float,heading:float):
	var other=t.cars.filter(func(c):return c.key==code)[1]
	other.stationary=true
	other.speed=.0
	other.model.visible=true
	var target=t.cars.filter(func(c):return c.key==code)[0]
	b.street_cars=[other]
	b.pos=AT
	var line:Vector2=b.right(heading)*side
	var tag=code+" "+str(side)+" "+str(heading)
	b.car_pos=b.pos-line*1.52
	b.car_angle=heading
	t.active.align(b.car_pos,b.car_angle)
	other.align(b.pos+line*1.849,heading)
	for j in 2:
		var goal=other if j==0 else t.active
		look(goal.pos)
		check(t.nearby_car()==goal,tag+" Tür im Blick "+str(j))
		b.pitch=-.813
		check(t.nearby_car()==goal,tag+" Griff im Blick "+str(j))
	# Bei Blick zwischen beide Wagen die nähere Tür als Rückfallebene.
	b.yaw=heading
	check(t.nearby_car()==t.active,tag+" nächste Tür")
	b.street_cars=[target]
	target.model.visible=true
	target.speed=7.6
	target.yielding=.0
	target.align(b.pos+line*7.33,heading-.441)
	look(target.pos)
	check(t.nearby_car()==target,tag+" Heranwinken neben Dienstwagen")
	look(b.car_pos)
	check(t.nearby_car()==t.active,tag+" Kein Ruf hinter dem Rücken")
	other.align(b.pos+line*1.849,heading)
	b.street_cars=[target,other]
	look(target.pos)
	check(t.nearby_car()==other,tag+" Nächster sichtbarer Wagen")
	b.car_pos=Vector2(12.,16.)
	b.street_cars=[target]
	target.align(b.pos+line*4.3,heading)
	look(target.pos)
	b.pitch=-.97
	check(t.nearby_car()==null,tag+" Kein Ruf zum Boden")
	b.street_cars=[target,other]
	other.align(b.pos-line*1.766,heading)
	look(target.pos)
	check(t.nearby_car()==target,tag+" Ruf neben fremdem Wagen")
	g.key_press(KEY_E)
	check(not b.driving and target.yielding>0.,tag+" E trifft beabsichtigtes Fahrzeug")
	if b.driving:
		g.start()
		return
	g.key_press(KEY_T)
	check(target.yielding==.0,tag+" T am Fahrzeug")
	target.speed=.0
	target.align(b.pos+line*1.49,heading)
	b.street_cars=[target,other]
	look(other.pos)
	check(t.nearby_car()==other,tag+" Zweite Ziviltür")
	b.street_cars.reverse()
	check(t.nearby_car()==other,tag+" Unabhängig von der Listenreihenfolge")
	look(target.pos)
	check(t.nearby_car()==target,tag+" Ziviltür zuerst")
	b.street_cars=[]
func go():
	g=load("res://code/Spiel.gd").new()
	g.test_only=true
	root.add_child(g)
	seed(727)
	b=g.b
	k=g.k
	s=g.s
	t=s.traffic
	b.test_commands=true
	b.commands=Vector2.ZERO
	g.start()
	for i in 5:
		for side in [-1.,1.]:
			for angle in [.0,.127,-1.61,PI*.88]:pair(str(i),side,angle)
	print("Fahrzeugwahl ",checks-problems," bestanden · ",problems," Fehler")
	g.queue_free()
	await process_frame
	await process_frame
	quit(0 if problems==0 and checks==600 else 1)
