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
	var args=OS.get_cmdline_user_args()
	var frames=60*(clampi(int(args[0]),15,3600) if args.size()>0 else 120)
	var wet=args.has("nass")
	g.k.wetter.regen=wet
	var barriers=[]
	var counts={}
	var durations={}
	var lengths=[]
	var lanes=t.contact.lanes
	# Je ein Fahrzeug auf einer langen Geraden, einer Querstraße und
	# der Zufahrt zu einer signalisierten Kreuzung außerhalb der Kurve.
	if args.has("hindernisse"):
		var inputs=[[Vector2(-74.,249.84),-PI*.5],[Vector2(-121.16,-70.),0.],[Vector2(-165.7,22.72),-PI*.5]]
		for j in inputs.size():
			var a=t.lots[j+11]
			a.align(inputs[j][0],inputs[j][1])
			a.taken=true
			lanes.block(a)
			barriers.append(a)
		t.rebuild()
		t.refresh(b.pos,true)
	var pairs=t.cars+barriers
	var measures=[]
	var red=0
	var hits={}
	var flicker=0
	var blocked={}
	var paths={}
	var stopping={}
	var reset=0
	for tick in frames:
		if tick%36000==0:print("Fortschritt ",tick/60," / ",frames/60," s, ","nass" if wet else "trocken")
		if tick%1200==0:
			b.pos=[Vector2(12.,13.45),Vector2(-115.,29.6),Vector2(-20.,-40.64),Vector2(120.,-123.9),Vector2(33.,160.),Vector2(126.,28.87)][(tick/1200)%6]
			t.refresh(b.pos,true)
			reset=tick
		var clock=Time.get_ticks_usec()
		t.run(1./60.)
		measures.append(Time.get_ticks_usec()-clock)
		t.render_frame(.66)
		if not barriers.is_empty():
			for id in lanes.passing:
				if not id in durations:
					var item=lanes.passing[id].serial
					counts[item]=counts.get(item,0)+1
					durations[id]=tick
			for id in durations.keys():
				if id not in lanes.passing:
					lengths.append(snappedf((tick-durations[id])/60.,.01))
					durations.erase(id)
		for c in t.cars:
			if c.model.visible and tick-reset>3 and c.serial in paths:
				var previous:Vector3=paths[c.serial]
				if c.model.position.distance_to(previous)>.28:flicker+=1
			if c.model.visible:paths[c.serial]=c.model.position
			else:paths.erase(c.serial)
			if c.speed<.05:
				if not stopping.has(c.serial):stopping[c.serial]=tick
				elif tick-stopping[c.serial]>2400:blocked[c.serial]=tick-stopping[c.serial]
			elif stopping.has(c.serial):stopping.erase(c.serial)
			if "lag" in c and c.lag>0.:continue
			for line in t.lights.stops[c.route]:
				var before=(line[0]-c.at)+c.speed*(c.elapsed if "elapsed" in c else 1./60.)-c.extent
				var now=line[0]-c.at-c.extent
				if now<0. and before>=0. and t.lights.state(line[1]) in [2,3]:
					red+=1
					if red<8:print("Rotfahrt ",c.serial," bei ",c.pos," t ",tick/60.," s ",before," -> ",now)
		if tick%8!=0:continue
		for c in t.cars:
			var right=b.right(c.yaw)
			for other in pairs:
				if other.serial<=c.serial or c.pos.distance_squared_to(other.pos)>24.:continue
				if t.contact.touches(c.pos,c.axis,right,c.width-.02,c.extent-.03,other):
					var key=Vector2i(c.serial,other.serial)
					if not hits.has(key):hits[key]=[tick/60.,c.pos.round(),other.pos.round()]
	measures.sort()
	if not barriers.is_empty():
		print("Vorbeifahrten ",counts," Längste Fahrt in s ",lengths.max()," aktiv ",durations.keys())
		if frames>=60*600:check(counts.size()==barriers.size(),"Vorbeifahrt an allen drei Engstellen")
	print("Verkehr µs ",measures[frames/2]," p95 ",measures[int(frames*.95)]," p99 ",measures[int(frames*.99)]," Schrittsprünge ",flicker," Rot ",red," Kontakte ",hits," Blockiert ",blocked)
	g.queue_free()
	await process_frame
	await process_frame
	quit(0 if errors.is_empty() and hits.is_empty() and flicker==0 and red==0 and blocked.is_empty() else 1)
