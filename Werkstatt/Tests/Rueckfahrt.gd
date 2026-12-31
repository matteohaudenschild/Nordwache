extends SceneTree
# Die rückwärtigen Ecken müssen beim Rangieren zwischen den Linien der
# Kamera bleiben, auch wenn Modell, Richtung und Physiktakt wechseln.
var b
var errors=0
var checks=0
func _initialize():call_deferred("go")
func check(ok:bool,msg:String):
	checks+=1
	if not ok:
		errors+=1
		if errors<18:print("FEHLER ",msg)
func go():
	var g=load("res://code/Spiel.gd").new()
	g.test_only=true
	root.add_child(g)
	seed(1148)
	g.start(true)
	b=g.b
	b.test_commands=true
	b.commands=Vector2.ZERO
	b.walkers.clear()
	b.guest_pos=Vector2(600.,600.)
	b.street_cars.clear()
	b.free_mode=true
	for key in ["dienst","0","1","2","3","4"]:
		b.select_car(key)
		var left=turn(-1.,120)
		var right=turn(1.,120)
		var alt=turn(1.,30)
		check(left.distance_to(right)<.001 and right.distance_to(alt)<.002,key+" Spiegelung und Physiktakt")
		var dry=power(false)
		var wet=power(true)
		check(wet.z>dry.z+.016,key+" weniger Haftung im Regen")
		check(wet.y<dry.y-.016,key+" weniger Zentripetalkraft im Regen")
		check(dry.x>3.9 and wet.x>3.7,key+" Rückwärtsfahrt")
		check(wet.y<.803 and dry.y<1.01,key+" Grenzbereich")
		print("%s · Leitlinie %.2f cm · Kurve trocken %s / nass %s"%[key,100*right.x,dry,wet])
	print("Rückfahrt ",checks-errors," bestanden · ",errors," Fehler")
	g.queue_free()
	await process_frame
	await process_frame
	quit(0 if errors==0 else 1)
func turn(direction:float,rate:int)->Vector3:
	var start=Vector2(-14.,20.87)
	b.car_pos=start
	b.car_angle=-PI*.5
	b.k.wetter.regen=false
	b.enter()
	b.handbrake=false
	b.cockpit=true
	var m=b.motor
	m.lock=direction*m.max_lock
	b.steer=direction
	b.commands=Vector2(direction,-.265)
	var k=tan(m.lock)/m.wheelbase
	var w=m.half_width+.075
	var a=m.half_length+.08-m.rear_dist
	var edge=start-Vector2.RIGHT*(m.half_length+.08)
	var worst=.0
	var min_gap=INF
	var stop_at=.0
	for i in rate*7:
		b.step(1./rate)
		if b.speed<-.001 and stop_at==.0:stop_at=(i+1.)/rate
		var behind=b.car_pos-b.forward(b.car_angle)*(m.half_length+.08)
		if m.odometry>=3.211 and (i+1)%(rate/30)==0:break
		for side in [-1.,1.]:
			var p=behind+side*w*b.right(b.car_angle)-edge
			var x=p.y
			var z=-p.x
			var measure=x-.5*k*(x*x+z*(z+2.*a)-w*w)
			worst=maxf(worst,absf(measure-side*w))
			var actual=behind+side*m.half_width*b.right(b.car_angle)-edge
			var limit=actual.y-.5*k*(actual.y*actual.y+actual.x*(actual.x-2.*a)-w*w)
			min_gap=minf(min_gap,w-side*limit)
	check(stop_at>.26 and stop_at<.622,"Schaltsperre "+b.car_key)
	check(m.gear<0 and b.speed<-.46 and b.stop_cause=="" and b.car_pos.distance_to(start)>2.35,"Weg "+b.car_key)
	check(worst<.018 and min_gap>.025,"Fahrkorridor "+b.car_key+" "+str([worst,min_gap]))
	return Vector3(worst,min_gap,direction*(b.car_angle+PI*.5))
func power(wet:bool)->Vector3:
	b.k.wetter.regen=wet
	b.car_pos=Vector2(-4.,20.87)
	b.car_angle=-PI*.5
	b.enter()
	b.handbrake=false
	b.speed=-5.15
	var m=b.motor
	m.gear=-1
	m.rain=wet
	var dt=1./120.
	var slippage=.0
	var peak=.0
	var limit=.0
	var speed=.0
	for i in 145:
		var steering=clampf(i/31.,.0,1.)
		m.steering(b,steering,dt)
		if wet:m.wet_contact(b,dt)
		var v=m.engine(b,Vector2(steering,-1.),dt)
		m.tires(b,v,dt)
		slippage=maxf(slippage,m.slide)
		peak=maxf(peak,absf(m.lateral_g))
		speed=maxf(speed,absf(b.speed))
		limit=maxf(limit,absf(m.angular))
	check(limit<1.7 and m.angular<-.52 and m.lateral<-.5,b.car_key+" Lenkrichtung")
	return Vector3(absf(b.speed),peak,slippage)
