extends SceneTree
# Eigene Spiegelkontur bei schmalen runden Pfosten, mehr als eine
# Wagenlänge langen Wänden, belegten Parklücken und niedrigen Kanten.
var passed:=0
var failed:=0
var samples:=0
var heights:PackedFloat32Array
var errors:=0
var frames:=0
var mid_errors:=0
var max_depth:=.0
var repeated:=0
var g
var b
var k
var t
var m
var event:=0
var extremes=Vector2(2.,.0)
var residual:=.0
const START=Vector2(11.,20.83)
const ARM=preload("res://code/Spiegelgelenk.gd")
func _initialize():call_deferred("go")
func check(v:bool,msg:String):
	if v:passed+=1
	else:
		failed+=1
		if failed<18:print("FEHLER ",msg)

func setup(key:String):
	k.heights=heights.duplicate()
	g.start(true)
	t=g.s.traffic
	if key!="dienst":
		var car=t.cars.filter(func(c):return c.key==key)[0]
		car.stationary=true
		car.speed=.0
		check(t.switch_to(car),"Wechsel "+key)
	m=t.active.finish.wing
	b.guest_pos=Vector2(400.,400.)
	b.walkers.clear()
	b.street_cars.clear()
	b.dynamic_boxes.clear()
	b.obstacles.clear()
	k.heights.clear()
	b.build_grid()
	b.test_commands=true
	b.commands=Vector2.ZERO

func stage(speed:float):
	b.car_angle=-.5*PI
	b.car_pos=START
	b.cockpit=true
	b.enter()
	b.motor.gear=-1 if speed<.0 else 1
	b.speed=speed
	b.mirror_touch.reset()
	m.reset()

func brush(key:String,rate:int,side:float,speed:float,kind:int):
	stage(speed)
	var i=0 if side<.0 else 1
	var sign_d=signf(speed)
	var pole=kind==1
	var clear=kind==2
	var low=kind==3
	var width=.031 if pole else .181
	var half=.031 if pole else .753
	var inner=m.profile.overhang+(.011 if clear else -.067)
	var at=START+Vector2(-m.profile.shaft.y+sign_d*(.715+half),side*(inner+width))
	var box=Rect2(at-Vector2(half,width),Vector2(half,width)*2.)
	b.obstacles.assign([box])
	k.heights.resize(1)
	k.heights[0]=.585 if low else 1.96
	if pole:k.circles[box]=width
	b.build_grid()
	var dt=1./rate
	var peak=.0
	var opposite=.0
	var impact=0
	var wrong=.0
	var touch=0
	var nudge=.0
	var miss=0
	var extent=.0
	var full=1.47+2.55/absf(speed)
	var casing=RectangleShape2D.new()
	casing.size=box.size*ARM.SCALE
	var post=CircleShape2D.new()
	post.radius=width*ARM.SCALE
	for tick in ceili(rate*full):
		b.step(dt)
		var d:float=m.angle[i]*sign_d
		wrong=maxf(wrong,-d)
		peak=maxf(peak,d)
		opposite=maxf(opposite,absf(m.angle[1-i]))
		if b.collided:impact+=1
		if b.mirror_touch.tap>.0:touch+=1
		nudge=maxf(nudge,absf(b.car_pos.y-START.y))
		var rotation=Transform2D(-b.car_angle,ARM.SCALE*(b.car_pos-at))*m.cylinder(i,m.angle[i])
		if not low and m.profile.shape[i].collide(rotation,post if pole else casing,Transform2D.IDENTITY):miss+=1
		if not clear and not low and (d>.0 or m.previous[i]!=.0 or not m.passage[i].is_empty()):
			for n in range(1,12):
				var u=n/12.
				var a=m.read(i,u)
				var p=b.last_place.lerp(b.car_pos,u)
				var tf=Transform2D(-lerp_angle(b.previous_angle,b.car_angle,u),ARM.SCALE*(p-at))*m.cylinder(i,a)
				frames+=1
				var hits=m.profile.shape[i].collide_and_get_contacts(tf,post if pole else casing,Transform2D.IDENTITY)
				if hits.size()>1:
					mid_errors+=1
					max_depth=maxf(max_depth,hits[0].distance_to(hits[1])*10.)
					if mid_errors<8:print("Wand ",key," ",rate," Hz ",kind," · ",[tick,u,a,m.angle[i],sign_d,max_depth])
		var inside=b.flanks.housings[i].rotation.y
		var f=Vector2(cos(inside),sin(inside))
		extent=maxf(extent,f.distance_to(Vector2.from_angle(-side*m.angle[i])))
		samples+=1
	if pole:k.circles.erase(box)
	var label="%s %d Hz · Seite %d · %.2f m/s · %d "%[key,rate,side,speed,kind]
	if not low and not clear:
		extremes.x=minf(extremes.x,peak)
		extremes.y=maxf(extremes.y,peak)
		check(peak>.21 and peak<=ARM.STOP+.0001 and wrong<.041,label+"Winkel "+str([peak,wrong]))
		check(touch==1 and m.knocks==1 and b.mirror_touch.side==i,label+"Impulse "+str([touch,m.knocks]))
		event+=touch
		if touch>1:repeated+=1
	else:check(peak+wrong<.00001 and touch==0,label+"berührungsfrei")
	errors+=miss
	check(miss==0,label+"verbliebene Durchdringungen "+str([miss,peak]))
	check(extent<.000038,label+"Abweichung Cockpit "+str(extent))
	check(nudge<.00012 and impact==0 and opposite<.00003,label+"kein künstlicher Karosseriestoß "+str([nudge,impact,opposite]))
	residual=maxf(residual,absf(m.angle[i]))
	check(absf(m.angle[i])<.008,label+"Rückstellung "+str(m.angle[i]))

func pass_by(key:String,other_key:String,rate:int,side:float,incoming:bool,offset:float):
	stage(6.76)
	b.obstacles.clear()
	b.build_grid()
	var i=0 if side<.0 else 1
	var j=i if incoming else 1-i
	var other=t.cars.filter(func(c):return c!=t.active and c.key==other_key)[0]
	var mate=other.finish.wing
	mate.reset()
	other.reset_motion()
	other.speed=9.15 if incoming else .0
	other.stationary=not incoming
	var dt=1./rate
	var wide=m.profile.overhang+mate.profile.overhang+offset
	var other_yaw=.5*PI if incoming else -.5*PI
	var ahead=1.145-m.profile.shaft.y+(-mate.profile.shaft.y if incoming else mate.profile.shaft.y)
	var origin=START+Vector2(ahead,wide*side)
	b.street_cars.assign([other])
	var pulses=0
	var peak=.0
	var out=.0
	var hit=0
	var miss=0
	var wrong=.0
	var label="%s / %s · %d Hz · Seite %d · %s · %.3f "%[key,other_key,rate,int(side),str(incoming),offset]
	for tick in ceili(rate*1.711):
		other.align(origin-Vector2.RIGHT*other.speed*dt*(tick+1.),other_yaw)
		b.step(dt)
		samples+=1
		if b.collided:hit+=1
		if b.mirror_touch.tap>.0:pulses+=1
		peak=maxf(peak,m.angle[i])
		out=maxf(out,mate.angle[j]*(1. if incoming else -1.))
		wrong=maxf(wrong,maxf(absf(m.angle[1-i]),absf(mate.angle[1-j])))
		var p1=Transform2D(-b.car_angle,ARM.SCALE*(b.car_pos-other.pos))*m.cylinder(i,m.angle[i])
		var p2=Transform2D(-other.yaw,Vector2.ZERO)*mate.cylinder(j,mate.angle[j])
		if m.angle[i]>.0 or mate.angle[j]!=.0 or not m.passage[i].is_empty():
			for n in range(1,12):
				var u=n/12.
				var p=b.last_place.lerp(b.car_pos,u)-other.pos-Vector2.RIGHT*other.speed*dt*(1.-u)
				var a=Transform2D(-b.car_angle,ARM.SCALE*p)*m.cylinder(i,m.read(i,u))
				var c=Transform2D(-other.yaw,Vector2.ZERO)*mate.cylinder(j,mate.read(j,u))
				frames+=1
				var hits=m.profile.shape[i].collide_and_get_contacts(a,mate.profile.shape[j],c)
				if hits.size()>1:
					mid_errors+=1
					max_depth=maxf(max_depth,hits[0].distance_to(hits[1])*10.)
					if mid_errors<9:print("Auto ",label,[tick,u,max_depth])
		if m.profile.shape[i].collide(p1,mate.profile.shape[j],p2):miss+=1
	if offset<.0:
		check(pulses==1 and mate.knocks==1,label+"beide Gelenke "+str([pulses,mate.knocks]))
		check(peak>.029 and out>.029,label+"Klappweg "+str([peak,out]))
		event+=pulses
	else:check(pulses+mate.knocks==0,label+"freie Durchfahrt")
	check(wrong<.002 and hit==0,label+"gegenüberliegende Seite "+str([wrong,hit]))
	check(miss==0,label+"Durchdringungen "+str([miss,peak,out]))
	check(m.angle.length()+mate.angle.length()<.006,label+"Rücklauf "+str([m.angle,mate.angle]))
	errors+=miss
	b.street_cars.clear()

func controls(key:String):
	stage(.0)
	b.obstacles.clear()
	b.build_grid()
	g.key_press(KEY_K)
	var old=.0
	var smooth=true
	for n in 93:
		b.step(1./60.)
		if m.angle.x<old or m.angle.x-old>.076:smooth=false
		old=m.angle.x
	check(m.folded and smooth and absf(old-ARM.POWER)<.001 and m.angle.x==m.angle.y,key+" Stellmotor "+str([smooth,old]))
	var saved=m.snapshot()
	m.load_pose(Vector3(NAN,.0,.0))
	check(not m.folded and m.angle==Vector2.ZERO,key+" defekte Daten überspringen")
	m.load_pose(saved)
	check(m.folded and m.angle.distance_to(Vector2.ONE*ARM.POWER)<.001,key+" Spiegelstellung merken")
	var inner=m.profile.overhang-.051
	var wall=Rect2(START+Vector2(-1.,inner),Vector2(4.,.22))
	b.dynamic_boxes.append(wall)
	g.key_press(KEY_K)
	for n in 97:b.step(1./60.)
	var c=m.angle.y
	check(c>.114 and m.angle.x<.0005 and m.knocks==0,key+" an einer Wand "+str([c,m.knocks]))
	var shell=RectangleShape2D.new()
	shell.size=wall.size*ARM.SCALE
	var tf=Transform2D(-b.car_angle,ARM.SCALE*(b.car_pos-wall.get_center()))*m.cylinder(1,m.angle.y)
	check(not m.profile.shape[1].collide(tf,shell,Transform2D.IDENTITY),key+" Spiegel geht nur bis zur Wand")
	b.dynamic_boxes.clear()
	for n in 104:b.step(1./60.)
	check(m.angle.length()<.001,key+" wieder frei")
	var e=InputEventJoypadButton.new()
	e.device=8
	e.button_index=JOY_BUTTON_DPAD_LEFT
	e.pressed=true
	b.pad.event(g,e)
	for n in 49:b.pad.mirror_button(g,1./60.)
	check(m.folded,key+" Steuerkreuz lang")
	e.pressed=false
	b.pad.event(g,e)
	b.pad.release(b)
	b.pad.device=-1
	b.pad.preferred=false
	b.speed=8.416
	b.step(1./60.)
	check(not m.folded,key+" oberhalb der Rangiergeschwindigkeit")
	g.key_press(KEY_K)
	check(not m.folded,key+" bei Fahrt gesperrt")

var pts:=0
var space=Vector2(1.,.0)
func geometry(key:String,index:int):
	var name="wagen" if key=="dienst" else "verkehr"+key
	var sign_x=index*2.-1.
	var mesh=k.meshes[name]
	var faces=PackedVector3Array()
	var mask={}
	var origin=Vector2.ZERO
	for j in 2:
		var a=mesh.surface_get_arrays(j)
		var points:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
		var ind:PackedInt32Array=a[Mesh.ARRAY_INDEX]
		var codes:PackedVector2Array=a[Mesh.ARRAY_TEX_UV2]
		var uv:PackedVector2Array=a[Mesh.ARRAY_TEX_UV]
		for f in range(0,ind.size(),3):
			var id=ind[f]
			var tag=codes[id]
			if j==0 and tag.y>7.:
				if sign_x*points[id].x>.0:
					origin=uv[id]
					for i in 3:mask[points[ind[f+i]]]=int(tag.x)
				continue
			if tag.x==22. or tag.x==23.:continue
			if sign_x*points[id].x<.26 or points[id].y<.56:continue
			for i in 3:faces.append(points[ind[f+i]]*100.)
	var outside=TriangleMesh.new()
	outside.create_from_faces(faces)
	var label=key+" · Seite "+str(index)
	check(mask.size()>587 and origin.distance_to(m.hinge(index))<.000021,label+" Drehachse "+str([origin,mask.size()]))
	var hit=0
	var far=.0
	var a=Vector3(origin.x,.0,origin.y)
	for s in [-1.,1.]:
		for p in mask:
			var prev:Vector3=p*100.
			for i in range(1,51):
				var angle=ARM.POWER if s>.0 and i==42 else i*.02*ARM.STOP*s
				var x=(a+(p-a).rotated(Vector3.UP,-angle*sign_x))*100.
				x.x-=sign_x*m.force_at(angle)*100.
				if i==42 and s>.0:far=maxf(far,sign_x*x.x*.01)
				pts+=1
				if not outside.intersect_segment(prev,x).is_empty():hit+=1
				prev=x
	check(hit==0,label+" Freigang zur Karosserie "+str(hit))
	var delta=m.profile.overhang-far
	space.x=minf(space.x,delta)
	space.y=maxf(space.y,delta)
	check(delta>.073,label+" Platzgewinn "+str(delta))

func go():
	g=load("res://code/Spiel.gd").new()
	g.test_only=true
	root.add_child(g)
	seed(78)
	b=g.b
	k=g.k
	heights=k.heights.duplicate()
	for key in ["dienst","0","1","2","3","4"]:
		setup(key)
		for index in 2:geometry(key,index)
		controls(key)
		for rate in [30,60,144]:
			for side in [-1.,1.]:
				for speed in [6.8,-4.51,20.3]:
					brush(key,rate,side,speed,0)
					brush(key,rate,side,speed,1)
				for kind in [2,3]:brush(key,rate,side,9.42,kind)
				for incoming in [true,false]:
					for other in ["4","2","0"]:pass_by(key,other,rate,side,incoming,-.072)
					pass_by(key,"1",rate,side,incoming,.031)
	print(pts," Wege am Fahrzeug · Platz pro Seite ",space," m")
	print(frames," Zwischenbilder · Fehler ",mid_errors," Tiefe ",max_depth," mm")
	check(mid_errors==0,"Zwischenbilder")
	print(samples," Stellungen, ",event," Kontakte, ",repeated," Doppelpulse, ",errors," Durchstöße · Winkel ",extremes," Rest ",residual)
	print("Spiegelkontakt ",passed," bestanden · ",failed," Fehler")
	g.queue_free()
	await process_frame
	await process_frame
	quit(1 if failed>0 else 0)
