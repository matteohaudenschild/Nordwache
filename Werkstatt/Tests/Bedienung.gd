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
func go():
	g=load("res://code/Spiel.gd").new()
	g.test_only=true
	root.add_child(g)
	seed(42)
	b=g.b
	g.start(true)
	var start=b.pos
	axis(JOY_AXIS_LEFT_X,.12)
	steps(8)
	expect(b.pos==start,"Totzone")
	axis(JOY_AXIS_LEFT_Y,-.75)
	steps(15)
	expect(b.pos.distance_to(start)>.12 and b.pos.distance_to(start)<.95,"Dosiertes Gehen")
	press(JOY_BUTTON_LEFT_STICK)
	steps(19)
	expect(b.run_amount>.61,"Sprint")
	press(JOY_BUTTON_A)
	steps(17)
	expect(b.altitude>.41,"Sprung")
	axis(JOY_AXIS_LEFT_Y,.0)
	steps(40)
	expect(b.grounded,"Landung")
	var yaw=b.yaw
	axis(JOY_AXIS_RIGHT_X,.48)
	steps(18)
	expect(absf(b.yaw-yaw)>.07,"Umsehen")
	axis(JOY_AXIS_RIGHT_X,.0)
	press(JOY_BUTTON_DPAD_RIGHT)
	expect(g.display_mode=="hilfe" and g.ui.pad_help,"Hilfe")
	press(JOY_BUTTON_X)
	expect(not g.ui.pad_help,"Tastatur anzeigen")
	press(JOY_BUTTON_B)
	expect(g.display_mode=="spiel","Schließen")
	press(JOY_BUTTON_BACK)
	expect(g.display_mode=="karte","Karte")
	press(JOY_BUTTON_BACK)
	press(JOY_BUTTON_RIGHT_SHOULDER)
	steps(22)
	expect(g.kit.tool==1,"Werkzeug")
	axis(JOY_AXIS_TRIGGER_LEFT,.81)
	expect(b.zoom,"Ziel")
	axis(JOY_AXIS_TRIGGER_RIGHT,1.)
	steps(32)
	axis(JOY_AXIS_TRIGGER_RIGHT,.55)
	expect(g.kit.bullets==14,"Kein Dauerfeuer")
	axis(JOY_AXIS_TRIGGER_RIGHT,.0)
	axis(JOY_AXIS_TRIGGER_LEFT,.0)
	press(JOY_BUTTON_DPAD_LEFT)
	expect(g.kit.tool==0,"Funkgerät")
	release_button(JOY_BUTTON_DPAD_LEFT)
	b.pos=b.car_pos+Vector2(.0,1.42)
	steps(2)
	press(JOY_BUTTON_Y)
	release_button(JOY_BUTTON_Y)
	expect(b.driving,"Einsteigen")
	expect(g.ui.car_keys()[2]==["Y","Abbrechen"],"Platzwechsel abbrechen")
	expect(g.ui.controls("G-14 mit R. Mit G die Zufahrt öffnen.")=="G-14 mit LS. Mit Steuerkreuz rechts die Zufahrt öffnen.","Ausweis und Tasten trennen")
	expect("RT" in g.ui.controls(g.ui.note) and "LT" in g.ui.controls(g.ui.note),"Hinweis auf Pedale")
	expect(g.ui.instruction().contains("View") and not "F2" in g.ui.instruction(),"Zielführung über Controller")
	axis(JOY_AXIS_TRIGGER_RIGHT,.424)
	axis(JOY_AXIS_LEFT_X,.484)
	var entry_ticks=0
	var prev=b.car_pos
	while b.boarding.waiting(b) and entry_ticks<60:
		steps(1)
		entry_ticks+=1
	expect(entry_ticks>=28 and entry_ticks<52 and b.speed==.0 and b.car_pos.distance_to(prev)<.002,"Stehen bis zum Fahrersitz")
	expect(b.boarding.stage>=.768 and b.pad.gas>.38 and b.pad.left.x>.47,"Pedaleingabe bleibt anliegend")
	steps(1)
	expect(b.motor.pedal>.031 and b.steer>.03,"Annahme im ersten freien Schritt")
	steps(15)
	expect(b.speed>.113 and b.speed<1. and b.steer>0. and b.steer<.5,"Analoge Pedale und Lenkung")
	axis(JOY_AXIS_LEFT_X,0.)
	axis(JOY_AXIS_TRIGGER_RIGHT,0.)
	press(JOY_BUTTON_A)
	steps(30)
	expect(b.handbrake and absf(b.speed)<.11,"Handbremse")
	expect(g.ui.car_keys()[2]==["Y","Aussteigen"],"Aussteigen im Stand")
	release_button(JOY_BUTTON_A)
	press(JOY_BUTTON_LEFT_SHOULDER)
	steps(3)
	expect(b.indicators.selection==-1,"Blinker")
	press(JOY_BUTTON_X)
	expect(not b.cockpit,"Außenkamera")
	press(JOY_BUTTON_X)
	press(JOY_BUTTON_DPAD_LEFT)
	steps(11)
	expect(g.navigator.show_map and not g.s.traffic.active.finish.wing.folded,"Links noch offen")
	release_button(JOY_BUTTON_DPAD_LEFT)
	expect(not g.navigator.show_map,"Funkdisplay kurz")
	press(JOY_BUTTON_DPAD_LEFT)
	steps(45)
	release_button(JOY_BUTTON_DPAD_LEFT)
	expect(not g.navigator.show_map and g.s.traffic.active.finish.wing.folded,"Nur Spiegel einklappen")
	press(JOY_BUTTON_DPAD_LEFT)
	steps(37)
	release_button(JOY_BUTTON_DPAD_LEFT)
	expect(not g.navigator.show_map and not g.s.traffic.active.finish.wing.folded,"Nur Spiegel ausklappen")
	axis(JOY_AXIS_TRIGGER_LEFT,.83)
	steps(48)
	expect(b.speed<-.5,"Rückwärtsfahrt")
	b.speed=-1.
	expect(g.ui.car_keys()[2]==["RT","Bremsen"] and "RT" in b.leave(),"Rückwärtsgang bremsen")
	b.speed=2.
	expect(g.ui.car_keys()[2]==["LT","Bremsen"] and "LT" in b.leave(),"Vorwärts bremsen")
	b.pad.preferred=false
	expect(g.ui.car_keys()[2]==["S","Bremsen"] and "S " in b.leave(),"Tastatur bremsen")
	b.speed=-3.9
	expect(g.ui.car_keys()[2]==["W","Bremsen"] and "W " in b.leave(),"Tastatur rückwärts bremsen")
	b.speed=.0
	b.motor.lateral=-.76
	expect(not b.stopped() and "Aussteigen" not in g.ui.car_keys()[2],"Rutschen")
	b.motor.lateral=.64
	expect(b.stopped() and ["E","Aussteigen"] in g.ui.car_keys(),"Stillstand")
	b.pad.preferred=true
	g.input_device(14,false)
	expect(b.pad.device==-1 and b.pad.brake==0. and not b.pad.preferred and g.display_mode=="pause","Controller getrennt")
	print("Gamepad ",checks," Prüfungen, ",failures," Fehler")
	quit(0 if failures==0 else 1)
