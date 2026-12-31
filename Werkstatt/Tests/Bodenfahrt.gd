extends SceneTree
# Zwei Achsen fahren über dieselbe Schachtabdeckung aus der Stadtgeometrie.
# Radnabe, Federweg und Karosserie werden im tatsächlich dargestellten
# Koordinatensystem geprüft, auch auf der interpolierten Hälfte eines Bildes.
const ROAD=preload("res://code/Fahrgrund.gd")
const COVER=Vector2(17.383,19.033)
var b
var errors=0
var checks=0
var points=0
var smallest=INF
var biggest=.0
func _initialize():call_deferred("go")
func check(ok:bool,msg:String):
	checks+=1
	if not ok:
		errors+=1
		if errors<10:print("FEHLER ",msg)
func go():
	var g=load("res://code/Spiel.gd").new()
	g.test_only=true
	root.add_child(g)
	seed(247)
	g.start(true)
	b=g.b
	b.test_commands=true
	b.commands=Vector2.ZERO
	b.walkers.clear()
	b.guest_pos=Vector2(600.,600.)
	b.street_cars.clear()
	check(absf(ROAD.level(COVER)+.003)<.0002,"Deckelhöhe")
	check(ROAD.level(COVER+Vector2.RIGHT)<-.009,"Anschluss an Fahrbahn")
	for key in ["dienst","0","1","2","3","4"]:
		var reference=run(key,120)
		for rate in [30,60]:
			var state=run(key,rate)
			check(state.distance_to(reference)<.00035,key+" Federweg bei "+str(rate))
	print("Messpunkte ",points," statische und dynamische Abplattung %.2f – %.2f mm"%[smallest*1e3,biggest*1e3])
	print("Bodenfahrt ",checks-errors," bestanden · ",errors," Fehler")
	g.queue_free()
	await process_frame
	await process_frame
	quit(0 if errors==0 else 1)

func run(key:String,rate:int)->Vector3:
	var prefix=key+" "+str(rate)+" "
	b.select_car(key)
	var axle=b.motor.axle_pos
	b.car_pos=COVER-Vector2(4.4,axle[0].x)
	b.car_angle=-PI*.5
	b.enter()
	b.cockpit=false
	b.speed=6.7
	var begin:float=b.motor.heave
	var front=INF
	var rear=INF
	var variation=.0
	var bump=.0
	var worst=.0
	var deep=INF
	var yaw=.0
	var dt=1./rate
	for tick in rate*2:
		b.step(dt)
		for u in [.5,1.]:
			b.update_view(dt*.5,u)
			for j in 4:
				var p:Vector3=b.wheels[j].global_position
				var pos=Vector2(p.x,p.z)
				var push=ROAD.level(pos)+b.motor.radius-p.y
				points+=1
				smallest=minf(smallest,push)
				biggest=maxf(biggest,push)
				deep=minf(deep,push)
				worst=maxf(worst,push)
				if not j in [0,1] or pos.distance_to(COVER)>.254:continue
				if j==0:front=minf(front,b.car_pos.x)
				else:rear=minf(rear,b.car_pos.x)
				bump=maxf(bump,p.y-b.motor.radius+.0242)
		variation=maxf(variation,absf(b.motor.heave-begin))
		yaw=maxf(yaw,absf(b.motor.roll))
	var length=rear-front
	check(absf(length-b.motor.wheelbase)<6.8*dt,prefix+"Achsabstand "+str(length))
	check(deep>-.0025 and worst<.0193,prefix+"Bodenkontakt "+str([deep,worst]))
	check(bump>.009 and variation>.00034 and variation<.011,prefix+"Federung "+str([bump,variation]))
	check(yaw>.0002 and yaw<.018,prefix+"einseitiges Einfedern "+str(yaw))
	var result=Vector3(b.motor.heave,b.motor.pitch,b.motor.roll)
	if rate==120:print(prefix+"Achsen %.3f m, Rad %.2f mm, Aufbau %.2f mm, Neigung %.3f°"%[length,bump*1e3,variation*1e3,rad_to_deg(yaw)])
	return result
