extends SceneTree
# Jede Optik direkt aus dem Spielbild lesen. Der Shader bekommt den
# Ausfall für jede Fahrzeugseite getrennt als Farbe der Lichtgeometrie.
var g
var b
var k
var fail:=0
var passed:=0
var frames:=0
var worst:=.0
const LIGHT=preload("res://code/Fahrlicht.gd")
func _initialize():call_deferred("go")
func check(v:bool,msg:String):
	if v:passed+=1
	else:
		print("FEHLER ",msg)
		fail+=1

func go():
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_VIEWPORT
	root.content_scale_size=Vector2i(1056,594)
	root.content_scale_aspect=Window.CONTENT_SCALE_ASPECT_KEEP
	g=load("res://code/Spiel.gd").new()
	g.test_only=true
	root.add_child(g)
	seed(90)
	b=g.b
	k=g.k
	var s=g.s
	b.test_commands=true
	b.commands=Vector2.ZERO
	g.set_process(false)
	g.set_physics_process(false)
	for j in 3:await process_frame
	var max_lines=.0
	var min_contrast=1.
	for x in 12:
		var step=(x*5)%12
		var pair=step%4
		var motion=step>=6
		g.quality=int(step/4.)
		k.wetter.regen=pair>=2
		g.day=pair%2
		g.apply_quality()
		g.start()
		b.pos=Vector2(14.638,14.14)
		b.yaw=-1.118
		b.pitch=-.223
		s.guest_at=s.HIDE
		s.change(5,"clear")
		for i in (125 if motion else 2):g._physics_process(1./60.)
		b.update_view(.0)
		g.key_press(KEY_E)
		var pair_shots=g.monitors.loading_views
		check(g.display_mode=="cargo" and pair_shots.size()==2,"Warenannahme")
		g.ui.update(.1)
		for j in 2:
			await process_frame
			await RenderingServer.frame_post_draw
		var vehicle=pair_shots[0].get_texture().get_image()
		var plate=pair_shots[1].get_texture().get_image()
		check(vehicle.get_size()==Vector2i(992,406) and plate.get_size()==Vector2i(684,162),"Auflösung")
		# Nach der Aufnahme muss das Bild unabhängig von der Szene bleiben.
		# Der Wert UPDATE_ONCE kann am Frontend auch nach dem Zeichnen
		# stehen bleiben, deshalb die echten Pixel beider Kameras prüfen.
		s.traffic.delivery.model.visible=false
		await process_frame
		await RenderingServer.frame_post_draw
		check(vehicle.get_data()==pair_shots[0].get_texture().get_image().get_data() and plate.get_data()==pair_shots[1].get_texture().get_image().get_data(),"Standbilder sind eingefroren")
		s.traffic.delivery.model.visible=true
		# Auf den Aufnahmen müssen alle fünf Zeichen und die Siegel
		# aus demselben 3D-Modell lesbar sein. In jedem Buchstaben und
		# neben dem Schriftzug einen echten Bildausschnitt abtasten.
		var paper=gray(plate,550,72)
		var darkest=.0
		for point in [Vector2i(170,64),Vector2i(286,88),Vector2i(356,99),Vector2i(462,101),Vector2i(527,94)]:
			darkest=maxf(darkest,gray(plate,point.x,point.y))
		min_contrast=minf(min_contrast,paper-darkest)
		check(paper-darkest>.184,"Prägung im Kamerabild "+str(step)+" Kontrast "+str(paper-darkest))
		var eu=plate.get_pixel(121,71)
		check(eu.b>eu.r+.051 and gray(plate,243,79)<paper-.071,"Band und Siegel "+str(step))
		var detail=.0
		var avg=.0
		for px in range(539,680):
			for py in range(91,184):
				var mid=vehicle.get_pixel(px,py).get_luminance()
				var dx=mid-vehicle.get_pixel(px+1,py).get_luminance()
				var dy=mid-vehicle.get_pixel(px,py+1).get_luminance()
				avg+=mid
				detail+=absf(dx)+absf(dy)
		var edges=detail/(141*93)
		max_lines=maxf(max_lines,edges)
		check(avg/(141*93)>.13 and avg/(141*93)<.975,"Transporter "+str(step))
		check(edges<(.031 if pair>=2 else .006),"Kanten auf Blech "+str(step)+" "+str(edges))
		frames+=2
	print("Kontrast ",min_contrast," · Lack ",max_lines)
	print("Lieferbild ",passed," bestanden · ",fail," Fehler · ",frames," Aufnahmen")
	g.queue_free()
	await process_frame
	await process_frame
	quit(1 if fail>0 else 0)

func gray(pic:Image,x:int,y:int)->float:
	var sum=.0
	for i in range(-2,3):
		for j in range(-2,3):
			sum+=pic.get_pixel(x+i,y+j).get_luminance()
	return sum/25.
