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
		var expected_at=-1.
		for rate in [30.,60.,90.,120.,144.]:
			stage(Vector2(-4.,19.217),-PI*.5,13.89,wet)
			advance(int(.4*rate),Vector2(.779,.0),rate)
			var start=b.car_pos
			var prev=start
			var amount=0.
			var slide=0.
			var limit=0.
			var impacts=0
			var at=-1.
			var cause=""
			var cleared=-1.
			for n in int(rate*2.7):
				var wish=Vector2(.62,-1.) if b.speed>.11 else Vector2.ZERO
				advance(1,wish,rate)
				if b.collided:
					impacts+=1
					at=(n+1.)/rate-.84+b.auto_stop
					cause=b.stop_cause
				if impacts>0 and b.auto_stop<=.0 and cleared<.0:cleared=(n+1.)/rate
				amount+=b.car_pos.distance_to(prev)
				prev=b.car_pos
				slide=maxf(slide,b.motor.saturation)
				limit=maxf(limit,b.motor.lateral_g)
			print(wet," Hz ",rate," Bremsung ",amount," v ",b.speed," Sättigung ",slide," g ",limit," Ziel ",b.car_pos," Kontakt ",b.auto_stop)
			if expected.is_zero_approx():
				expected=b.car_pos
				expected_at=at
			var end=b.car_pos
			var stopped=absf(b.speed)<.05
			# Bei Nässe fängt der Bordstein den rechten Reifen auf. Die Meldung
			# endet 840 ms nach dem Kontakt, unabhängig vom Ende der Fahrprobe.
			for n in ceili(rate*.106):
				advance(1,Vector2.ZERO,rate)
				if b.collided:impacts+=1
				if impacts>0 and b.auto_stop<=.0 and cleared<.0:cleared=(int(rate*2.7)+n+1.)/rate
			check(impacts==(1 if wet else 0) and (not wet or cause=="Bordsteinkontakt"),"Kontaktart "+str(rate))
			check(absf(expected_at-at)<.024 and (not wet or (cleared-at>=.8399 and cleared-at<=.84001+1./rate)),"Meldedauer "+str(rate))
			check(stopped and end.distance_to(b.car_pos)<.006 and expected.distance_to(b.car_pos)<.085 and absf(b.speed)<.01 and b.auto_stop<=0.,"Kurve "+str(rate))
			check(slide>.024 and limit>.11,"Kombinierte Haftgrenze "+str(rate))
	print("Kamm ",passes," bestanden · ",fails," Fehler")
	g.queue_free()
	await process_frame
	await process_frame
	quit(0 if fails==0 else 1)
