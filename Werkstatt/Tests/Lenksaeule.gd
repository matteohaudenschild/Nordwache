extends SceneTree
# Vom Kontaktpunkt zur realen Lenkspindel. Die Winkel der Hände bleiben
# auch nach mehreren Umdrehungen am Anschlag stetig.
const RIM=preload("res://code/Lenksaeule.gd")
var g
var b
var checks=0
var failed=0
var fastest=.0
var error=.0
var samples=0
func check(ok:bool,where:String):
	checks+=1
	if not ok:
		if failed<15:print("FEHLER ",where)
		failed+=1
func _initialize():call_deferred("go")
func pull():
	var previous=Vector2.ZERO
	var hand_speed=.0
	var held=0.
	var skip=.0
	var both=.0
	var slope=Vector2.ONE
	var crossing=0.
	var jumps=.0
	var step=.00025
	for i in range(-37000,37001):
		var angle=step*i
		var hands=Vector2(RIM.hold(angle,-1.),RIM.hold(angle,1.))
		var slide=Vector2(sin(RIM.stage(angle,-1.)*PI),sin(RIM.stage(angle,1.)*PI))
		both=maxf(both,minf(slide.x,slide.y))
		held=maxf(held,hands.abs()[hands.abs().max_axis_index()])
		crossing=maxf(crossing,maxf(.151-hands.x,.151+hands.y))
		if i>-37000:
			var speed=(hands-previous)/step
			hand_speed=maxf(hand_speed,maxf(absf(speed.x),absf(speed.y)))
			skip=maxf(skip,minf(absf(speed.x-1.),absf(speed.y-1.)))
			if i> -36999:jumps=maxf(jumps,speed.distance_to(slope))
			slope=speed
		previous=hands
	check(hand_speed<1.46 and jumps<.028,"kein Sprung am Griff "+str([hand_speed,jumps]))
	check(skip<.008 and both<.00001,"immer mindestens eine Hand fest "+str([skip,both]))
	check(crossing<1.49 and held<1.39,"Hände kreuzen nicht "+str([held,crossing]))
	print("74001 Winkel · Hub ",held," · Spitzenverhältnis ",hand_speed," · Schlupf ",skip)
func test(key:String,hz:int,side:float,scale:int):
	var label="%s %d Hz Seite %d %d %%"%[key,hz,int(side),scale]
	b.select_car(key)
	b.enter()
	b.cockpit=true
	b.steer_speed=scale
	b.speed=.0
	var m=b.motor
	var ratio=m.steering_ratio
	var span=m.max_lock*ratio
	check(span/PI>2.32 and span/PI<2.82,label+" Lenkradweg")
	var bound=.0
	var turn=.0
	var first=.0
	var switched=.0
	var release=.0
	var local=.0
	var backward=.0
	var snap=.0
	var previous=.0
	var dt=1./hz
	var div=ceili(dt*119.99)
	var full=int(hz*1.85)
	var sequence=[side,-side,.0]
	for k in 3:
		for i in (full*2 if k==1 else full):
			var before=m.lock
			var prev=m.rack_speed
			for j in div:
				m.steering(b,sequence[k],dt/div)
				bound=maxf(bound,absf(m.rack_speed)*ratio)
				samples+=1
			var now=(i+1.)/hz
			if k==0:
				if first==.0 and absf(m.lock)>=m.max_lock*.98:first=now
				backward=minf(backward,side*(m.lock-before))
			elif k==1:
				if switched==.0 and m.lock*side<=-m.max_lock*.98:switched=now
			else:
				if release==.0 and absf(m.lock)<.016:release=now
				backward=minf(backward,side*(m.lock-before))
			# Ein äußerer Winkelunterschied von 360° darf weder eine
			# Gegenrotation noch einen Sprung in der Animation verursachen.
			if before==m.lock and absf(prev)<.00001 and i>1:continue
			for j in 3:
				var portion=(j+1.)/3.
				var a=-lerpf(before,m.lock,portion)*ratio
				b.hold(a,lerpf(prev,m.rack_speed,portion))
				var matrix=b.steering.basis
				var angle=atan2(matrix.x.dot(Vector3(.0,cos(.314),-sin(.314))),matrix.x.x)
				turn+=angle_difference(previous,angle)
				previous=angle
				local=maxf(local,absf(turn-a))
				if k==0:snap=maxf(snap,absf(turn))
	fastest=maxf(fastest,bound)
	error=maxf(error,local)
	var adjust=minf(scale*.01,1.22)
	check(absf(snap-span)<.001 and local<.00048,label+" Winkel "+str([snap,span,local]))
	check(backward>-.00001,label+" stetiger Lenkeinschlag "+str(backward))
	check(bound<=13.86*adjust and bound>11.*adjust,label+" Lenktempo "+str(bound))
	check(first*adjust>.609 and first*adjust<.912 and release*adjust>.459 and release*adjust<.884,label+" Spielraum "+str([first,release,adjust]))
	check(switched*adjust>1.1 and switched*adjust<1.67,label+" Gegenlenken "+str(switched))
	check(absf(m.lock)<.00001 and absf(b.steer)<.00001 and b.last_release==.0,label+" Ruhelage")
	# Mitten in einem Zug loslassen. Eine veraltete Eingabe darf beim
	# Rangieren keinen zusätzlichen Weg am Kranz verursachen.
	for i in ceili(hz*.217)*div:m.steering(b,side,dt/div)
	var point=m.lock
	var farthest=.0
	for i in ceili(hz*.5)*div:
		m.steering(b,.0,dt/div)
		farthest=maxf(farthest,(m.lock-point)*side*ratio)
	check(farthest<.00005 and absf(m.lock)<.01,label+" Nachlauf "+str(farthest))
	if side==1. and hz==60 and scale==100:print("%s · %.3f U · %.3f s · Gegenseite %.3f s · Rückstellung %.3f s"%[key,span/PI,first,switched,release])
func go():
	pull()
	g=load("res://code/Spiel.gd").new()
	g.test_only=true
	root.add_child(g)
	seed(78)
	g.start(true)
	b=g.b
	b.test_commands=true
	b.commands=Vector2.ZERO
	for key in RIM.RATIOS:
		for side in [-1.,1.]:
			for hz in [30,60,144]:
				for scale in [65,100,145]:test(key,hz,side,scale)
	g.queue_free()
	await process_frame
	await process_frame
	print(samples," Schritte · Führungsfehler ",rad_to_deg(error),"° · Maximum über alle Optionen ",rad_to_deg(fastest),"°/s")
	print("Lenksäule ",checks-failed," bestanden · ",failed," Fehler")
	quit(0 if failed==0 and checks>=867 else 1)
