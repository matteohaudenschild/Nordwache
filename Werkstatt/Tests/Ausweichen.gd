extends SceneTree
# Nach einem Wechsel zählt die wirkliche Lage des Autos, auch in der Ferne.
var g
var b
var t
var score:=0
var problems:=0
var label:=""
const AT=Vector2(-74.,249.84)
func _initialize():call_deferred("go")
func check(v:bool,msg:String):
	if v:score+=1
	else:
		print("FEHLER ",label," ",msg)
		problems+=1
func driver(c,at:float):
	c.stationary=false
	c.interrupted=false
	c.at=at
	c.speed=c.requested
	c.track.reset()
	t.sample(c)
	c.align(c.pos,c.yaw)
func experiment(kind:String,near:bool,rate:float,wet:bool):
	var dt=1./rate
	label="%s %s %.0f Hz %s"%[kind,"nah" if near else "fern",rate,"nass" if wet else "trocken"]
	t.contact.reset()
	t.played=0.
	b.k.wetter.regen=wet
	b.pos=Vector2(-74.,256.) if near else Vector2(9.,14.)
	b.car_pos=Vector2(12.,17.)
	b.walkers.clear()
	t.refresh(b.pos,true)
	var subject=t.cars[0]
	var other=t.cars[1]
	var counter=t.cars[24]
	var follower=t.cars[10]
	var target=AT if kind!="kreuzung" else Vector2(-51.,249.84)
	var at=subject.route.get_closest_offset(target)
	for c in t.cars:
		c.stationary=true
		c.taken=false
		c.reset_motion()
		c.align(Vector2(50.,62.),0.)
		c.speed=0.
	driver(subject,at-38.)
	driver(other,at)
	other.speed=0.
	other.interrupted=true
	if kind!="versetzt" and kind!="panne":
		other.stationary=true
		other.taken=true
	if kind in ["versetzt","frei"]:other.align(other.pos+Vector2(0.,2.74),other.yaw)
	if kind=="quer":other.align(other.pos,0.)
	t.contact.lanes.block(other)
	var advancing=[subject]
	var encounters=[other]
	if kind in ["gegenverkehr","kolonne","spaet"]:
		driver(counter,counter.route.get_closest_offset(Vector2(-41.,246.16)))
		if kind=="spaet":counter.stationary=true
		advancing.append(counter)
	if kind=="kolonne":
		driver(follower,at-50.)
		advancing.append(follower)
	encounters.append_array(advancing)
	t.junctions.reset(t.cars)
	var collision=0
	var high=.0
	var min_gap=100.
	var dist=.0
	var stopped=0.
	var before=subject.pos
	var peak=0.
	var acceleration=0.
	var maximum_turn=0.
	var wrong=false
	var simultaneous=false
	var signals=0
	var stale=0.
	var blocked=kind in ["kreuzung","quer"]
	var clear=kind in ["frei","versetzt"]
	for j in roundi(35.*rate):
		t.played+=dt
		t.lights.tick(t.played)
		if kind=="spaet" and counter.stationary and t.contact.lanes.passing.has(subject.serial):
			counter.stationary=false
		var prev=subject.pos
		var v0=subject.speed
		for c in advancing:
			if c.stationary:continue
			c.elapsed=dt
			t.simulate(c,c.pos.distance_squared_to(b.pos),dt)
		for a in encounters:
			for z in encounters:
				if z.serial<=a.serial or a.pos.distance_squared_to(z.pos)>26.:continue
				if t.contact.touches(a.pos,a.axis,b.right(a.yaw),a.width-.02,a.extent-.03,z):collision+=1
		if subject.speed<.05:stopped+=dt
		if follower in advancing and follower.speed<.05:stale+=dt
		if t.contact.lanes.passing.size()>1:simultaneous=true
		high=maxf(high,absf(subject.pos.y-before.y))
		min_gap=minf(min_gap,subject.pos.distance_to(other.pos))
		peak=maxf(peak,absf(subject.pos.distance_to(prev)/dt-subject.speed))
		acceleration=maxf(acceleration,absf(subject.speed-v0)/dt)
		if subject.speed>.6:
			maximum_turn=maxf(maximum_turn,absf(subject.rotation_rate())*subject.speed)
		if subject.indication==-1:signals|=1
		if subject.indication==1:signals|=2
		dist=subject.pos.x-before.x
		if kind in ["gegenverkehr","kolonne"] and high>.045 and counter.pos.x>AT.x-20.95:wrong=true
		if (dist>61. and (kind!="kolonne" or follower.pos.x>AT.x+21.)) or (blocked and t.played>9.):break
	print(label," · Weg %.2f m, quer %.2f m, Abstand %.2f m, Stand %.2f s, Kontakt %d, Δv %.4f, a %.3f, Seite %.3f, Folge %.2f"%[dist,high,min_gap,stopped,collision,peak,acceleration,maximum_turn,stale])
	check(collision==0,"keine Überschneidungen")
	check(peak<.023,"Bogenlänge und Geschwindigkeit")
	check(acceleration<(3.13 if wet else 3.91),"vorausschauende Verzögerung")
	check(not simultaneous,"nur ein Fahrer im Engpass")
	check(not wrong,"Vorrang des Gegenverkehrs")
	check(t.contact.lanes.passing.is_empty(),"Fahrbahn freigegeben")
	if blocked:
		var projected=other.width if kind=="quer" else other.extent
		var gap=other.pos.x-subject.pos.x-subject.extent-projected
		check(gap>.90 and gap<.98 and stopped>1. and high<.01,"Abstand vor tatsächlicher Außenkontur")
	elif clear:
		check(dist>61. and high<.01 and stopped==0.,"freie Spur ohne Geisterhindernis")
	else:
		check(dist>61. and high>2.25 and absf(subject.pos.y-before.y)<.01,"ausscheren und einfädeln")
		check(signals==3,"beide Blinkrichtungen")
		check(maximum_turn<2.88,"Querbeschleunigung")
		if kind in ["gegenverkehr","kolonne"]:check(stopped>.5,"Gegenverkehr abgewartet")
		if kind=="kolonne":check(follower.pos.x>AT.x+21. and stale>1.,"auch der zweite Wagen kommt vorbei")
func go():
	g=load("res://code/Spiel.gd").new()
	g.test_only=true
	root.add_child(g)
	seed(78)
	b=g.b
	t=g.s.traffic
	b.test_commands=true
	g.start(true)
	g._physics_process(1./60.)
	for rate in [60.,15.]:
		for wet in [false,true]:
			for kind in ["frei","versetzt","panne","abgestellt","gegenverkehr","kolonne","spaet","kreuzung","quer"]:experiment(kind,rate==60.,rate,wet)
	print("Vorbeifahrt ",score," bestanden · ",problems," Fehler")
	g.queue_free()
	await process_frame
	await process_frame
	quit(0 if problems==0 and score==304 else 1)
