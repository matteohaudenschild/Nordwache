extends SceneTree
# Nach einem Anstoß gegen das Tor, eine Wand oder einen Bordstein rutschen.
const K=preload("res://code/Kontakt.gd")
const WALL=Rect2(-7.,14.,.12,14.)
const START=Vector2(-11.,20.88)
var b
var t
var car
var score:=0
var problems:=0
var label:=""
func _initialize():call_deferred("go")
func check(v:bool,msg:String):
	if v:score+=1
	else:
		print("FEHLER ",label," ",msg)
		problems+=1
func energy(c):
	return c.drift.length_squared()+c.spin*c.spin*c.moment
func place(start:Vector2,angle:float,velocity:Vector2,turn:=0.):
	car.reset_motion()
	car.finish.reset()
	car.speed=0.
	car.stationary=true
	car.align(start,angle)
	t.contact.reset()
	t.contact.shove(car,velocity,turn)
	b.street_cars.clear()
func wall(tilt:float,gate:bool,rate:float):
	b.obstacles.clear()
	b.dynamic_boxes.clear()
	if gate:b.dynamic_boxes.append(WALL)
	else:b.obstacles.append(WALL)
	b.build_grid()
	var direction=signf(tilt) if tilt!=0. else 1.
	var oblique=tilt!=0.
	var angle=-PI*.5+tilt
	place(START,angle,Vector2(11.,2.85*direction if oblique else 0.))
	var before=energy(car)
	var worst=0.
	var rebound=0.
	var spin=0.
	var drift=0.
	var active=false
	var closest=INF
	var runs=roundi(2.28*rate)
	var slices=ceili(119.99/rate)
	for i in runs:
		t.contact.begin_tick()
		for j in slices:
			t.contact.step(b,1./(rate*slices))
			var tip=K.reach(b.right(car.yaw),car.axis,car.width,car.extent,car.radii,Vector2.RIGHT)
			closest=minf(closest,WALL.position.x-car.pos.x-tip)
			if not active and car.drift.x<7.2:
				rebound=-car.drift.x
				drift=direction*car.drift.y
				active=true
			spin=maxf(spin,absf(car.spin))
			var after=energy(car)
			worst=maxf(worst,after-before)
			before=after
		if t.contact.loose.is_empty():break
	label="%s %.2f %s %d Hz"%[car.key,tilt,"Tor" if gate else "Wand",rate]
	if rate==60 or OS.get_cmdline_user_args().has("alle"):print("%s · Rest %.5f, Rückstoß %.3f, Drehung %.3f, Tangente %.3f, ΔE %.4f, Weg %s"%[label,closest,rebound,spin,drift,worst,car.pos-START])
	check(absf(closest)<.002,"exakt an der Karosserie")
	check(worst<.0002,"kein Energiegewinn")
	check(active and t.contact.loose.is_empty(),"Stillstand nach Kontakt")
	check(not car.finish.dents.is_empty(),"Spur am Blech")
	if not oblique:
		check(spin<.003 and absf(car.pos.y-START.y)<.003,"symmetrisch")
		check(rebound>.28 and rebound<1.53,"geringer Rückstoß")
	else:
		check(spin>.12,"Drehung über die Ecke")
		check(drift>.33,"Gleiten entlang der Fläche")
	return Vector3(car.pos.x,car.pos.y,car.yaw)
func sidewalk(direction:float,nose:bool):
	b.obstacles.clear()
	b.dynamic_boxes.clear()
	b.build_grid()
	var angle=PI*.5*(direction+1.) if nose else -PI*.5
	place(START,angle,Vector2(.0 if nose else 4.4,11.6*direction))
	var before=energy(car)
	var worst=.0
	var max_tire=0.
	var rotation=0.
	for i in 245:
		t.contact.step(b,1./120.)
		var after=energy(car)
		worst=maxf(worst,after-before)
		rotation=maxf(rotation,absf(car.spin))
		before=after
		for wheel in b.k.flotte.hubs[car.key]:
			var arm=b.right(car.yaw)*wheel.x-car.axis*wheel.z
			var edge=direction*(car.pos.y+arm.y-START.y)+(.19 if nose else .102)
			max_tire=maxf(max_tire,edge)
		if t.contact.loose.is_empty():break
	label="%s Bordstein %d %d"%[car.key,direction,int(nose)]
	check(absf(max_tire-6.192)<.002,"Reifenkante statt Stoßfänger")
	check(worst<.0002,"keine Zusatzenergie")
	# Beim reinen Frontalstoß wirkt die Normalkraft mittig. Beim Streifen
	# greift die Reibung seitlich am Reifen an und erzeugt ein kleines Moment.
	if nose:check(rotation<.001,"kein Drehstoß bei symmetrischer Anfahrt")
	else:check(rotation>.09 and rotation<.65 and direction*angle_difference(angle,car.yaw)<0.,"Reibmoment mit passendem Vorzeichen")
	check(car.finish.dents.is_empty() and t.contact.loose.is_empty(),"Reifen fängt den Stoß ab")
	if not nose:check(car.pos.x-START.x>1.92,"gleitet am Bordstein entlang")
	return Vector3(car.pos.x-START.x,(car.pos.y-START.y)*direction,rotation)

func gateway():
	place(Vector2(17.73,18.18),0.,Vector2(0.,-12.2))
	for i in 235:t.contact.step(b,1./120.)
	check(car.pos.y<10.1 and absf(car.pos.x-17.73)<.002 and t.contact.loose.is_empty(),"abgesenkte Einfahrt")

func go():
	var g=load("res://code/Spiel.gd").new()
	g.test_only=true
	root.add_child(g)
	seed(78)
	b=g.b
	t=g.s.traffic
	b.test_commands=true
	g.start(true)
	b.enter()
	b.car_pos=Vector2(-11.,17.)
	b.walkers.clear()
	b.guest_pos=Vector2(500.,500.)
	var models={}
	for c in t.cars+t.lots:models[c.key]=c
	models["4"]=t.delivery
	t.cars=[]
	for id in ["dienst","0","1","2","3","4"]:
		car=models[id]
		t.lots=[car]
		for tilt in [0.,-.378,.378]:
			var aim=wall(tilt,false,60.)
			for rate in [30.,60.,120.]:
				var other=wall(tilt,true,rate)
				check(aim.distance_to(other)<.003,"Tor und Wand bei unterschiedlichem Takt")
		for nose in [true,false]:
			var left=sidewalk(-1.,nose)
			var right=sidewalk(1.,nose)
			check(left.distance_to(right)<.001,"gespiegelte Reaktion am gegenüberliegenden Bordstein")
		gateway()
	print("Abgleiten ",score," bestanden · ",problems," Fehler")
	g.queue_free()
	await process_frame
	await process_frame
	quit(0 if problems==0 and score==612 else 1)
