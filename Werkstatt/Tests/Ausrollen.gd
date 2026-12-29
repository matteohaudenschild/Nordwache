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
# Ohne Gas und ohne äußere Kontakte dürfen weder das Einlenken noch der
# Übergang zum Rangieren Energie erzeugen. Das Fahrwerk rechnet intern mit 120 Hz.
func neutral(key:String,rate:float,start_speed:float,hold:bool,wet:bool,swerve:bool):
	stage(Vector2(-4.,20.87),-PI*.5,start_speed,wet)
	b.select_car(key)
	b.speed=start_speed
	var m=b.motor
	m.effective_grip=.756 if wet else 1.
	var h=1./rate
	var peak=.0
	var total=0.
	var before:float=start_speed*start_speed
	for i in roundi(5.*rate):
		var now=i*h
		b.handbrake=now>.29 and now<1.48 and hold
		var wish=Vector2(1. if not swerve or now<.6 else (-1. if now<1.29 else 0.),0.)
		m.steering(b,wish.x,h)
		var v=m.engine(b,wish,h)
		m.tires(b,v,h)
		var kinetic:float=b.speed*b.speed+m.lateral*m.lateral+m.inertia*m.angular*m.angular
		peak=maxf(peak,(kinetic-before)/(2.*h))
		total+=maxf(0.,kinetic-before)
		before=kinetic
	if peak>.1 or total>=.03:print("Energie ",key," ",start_speed," ",rate," Hz Hand ",hold," Regen ",wet," Wechsel ",swerve," Zuwachs ",snappedf(peak,.01)," W/kg kumuliert ",snappedf(total*.5,.01)," J/kg")
	check(peak<=.1 and total<.03 and b.speed>=0.,"Leerlauf "+key)

func go():
	g=load("res://code/Spiel.gd").new()
	g.test_only=true
	root.add_child(g)
	seed(78)
	b=g.b
	s=g.s
	b.test_commands=true
	b.commands=Vector2.ZERO
	g.start(true)
	for key in ["dienst","0","1","2","3","4"]:
		for v in [2.,5.,8.,12.,16.,20.]:
			for wet in [false,true]:
				for lock in [false,true]:
					for turn in [false,true]:neutral(key,120.,v,lock,wet,turn)
	print("Energie ",passes," bestanden · ",fails," Fehler")
	g.queue_free()
	await process_frame
	await process_frame
	quit(0 if fails==0 else 1)
