extends RefCounted
# Integrationstest. Kein Versetzen des Spielers. Nur Laufen, Kurven und Bedienhandlungen.
var g
var b
var s
var stopped=false
var k
var seconds:=0.
var walk_m:=0.
var dt=1./45.
func fail(msg):
	if stopped:return
	stopped=true
	print("Hindernis ",b.stop_cause," ",b.auto_stop," ",b.motor.protect," ",b.motor.lock," ",b.speed," angle ",b.car_angle," Zeit ",seconds)
	for car in b.street_cars:print("Wagen ",car.serial," · ",car.key," pos ",car.pos," speed ",car.speed," at ",car.yaw)
	for p in b.walkers:
		if p.distance_to(b.car_pos)<5.:print("Mensch ",p)
	print("FAIL ",msg," | ",s.duty," ",s.phase," ",b.pos," ",s.prompt()," ",s.guest_at," ",s.small," ",s.big," page ",g.display_mode)
	for rect in b.obstacles+b.dynamic_boxes:
		if b.in_box(b.pos,.34,rect):print("wall ",rect)
func check(ok:bool,msg:String):
	if not ok:fail(msg)
func tick():
	if stopped:return
	seconds+=dt
	var old=b.pos
	g._physics_process(dt)
	if not b.driving:walk_m+=old.distance_to(b.pos)
func wait_for(sec):
	b.commands=Vector2.ZERO
	for i in ceili(sec/dt):tick()
	if s.phase=="glass":
		use("safe")
		check(s.phase=="safety","sign missing")
		press(KEY_R)
		check(s.cleared,"dispatch")
func press(code):
	if not stopped:g.key_press(code)
func click(key):
	if not stopped:g.command(key)
func use(kind=""):
	if stopped:return
	var p=s.prompt()
	if p.is_empty() or p[0]!=kind:fail("interaction "+kind);return
	press(KEY_E)
func walk(x,z):
	if stopped:return
	var target=Vector2(x,z)
	var retries=0
	for j in 1600:
		var v=target-b.pos
		if v.length()<.09:
			b.commands=Vector2.ZERO
			return
		b.yaw=atan2(-v.x,-v.y)
		b.commands=Vector2.UP*-1.
		var old=b.pos
		tick()
		if old.distance_to(b.pos)<.008:
			retries+=1
			if retries>5:break
	fail("walking to "+str(target))
func drive(x,z):
	if stopped:return
	var target=Vector2(x,z)
	b.handbrake=false
	for i in 720:
		var v=target-b.car_pos
		if v.length()<1.52:return
		var err=b.forward(b.car_angle).angle_to(v)
		b.commands=Vector2(clampf(err*2.7,-1.,1.),float(b.speed<4.2))
		tick()
		if b.auto_stop>0. and b.stop_cause!="Notbremsung · Person":break
	fail("driving to "+str(target))
func come_to_rest():
	# Mit dem Pedal anhalten und erst im Stand die Handbremse ziehen.
	for i in ceili(2./dt):
		if stopped or absf(b.speed)<.07:break
		b.commands=Vector2(0.,-signf(b.speed))
		tick()
	b.commands=Vector2.ZERO

func give_way(start:float,end:float):
	b.commands=Vector2.ZERO
	b.handbrake=true
	for i in ceili(17./dt):
		var blocked=false
		for other in s.traffic.cars:
			if Rect2(start,12.7,end-start,8.5).has_point(other.pos):
				blocked=true
				break
		if not blocked:break
		tick()

# Beim Linksabbiegen auf dem Ring Gegenverkehr und die Straße von rechts
# beobachten. Wie beim Ausparken wird nur die normale Bremse betätigt.
func yield_left(x:float,z:float):
	if stopped:return
	var center=Vector2(x,z)
	for i in ceili(23./dt):
		var blocked=false
		for other in s.traffic.cars:
			var delta:Vector2=other.pos-center
			if delta.length_squared()>1350.:continue
			if delta.dot(other.axis)>5.:continue
			# Fahrzeuge, die von hinten in derselben Spur folgen, warten selbst.
			var ahead:Vector2=b.forward(b.car_angle)
			if ahead.dot(other.axis)>.733 and (other.pos-b.car_pos).dot(ahead)<-.1:continue
			if delta.length()<maxf(10.,other.speed*3.4+4.):
				blocked=true
				break
		if not blocked:break
		b.commands=Vector2.ZERO
		b.handbrake=true
		tick()
	b.handbrake=false

func park():
	if stopped:return
	come_to_rest()
	b.handbrake=true
	wait_for(.24)
	b.handbrake=false
func task_run(id:int):
	seed(id+117)
	g.day=id%2
	click("force")
	s.auto_hold=true
	s.hazard_id=id%3
	s.defect=id%3
	check(b.space(b.pos,.281),"start space")
	press(KEY_R)
	walk(5.4,17.74)
	walk(6.32,14.01)
	for i in 3:
		use("visitor")
		if i==1:
			click("verify")
			check(s.offer_hint,"verify")
		if s.valid_visit():
			click("accept")
			use("small")
			wait_for(7.)
			use("small")
			wait_for(2.24)
		else:
			click("reject")
			wait_for(10.)
	if stopped:return
	check(s.duty==2,"three visits")
	use("small")
	wait_for(1.71)
	walk(5.66,11.44)
	walk(5.71,9.43)
	walk(8.63,9.46)
	use("desk")
	check(g.display_mode=="cctv","CCTV")
	click("feed"+str(s.hazard_id))
	click("identify")
	check(s.duty==3,"found")
	walk(5.7,9.51)
	walk(5.15,5.453)
	if s.hazard_id==0:walk(-3.3,5.51)
	elif s.hazard_id==2:
		walk(6.55,5.154)
		walk(17.68,5.21)
		walk(19.49,2.24)
		walk(21.54,-8.43)
	press(KEY_R)
	check(g.display_mode=="incident","radio")
	click("incident1")
	check(s.duty==4,"report")
	if stopped:return
	var reverse=(s.hazard_id==2)
	if reverse:
		use("scan")
		wait_for(1.7)
		walk(19.4,-20.4)
	else:
		walk(1.665,5.506)
		walk(-4.84,6.105)
		walk(-20.171,6.192)
		walk(-20.495,3.98)
		use("scan")
		wait_for(1.7)
		walk(-22.34,.116)
		walk(-22.636,-7.121)
		walk(-22.128,-11.65)
		walk(-21.24,-20.11)
	walk(.96,-19.58)
	use("scan")
	wait_for(1.7)
	if id==1:
		press(KEY_ESCAPE)
		check(g.display_mode=="pause","pause")
		click("home")
		check(g.can_resume,"save")
		click("resume")
		check(g.display_mode=="spiel","resume")
	if stopped:return
	if reverse:
		walk(-21.23,-20.12)
		walk(-22.128,-11.65)
		walk(-22.636,-7.121)
		walk(-22.34,.116)
		walk(-21.02,4.24)
		use("scan")
		wait_for(1.8)
		walk(-19.89,6.192)
		walk(-4.73,6.105)
	else:
		walk(19.77,-19.61)
		walk(21.54,-8.43)
		use("scan")
		wait_for(1.8)
		walk(19.76,5.38)
	walk(5.596,5.7)
	walk(5.545,13.98)
	walk(-19.38,14.01)
	use("scan")
	wait_for(1.8)
	walk(14.638,14.14)
	use("cargo")
	if s.cargo_error:click("cargohelp")
	click("accept")
	use("big")
	wait_for(18.9)
	check(s.phase=="close","unload and exit")
	use("big")
	wait_for(3.)
	walk(8.5,14.287)
	use("car")
	check(b.driving,"enter vehicle")
	press(KEY_C)
	press(KEY_F)
	press(KEY_C)
	# Mit laufendem Gegenverkehr in den Rechtsverkehr einordnen.
	# Beim Ausparken hat der Verkehr in der durchgehenden Spur Vorrang.
	give_way(3.2,32.5)
	drive(16.1,18.6)
	drive(23.,22.43)
	drive(26.55,22.64)
	yield_left(33.,20.88)
	drive(28.,22.59)
	drive(32.55,20.44)
	drive(34.84,16.)
	drive(34.84,-26.24)
	yield_left(33.,-33.16)
	drive(34.84,-27.5)
	drive(32.44,-32.39)
	drive(28.,-34.98)
	drive(15.,-35.)
	drive(2.,-35.)
	park()
	press(KEY_R)
	check(s.drive_i==2,"road checkpoint")
	drive(-26.24,-35.)
	yield_left(-33.,-33.16)
	drive(-27.,-35.)
	drive(-32.45,-32.42)
	drive(-34.84,-27.2)
	drive(-34.84,14.18)
	yield_left(-33.,20.88)
	drive(-34.84,15.)
	drive(-32.4,20.63)
	drive(-27.,22.72)
	drive(-5.3,22.72)
	# Vor dem Abbiegen den Gegenverkehr passieren lassen.
	give_way(-9.,21.)
	drive(3.43,18.21)
	drive(9.4,16.441)
	park()
	press(KEY_E)
	check(s.duty==7,"park at goal")
	walk(5.5,14.092)
	if not s.small_open:
		use("small")
		wait_for(1.86)
	walk(5.5,9.48)
	walk(8.791,9.422)
	use("desk")
	wait_for(2.6)
	if g.display_mode=="spiel":use("desk")
	check(g.display_mode=="report","sign")
	click("book")
	click("close")
	check(g.display_mode=="report","review")
	click("report"+str(s.hazard_id))
	check(g.display_mode=="end","result")
	if not stopped:
		print("END ",id," ",roundi(seconds)," s elapsed ",roundi(walk_m)," m walking ",roundi(b.odometer)," m driving ",s.score," pts")
func run(game):
	g=game
	b=g.b
	s=g.s
	k=g.k
	b.test_commands=true
	for i in 3:
		seconds=0.
		walk_m=0.
		task_run(i)
		if stopped:break
		click("home")
	if not stopped:free_run()
	return not stopped

func free_run():
	seed(294481)
	g.day=0
	click("free")
	b.commands=Vector2.ZERO
	tick()
	check(b.free_mode and s.traffic.enabled,"freies Spiel")
	check(k.wetter.glass and k.lichtplan.get_width()==2048,"Licht und Spiegelung")
	press(KEY_F4)
	check(k.wetter.regen and k.wetter.showers.visible,"Regen")
	press(KEY_F4)
	check(not k.wetter.regen,"trockenes Wetter")
	press(KEY_M)
	click("suedNav")
	check(s.pin!=s.HIDE and g.ui.all_city,"Stadtkarte")
	press(KEY_M)
	var old=b.pos
	b.run_held=true
	b.yaw=PI*.5
	b.commands=Vector2(0.,1.)
	press(KEY_SPACE)
	var highest=0.
	for i in 44:
		tick()
		highest=maxf(highest,b.altitude)
	check(highest>.726 and b.land_count==1 and b.grounded,"Sprung und Landung")
	check(b.pos.distance_to(old)>4.56,"Sprint")
	b.run_held=false
	b.commands=Vector2.ZERO
	var actor=s.others[2]
	var kit=g.kit
	# Während dieser Prüfung bleibt eine Spielfigur für die Kollisionsabfrage am Ort.
	actor.visible=true
	actor.set_flat(b.pos+Vector2(-1.59,0.))
	actor.lod(b.pos)
	check(actor.close_view,"Nahmodell")
	b.pitch=-.223
	b.update_view(0.)
	press(KEY_1)
	kit.tick(.28)
	for i in 3:
		kit.fire()
		kit.tick(.21)
		check(kit.stamp.get("person")==actor,"Figur erkannt")
		check(actor.dead==(i==2),"Treffer und Ende der Bewegung")
		actor.reaction(.22)
	check(kit.bullets==12,"Magazin")
	press(KEY_R)
	kit.tick(1.3)
	check(kit.bullets==15,"Nachladen")
	actor.restore()
	press(KEY_2)
	kit.tick(.26)
	for i in 4:
		kit.fire()
		kit.tick(.19)
		kit.tick(.39)
		actor.reaction(.59)
		check(actor.dead==(i==3),"Schlagstock")
	press(KEY_3)
	check(kit.tool==0,"Funkgerät")
	click("home")
	click("free")
	tick()
	check(not actor.dead and kit.bullets==15,"Neustart")
	b.commands=Vector2.ZERO
	press(KEY_1)
	kit.tick(.35)
	b.pitch=-1.
	b.update_view(0.)
	kit.fire()
	check(not kit.stamp.is_empty() and kit.hit.marks.size()>0,"Umgebung")
	press(KEY_3)
	walk(7.81,18.19)
	use("car")
	press(KEY_M)
	click("suedNav")
	var route=g.ui.minimap.navigation(b.where(),s.pin)
	check(route.size()>=4,"Brückenroute")
	press(KEY_M)
	check(b.driving and g.display_mode=="spiel","Fahrt")
	press(KEY_E)
	click("home")
	if not stopped:print("FREI OK | Sprung, Sprint, Regen, Figuren, Ausrüstung, Treffer und Fahrstrecke")
