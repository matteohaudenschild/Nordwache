extends SceneTree
# Nach einem Platzwechsel die Matrizen der vier Radnaben in der echten
# Szene vergleichen. Die Autos werden abwechselnd im und außerhalb des
# Detailbereichs abgestellt, danach an derselben Stelle wieder übernommen.
var g
var b
var s
var t
var passed:=0
var failed:=0
var step:=1./60.
var error_count:=0
var angular:=.0
var vertical:=.0
func _initialize():call_deferred("go")
func check(v:bool,msg:String):
	if v:passed+=1
	else:
		if failed<8:print("FEHLER ",msg)
		failed+=1
func capture(wheels:Array)->Array:
	var out=[]
	for w in wheels:out.append(w.global_transform)
	return out
func compare(expected:Array,actual:Array,where:String):
	if actual.size()!=4:
		check(false,where+" Räder fehlen")
		return
	var angle:=0.
	var shift:=0.
	for i in 4:
		var old:Transform3D=expected[i]
		var current:Transform3D=actual[i]
		angle=maxf(angle,old.basis.get_rotation_quaternion().angle_to(current.basis.get_rotation_quaternion()))
		shift=maxf(shift,old.origin.distance_to(current.origin))
	angular=maxf(angular,angle)
	vertical=maxf(vertical,shift)
	error_count+=1
	check(angle<.0021 and shift<.00014,where+" Winkel %.3f° · Abstand %.3f mm"%[rad_to_deg(angle),1000.*shift])

func vehicle(car,signum:float,roadside:bool,rate:float):
	step=1./rate
	g.start(true)
	var tag="%s Seite %d Rand %s Takt %d "%[car.key,int(signum),roadside,int(rate)]
	if car!=t.selection:
		car.stationary=true
		car.speed=0.
		check(t.switch_to(car),tag+"vorbereitet")
	b.car_pos=Vector2(-13.,20.88+signum*(4.986 if roadside else .0))
	b.car_angle=-PI*.5
	b.enter()
	b.cockpit=false
	b.street_cars.clear()
	b.commands=Vector2.ZERO
	b.speed=2.1
	for j in int(rate*1.32):b.step(step)
	b.commands=Vector2(signum,-1.)
	for j in int(rate*.223):b.step(step)
	b.commands=Vector2(signum,.0)
	for j in int(rate*.43):b.step(step)
	b.commands=Vector2.ZERO
	check(absf(b.motor.lock)>.4 and absf(b.speed)<.52,tag+"Lenkeinschlag")
	if roadside:check(b.motor.lift[0]+b.motor.lift[2]>.009,tag+"zwei Höhen")
	var pos=b.car_pos
	var turn=b.motor.lock
	var before=capture(b.wheels)
	check(b.leave(true)=="",tag+"ausgestiegen")
	if b.driving:return
	compare(before,capture(b.wheels),tag+"ausgestiegen")
	for i in int(rate*.7):b.step(step)
	compare(before,capture(b.wheels),tag+"im Stand")
	var keep=s.snapshot().duplicate(true)
	b.enter(true)
	for j in int(rate*.34):b.step(step)
	compare(before,capture(b.wheels),tag+"eingestiegen")
	check(absf(turn-b.motor.lock)<.001 and b.car_pos.distance_to(pos)<.0001,tag+"Lenkrad ruht")
	b.leave(true)
	var other=t.lots[6] if car==t.selection else t.selection
	check(t.switch_to(other),tag+"anderer Wagen")
	t.refresh(pos+Vector2(36.,0.),true)
	t.refresh(pos,true)
	if car in t.cars:
		t.detail_for(car,4.,step)
		car.track.present(car,1.)
	var visible_rims=t.close_lots.get(car,car.wheels)
	compare(before,capture(visible_rims),tag+"ursprüngliches Fahrzeug")
	check(t.switch_to(car),tag+"zurück")
	b.enter(true)
	b.step(step)
	compare(before,capture(b.wheels),tag+"erneut eingestiegen")
	b.commands=Vector2(0.,1.)
	for j in int(rate*.82):b.step(step)
	check(absf(b.motor.lock)<.058 and b.speed>1.,tag+"Beim Anrollen frei")
	if car==t.selection:
		check(s.resume(keep),tag+"alter Spielstand")
		compare(before,capture(b.wheels),tag+"Stand geladen")
func go():
	g=load("res://code/Spiel.gd").new()
	g.test_only=true
	root.add_child(g)
	seed(875)
	b=g.b
	s=g.s
	t=s.traffic
	b.test_commands=true
	var by_key={"dienst":t.selection}
	for car in t.lots:by_key[car.key]=car
	for car in t.cars:
		if car.key=="4":by_key["4"]=car
	for key in ["dienst","0","1","2","3","4"]:
		for side in [1.,-1.]:
			for rate in [30.,60.,120.]:
				vehicle(by_key[key],side,false,rate)
				vehicle(by_key[key],side,true,rate)
	print(error_count," Vergleiche · Winkel ",rad_to_deg(angular),"° · Abstand ",vertical*1000.," mm")
	print("Abstellen ",passed," bestanden · ",failed," Fehler")
	g.queue_free()
	await process_frame
	await process_frame
	quit(0 if failed==0 and passed==912 and error_count==372 else 1)
