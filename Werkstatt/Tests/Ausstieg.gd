extends SceneTree
# Je fünf Figuren und Modelle auf beiden Seiten. Die Skelettpositionen
# werden im Raum der Karosserie und der drehenden Tür ausgewertet.
# Die Prüfradien beziehen sich auf die Gelenke und den Kopf.
var g
var b
var t
var c
var walls=[]
var passed=0
var failed=0
var rays=0
var room:=INF
var boots:=0
func _initialize():call_deferred("go")
func check(v:bool,msg:String):
	if v:passed+=1
	else:
		failed+=1
		if failed<30:print("FEHLER ",msg)

func shell_shape():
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
				if f.z>1.25 or f.y<.137:continue
				var liner=u.x==26. and a[Mesh.ARRAY_COLOR][ids[i]].to_rgba32()>>8 in [0x222832,0x282e37]
				if k==0 and (absf(f.x)<.526 and f.y<1.064 or u.x==31. or u.x==26.) and not liner:continue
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

var near=INF
var head_speed=.0
var speed=[.0,.0,.0,.0,.0,.0,.0,.0,.0,.0,.0,.0,.0,.0,.0,.0,.0]
var where={}
var worst=.0
var feet_min=INF
var door_touched=0
var cpos:=Vector2(-16.13,22.74)
func skel(anim,dt:float,ages):
	var origin=b.body.global_transform.affine_inverse()*anim.rig.global_transform
	var info=[anim.index,anim.side,anim.rig.id]
	var angle=anim.gate.angle
	var pivot=Vector3(anim.bar.x*anim.side,.0,anim.bar.y)
	for p in [[4,.132,.075],[3,.112,.0],[2,.119,.0],[5,.072,.0],[11,.072,.0],[6,.05,.0],[12,.05,.0],[8,.069,.0],[14,.069,.0],[9,.075,.0],[15,.075,.0],[10,.054,.0],[16,.054,.0],[7,.038,.0],[13,.038,.0]]:
		var loc=origin*anim.rig.get_bone_global_pose(p[0]).origin
		var desc=str(info)+str(p[0])
		var v0=ages.get(desc,loc)
		var v1=loc.distance_to(v0)/dt
		if v1>speed[p[0]]:
			speed[p[0]]=v1
			where[p[0]]=[desc,snappedf(anim.phase,.001),snappedf(v1,.01)]
		ages[desc]=loc
		if p[0]==4:
			var former=ages.get(anim,loc)
			var velocity=former.distance_to(loc)/dt
			if velocity>head_speed:head_speed=velocity
			ages[anim]=loc
		loc.y+=p[2]
		for k in 2:
			var v=loc if k==0 else pivot+(loc-pivot).rotated(Vector3.UP,-anim.side*angle)
			var touch=ray_eye(k,v,p[1])
			if touch==Vector3.ZERO:continue
			if k==0 and absf(loc.x)<.447 and loc.y<1.09:continue
			var key=str(info)+str([k,p[0]])
			var depth=p[1]-touch.distance_to(v)
			if not data.has(key):data[key]=[depth,loc,anim.phase,1,p[0]]
			else:
				if data[key][0]<depth:
					data[key][0]=depth
					data[key][1]=loc
					data[key][2]=anim.phase
				data[key][3]+=1
		if p[0] in [10,16]:
			var shoe=anim.rig.GAIT.profiles[anim.rig.id]
			var tf=anim.rig.global_transform*anim.rig.get_bone_global_pose(p[0])
			var to_car=b.body.global_transform.affine_inverse()
			for v in shoe[4 if p[0]==16 else 3]:
				var world=tf*v
				var ground=b.ROAD.level(b.plane(world))
				if anim.index==4:
					var foot:Vector3=to_car*world
					var space=maxf(.512-absf(foot.x),maxf(1.175+foot.z,foot.y-.771))
					room=minf(room,space)
					boots+=1
				feet_min=minf(feet_min,world.y-ground)
var data={}
func series():
	b.test_commands=true
	b.commands=Vector2.ZERO
	b.cockpit=true
	b.shake=2
	for id in 5:
		g.start(true)
		c=t.cars.filter(func(m):return m.key==str(id))[0]
		c.stationary=true
		c.speed=.0
		b.pos=c.pos
		t.switch_to(c)
		b.car_angle=.0
		b.car_pos=cpos
		c.align(cpos,.0)
		b.motor.settle_at(b)
		b.update_visuals()
		shell_shape()
		for side in [-1.,1.]:
			var d=preload("res://code/Tuerraum.gd").new()
			var anim=preload("res://code/Ausstieg.gd")
			d.base(b,c,side)
			var n=0
			for i in [1,2,3,4,5]:
				var person=preload("res://code/Insasse.gd").new()
				b.body.add_child(person)
				person.create(g.k,i,false,side>.0,i)
				person.place(c.key)
				person.pose(.0)
				var a=preload("res://code/Figur.gd").new()
				t.add_child(a)
				a.style=i
				a.build(g.k,i,b.car_pos+Vector2(side*(c.width+.406),anim.PASS[id]+.205),side*PI*.5)
				a.lod(b.car_pos)
				var j=anim.new()
				j.start(a,person,d,d.LIMIT[id])
				var ages={}
				var dt=1./104.
				for step in 105:
					var f=float(step)/104.
					d.pose(j.limit*smoothstep(.138,.421,f))
					j.draw(b.body.global_transform,f,d.angle)
					skel(j,dt*(1.552 if id==4 else 1.452),ages)
				j.settle()
				a.queue_free()
				person.queue_free()
				n+=1
			check(n==5,"Belegung "+str([id,side]))

func probe(id:int,side:float,rate:int,go:bool,stop:=.0):
	g.start(true)
	b.commands=Vector2.ZERO
	b.test_commands=true
	b.cockpit=true
	b.shake=2
	var dt=1./rate
	g._physics_process(dt)
	c=t.cars.filter(func(m):return m.key==str(id) and m.guest_id>0)[0]
	c.align(cpos,-PI*.5)
	c.speed=.0
	c.yielding=20.
	c.interrupted=true
	c.model.visible=true
	t.detail_for(c,3.,.114)
	c.track.present(c,1.)
	b.pos=c.pos+b.right(c.yaw)*side*(1.298 if go else 2.162)-b.forward(c.yaw)*(-.107 if c.key=="4" else .795)
	var to=b.pos-(c.pos+b.right(c.yaw)*side*.83+b.forward(c.yaw)*(.821 if c.key=="4" else .232))
	b.yaw=atan2(to.x,to.y)
	b.pitch=-.421
	t.refresh(b.pos,true)
	g._physics_process(dt)
	g._physics_process(dt)
	var before=c.pos
	var old=[c.driver.suit.global_transform*c.driver.suit.get_bone_global_pose(4).origin,c.passenger.suit.global_transform*c.passenger.suit.get_bone_global_pose(4).origin]
	g.key_press(KEY_E)
	var h=t.handover
	var tag=str([id,side,rate,go,stop])
	check(b.driving and b.boarding.active and h.seats.size()==2,tag+" Wechsel "+str([h.seats.size(),h.leaves]))
	if h.seats.size()!=2:return

	var speeds=Vector3.ZERO
	var joint=.0
	var mindist=INF
	var angular=.0
	var last=c.finish.swing
	var former=b.camera.transform
	var time=.0
	var move=0.
	if go and stop==.0:b.commands=Vector2(.0,1.)
	var past=false
	var aborted=false
	var diff=.0
	var slide=.0
	var door_gap=.0
	var shot=0
	var count=0
	var touches=door_touched
	for k in range(ceili(rate*(4.166 if stop>.0 else 3.34))):
		if not aborted and stop>.0 and time>=stop:
			aborted=true
			var view=b.camera.global_transform
			g.key_press(KEY_E)
			diff=b.camera.global_position.distance_to(view.origin)
			slide=b.camera.basis.get_rotation_quaternion().angle_to(view.basis.get_rotation_quaternion())
			check(not b.driving,tag+" verlassen")
		var cam=b.camera.global_position
		var lapse=b.boarding.blink>.625
		if not past and not lapse:
			angular=maxf(angular,former.basis.get_rotation_quaternion().angle_to(b.camera.basis.get_rotation_quaternion())/dt)
			speeds.x=maxf(speeds.x,former.origin.distance_to(cam)/dt)
		past=lapse
		former=b.camera.transform
		speeds.y=maxf(speeds.y,c.finish.swing.distance_to(last)/dt)
		last=c.finish.swing
		if h.waiting():move=maxf(move,before.distance_to(b.car_pos))
		for a in t.dismounted:
			var sk=a.outfit
			var head=sk.global_transform*sk.get_bone_global_pose(4).origin
			near=minf(near,head.distance_to(cam))
			mindist=minf(mindist,head.distance_to(cam))
			var v=b.plane(sk.global_transform*sk.get_bone_global_pose(0).origin)
			if k==0:joint=maxf(joint,head.distance_to(old[t.dismounted.find(a)]))
			if not a.emerging and h.car:
				for x in h.seats:
					if x.gate.near(v,.257):
						door_touched+=1
			if a.emerging:
				count+=1
				var hit=a.impact(head+Vector3.UP*.243,head-Vector3.UP*.243,.0)
				if hit!=null:shot+=1
		if not b.driving and h.car:
			for a in h.seats:
				if a.gate.near(b.pos,.262):door_gap+=1
		g._physics_process(dt)
		time+=dt
	check(aborted==(stop>.0) and b.driving!=aborted and not h.car and not b.boarding.active and c.finish.swing.is_zero_approx(),tag+" Ende")
	check(speeds.x<8. and speeds.y<9. and angular<8. and diff<.003 and slide<.003,tag+" stetig "+str([speeds,angular,diff,slide]))
	check(door_gap==.0 and touches==door_touched and mindist>.423,tag+" Platz "+str([door_gap,door_touched-touches,mindist]))
	check(joint<.004 and move<.002 and shot==count and count>=rate*2,tag+" Sitz und Kontur "+str([joint,move,shot,count]))
	check(t.dismounted.size()==2 and t.dismounted.all(func(a):return not a.emerging and a.outfit.transform==Transform3D.IDENTITY),tag+" Gang")
	check(b.speed>1. if go and stop==.0 else absf(b.speed)<.032,tag+" Gas "+str(b.speed))
	worst=maxf(worst,speeds.x)

func go():
	g=load("res://code/Spiel.gd").new()
	g.test_only=true
	root.add_child(g)
	seed(90)
	b=g.b
	t=g.s.traffic
	g.set_physics_process(false)
	g.set_process(false)
	series()
	for name in data:
		var r=data[name]
		print("Kontakt ",name," mm ",snappedf(r[0]*1000.,.1)," Pos ",r[1]," t ",snappedf(r[2],.01)," f ",r[3])
	check(data.is_empty() and rays>=1102500,"Kopf und Gliedmaßen im Türausschnitt")
	print(boots," Schuhpunkte über dem Radkasten, geringster Abstand ",snappedf(room*1000.,.001)," mm")
	check(boots>5000 and room>=.0,"Radkasten beim Aufstehen")
	check(feet_min>-.003 and head_speed<3.33,"Sohlen und Bewegung")
	for j in speed.size():
		if j>1:check(speed[j]<6.6,"Gelenk "+str(where.get(j,j)))
	for id in 5:
		for side in [-1.,1.]:probe(id,side,60,side>.0)
	for rate in [30,144]:
		probe(4,1.,rate,true)
		probe(2,-1.,rate,false)
	for id in [0,2,4]:
		for t0 in [.145,.88,1.976,2.38]:probe(id,-1. if t0<1.6 else 1.,60,t0<.5,t0)
	print("%d Strahlen · Kopf %.3f m/s · Füße %.3f mm · Kamera %.3f m Abstand · höchstens %.3f m/s"%[rays,head_speed,feet_min*1.e3,near,worst])
	print("Ausstieg ",passed," bestanden · ",failed," Fehler")
	g.queue_free()
	await process_frame
	await process_frame
	quit(1 if failed>0 else 0)
