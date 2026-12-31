extends SceneTree
# Anfahren, Schaltübergang und ASR auf einem geteilten Reibwertfeld.
# Zahlen sind Leistungsmessungen im Spiel, keine Herstellerangaben.
const ROAD=preload("res://code/Fahrgrund.gd")
const UNIT=preload("res://code/Antrieb.gd")
var g
var b
var checks=0
var failures=0
var high=.0
var loops=0
var path_error=.0
var max_jerk=.0
var max_idle=.0
var worst=.0
var tallest=.0

func _initialize():call_deferred("go")
func check(ok:bool,msg:String):
	checks+=1
	if not ok:
		failures+=1
		if failures<=19:print("FEHLER ",msg)

func go():
	g=load("res://code/Spiel.gd").new()
	g.test_only=true
	root.add_child(g)
	seed(78)
	b=g.b
	b.test_commands=true
	g.start(true)
	b.walkers.clear()
	b.guest_pos=Vector2(490.,490.)
	b.street_cars.clear()
	var original=ROAD.film
	var films=[]
	for mode in 4:
		var film=PackedByteArray()
		film.resize(2048*2048)
		if mode==1:film.fill(255)
		if mode>=2:
			for z in range(970,1040):
				if (z<1008)!=(mode==2):continue
				for x in range(880,1141):film[z*2048+x]=255
		films.append(film)
	for key in ["dienst","0","1","2","3","4"]:
		b.select_car(key)
		var dry=trial(key,false,120,1.)
		var wet=trial(key,true,120,1.)
		check(wet.x>dry.x+.07 and wet.z<dry.z,key+" Anfahren bei Nässe "+str([dry,wet]))
		check(dry.x>3.1 and dry.x<5.6 and dry.y>dry.x+1.6 and dry.y<10.,key+" Beschleunigung "+str(dry))
		for rate in [90,144,265]:
			var test=trial(key,false,rate,1.)
			worst=maxf(worst,absf(dry.x-test.x))
			check(absf(test.x-dry.x)<.05 and absf(test.y-dry.y)<.076,key+" Takt "+str([rate,dry,test]))
		var creep=trial(key,false,120,.15)
		var easy=trial(key,false,120,.3)
		var half=trial(key,false,120,.5)
		check(creep.z>.175 and creep.z<8. and easy.z>creep.z+2. and half.z>easy.z+5. and half.z<dry.z-.7,key+" Gasdosierung "+str([creep.z,easy.z,half.z]))
		var split=[]
		for side in [2,3]:
			ROAD.film=films[side]
			split.append(puddle(key,side,60))
			for rate in [30,144]:
				var actual=puddle(key,side,rate)
				var delta=actual-split.back()
				path_error=maxf(path_error,absf(delta.x))
				check(absf(delta.x)<.018 and absf(delta.y)<.0017,key+" Takt Pfütze "+str([side,rate,delta]))
		check(absf(split[0].y+split[1].y)<.0006 and absf(split[0].x-split[1].x)<.008,key+" Links und rechts "+str(split))
		print(key," · 50/70 km/h, v nach 4 s, Spitzenruck ",dry," nass ",wet," · Einseitig ",split[0])
	ROAD.film=original
	print(loops," Antriebsproben · max. Schlupf ",high," · max. Ruck ",max_jerk," · Taktzeit ",worst," · Weg ",path_error," · Nachlauf ",max_idle)
	print("Antrieb ",checks-failures," bestanden · ",failures," Fehler")
	g.queue_free()
	await process_frame
	await process_frame
	quit(1 if failures>0 else 0)

func trial(key:String,wet:bool,rate:int,gas:float)->Vector4:
	b.speed=.0
	b.steer=.0
	b.handbrake=false
	var m=b.motor
	m.reset()
	m.rain=wet
	m.water.fill(.5 if wet else .0)
	m.wet_axles=Vector2.ONE*(.756 if wet else 1.)
	m.effective_grip=m.wet_axles.x
	var marks=Vector4.ZERO
	var previous=.0
	var dt=1./rate
	var exact=true
	var changes=0
	var lamp=false
	var u=m.drive_unit
	for j in (rate*10 if gas==1. else rate*4):
		var old=b.speed
		var gear=m.gear
		var mid=m.engine(b,Vector2(.0,gas),dt)
		m.tires(b,mid,dt)
		var a=(b.speed-old)*rate
		if m.gear!=gear:
			if m.gear!=gear+1:exact=false
			changes+=1
		var jerk=absf(a-previous)*rate
		previous=a
		if j>3:
			max_jerk=maxf(jerk,max_jerk)
			marks.w=maxf(jerk,marks.w)
		if u.force.x>u.limit.x+.0001 or u.force.y>u.limit.y+.0001 or u.force.x<.0 or u.force.y<.0:exact=false
		if absf(m.angular)>.00001 or u.slip.x<.0 or u.slip.x>.186 or u.slip.x!=u.slip.y:exact=false
		high=maxf(high,u.slip.x)
		if u.lamp:lamp=true
		var kmh=b.speed*3.6
		if j==4*rate-1:marks.z=kmh
		for p in 2:
			if marks[p]==0. and kmh>=50.+20.*p:marks[p]=(j+1.)/rate
		loops+=2
	check(exact and b.speed<22.21 and marks.w<53.,key+" Haftung "+str([wet,gas,rate,marks,exact]))
	if gas==1.:
		check(changes>=2 and changes<=4 and marks.x>.0 and marks.y>.0,key+" Gänge "+str(marks))
		if wet:check(lamp,key+" ASR nass")
	elif gas<=.3:check(not lamp,key+" Kein ASR-Eingriff bei Teillast")
	for tick in rate:
		m.engine(b,Vector2.ZERO,dt)
	max_idle=maxf(max_idle,u.push)
	check(not u.lamp and u.pull<.0005 and u.slip.length()<.001,key+" Lösen")
	return marks

func puddle(key:String,side:int,rate:int)->Vector4:
	b.k.wetter.regen=true
	b.car_pos=Vector2(-19.,21.)
	b.car_angle=-PI*.5
	b.enter()
	b.handbrake=false
	b.speed=.0
	b.cockpit=true
	var m=b.motor
	var u=m.drive_unit
	var old=PackedFloat32Array([0.,0.,0.,0.])
	var length=PackedFloat32Array([0.,0.,0.,0.])
	var error=.0
	var difference=.0
	var peak=.0
	var touched=false
	var miss=false
	for i in 2*rate:
		m.drive(b,Vector2.DOWN,1./rate)
		for j in 4:
			length[j]+=angle_difference(m.spin[j],old[j])*m.radius
			old[j]=m.spin[j]
		var sign_side=1. if side==2 else -1.
		error+=sign_side*(u.force.y-u.force.x)/rate
		difference+=absf(u.slip.x-u.slip.y)/rate
		peak=maxf(peak,u.chatter)
		if i%6==0:
			b.update_visuals()
			touched=touched or u.lamp
			if u.lamp!=g.k.materials.instrumente.get_shader_parameter("asr"):miss=true
	check(error>.006 and difference>.00003,key+" Traktion je Rad "+str([side,error,difference]))
	check(length[0]>length[1]+.077 and length[2]>length[3]+.077,key+" angetriebene Räder "+str([length,side]))
	check(not miss and touched and peak>.23,key+" ASR-Anzeige "+str([peak,side]))
	var result=Vector4(b.car_pos.distance_to(Vector2(-19.,21.)),b.car_angle+PI*.5,error,difference)
	m.drive(b,Vector2.UP,1./rate)
	check(u.pull==.0 and u.travel==Vector2.ZERO and not u.lamp and b.slowing,key+" Vorrang der Bremse")
	return result
