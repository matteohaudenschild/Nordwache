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
	b.handbrake=true
	advance(int(rate*2.7),Vector2.ZERO,rate)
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
	for wet in [false,true]:
		var expected=Vector2.ZERO
		for rate in [30.,60.,90.,120.,144.]:
			stage(Vector2(-4.,19.217),-PI*.5,13.89,wet)
			advance(int(.4*rate),Vector2(.779,.0),rate)
			var start=b.car_pos
			var prev=start
			var amount=0.
			var slide=0.
			var limit=0.
			for n in int(rate*2.7):
				var wish=Vector2(.62,-1.) if b.speed>.11 else Vector2.ZERO
				advance(1,wish,rate)
				amount+=b.car_pos.distance_to(prev)
				prev=b.car_pos
				slide=maxf(slide,b.motor.saturation)
				limit=maxf(limit,b.motor.lateral_g)
			print(wet," Hz ",rate," Bremsung ",amount," v ",b.speed," Sättigung ",slide," g ",limit," Ziel ",b.car_pos," Kontakt ",b.auto_stop)
			if expected.is_zero_approx():expected=b.car_pos
			check(expected.distance_to(b.car_pos)<.26 and absf(b.speed)<.2 and b.auto_stop<=0.,"Kurve "+str(rate))
			check(slide>.024 and limit>.11,"Kombinierte Haftgrenze "+str(rate))
	print("Kamm ",passes," bestanden · ",fails," Fehler")
	g.queue_free()
	await process_frame
	await process_frame
	quit(0 if fails==0 else 1)
