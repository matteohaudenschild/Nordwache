extends SceneTree
# Nach einem Wechsel zum Hauptmenü dürfen weder Personen noch Schäden oder
# geliehene Autos in die neue Schicht übernommen werden.
var g
var b
var s
var t
var failed:=0
var passed:=0

func _initialize():call_deferred("go")
func check(v:bool,msg:String):
	if v:passed+=1
	else:
		print("FEHLER ",msg)
		failed+=1
func tick():
	for i in 4:g._physics_process(1./60.)
func clean(previous:bool):
	check(not s.prepared and s.active,"Schicht aktiv")
	check(t.active==t.selection and b.car_key=="dienst","Dienstwagen aktiv")
	check(b.car_pos==b.STELLPLATZ and b.pos==b.SPAWN and not b.driving,"Ausgangsposition")
	check(s.population.all(func(p):return not p.dead and p.vitality==100.),"Mannschaft anwesend")
	check(s.visitors.all(func(p):return p.outfit!=null and not p.visible),"Alle drei kommenden Besuche vorbereitet")
	check(t.cars.all(func(c):return not c.stationary and not c.taken and c.yielding==.0 and c.speed>0.),"Verkehr zurückgesetzt")
	check(t.lots.all(func(c):return c.stationary and not c.taken and c.pos.is_equal_approx(b.plane(c.original.origin))),"Stellplätze")
	check(t.lots.all(func(c):return c.finish.dents.is_empty()),"Frischer Lack")
	check(t.contact.loose.is_empty() and t.dismounted.is_empty(),"keine laufende Kollision")
	check(s.guest_at==s.HIDE and not s.package.visible and not s.van.visible,"Keine alte Aufgabe")
	check(s.visits.size()==3 and s.book.size()==1 and s.guest_index==0,"Neue Liste und Buch")
	check(b.speed==.0 and b.motor.spin[0]==.0,"keine alte Bewegung")
	check(not s.scanning and not s.scans.has(true) and not s.big_open and not s.small_open,"Aufgaben zurückgesetzt")
	check(g.handset_screen.station==-1 and g.handset_screen.confirmed==.0,"Scanner")
	check(g.k.flotte.materials.dienstlack.get_shader_parameter("spaet")==float(g.day),"Tageszeit Dienstwagen")
	var test=t.cars[7].finish.body
	check(test.get_shader_parameter("regen")==float(g.k.wetter.regen) and test.get_shader_parameter("spaet")==float(g.day),"Tageszeit und Regen Zivilwagen")
	if previous:check(s.score==100 and not s.free_mode and s.duty==0,"Dienst neu")
func change():
	var auto=t.lots[9]
	b.pos=auto.pos
	t.refresh(b.pos,true)
	check(t.switch_to(auto),"Fahrzeug wechseln")
	b.enter()
	b.motor.spin[0]=-1.
	b.speed=2.
	auto.finish.impact(Vector2(.81,-.74),Vector2.DOWN,7.)
	s.colleague.dead=true
	s.colleague.vitality=0.
	s.big_open=true
	s.small_open=true
	s.record("Probe")
	s.scans[1]=true
	t.cars[3].yielding=8.
	g.handset_screen.feedback(3,true)
func go():
	g=load("res://code/Spiel.gd").new()
	g.test_only=true
	root.add_child(g)
	seed(522)
	b=g.b
	s=g.s
	t=s.traffic
	b.test_commands=true
	for i in 4:
		check(s.prepared and not s.active,"Menü vorbereitet")
		g.command("tag1" if i%2 else "tag0")
		if g.k.wetter.regen!=(i>=2):g.command("wet+")
		g.start()
		clean(true)
		s.send_radio()
		tick()
		check(s.duty==1 and s.visitors.all(func(f):return f.visible and f.outfit!=null),"Besucheranmeldung")
		var data=s.snapshot().duplicate(true)
		change()
		g.menu()
		g.start(true)
		clean(false)
		change()
		g.start()
		clean(true)
		change()
		g.menu()
		g.savegame=data
		g.resume_saved()
		tick()
		check(not s.prepared and s.duty==1 and s.visits==data.visits and s.day==i%2,"Schicht fortsetzen")
		g.menu()
	print("Schichtstart ",passed," bestanden · ",failed," Fehler")
	g.queue_free()
	await process_frame
	await process_frame
	quit(0 if failed==0 and passed==224 else 1)
