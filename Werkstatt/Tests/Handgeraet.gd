extends SceneTree
# Tastenereignisse, Scans und Zielrichtung am Handfunkgerät.
var g
var s
var b
var device
var tests:=0
var failed:=0
func _initialize():call_deferred("go")
func check(v:bool,msg:String):
	if v:tests+=1
	else:
		print("FEHLER ",msg)
		failed+=1
func press(key:Key,down:bool):
	var event=InputEventKey.new()
	event.physical_keycode=key
	event.keycode=key
	event.pressed=down
	Input.parse_input_event(event)
	Input.flush_buffered_events()
func pad(down:bool):
	var e=InputEventJoypadButton.new()
	e.device=15
	e.button_index=JOY_BUTTON_DPAD_LEFT
	e.pressed=down
	g._input(e)
func run_for(n:int):
	for i in n:
		s.scan_tick(1./60.)
		device.place(g,1./60.)
func scan_at(index:int):
	b.pos=s.PATROL[index]+Vector2(.23,.36)
	press(KEY_E,true)
	run_for(35)
	check(s.scanning and s.scan_i==index,"Lesen "+str(index))
	check(device.mode=="scan" and device.progress>=41 and device.progress<=47 and device.message==s.STATION[index],"Anzeige "+str(index))
	check(g.led.visible and g.gesture>.96 and device.press>.99,"Aktiv "+str(index))
	if index==3:b.pos+=Vector2(3.2,.0)
	else:press(KEY_E,false)
	run_for(6)
	press(KEY_E,false)
	check(device.mode=="abbruch" and not s.scanning and not s.scans[index],"Unterbrechung "+str(index))
	check(not g.led.visible and device.press<.12,"Ruhezustand "+str(index))
	b.pos=s.PATROL[index]+Vector2(-.02,.32)
	press(KEY_E,true)
	run_for(78)
	press(KEY_E,false)
	check(s.scans[index] and not s.scanning,"Prüfung "+str(index))
	check(device.mode=="ok" and device.progress==100 and device.message==s.STATION[index],"Bestätigung "+str(index))
	run_for(99)
	check(device.mode=="ruhe" and not g.led.visible and g.gesture<.034,"Rückkehr "+str(index))
func go():
	g=load("res://code/Spiel.gd").new()
	g.test_only=true
	root.add_child(g)
	seed(222)
	b=g.b
	s=g.s
	device=g.handset_screen
	g.day=1
	g.start(true)
	g.set_physics_process(false)
	g.set_process(false)
	run_for(10)
	check(g.handset.visible and device.mode=="ruhe" and device.clock=="18:00","Abenddienst")
	check(device.thumb.layers==2 and g.handset.layers==2 and g.led.layers==2,"Nur Spielkamera")
	g.key_press(KEY_F2)
	check(not g.ui.visible and g.handset.visible,"Ohne Anzeigen")
	s.pin_name="Stadtpark"
	for yaw in [.0,.515,PI,-2.324]:
		b.yaw=yaw
		press(KEY_Q,true)
		for a in [0.,PI*.5,PI,-PI*.5]:
			s.pin=b.pos+b.forward(yaw).rotated(a)*82.
			run_for(20)
			check(device.mode=="lesen" and device.distance==82 and device.message=="Stadtpark" and g.gesture>.97,"Richtungsanzeige "+str([yaw,a]))
			check(absf(angle_difference(device.bearing,a))<.014,"Pfeil "+str([yaw,a]))
		press(KEY_Q,false)
		run_for(42)
		check(device.mode=="ruhe" and g.gesture<.008,"Gerät abgesenkt")
	pad(true)
	run_for(25)
	check(b.pad.readout and device.mode=="lesen","Steuerkreuz links")
	g.screen("pause")
	pad(false)
	check(not g.handset.visible and not b.pad.readout,"Menü gibt Gerät zurück")
	g.screen("spiel")
	run_for(39)
	check(device.mode=="ruhe","Pause beendet")
	g.key_press(KEY_2)
	run_for(3)
	check(g.kit.tool==2 and not g.handset.visible,"Ausrüstung")
	for index in 4:scan_at(index)
	check(g.kit.tool==0 and s.scans.count(true)==4,"Handgerät zum Scannen genommen")
	b.zoom=true
	run_for(14)
	check(not g.handset.visible,"Freie Sicht beim Heranzoomen")
	b.zoom=false
	run_for(3)
	check(device.motion>.1 and device.motion<.99,"Sanftes Zurückholen")
	run_for(18)
	check(g.handset.visible and device.motion==.0,"Nach Zoom sichtbar")
	b.enter()
	run_for(3)
	check(not g.handset.visible,"Im Auto verstaut")
	g.start(false)
	g.key_press(KEY_R)
	run_for(22)
	check(device.mode=="funk" and device.message=="Leitstelle" and g.led.visible,"Gespräch")
	g.audio_flash=.0
	press(KEY_Q,true)
	run_for(36)
	check(device.mode=="lesen" and device.message=="Besuch 1 / 3","Auftrag")
	press(KEY_Q,false)
	g.view_hand=false
	run_for(30)
	check(not g.handset.visible,"Einstellung für Funkgerät")
	print("Handgerät ",tests," bestanden · ",failed," Fehler")
	g.queue_free()
	await process_frame
	await process_frame
	quit(0 if failed==0 and tests==83 else 1)
