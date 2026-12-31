extends SceneTree
# Die reale Fahrsicht samt Lenksäule und Händen. Die Messfenster werden aus
# der geneigten Instrumententafel in den tatsächlichen Bildspeicher projiziert.
var g
var b
var k
var frames:=0
var checks:=0
var failed:=0
var sample_count:=0
var low:=Vector3i(100000,100000,100000)
var high:=Vector2i.ZERO

func _initialize():call_deferred("go")
func check(ok:bool,what:String):
	checks+=1
	if ok:return
	failed+=1
	if failed<15:print("FEHLER ",what)

func point(u:float,v:float,pic:Image)->Vector2i:
	var h=(.5-v)*.1275
	var at=b.seats.to_global(Vector3(-.377+(u-.5)*.34,.845+h,-.403-.077*h))
	var camera:Camera3D=b.camera
	var p=camera.unproject_position(at)*Vector2(pic.get_size())/camera.get_viewport().get_visible_rect().size
	return Vector2i(p.round())

func count(pic:Image,from:Vector2,to:Vector2,index:int)->int:
	var cnt=0
	var a=point(from.x,from.y,pic)
	var z=point(to.x,to.y,pic)
	var size=pic.get_size()
	if a.x<0 or a.y<0 or z.x>size.x or z.y>size.y:return -1
	for y in range(a.y,z.y):
		for x in range(a.x,z.x):
			var c=pic.get_pixel(x,y)
			sample_count+=1
			match index:
				0:cnt+=int(c.g>.39 and c.g-c.r>.136 and c.g-c.b>.103)
				1:cnt+=int(c.r>.38 and c.r-c.b>.219 and c.g-c.b>.127)
				2:cnt+=int(minf(c.r,minf(c.g,c.b))>.526)
				3:cnt+=int(maxf(c.r,maxf(c.g,c.b))>.55)
	return cnt

func go():
	g=load("res://code/Spiel.gd").new()
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_VIEWPORT
	root.content_scale_size=Vector2i(1280,720)
	root.content_scale_aspect=Window.CONTENT_SCALE_ASPECT_KEEP
	g.test_only=true
	root.add_child(g)
	g.set_process(false)
	g.set_physics_process(false)
	b=g.b
	k=g.k
	for j in 3:await process_frame
	for phase in 2:
		var close=phase==1
		g.quality=2 if close else 1
		k.wetter.regen=close
		g.day=phase
		g.apply_quality()
		g.start(true)
		g.raster.set_detail(g.quality,1.)
		g.ui.visible=false
		for i in 6:
			b.select_car("dienst" if i==0 else str(i-1))
			b.car_pos=Vector2(-19.,21.)
			b.car_angle=-PI*.5
			b.enter()
			b.cockpit=true
			for j in 8:
				var gear=j-1
				var lit=bool(j&1)
				var active=bool(j&2)
				var speed=[-8.,0.,1.,11.,27.,54.,93.,123.][j]
				b.speed=speed/3.6
				b.lights=lit
				b.motor.gear=gear if gear!=0 else 1
				b.handbrake=gear==0
				b.motor.rpm=925.+350.*j
				b.motor.drive_unit.lamp=active
				b.update_visuals()
				b.update_view(.0)
				if close:
					b.camera.look_at(.5*(b.needles[0].global_position+b.needles[1].global_position))
					b.camera.fov=17.
				var a=k.materials.instrumente
				var label="%s · Stufe %d · Nähe %s "%[b.car_key,gear,str(close)]
				check(a.get_shader_parameter("modell")==i and int(a.get_shader_parameter("stufe"))==gear and a.get_shader_parameter("tempo")==absf(speed),label+"Messwerte")
				check(absf(b.needles[0].rotation.z-2.095+.00052375*b.motor.rpm)<.00001 and absf(b.needles[1].rotation.z-2.095+.02095*absf(speed))<.00001,label+"Winkel")
				for delay in (5 if j==0 else 2):
					await process_frame
					await RenderingServer.frame_post_draw
				var pic=root.get_texture().get_image()
				frames+=1
				var lamp=count(pic,Vector2(.395,.567),Vector2(.459,.738),0)
				var asr=count(pic,Vector2(.541,.567),Vector2(.605,.738),1)
				var digit=count(pic,Vector2(.398,.349),Vector2(.602,.575),2)
				var stage=count(pic,Vector2(.455,.188),Vector2(.545,.321),3)
				var limits=Vector4i(810,865,937,160) if close else Vector4i(41,42,38,10)
				check(lamp>=limits.x if lit else lamp==0,label+"Abblendlicht %d"%lamp)
				check(asr>=limits.y if active else asr==0,label+"Traktion %d"%asr)
				check(digit>=limits.z and stage>=limits.w,label+"Tempo %d · Anzeige %d/%d"%[speed,digit,stage])
				if lit:low.x=mini(low.x,lamp)
				else:high.x=maxi(high.x,lamp)
				if active:low.y=mini(low.y,asr)
				else:high.y=maxi(high.y,asr)
				low.z=mini(low.z,digit)
		print("Nähe ",close," an ",low," aus ",high)
		low=Vector3i(100000,100000,100000)
	print(frames," Bilder · ",sample_count," Farbmessungen")
	print("Instrumente ",checks-failed," bestanden · ",failed," Fehler")
	g.queue_free()
	await process_frame
	await process_frame
	quit(1 if failed>0 else 0)
