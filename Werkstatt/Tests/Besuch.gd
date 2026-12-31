extends SceneTree
# Ausweisfoto, Terminliste, Wachbuch, Freigabe und Wiederaufnahme.
var g
var s
var b
var ok:=0
var failed:=0
var faults:={}
func _initialize():
	call_deferred("go")
func check(v:bool,msg:String):
	if v:ok+=1
	else:
		failed+=1
		if failed<9:print("FEHLER ",msg)

func go():
	g=load("res://code/Spiel.gd").new()
	g.test_only=true
	root.add_child(g)
	s=g.s
	b=g.b
	g.set_process(false)
	g.set_physics_process(false)
	b.test_commands=true
	b.commands=Vector2.ZERO
	seed(987)
	g.start()
	for j in 128:
		s.gen_visits()
		var invalid:=0
		for v in s.visits:
			var why=s.discrepancy(v)
			if not why.is_empty():
				faults[why]=faults.get(why,0)+1
				invalid+=1
		check(invalid==1,"genau ein Widerspruch")
	check(faults.size()==4,"alle Fälle "+str(faults))
	g.key_press(KEY_R)
	b.pos=Vector2(5.842,16.05)
	for n in 3:
		s.guest_index=n
		s.arrive()
		var v=s.visit()
		v.valid=true
		v.booking=v.name
		v.reg=v.code
		v.photo=v.typ
		var person=s.visitors[v.typ-1]
		var badge=person.outfit.badge
		check(not badge.visible,"wartender Besuch "+str(n))
		for key in ["booking","reg","photo","valid"]:
			var old=v[key]
			if key=="photo":v.photo=1+v.typ%3
			elif key=="valid":v.valid=false
			else:v[key]+="a"
			s.instant_feedback=""
			check(not s.valid_visit() and not s.visitor_choice(true),"Ablehnen "+key)
			check(not badge.visible and not s.small_open and not s.instant_feedback.is_empty(),"keine Ausgabe "+key)
			check(s.visitor_choice(false) and s.phase=="reject" and not badge.visible,"abweisen "+key)
			v[key]=old
			s.arrive()
		check(s.valid_visit(),"korrekt")
		check(not s.visitor_choice(false) and s.phase=="check","versehentlich abgewiesen")
		check(s.visitor_choice(true) and badge.visible,"freigegeben")
		check(s.prompt()[0]=="small","Tor hat Vorrang am Prüfpunkt")
		var mat=badge.get_child(0).material_override
		check(mat.get_shader_parameter("bild").resource_path.ends_with("gast"+str(v.typ)+".png"),"Gesicht")
		check(mat.get_shader_parameter("aufdruck").resource_path.ends_with("besuch"+v.pass.right(2)+".png"),"Nummer")
		check(s.book.any(func(entry):return (v.name+" · Besucherausweis "+v.pass+" ausgegeben") in entry),"Wachbuch")
		var saved=s.snapshot().duplicate(true)
		saved.visits[n].photo=9
		check(not s.valid_snapshot(saved),"Bild außerhalb der Auswahl")
		saved.visits[n].erase("photo")
		saved.visits[n].erase("booking")
		badge.visible=false
		check(s.resume(saved) and s.valid_visit() and badge.visible,"ältere Fassung")
		g.key_press(KEY_E)
		check(s.phase=="enter" and s.small_open,"Einlass")
		s.small_open=false
	for p in s.others:
		p.prepare_outfit()
		check(p.outfit.badge==null or not p.outfit.badge.visible,"Passant ohne Besuchskarte")
	g.start()
	for p in s.visitors:check(not p.outfit.badge.visible,"Rückgabe bei Dienstende")
	print(faults)
	print("Besuchsprüfung ",ok," bestanden · ",failed," Fehler")
	g.queue_free()
	await process_frame
	await process_frame
	quit(0 if failed==0 else 1)
