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
	root.add_child(g)
	seed(42)
	b=g.b
	await draw()
	click("settings")
	await draw()
	expect(g.display_mode=="optionen" and not g.advanced_settings,"Seite eins")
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
	print("Menüs ",checks," Prüfungen, ",failures," Fehler")
	g.queue_free()
	await process_frame
	await process_frame
	quit(0 if failures==0 else 1)
