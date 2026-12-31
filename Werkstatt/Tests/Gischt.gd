extends SceneTree
# Reifenaufstand, Auswurfrichtung, Zeit und sichtbares Wasser im selben Versuch.
const ROAD=preload("res://code/Fahrgrund.gd")
const FOG=preload("res://code/Radspray.gd")
var g
var b
var sensor
var checks=0
var failures=0
var samples=0
var maxerror=.0
var deviation=.0

func _initialize():call_deferred("go")
func check(v:bool,msg:String):
	checks+=1
	if not v:
		failures+=1
		if failures<=9:print("FEHLER ",msg)

func go():
	g=load("res://code/Spiel.gd").new()
	g.test_only=true
	root.add_child(g)
	seed(278)
	g.start(true)
	g.set_physics_process(false)
	g.set_process(false)
	b=g.b
	b.test_commands=true
	b.commands=Vector2.ZERO
	b.walkers.clear()
	b.guest_pos=Vector2(490.,490.)
	b.street_cars.clear()
	b.cabin_quality=2
	b.k.wetter.regen=true
	sensor=b.traces.spray
	for key in ["dienst","0","1","2","3","4"]:
		for sign in [1.,-1.]:
			var lo=INF
			var hi=-INF
			for rate in [30,60,144]:
				var length=trial(key,sign,rate)
				lo=minf(lo,length)
				hi=maxf(hi,length)
			check(hi-lo<.005,key+" Strecke")
			deviation=maxf(deviation,hi-lo)
	nearby()
	print("%d Auswürfe · Ablösung %.3f mm · Taktdifferenz %.3f mm"%[samples,maxerror*1e3,deviation*1e3])
	g.visible=false
	await optical()
	print("Gischt ",checks-failures," bestanden · ",failures," Fehler")
	quit(1 if failures>0 else 0)

func trial(key:String,dir:float,rate:int)->float:
	var id="%s %.0f %d"%[key,dir,rate]
	b.select_car(key)
	b.cockpit=false
	b.car_pos=Vector2(-16.,20.92)
	b.car_angle=-PI*.5
	b.enter()
	b.motor.gear=-1 if dir<.0 else 2
	b.speed=-5.31 if dir<.0 else 17.49
	var path=Vector2.ZERO
	sensor.reset()
	var worst=.0
	var right=true
	var clocks=true
	var loc=true
	var axis=true
	for n in ceili(rate*.7):
		var dt=minf(1./rate,.7-n/float(rate))
		var start=b.car_pos
		var forward=b.forward(b.car_angle)
		var across=b.right(b.car_angle)
		var before=sensor.count
		b.step(dt)
		for side in 2:
			var arm:Vector2=b.motor.axle_pos[2*side+int(dir>.0)]
			var p=start+forward*arm.y+across*arm.x
			var q=b.car_pos+b.forward(b.car_angle)*arm.y+b.right(b.car_angle)*arm.x
			var stride=q-p
			path[side]+=stride.length()
			for i in range(before,sensor.count):
				var tf:Transform3D=sensor.multimesh.get_instance_transform(i)
				if int(tf.origin.z>b.car_pos.y)!=side:continue
				samples+=1
				var data:Color=sensor.multimesh.get_instance_custom_data(i)
				var born=tf.basis.y.x*FOG.TIMESCALE
				var u=1.-(sensor.clock-born)/dt
				if u<-.0002 or u>1.0002 or data.g<=.0 or data.g>1.:clocks=false
				var away=Vector2(tf.basis.x.x,tf.basis.x.z)
				var travel=Vector2(tf.basis.z.x,tf.basis.z.z)
				if travel.dot(stride.normalized())<.99999:axis=false
				if (.5-side)*away.dot(across)>-.498:right=false
				var point=p+stride*u
				var j=Vector2(tf.origin.x,tf.origin.z)-point
				var d=absf(j.dot(travel)+.108+.045*data.b)
				worst=maxf(worst,d)
				if absf(j.dot(away))>ROAD.width(key)*.42 or absf(ROAD.level(point)+.026-tf.origin.y)>.0005:loc=false
	maxerror=maxf(worst,maxerror)
	check(sensor.active and sensor.count>48 and sensor.visible,id+" aktiv")
	check(right and axis,id+" Seiten und Richtung")
	check(loc and worst<.0005,id+" Aufstand "+str(worst))
	check(clocks,id+" Alter")
	for i in 2:check(absf(path[i]-sensor.own[i]*FOG.CAR)<=FOG.CAR+.00001,id+" Stückzahl")
	return path.x

func nearby():
	var c=g.s.traffic.cars[0]
	sensor.reset()
	sensor.begin(b,.02)
	c.align(Vector2(-12.2,19.5),-PI*.5)
	c.last_yaw=c.yaw
	c.last_pos=c.pos-Vector2(.463,.0)
	c.speed=23.15
	c.stationary=false
	sensor.traffic(b,c,50.)
	check(sensor.others==4 and sensor.own==Vector2i.ZERO,"Verkehr")
	sensor.traffic(b,c,550.)
	check(sensor.others==4,"Entfernung")
	sensor.send(0,Vector2.ZERO,Vector2.ONE*.11,.23,.7,.5)
	sensor.send(1,Vector2.ZERO,Vector2.ONE*11.,.23,.7,12.)
	check(sensor.count==4,"Stillstand und Sprung")
	b.traces.length=24
	b.traces.elapsed=90.
	b.traces.previous=.0
	b.driving=false
	b.traces.step(b,.02)
	check(sensor.active and sensor.count==4,"Alte Spur gelöscht")
	sensor.begin(b,.31)
	check(sensor.visible,"Auslauf")
	sensor.begin(b,.32)
	sensor.begin(b,.01)
	check(not sensor.active and sensor.count==0,"Aufgelöst")
	for n in 360:
		sensor.begin(b,.015)
		sensor.traffic(b,c,7.)
	check(sensor.count==FOG.SLOTS and sensor.multimesh.visible_instance_count==FOG.SLOTS,"Puffer")
	b.k.wetter.regen=false
	sensor.begin(b,.01)
	check(not sensor.visible and sensor.count==0,"Wetterwechsel")
	b.k.wetter.regen=true
	b.cabin_quality=0
	sensor.begin(b,.02)
	sensor.traffic(b,c,11.)
	check(not sensor.visible,"Kleine Stufe")

var plane=SubViewport.new()
var lens=Camera3D.new()
func optical():
	plane.size=Vector2i(486,244)
	plane.own_world_3d=true
	plane.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(plane)
	plane.add_child(lens)
	lens.current=true
	lens.environment=Environment.new()
	lens.environment.background_mode=Environment.BG_COLOR
	lens.environment.background_color=Color.BLACK
	lens.near=.04
	lens.far=31.
	lens.fov=31.
	lens.look_at_from_position(Vector3(.0,.32,21.94),Vector3(.0,.186,20.01))
	sensor=FOG.new()
	sensor.build(plane)
	await process_frame
	var ref=await mark(.0)
	var total=0.
	var rising=0
	for z in ref:
		total+=z
		if z>9:rising+=1
	check(rising>162 and total>5000.,"Sichtbare Strahlen")
	var worst=.0
	for delay in [17.71,371.13,3619.3]:
		var later=await mark(delay)
		var delta=.0
		for i in ref.size():delta+=abs(int(ref[i])-int(later[i]))
		var gap=delta/maxf(1.,total)
		print("Bild ",delay," · Abweichung ",gap)
		check(gap<.042,"Zeitstabilität "+str(delay))
		worst=maxf(worst,gap)
	sensor.ink.set_shader_parameter("zeit",sensor.clock+.605)
	var rest=await pixels()
	var fading=0
	for z in rest:fading+=z
	check(fading<total*.001,"Kein Restlicht")
	print("Lichtpunkte ",rising," · Summe ",int(total)," · Relative Abweichung ",worst)
	plane.queue_free()
	await process_frame
	await process_frame

func mark(offset:float)->PackedByteArray:
	sensor.reset()
	sensor.clock=offset
	var mock={"k":{"wetter":{"regen":true},"night":.0},"cabin_quality":2}
	for i in 24:
		sensor.begin(mock,.01)
		var anchor=Vector2(-3.87+i*.181,20.01)
		sensor.send(1,anchor,anchor+Vector2(.181,.0),.212,.97,18.1)
	sensor.render(.684)
	return await pixels()

func pixels()->PackedByteArray:
	await process_frame
	await RenderingServer.frame_post_draw
	var pic=plane.get_texture().get_image()
	pic.convert(Image.FORMAT_L8)
	return pic.get_data()
