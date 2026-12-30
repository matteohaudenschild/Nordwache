extends SceneTree
# Heranwinken auf einer freien Geraden mit realen Verkehrsfahrzeugen und
# Eingaben. Die Haltelinien und der normale Abstandsschutz bleiben aktiv.
var g
var b
var k
var s
var t
var cases:=0
var failed:=0
func _initialize():call_deferred("go")
func check(v:bool,msg:String):
	cases+=1
	if not v:
		failed+=1
		if failed<30:print("FEHLER ",msg)
func stop(key:String,v:float,gap:float,wet:bool,rate:int):
	g.start(true)
	k.wetter.regen=wet
	t.enabled=true
	t.visible=true
	var c=t.cars.filter(func(q):return q.key==key and q.serial<11)[0]
	var p=Vector2(-78.,249.84)
	c.at=c.route.get_closest_offset(p)
	t.sample(c)
	c.last_pos=c.pos
	c.last_yaw=c.yaw
	c.model.visible=true
	c.elapsed=1./rate
	c.requested=v
	c.speed=v
	c.lag=.0
	t.detail_for(c,7.,.02)
	var start:Vector2=c.pos
	var side:Vector2=-b.right(c.yaw)
	b.pos=c.pos+c.axis*gap+side*2.52
	b.yaw=atan2(b.pos.x-c.pos.x,b.pos.y-c.pos.y)
	b.pitch=-atan2(.64,b.pos.distance_to(c.pos))
	var dt=1./rate
	b.update_view(.0)
	t.refresh(b.pos,true)
	var label="%s v %.2f Sicht %.2f %d Hz %s"%[key,v,gap,rate,"Regen" if wet else "trocken"]
	if t.nearby_car()!=c:
		print(label," kein Ziel ",b.pos," ",c.pos," ",b.yaw," nearest ",t.nearby_car())
		check(false,label+" Auswahl")
		return
	g.key_press(KEY_E)
	check(c.yielding>.0 and not b.driving,label+" Anhalten")
	var slow=.0
	var jerk=.0
	var old=.0
	var last:float=v
	var n=0
	var tail=true
	var steady=true
	var off=.0
	for j in 6*rate:
		t.simulate(c,6.,dt)
		n+=1
		var acc:float=(last-c.speed)*rate
		if acc<-.00001:steady=false
		if acc>.75 and not c.braking:tail=false
		slow=maxf(slow,acc)
		jerk=maxf(jerk,absf(acc-old)*rate)
		off=maxf(off,absf((c.pos-start).dot(side)))
		last=c.speed
		old=acc
		if c.speed==.0:break
	var distance:float=c.pos.distance_to(start)
	var sec=n*dt
	print(label," · %.4f m · %.3f s · a %.3f · Ruck %.2f · Spur %.3f · Rest %.2f"%[distance,sec,slow,jerk,off,c.speed])
	check(tail and c.braking and steady and c.speed==0. and sec<5.4,label+" monoton mit Bremslicht")
	check(slow<=6.21 and slow>2.42 and jerk<35.,label+" begrenzter Bremsdruck")
	check(distance>v*v/12.67 and (gap<6. or absf(distance-gap)<.18) and off<.039,label+" Position am Gehweg")
	b.pos=c.pos+side*1.694
	b.yaw=atan2(side.x,side.y)
	b.pitch=-.085
	t.refresh(b.pos,true)
	g.key_press(KEY_T)
	check(c.yielding==.0 and not b.driving,label+" Freigabe")
	var jump=.0
	var previous=.0
	for j in 2*rate:
		var oldv:float=c.speed
		t.simulate(c,6.,dt)
		var a:float=(c.speed-oldv)*rate
		jump=maxf(jump,absf(a-previous)*rate)
		previous=a
	check(c.speed>1.5 and jump<5.1,label+" ruhig wieder anfahren")
	return distance

func go():
	g=load("res://code/Spiel.gd").new()
	g.test_only=true
	root.add_child(g)
	seed(2081)
	b=g.b
	k=g.k
	s=g.s
	t=s.traffic
	b.test_commands=true
	b.commands=Vector2.ZERO
	for key in ["0","1","2","3","4"]:
		for wet in [false,true]:
			for gap in [.39,12.52]:
				var lengths=[]
				for rate in [30,60,120]:
					var result=stop(key,[5.63,7.22,7.74,8.25,9.12][int(key)],gap,wet,rate)
					if result!=null:lengths.append(result)
				if lengths.size()==3:check(lengths.max()-lengths.min()<.027,"Physiktakt "+key)
	print("Anhalteweg ",cases-failed," bestanden · ",failed," Fehler")
	g.queue_free()
	await process_frame
	await process_frame
	quit(0 if failed==0 and cases==380 else 1)
