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
	var results=[]
	for rate in [30.,60.,120.]:
		var data=line(rate)
		results.append(data)
	for sample in results:
		check(absf(sample[0]-results[1][0])<.168 and absf(sample[1]-results[1][1])<.186,"Zeitschritt")
	for direction in [-1.,1.]:glance(direction)
	print("Kollisionen ",passes," bestanden · ",fails," Fehler")
	quit(0 if fails==0 else 1)

func line(rate:float):
	g.start(true)
	var t=s.traffic
	stage(Vector2(-16.,20.87),-PI*.5,17.1)
	var a=t.lots[0]
	var other=t.lots[8]
	a.align(Vector2(-5.3,20.87),-PI*.5)
	other.align(Vector2(.32,20.87),-PI*.5)
	t.rebuild()
	t.refresh(b.car_pos,true)
	var energy=.5*t.active.mass*b.speed*b.speed
	var worst=0.
	var hardest=0.
	var contact=false
	for i in roundi(3.*rate):
		t.refresh(b.car_pos)
		b.step(1./rate)
		if b.collided:contact=true
		if contact:b.handbrake=true
		var kinetic=.5*t.active.mass*(b.speed*b.speed+b.motor.lateral*b.motor.lateral+b.motor.inertia*b.motor.angular*b.motor.angular)
		for c in [a,other]:kinetic+=.5*c.mass*(c.drift.length_squared()+c.spin*c.spin*c.moment)
		worst=maxf(worst,kinetic-energy)
		hardest=maxf(hardest,a.extent+other.extent-(other.pos.x-a.pos.x))
	print("Reihe ",rate," Hz: ",b.car_pos," ",a.pos," ",other.pos," Überdeckung ",hardest," Energieplus ",worst)
	check(contact,"Primärkontakt")
	check(hardest<.03,"Überdeckung")
	check(worst<.5,"Keine Energieerzeugung")
	check(other.pos.x>.35 and not other.finish.dents.is_empty(),"Zweitkontakt")
	check(t.contact.loose.size()==0,"Alle stehen")
	return [a.pos.x,other.pos.x]

func glance(side:float):
	g.start(true)
	var t=s.traffic
	stage(Vector2(-12.2,21.21+side*1.214),-PI*.5,12.7)
	var car=t.lots[6]
	car.align(Vector2(-2.01,21.21),-PI*.5)
	t.rebuild()
	t.refresh(b.car_pos,true)
	var speed_before=0.
	var speed_after=0.
	var spin=0.
	for i in 180:
		t.refresh(b.car_pos)
		var prev=b.speed
		b.step(1./120.)
		if b.collided:
			speed_before=prev
			speed_after=b.speed
		spin=maxf(spin,absf(car.spin))
		if speed_after>0.:b.handbrake=true
	print("Versatz ",side," Winkelimpuls ",spin," vorher ",speed_before," nachher ",speed_after)
	check(speed_after<speed_before and speed_before>1.,"Verzögerung")
	check(spin>.09,"Winkelimpuls")
	check(not car.finish.dents.is_empty(),"Stoßspur")
