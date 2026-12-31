extends SceneTree
# Kamera durch den tatsächlich gerenderten Türausschnitt führen.
var g
var b
var t
var c
var walls=[]
var passed=0
var failed=0
var rays=0
var peaks=Vector3.ZERO
var rough=Vector3.ZERO
var glitches=0
var samples=0
var limit=.0
const CLOSE=[
	Vector3(1.256,1.,.317),
	Vector3(1.304,1.,-.53),
	Vector3(1.357,.0,-.718),
	Vector3(1.43,1.,.47),
	Vector3(1.596,1.,.473),
	Vector3(1.731,1.,.226),
	Vector3(1.892,1.,-.452),
	Vector3(1.982,1.,-.573),
	Vector3(2.182,1.,.376),
	Vector3(1.34,.0,.12),
	Vector3(1.27,1.,.017),
	Vector3(1.342,1.,-.37),
	Vector3(1.21,.0,-.489),
	Vector3(1.301,.0,1.52),
	Vector3(2.263,.0,-.616),
	Vector3(1.736,.0,-.512),
	Vector3(1.566,.0,1.722),
	Vector3(2.349,1.,1.455)]
func _initialize():call_deferred("go")
func check(v:bool,msg:String):
	if v:passed+=1
	else:
		failed+=1
		if failed<30:print("FEHLER ",msg)

func configure(key):
	g.start(true)
	b.commands=Vector2.ZERO
	b.test_commands=true
	b.cockpit=true
	b.shake=2
	if key!="dienst":
		c=t.cars.filter(func(m):return m.key==key)[0]
		c.stationary=true
		c.speed=.0
		c.interrupted=false
		c.drift=Vector2.ZERO
		c.spin=.0
		b.car_pos=Vector2(12.,56.)
		b.pos=c.pos
		t.refresh(b.pos,true)
		t.switch_to(c)
		b.car_pos=b.STELLPLATZ
		b.car_angle=-PI*.5
		c.align(b.car_pos,b.car_angle)
		c.park=null
	else:c=t.active
	b.street_cars.clear()
	b.walkers.clear()
	b.motor.settle_at(b)
	b.update_visuals()
	b.update_view(.0)
	walls.clear()
	for k in 2:
		var pieces=PackedVector3Array()
		var shell=b.body.mesh
		for j in 2:
			var a=shell.surface_get_arrays(j)
			var pos=a[Mesh.ARRAY_VERTEX]
			var uv=a[Mesh.ARRAY_TEX_UV2]
			var ids=a[Mesh.ARRAY_INDEX]
			for i in range(0,ids.size(),3):
				var u=uv[ids[i]]
				if j==0 and (u.y<-.01 or u.x>=32.):continue
				var mobile=u.y>2.5 if j==0 else u.x==27.
				if mobile!=(k==1):continue
				var f=pos[ids[i]]
				if f.z>1.3 or f.y<.53:continue
				for q in 3:pieces.append(100.*pos[ids[i+q]])
		var obstacle=TriangleMesh.new()
		obstacle.create_from_faces(pieces)
		walls.append(obstacle)

func ray_eye(k:int,p:Vector3,r:float)->Vector3:
	for axis in [Vector3.UP,Vector3.RIGHT,Vector3.BACK,Vector3(.581,.575,.576),Vector3(-.575,.571,.579),Vector3(.574,.576,-.577),Vector3(-.577,.581,-.576)]:
		var hit=walls[k].intersect_segment((p-axis*r)*100.,(p+axis*r)*100.)
		rays+=1
		if not hit.is_empty():return hit.position*.01
	return Vector3.ZERO

func probe(key:String,dir:float,rate:int,turn:float,local:Vector3=Vector3.ZERO):
	if b.driving:b.leave()
	b.boarding.clear()
	b.entry.reset()
	b.reset_walk()
	b.car_angle=-PI*.5
	b.car_pos=b.STELLPLATZ
	b.pos=b.car_pos+b.right(b.car_angle)*dir*2.166-b.forward(b.car_angle)*(-.105 if key=="4" else .795)
	if local!=Vector3.ZERO:
		b.pos=b.car_pos+b.right(b.car_angle)*dir*local.x-b.forward(b.car_angle)*(local.z+(-.894 if key=="4" else .0))
		b.duck=local.y
		b.bend=local.y
	b.yaw=b.car_angle+dir*1.04
	b.pitch=-.414
	b.altitude=b.support(b.pos,.282)
	b.update_visuals()
	b.update_view(.0)
	var dt=1./rate
	var title=str([key,dir,rate,turn,local])
	var former=b.camera.transform
	var last=b.camera.fov
	var maxima=Vector3.ZERO
	var clash=[]
	var steps=0
	var cross=false
	var prior=.0
	b.enter(true)
	check(b.driving and b.boarding.active and b.dashboard.anchor.visible,title+" Einstieg")
	var display_ok=true
	for i in 2:
		if i==1:
			var wh=b.leave(true)
			check(wh=="",title+" Ausstieg "+wh)
		while steps<rate*4:
			steps+=1
			var ab=b.boarding
			var phi=former.basis.get_rotation_quaternion().angle_to(b.camera.basis.get_rotation_quaternion())
			var error=Vector3(b.camera.position.distance_to(former.origin),phi,absf(last-b.camera.fov))
			var angle=maxf(c.finish.swing.x,c.finish.swing.y)
			var shift=absf(angle-prior)
			limit=maxf(limit,shift/dt)
			if not cross and ab.blink<.71:
				maxima=maxima.max(error/dt)
			former=b.camera.transform
			last=b.camera.fov
			cross=ab.blink>=.71
			prior=angle
			if not ab.active:break
			display_ok=display_ok and b.body.visible!=b.seats.visible and b.body.visible==b.dashboard.anchor.visible
			display_ok=display_ok and (b.wheels[0].layers&1)==int(b.body.visible)
			if b.body.visible and not ab.long_way and ab.blink<.95:
				var p=b.body.to_local(b.camera.position)
				for k in 2:
					var v=p
					if k==1:
						var pivot=Vector3(ab.side*c.finish.joint.x,.0,c.finish.joint.y)
						v=pivot+(p-pivot).rotated(Vector3.UP,-ab.side*angle)
					var hit=ray_eye(k,v,.056)
					if hit!=Vector3.ZERO:
						if clash.is_empty():clash=[i,k,ab.stage,v,hit]
						glitches+=1
						break
				samples+=1
			if i==0 and turn>.0 and ab.stage>=turn:break
			b.step(dt)
	peaks=peaks.max(maxima) if turn==.0 else peaks
	if turn>.0:rough=rough.max(maxima)
	check(maxima.x<7.5 and maxima.y<8. and maxima.z<12.,title+" gleichmäßige Bewegung "+str(maxima))
	check(clash.is_empty(),title+" Durchgang "+str(clash))
	check(display_ok and not b.driving and not b.boarding.active and b.boarding.blink==.0 and b.body.visible and not b.dashboard.anchor.visible and c.finish.swing.is_zero_approx(),title+" alle Bauteile zurückgesetzt")

func controls(key):
	var title=key+" Eingaben "
	b.pos=b.car_pos-b.right(b.car_angle)*2.206-b.forward(b.car_angle)*(.067 if key=="4" else .795)
	b.altitude=b.support(b.pos,.282)
	b.update_view(.0)
	check(b.entry.toggle(b,c),title+"Tür gewählt")
	for i in 46:b.step(1./60.)
	var angle=c.finish.swing.x
	check(angle>.9 and b.dashboard.anchor.visible and not b.dashboard.live,title+" vorab geöffnet "+str(angle))
	b.enter(true)
	check(b.boarding.manual and is_equal_approx(c.finish.swing.x,angle) and b.dashboard.live,title+" ohne Zuschlagen")
	for i in 18:b.step(1./60.)
	check(b.leave(true)=="",title+" unterbrechen")
	for i in 77:b.step(1./60.)
	check(not b.driving and b.entry.held and b.entry.opening and absf(c.finish.swing.x-angle)<.001,title+" Tür bleibt offen")
	b.enter(true)
	for i in 76:b.step(1./60.)
	check(b.driving and b.seats.visible and not b.boarding.active and not b.entry.held and c.finish.swing.is_zero_approx(),title+" Automatik")
	b.car_look=.741
	b.car_pitch=-.219
	b.update_view(.0)
	check(b.leave(true)=="",title+" Ausstieg")
	for i in 6:b.step(1./60.)
	var view=b.camera.transform
	b.enter(true)
	check(b.boarding.returning and b.camera.position.distance_to(view.origin)<.005 and b.camera.basis.get_rotation_quaternion().angle_to(view.basis.get_rotation_quaternion())<.005,title+" erneutes Einsteigen")
	for i in 28:b.step(1./60.)
	check(not b.boarding.active and b.driving and absf(b.car_look-.741)<.001 and absf(b.car_pitch+.219)<.001,title+" Blick im Cockpit")
	g.key_press(KEY_C)
	check(not b.cockpit and b.body.visible and not b.seats.visible,title+" Außenkamera")
	g.key_press(KEY_C)
	check(b.cockpit and b.seats.visible and not b.body.visible,title+" wieder Cockpit")
	b.shake=0
	check(b.leave(true)=="" and not b.boarding.active,title+" ruhiger Ausstieg")
	b.enter(true)
	check(not b.boarding.active and b.seats.visible and not b.body.visible and b.boarding.blink==.0,title+" ruhiger Einstieg")
	b.leave()

func go():
	g=load("res://code/Spiel.gd").new()
	g.test_only=true
	root.add_child(g)
	b=g.b
	t=g.s.traffic
	g.set_physics_process(false)
	g.set_process(false)
	for key in ["dienst","0","1","2","3","4"]:
		configure(key)
		var before=glitches
		for dir in [-1.,1.]:
			for rate in [30,60,144]:
				probe(key,dir,rate,.0)
				if rate==60:
					for turn in [.073,.329,.498,.697,.762,.931]:
						probe(key,dir,rate,turn)
						probe(key,dir,rate,turn,Vector3(1.326,1.,-.51))
					for loc in CLOSE:probe(key,dir,rate,.0,loc)
		controls(key)
		print("FAHRZEUG ",key," ",glitches-before)
	check(limit<5.7 and samples>29500 and glitches==0,"Öffnungswinkel und Durchgang")
	print(samples," Augenpositionen · ",rays," Strahlen · ",glitches," nah · normal ",peaks," umkehren ",rough," Blatttempo ",limit)
	print("Umstieg ",passed," bestanden · ",failed," Fehler")
	g.queue_free()
	await process_frame
	await process_frame
	quit(1 if failed>0 else 0)
