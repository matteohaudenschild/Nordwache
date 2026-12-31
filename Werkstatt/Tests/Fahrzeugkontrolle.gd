extends SceneTree
var g
var b
var failures:=0
var checks:=0
func _initialize():call_deferred("go")
func expect(ok:bool,msg:String):
	checks+=1
	if not ok:
		failures+=1
		print("FEHLER ",msg)
func press(idx):
	var e=InputEventJoypadButton.new()
	e.device=14
	e.button_index=idx
	e.pressed=true
	g._input(e)
func release_button(idx):
	var e=InputEventJoypadButton.new()
	e.device=14
	e.button_index=idx
	e.pressed=false
	g._input(e)
func axis(idx,x):
	var e=InputEventJoypadMotion.new()
	e.device=14
	e.axis=idx
	e.axis_value=x
	g._input(e)
func steps(n):
	for i in n:g._physics_process(1./60.)
func click(id:String):
	for button in g.ui.buttons:
		if button[0]!=id:continue
		var point=button[1].get_center()*g.ui.ratio+g.ui.shift
		var m=InputEventMouseMotion.new()
		m.position=point
		m.screen_relative=point
		g._input(m)
		expect(g.ui.hovered==id,"Zeiger "+id)
		var left=InputEventMouseButton.new()
		left.position=point
		left.button_index=MOUSE_BUTTON_LEFT
		left.pressed=true
		g._input(left)
		return
	expect(false,"Kein Knopf "+id)
func select_tab(id:String,pad:bool):
	for j in g.ui.buttons.size()+1:
		if g.ui.focus>=0 and g.ui.buttons[g.ui.focus][0]==id:
			if pad:
				press(JOY_BUTTON_A)
				release_button(JOY_BUTTON_A)
			else:g.key_press(KEY_ENTER)
			return
		if pad:press(JOY_BUTTON_DPAD_RIGHT)
		else:g.key_press(KEY_RIGHT)
	expect(false,"Nicht anwählbar "+id)
func draw():
	for n in 3:await process_frame
	await RenderingServer.frame_post_draw
# Die echte Fahrzeugtafel mit Maus, Tastatur und Gamepad bedienen und
# das Farbbild aus dem zugehörigen 3D-Viewport prüfen.
var pixels:=0
var images:=0

func go():
	g=load("res://code/Spiel.gd").new()
	g.test_only=true
	root.add_child(g)
	seed(78)
	b=g.b
	g.set_process(false)
	g.set_physics_process(false)
	var s=g.s
	var f=s.inspection
	var writes=[0]
	s.checkpoint.connect(func():writes[0]+=1)
	b.test_commands=true
	b.commands=Vector2.ZERO
	g.start()
	b.enter()
	await draw()
	g.key_press(KEY_F3)
	await draw()
	expect(g.display_mode=="wagen" and g.return_to=="spiel","F3")
	await check_picture("dienst")
	var start=s.book.size()
	click("check_vehicle")
	await draw()
	expect(s.book.size()==start+1 and s.book.back()[1].ends_with("ohne Befund"),"Bericht")
	g.command("check_vehicle")
	await draw()
	expect(s.book.size()==start+1,"keine Dublette")
	click("show_report")
	await draw()
	expect(g.display_mode=="buch" and not g.ui.fleet.screen,"Wachbuch")
	select_tab("vehicle",true)
	await draw()
	expect(g.display_mode=="wagen","Gamepad")
	g.key_press(KEY_F3)
	expect(g.display_mode=="spiel","F3 schließen")
	var c=s.traffic.active
	var p=c.tyres
	p.pinch(1,13.)
	p.tick(4.)
	c.finish.impact(c.finish.front,Vector2(.0,1.),13.,1.4)
	b.motor.settle_at(b)
	b.motor.lock=.188
	b.lights=true
	b.update_visuals()
	b.speed=.081
	g.key_press(KEY_F3)
	await draw()
	expect(f.block(b)!="" and f.needs(c) and f.defects(c)==1,"mit Schaden in Bewegung")
	g.command("repair")
	g.command("do_repair")
	expect(not g.ui.fleet.confirm and p.alarm and f.minutes==0,"keine Reparatur während der Fahrt")
	g.key_press(KEY_F3)
	b.speed=.0
	var old=c.finish.condition
	var plate=c.finish.registration
	var wheels=b.motor.spin.duplicate()
	g.key_press(KEY_ESCAPE)
	g.key_press(KEY_F3)
	await draw()
	expect(g.display_mode=="wagen" and g.return_to=="pause","aus Pause")
	var before=writes[0]
	click("repair")
	await draw()
	expect(g.ui.fleet.confirm and f.duration(c)==50,"Dauer")
	press(JOY_BUTTON_B)
	await draw()
	expect(g.display_mode=="wagen" and not g.ui.fleet.confirm and c.finish.condition==old,"Abbruch")
	select_tab("repair",false)
	await draw()
	select_tab("do_repair",true)
	await draw()
	expect(writes[0]-before==1,"Reservespielstand beibehalten")
	expect(not p.active and c.finish.condition==Vector4.ONE and not c.finish.damaged,"Tausch und Licht")
	expect(is_equal_approx(b.motor.lock,.188) and b.lights and c.finish.registration==plate and b.motor.spin==wheels,"Stellung und Kennung beibehalten")
	expect(not f.needs(c) and f.minutes==50 and s.clock_text()=="07:50","Uhr "+s.clock_text())
	expect(s.book.size()==start+3 and "Reifen HL" in s.book[-2][1] and "Reparatur" in s.book[-1][1],"Wachbuch")
	var saved=s.snapshot().duplicate(true)
	g.command("do_repair")
	expect(s.book.size()==start+3 and f.minutes==50,"Auftrag nur einmal")
	g.key_press(KEY_ESCAPE)
	expect(g.display_mode=="pause","Zurück zur Pause")
	g.key_press(KEY_ESCAPE)
	expect(s.resume(saved) and s.clock_text()=="07:50" and not f.needs(s.traffic.active),"Schicht fortsetzen")
	g.start(true)
	b.pos=Vector2(45.,58.)
	g.key_press(KEY_F3)
	await draw()
	expect(f.block(b)!="" and not f.write(s),"außer Reichweite")
	g.key_press(KEY_ESCAPE)
	b.pos=b.car_pos+Vector2(.0,1.635)
	b.motor.tyres.pinch(2,13.)
	b.motor.tyres.tick(4.)
	g.key_press(KEY_F3)
	await draw()
	click("repair")
	await draw()
	click("do_repair")
	await draw()
	expect(not b.driving and not f.needs(s.traffic.active) and f.minutes==15,"Hilfe am Straßenrand")
	g.key_press(KEY_ESCAPE)
	var sizes=[Vector2i(1280,720),Vector2i(1024,768),Vector2i(1680,720)]
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_VIEWPORT
	root.content_scale_aspect=Window.CONTENT_SCALE_ASPECT_KEEP
	for i in 5:
		g.start(true)
		root.content_scale_size=sizes[i%3]
		g.day=i%2
		g.k.wetter.regen=i>=2
		g.k.set_time(g.day)
		var other=s.traffic.cars.filter(func(m):return m.key==str(i))[0]
		other.speed=.0
		other.stationary=true
		expect(s.traffic.switch_to(other),"Kfz "+str(i))
		b.enter()
		g.key_press(KEY_F3)
		await draw()
		await check_picture(str(i))
		click("back_vehicle")
		expect(g.display_mode=="spiel","Zurück aus der Fahrzeugkontrolle")
	print(images," Wagenbilder · ",pixels," Pixelproben")
	print("Fahrzeugkontrolle ",checks-failures," bestanden · ",failures," Fehler")
	g.queue_free()
	await process_frame
	await process_frame
	quit(1 if failures>0 else 0)

func check_picture(key:String):
	var view=g.ui.fleet
	var tags=[]
	for a in g.ui.buttons:
		expect(a[0] not in tags and Rect2(168,55,1104,700).encloses(a[1]),key+" Zielfläche "+a[0])
		tags.append(a[0])
		for other in g.ui.buttons:
			if a!=other:expect(not a[1].intersects(other[1]),key+" Trennung "+a[0]+other[0])
	expect(view.body.mesh==b.body.mesh and b.car_key==key,key+" echtes Modell")
	expect(view.body.get_surface_override_material(0)!=b.traffic.active.finish.body,key+" gesonderte Ausleuchtung")
	var pic=view.screen.get_texture().get_image()
	var body=0
	var space=0
	var lo=1.
	var hi=.0
	for y in range(0,pic.get_height(),4):
		for x in range(0,pic.get_width(),4):
			pixels+=1
			var sample=pic.get_pixel(x,y)
			if sample.a>.9:
				body+=1
				lo=minf(lo,sample.g)
				hi=maxf(hi,sample.g)
			if sample.a<.05:space+=1
	images+=1
	expect(body>13800 and space>16300 and hi-lo>.24,key+" Fahrzeug im Bild "+str([body,space,lo,hi]))
	await draw()
	expect(view.screen.get_texture().get_image().get_data()==pic.get_data(),key+" stehende Ansicht")
