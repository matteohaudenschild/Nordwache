extends SceneTree
# Originale Dachkarte, Regengeräusch und Fallrichtung auf dem Zielrenderer.
var g
var b
var k
var w
var checks=0
var failures=0
var pane=SubViewport.new()
var observer=Camera3D.new()
var drops=MultiMeshInstance3D.new()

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
	seed(86)
	g.start(true)
	g.set_physics_process(false)
	g.set_process(false)
	g.visible=false
	b=g.b
	k=g.k
	w=k.wetter
	w.regen=true
	k.set_time(.0)
	coverage()
	listen()
	setup()
	for rate in [30,60,144]:
		w.framed=false
		var away=Vector3(10.,1.4,21.)
		for i in rate:
			observer.position=away+Vector3.RIGHT*float(i)*12.5/rate
			observer.rotation.y=i*.464/rate
			w.motion(observer,1./rate)
		check(w.velocity.distance_to(Vector3.RIGHT*12.5)<.004,"Geschwindigkeit "+str(rate))
		check(w.angle.distance_to(Vector3.UP*.464)<.002,"Schwenk "+str(rate))
		observer.position=away
		w.motion(observer,1./rate)
		check(w.velocity.is_zero_approx() and w.angle.is_zero_approx(),"Kameraschnitt "+str(rate))
	observer.rotation=Vector3.ZERO
	observer.position=Vector3(-19.,1.45,22.09)
	await process_frame
	await optical()
	print("Regenschutz ",checks-failures," bestanden · ",failures," Fehler")
	pane.queue_free()
	await process_frame
	await process_frame
	quit(1 if failures>0 else 0)

func coverage():
	var map=w.roof
	var blocked=0
	var wet=0
	var puddles=preload("res://code/Fahrgrund.gd").film
	for index in map.size():
		if map[index]>0:
			blocked+=1
			if puddles[index]>0:wet+=1
	check(blocked>100000 and blocked<3500000 and wet==0,"Dachkarte und Wasser")
	print("Dächer ",blocked," / ",map.size()," · Überdeckung Pfützen ",wet)
	for rect in [Rect2(7.54,7.53,5.75,3.8),Rect2(5.62,-9.6,6.34,9.3),Rect2(2.42,.97,9.44,2.77),Rect2(4.09,11.67,2.86,1.19)]:
		var low=INF
		for i in 37:
			for j in 17:
				var p=rect.position+rect.size*Vector2(i/36.,j/16.)
				low=minf(low,w.cover(p))
		print("Dach ",rect," · Minimum ",low)
		check(low>2.65,"Innenraum oder Vordach "+str(rect))
	for p in [Vector2(7.64,4.52),Vector2(5.51,13.47),Vector2(-16.,20.4),Vector2(17.743,12.41),Vector2(-252.,-224.)]:
		check(w.cover(p)==.0,"Unter freiem Himmel "+str(p))

func listen():
	var fx=preload("res://code/Funk.gd").new()
	root.add_child(fx)
	fx.build()
	fx.quiet=false
	var samples=[]
	for p in [Vector2(5.5,15.),Vector2(5.5,12.55),Vector2(10.43,9.54),Vector2(9.,-4.)]:
		b.pos=p
		for i in 80:fx.update(g.s,b,1./60.,true,false)
		samples.append(fx.rain.volume_db)
	print("Regen dB ",samples)
	check(samples[0]>samples[1]+8. and samples[1]>samples[2]+3. and samples[0]>samples[3]+8.,"Dämpfung")
	fx.queue_free()

func setup():
	pane.size=Vector2i(640,384)
	pane.own_world_3d=true
	pane.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(pane)
	pane.add_child(observer)
	observer.current=true
	observer.environment=Environment.new()
	observer.environment.background_mode=Environment.BG_COLOR
	observer.environment.background_color=Color.BLACK
	observer.near=.04
	observer.far=19.
	observer.fov=65.
	drops.multimesh=w.showers.multimesh
	pane.add_child(drops)

func take(speed:float,phase:float)->PackedByteArray:
	w.streak.set_shader_parameter("fluss",phase)
	w.streak.set_shader_parameter("fahrt",Vector3.RIGHT*speed)
	w.streak.set_shader_parameter("drehung",Vector3.ZERO)
	await process_frame
	await RenderingServer.frame_post_draw
	var pic=pane.get_texture().get_image()
	pic.convert(Image.FORMAT_L8)
	return pic.get_data()

func support(pic:PackedByteArray)->Vector3:
	var gx=.0
	var gy=.0
	var xy=.0
	var power=.0
	for j in range(1,383):
		for i in range(1,639):
			var at=j*640+i
			var dx=int(pic[at+1])-int(pic[at-1])
			var dy=int(pic[at+640])-int(pic[at-640])
			gx+=dx*dx
			gy+=dy*dy
			xy+=dx*dy
			power+=pic[at]
	# Die Hauptachse bleibt auch bei unterpixelbreiten Tropfen stabil.
	return Vector3(rad_to_deg(.5*atan2(2.*xy,gx-gy)),sqrt((gx-gy)*(gx-gy)+4.*xy*xy)/maxf(1.,gx+gy),power)

func optical():
	w.regen=true
	k.set_detail(1)
	w.apply()
	var dry=Image.create(32,32,false,Image.FORMAT_R8)
	dry.fill(Color.WHITE)
	var dome=ImageTexture.create_from_image(dry)
	w.streak.set_shader_parameter("dach",dome)
	var empty=support(await take(.0,123.424))
	check(empty.z<2.,"Keine Tropfen unter der Überdachung")
	w.streak.set_shader_parameter("dach",w.roofs)
	for time in [2.4,45.11,207.313]:
		var still=support(await take(.0,time))
		var fast=support(await take(17.,time))
		var back=support(await take(-17.,time))
		print("Winkel · Kohärenz · Helligkeit ",time," · ",still," / ",fast," / ",back)
		check(still.z>550. and fast.z>355.,"Regen sichtbar")
		check(absf(still.x)<18. and still.y>.18,"Unbewegter Blick")
		check(fast.x>32. and back.x< -32. and fast.y>.031 and back.y>.031,"Seitenblick während der Fahrt")
	var a=await take(.0,.0)
	var z=await take(.0,256.)
	var mean=.0
	for i in a.size():mean+=absi(a[i]-z[i])
	mean/=a.size()
	print("Naht ",mean)
	check(mean<.383,"Kein Sprung nach 256 Sekunden")
