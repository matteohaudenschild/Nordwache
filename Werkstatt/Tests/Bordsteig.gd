extends SceneTree
# Trittstufen, Laufen, Interpolation und Sprünge bei verschiedenen Taktraten.
var b
var checks=0
var bad=0
func _initialize():call_deferred("go")
func check(v:bool,msg:String):
	checks+=1
	if not v:
		bad+=1
		print("FEHLER ",msg)
func setup():
	b.reset_walk()
	b.pos=Vector2(7.43,18.3)
	b.yaw=.0
	b.pitch=.0
	b.shake=0
	b.altitude=b.support(b.pos,.282)
	b.commands=Vector2.ZERO
	b.update_view(.0)
func cross(rate:int,step:bool,fast:bool):
	var dt=1./rate
	b.obstacles.clear()
	b.k.heights.clear()
	if step:
		b.obstacles.append(Rect2(7.,15.08,1.3,1.45))
		b.k.heights.append(.104)
	b.build_grid()
	setup()
	var ground=b.altitude
	var old=b.camera.position.y
	var worst=.0
	var peak=.0
	var lowest=INF
	var grounded=true
	var middle=.0
	b.commands=Vector2(0.,1.)
	b.run_held=fast
	var end=1. if fast else 2.
	for i in roundi((end+.63)*rate):
		if i>=roundi(rate*end):b.commands=Vector2.ZERO
		b.step(dt)
		var y=b.camera.position.y
		var distance=b.altitude-b.support(b.pos,.282)
		lowest=minf(lowest,distance)
		grounded=grounded and b.grounded
		peak=maxf(peak,b.altitude-ground)
		b.update_view(dt*.5,.5)
		middle=maxf(middle,absf((old+y)*.5-b.camera.position.y))
		worst=maxf(worst,absf(old-y)*rate)
		old=y
	var label=str([rate,step,fast])
	check(grounded and lowest>-.001 and b.land_count==0,label+" durchgehender Kontakt")
	check(absf(b.camera.position.y-1.68-b.altitude)<.001 and middle<.0005,label+" Augenhöhe und Zwischenbild")
	check(peak>(.105 if step else .009) and b.pos.y<12.86,label+" Stufe "+str([peak,b.pos]))
	check(worst<(1.99 if step else .84),label+" Aufsetzen "+str(worst))
	if rate==60:print("Stufe ",step," Sprint ",fast," maximale Änderung der Augenhöhe ",worst," m/s")
func jump(rate:int):
	b.obstacles.clear()
	b.k.heights.clear()
	b.build_grid()
	setup()
	var start=b.altitude
	var top=start
	var land=0.
	b.jump()
	for i in rate:
		b.step(1./rate)
		top=maxf(top,b.altitude)
		if b.grounded and land==0.:land=(i+1.)/rate
	print("Sprung ",rate," Hz : ",top-start," m, ",land," s")
	check(absf(top-start-.88127)<.0015,"Sprunghöhe")
	check(land>=.597 and land<=.598+1./rate and b.land_count==1 and b.grounded,"Genau eine Landung")
func go():
	var game=load("res://code/Spiel.gd").new()
	game.test_only=true
	root.add_child(game)
	game.start(true)
	b=game.b
	b.test_commands=true
	b.guest_pos=Vector2(500.,500.)
	b.dynamic_boxes.clear()
	b.street_cars.clear()
	b.car_pos=Vector2(-1.,15.)
	for rate in [30,60,90,120,144]:
		for fast in [false,true]:
			cross(rate,false,fast)
			cross(rate,true,fast)
		jump(rate)
	print("Bordsteig ",checks-bad," bestanden · ",bad," Fehler")
	game.queue_free()
	await process_frame
	await process_frame
	quit(0 if bad==0 else 1)
