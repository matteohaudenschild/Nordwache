extends SceneTree
var g
var b
var s
var t
var errors=[]
var score=0
func _initialize():
	call_deferred("go")
func check(v:bool,msg:String):
	if v:score+=1
	else:
		print("FEHLER ", msg)
		errors.append(msg)
func update(n:int):
	for j in n:g._physics_process(1./60.)
func go():
	var scr=load("res://code/Spiel.gd")
	if scr==null or not scr.can_instantiate():
		quit(1)
		return
	g=scr.new()
	g.test_only=true
	root.add_child(g)
	seed(9473)
	b=g.b
	s=g.s
	t=s.traffic
	b.test_commands=true
	b.commands=Vector2.ZERO
	g.start(true)
	update(1)
	var all=t.cars
	var c=all[43]
	var line=t.lights.stops[c.route][0]
	var old_leader=c.leader
	t.cars=[c]
	c.leader=0
	s.reserved.clear()
	b.pos=Vector2(12.,13.45)
	b.car_pos=Vector2(-1.,20.)
	for wet in [false,true]:
		g.k.wetter.regen=wet
		for hz in [12.,15.,30.,60.,120.]:
			series(c,line,1./hz,wet)
	c.leader=old_leader
	t.cars=all
	print("Ampelwechsel ",score," bestanden · ",errors.size()," Fehler")
	g.queue_free()
	await process_frame
	await process_frame
	quit(0 if errors.is_empty() and score==60 else 1)

func series(c,line,dt:float,wet:bool):
	var begin=posmod(14-line[1],t.lights.PERIODE)
	var red=0
	var stopped=0
	var through=0
	var renewed=0
	var cleared=0
	var peak=0.
	var min_gap=INF
	var max_gap=0.
	for first in range(1,63):
		var start=.493*first
		c.reset_motion()
		c.track.reset()
		c.at=line[0]-c.extent-start
		c.speed=c.requested
		t.sample(c)
		t.junctions.reset([])
		var slowing=false
		var previous=start
		var must_wait=(start-.613)>=c.speed*c.speed/(5.56 if wet else 6.92)
		for frame in ceili(7./dt):
			t.lights.tick(begin+dt*frame)
			var before=c.speed
			t.simulate(c,5298.,dt)
			var now=line[0]-c.at-c.extent
			if now<0. and previous>=0.:
				if t.lights.state(line[1])!=t.lights.GELB:red+=1
				through+=1
				if not must_wait:cleared+=1
				break
			if c.speed<before-.011:slowing=true
			if slowing and c.speed>before+.001:renewed+=1
			if must_wait:peak=maxf(peak,(before-c.speed)/dt)
			if c.speed<.0001 and frame*dt>4.5:
				stopped+=1
				min_gap=minf(min_gap,now)
				max_gap=maxf(max_gap,now)
				break
			previous=now
	var id=("nass " if wet else "trocken ")+str(roundi(1./dt))+" Hz"
	print("%s · Rot %d · Halt %d · Gelb %d · erneut Gas %d · Abstand %.3f…%.3f · Verzögerung %.3f" % [id,red,stopped,through,renewed,min_gap,max_gap,peak])
	check(red==0,"Rotlicht "+id)
	check(stopped+through==62 and stopped>=34,"Halt und Freigabe "+id)
	check(through==cleared and cleared>=17,"Entscheidung bei Gelb "+id)
	check(renewed==0,"Kein Gas nach Bremsbeginn "+id)
	check(min_gap>.57 and max_gap<.67,"Haltelinie "+id)
	check(peak<(2.86 if wet else 3.54),"Verzögerung "+id)
