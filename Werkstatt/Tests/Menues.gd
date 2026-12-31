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
		else:g.key_press(KEY_TAB)
	expect(false,"Nicht anwählbar "+id)
func draw():
	for n in 3:await process_frame
	await RenderingServer.frame_post_draw
func go():
	g=load("res://code/Spiel.gd").new()
	g.test_only=true
	g.test_start=true
	root.add_child(g)
	while not g.live:await process_frame
	seed(42)
	b=g.b
	await draw()
	expect(not g.s.active and g.display_mode=="menu","Nach dem Laden im Hauptmenü")
	expect(not b.driving and b.car_pos==b.STELLPLATZ and b.cockpit and not b.torch_on,"Übergabe des Dienstwagens")
	expect(not g.s.traffic.visible and not g.s.traffic.enabled and not b.driver.visible,"Kein Verkehr der Ladeansicht")
	expect(not g.k.wetter.regen and g.k.night==0. and not g.k.wetter.showers.visible,"Wetter der Ladeansicht zurückgesetzt")
	click("settings")
	await draw()
	expect(g.display_mode=="optionen" and not g.advanced_settings,"Seite eins")
	expect(g.performance.selected==0 and g.raster.factor==1.,"Auflösung automatisch")
	click("scale+")
	expect(g.performance.selected==1 and g.raster.factor==1.,"Feste volle Größe")
	await draw()
	select_tab("scale+",true)
	await draw()
	expect(g.performance.selected==2 and absf(g.raster.factor-.90)<.00001,"90 Prozent per Controller")
	click("scale-")
	await draw()
	click("scale-")
	await draw()
	expect(g.performance.selected==0 and g.raster.factor==1.,"Zurück zur Automatik")
	click("sens-")
	expect(b.sens<.99,"Mausgeschwindigkeit")
	select_tab("advanced",false)
	await draw()
	expect(g.advanced_settings,"Seite zwei")
	click("auto-")
	expect(not g.performance.enabled and g.performance.current==g.quality,"Automatik aus")
	click("auto+")
	expect(g.performance.enabled,"Automatik an")
	click("view+")
	click("motion-")
	expect(b.fov_offset==2 and b.shake==1,"Kamera")
	select_tab("limit-",true)
	expect(g.LIMITS[g.fps_slot]==50,"Bildrate ändern")
	select_tab("fps+",true)
	select_tab("vsync+",true)
	expect(g.show_fps and g.vsync,"Bildrate anzeigen")
	click("steering+")
	expect(g.b.pad.rumble==1,"Vibration dezent")
	click("rumble-")
	expect(g.b.pad.rumble==0,"Vibration aus")
	click("rumble-")
	expect(g.b.pad.rumble==2,"Vibration normal")
	click("rumble+")
	click("rumble+")
	expect(g.b.pad.rumble==1,"Vibration wieder dezent")
	expect(b.steer_speed==105,"Lenkung ändern")
	click("invert+")
	var p=b.pitch
	b.look(Vector2(.0,22.))
	expect(b.pitch>p,"Vertikale Richtung")
	select_tab("advanced",true)
	await draw()
	expect(not g.advanced_settings,"Zurück mit dem Controller")
	click("close")
	expect(g.display_mode=="menu","Bestätigen")
	g.start(true)
	g.key_press(KEY_ESCAPE)
	await draw()
	select_tab("settings",false)
	await draw()
	select_tab("advanced",false)
	await draw()
	press(JOY_BUTTON_B)
	expect(g.display_mode=="pause","Zum Pausenmenü")
	g.key_press(KEY_ESCAPE)
	b.enter()
	g.key_press(KEY_C)
	await draw()
	expect(b.driving and not b.cockpit and b.body.visible and not b.seats.visible and b.driver.visible,"Außenkamera")
	g.key_press(KEY_C)
	await draw()
	expect(b.cockpit and not b.body.visible and b.seats.visible,"Innenkamera")
	await pools()
	await regenbilder()
	await tonspuren()
	await abschliessen()
	print("Menüs ",checks," Prüfungen, ",failures," Fehler")
	quit(0 if failures==0 else 1)

func pools():
	# Der Kanal, die beiden Brunnen und der Teich teilen sich eine Kamera.
	var k=g.k
	g.set_process(false)
	g.set_physics_process(false)
	k.set_detail(1)
	var fountains=k.copies_by_name["fontaene"]
	var pond=k.copies_by_name["parkteich"]
	expect(fountains.size()==2 and pond.size()==1,"Getrennte Becken")
	for index in [1,2,3]:
		var expected=k.WATER_PLANES[index]
		var transforms=pond if index==3 else fountains
		var found=false
		for tf in transforms:
			if (tf.origin+Vector3.UP*(.2285 if index==3 else .489)).distance_to(expected)<.005:found=true
		expect(found,"Wasserspiegel auf Modellhöhe "+str(index))
	for index in [0,1,3,2,1]:
		var aim=k.WATER_PLANES[index]
		b.camera.look_at_from_position(aim+Vector3(-3.92,1.411,7.23),aim)
		k.reflect_water(b.camera,.001)
		await draw()
		var marker=k.WATER_NAMES[index]
		expect(k.active_water==index and k.showing,"Spiegelkamera "+str(index))
		var height=k.reflection.global_position.y
		expect(absf(height+b.camera.global_position.y-2.*aim.y)<.0001,"Spiegelebene "+str(index))
		for mat in ["wasser","becken","teich"]:
			var v=k.materials[mat].get_shader_parameter("real")
			expect((v!=null and v>.5)==(mat==marker),"Nur ein Spiegelbild "+mat+" / "+marker)
	k.set_detail(0)
	k.reflect_water(b.camera,.01)
	expect(not k.showing and k.active_water<0,"Spiegelung im Sparmodus aus")
	k.set_detail(1)
	b.camera.look_at_from_position(Vector3(9.,1.43,18.),Vector3(0.,2.,0.))
	k.reflect_water(b.camera,.1)
	expect(not k.showing,"Kamera in der Stadt deaktiviert")

func regenbilder():
	var k=g.k
	var w=k.wetter
	# Der Blick über die Allee enthält nassen Boden und Baumstämme.
	b.camera.look_at_from_position(Vector3(29.,1.5,23.),Vector3(-25.,.48,18.))
	expect(k.materials.rinde.get_shader_parameter("nassbild")==null,"Rinde verwendet kein Bild der eigenen Kamera")
	for material in w.PUDDLES:
		expect(k.materials[material].get_shader_parameter("nassbild")==w.glass.get_texture(),"Regenkamera auf "+material)
	for level in [2,0,1]:
		k.set_detail(level)
		w.regen=true
		w.apply()
		w.run(b.camera,.32,false)
		var active=level>0
		expect((w.glass.render_target_update_mode==SubViewport.UPDATE_ONCE)==active,"Regenkamera auf Stufe "+str(level))
		expect((k.materials.asphalt.get_shader_parameter("spiegel")>.5)==active,"Nasser Asphalt auf Stufe "+str(level))
		await draw()
		w.regen=false
		w.apply()
		expect(w.glass.render_target_update_mode==SubViewport.UPDATE_DISABLED and not w.showers.visible,"Regen abschalten")
		await draw()

func tonspuren():
	var f=g.sound
	expect(f.loops.size()==12 and f.spray.size()==2 and f.spray[0]!=f.spray[1],"Zehn Dauerspuren und zwei Seiten für Spritzwasser")
	if AudioServer.get_driver_name()=="Dummy" and Engine.get_write_movie_path().is_empty():
		expect(f.quiet and not g.s.traffic.audible,"Stummer Testmodus")
	expect(f.loops.all(func(t):return not t.playing),"Stille Spuren inaktiv")
	# Lautstärke bleibt während dieser Prüfung auf dem Hauptbus stumm.
	var level=f.volume
	f.volume=.51
	f.background.volume_db=-20.
	f.rain.volume_db=-80.
	f.mix_loops()
	expect(f.background.playing and not f.rain.playing,"Nur die Stadt ist hörbar")
	f.rain.volume_db=-47.
	f.mix_loops()
	expect(f.background.playing and f.rain.playing,"Regen einblenden")
	f.rain.volume_db=-73.
	f.mix_loops()
	expect(f.rain.playing,"Leises Ausklingen")
	f.rain.volume_db=-80.
	f.mix_loops()
	expect(f.background.playing and not f.rain.playing,"Regen beendet")
	f.volume=0.
	f.mix_loops()
	expect(f.loops.all(func(t):return not t.playing),"Stummschalten gibt Spuren frei")
	f.volume=level
	await draw()

func abschliessen():
	# Mehr Aufgaben als gleichzeitig freie Hintergrundplätze einreihen.
	var auftraege=[]
	var jobs=clampi(OS.get_processor_count(),16,128)
	var parallel=maxi(1,int(OS.get_processor_count()*.3))
	for n in jobs:
		auftraege.append(WorkerThreadPool.add_task(OS.delay_msec.bind(16)))
	g.queue_free()
	await process_frame
	var rest=0
	for id in auftraege:
		if not WorkerThreadPool.is_task_completed(id):rest+=1
	expect(rest<=parallel,"Keine lange Warteschlange beim Beenden")
	var errors=0
	for id in auftraege:
		if WorkerThreadPool.wait_for_task_completion(id)!=OK:errors+=1
	expect(errors==0,"Alle Hintergrundaufträge abschließen")
	await process_frame
