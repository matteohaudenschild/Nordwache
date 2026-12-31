extends SceneTree
# Tasten, Freigaben und wechselnde Hinweise müssen im selben Zustand sein.
var g
var s
var b
var ok:=0
var failed:=0
func _initialize():
	call_deferred("go")
func check(v:bool,msg:String):
	if v:ok+=1
	else:
		failed+=1
		print("FEHLER ",msg)
func tick(n:int):
	for j in n:g._physics_process(1./60.)
	g.ui.update(.016)
func reach_phase(key:String,limit:int):
	for j in limit:
		if s.phase==key:break
		g._physics_process(1./60.)
	g.ui.update(.016)
func go():
	g=load("res://code/Spiel.gd").new()
	g.test_only=true
	root.add_child(g)
	seed(41)
	s=g.s
	b=g.b
	b.test_commands=true
	b.commands=Vector2.ZERO
	g.start()
	g.key_press(KEY_R)
	b.pos=Vector2(6.32,14.01)
	if not s.valid_visit():
		g.key_press(KEY_E)
		g.command("reject")
		tick(601)
	check(s.prompt()[0]=="visitor","Ausweis")
	g.key_press(KEY_E)
	g.command("accept")
	check(s.phase=="approved" and s.prompt()[0]=="small","Freigabe erteilt")
	check(g.ui.note_until>g.ui.msec,"Torhinweis sichtbar")
	g.key_press(KEY_E)
	tick(1)
	check(s.small_open and s.phase=="enter","Tor fährt auf")
	check(g.ui.note_until<=g.ui.msec,"Öffnungshinweis beendet")
	check(s.prompt()[0]=="wait","Keine Schließtaste im Durchgang")
	g.key_press(KEY_E)
	tick(436)
	check(s.small_open and s.phase=="close" and s.prompt()[0]=="small","Besuch passiert")
	g.key_press(KEY_E)
	tick(1)
	check(not s.small_open and s.prompt()[0]=="wait","Kein neues Öffnen beim Schließen")
	tick(104)
	check(s.guest_index>0 and s.phase=="check","Nächster Besuch")
	b.pos=Vector2(14.638,14.14)
	s.guest_at=s.HIDE
	s.change(5,"clear")
	tick(2)
	check(s.phase=="check" and s.prompt()[0]=="cargo","Anmeldung Lieferung")
	g.key_press(KEY_E)
	if s.cargo_error:g.command("cargohelp")
	g.command("accept")
	check(s.phase=="approved" and s.prompt()[0]=="big","Lieferschein bestätigt")
	g.key_press(KEY_E)
	tick(1)
	check(s.phase=="enter" and s.big_open,"Zufahrt fährt auf")
	check(g.ui.note_until<=g.ui.msec and s.prompt()[0]=="wait","Zufahrt zeigt keine veralteten Aktionen")
	g.key_press(KEY_E)
	reach_phase("unload",580)
	check(s.big_open and s.phase=="unload" and s.prompt()[0]=="wait","Warenübergabe")
	reach_phase("back",210)
	check(s.big_open and s.phase=="back" and s.prompt()[0]=="wait","Rückfahrt")
	reach_phase("close",430)
	check(s.big_open and s.phase=="close" and s.prompt()[0]=="big","Lieferwagen außerhalb")
	g.key_press(KEY_E)
	tick(2)
	check(not s.big_open and s.prompt()[0]=="wait","Tor beendet die Warenannahme")
	tick(168)
	check(s.duty==6,"Streifenfahrt startet")
	b.enter()
	s.drive_i=3
	tick(2)
	check(s.phase=="finish","Parkposition")
	b.speed=1.6
	tick(3)
	check(s.phase=="road" and g.ui.note_until<=g.ui.msec,"Anfahren beendet Parkposition")
	b.speed=0.
	# An dieser Stelle steht noch der Lieferwagen. Keine der
	# beiden Türen darf sich durch seine Karosserie bewegen.
	b.car_pos=s.DRIVE[3]+Vector2(8.7,0)
	b.pos=b.car_pos
	s.phase="finish"
	check(not b.clearance(b.car_pos,b.car_angle) and s.van.visible,"Stellplatz belegt")
	g.key_press(KEY_E)
	check(b.driving and s.duty==6 and "blockiert" in g.ui.note,"Beide Türen versperrt")
	# Gleiche Entfernung in die andere Richtung auf einen freien Platz.
	b.car_pos=s.DRIVE[3]-Vector2(8.7,0)
	b.pos=b.car_pos
	check(b.clearance(b.car_pos,b.car_angle),"Freier Stellplatz")
	g.key_press(KEY_E)
	check(not b.driving and s.duty==6,"Entferntes Aussteigen zählt nicht")
	b.car_pos=s.DRIVE[3]
	b.enter()
	tick(2)
	g.key_press(KEY_E)
	check(not b.driving and s.duty==7,"Abgabe am Stellplatz")
	print("Torwache ",ok," bestanden · ",failed," Fehler")
	quit(1 if failed>0 else 0)
