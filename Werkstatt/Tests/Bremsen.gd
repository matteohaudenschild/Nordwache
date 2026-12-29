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
# Vergleich der Bremswege aus 50 km/h. Nach dem Halt keine Gegeneingabe mehr.
func stop_at(key:String,rain:bool,rate:float,hold:bool,dual:=false)->float:
	var start=Vector2(-13.,20.87)
	stage(start,-PI*.5,50./3.6,rain)
	b.select_car(key)
	b.speed=50./3.6
	b.handbrake=hold
	var fastest=0.
	var monotone=true
	var front=.0
	var rear=.0
	for i in ceili(7.*rate):
		var old=b.speed
		var m=b.motor
		var f=m.spin[0]
		var r=m.spin[1]
		advance(1,Vector2(0.,-1. if not hold or dual else 0.),rate)
		if b.speed>old+.001 or b.speed<-.001 or b.collided:monotone=false
		fastest=maxf(fastest,(old-b.speed)*rate)
		front+=absf(angle_difference(f,m.spin[0]))
		rear+=absf(angle_difference(r,m.spin[1]))
		if b.speed<=.001:break
	var name=key+" Regen "+str(rain)+" Hand "+str(hold)+" Pedal "+str(not hold or dual)
	check(monotone and b.speed<.001 and b.motor.gear>0,name+" bis zum Stillstand")
	check(fastest<(5.3 if hold and not dual else 10.),name+" stetige Verzögerung")
	check(front>21. and ((rear<2.1) if hold else (absf(rear-front)<.04)),name+" Achsen")
	var path=start.distance_to(b.car_pos)
	if rate==60. and key=="dienst":print(name," dual ",dual," Bremsweg %.2f m · Spitze %.2f m/s²"%[path,fastest])
	return path

func yaw_at(key:String,rain:bool,rate:float,hold:bool)->float:
	stage(Vector2(-9.,19.46),-PI*.5,11.56,rain)
	b.select_car(key)
	b.speed=11.56
	advance(roundi(.3*rate),Vector2(.644,0.),rate)
	var before=b.car_angle
	b.handbrake=hold
	advance(roundi(.5*rate),Vector2(.644,0.),rate)
	var angle=absf(angle_difference(before,b.car_angle))
	check(not b.collided and angle<.599,"Kontrollierbar "+key)
	return angle

func sequence(key:String,rate:float):
	var base=0.
	for rain in [false,true]:
		var full=stop_at(key,rain,rate,false)
		var rear=stop_at(key,rain,rate,true)
		var both=stop_at(key,rain,rate,true,true)
		var path=yaw_at(key,rain,rate,false)
		var drift=yaw_at(key,rain,rate,true)
		if rate==60.:print("Fahrzeug ",key," nass ",rain," Fuß %.2f m · Hand %.2f m · beide %.2f m · Winkel %.3f / %.3f"%[full,rear,both,path,drift])
		check(full>9.2 and full<16.2 and rear>1.8*full and rear<40.,"Bremswege "+key)
		check(both>=full*.91 and both<full*1.193,"Kombination "+key)
		check(drift>path+.027,"Weniger Seitenhalt hinten "+key)
		if rain:check(rear>base*1.18,"Nasser Asphalt "+key)
		base=rear

func go():
	g=load("res://code/Spiel.gd").new()
	g.test_only=true
	root.add_child(g)
	seed(78)
	b=g.b
	s=g.s
	b.test_commands=true
	b.commands=Vector2.ZERO
	g.start(true)
	for key in ["dienst","0","1","2","3","4"]:sequence(key,60.)
	for wet in [false,true]:
		var path=stop_at("dienst",wet,30.,true)
		for rate in [45.,90.,120.,144.]:
			check(absf(path-stop_at("dienst",wet,rate,true))<.035,"Handbremse "+str(rate)+" Hz")
	print("Bremsen ",passes," bestanden · ",fails," Fehler")
	g.queue_free()
	await process_frame
	await process_frame
	quit(0 if fails==0 else 1)
