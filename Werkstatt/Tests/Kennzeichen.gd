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
const LABEL=preload("res://code/Kennzeichen.gd")
func go():
	g=load("res://code/Spiel.gd").new()
	g.test_only=true
	root.add_child(g)
	seed(2457)
	s=g.s
	b=g.b
	b.test_commands=true
	b.commands=Vector2.ZERO
	g.start()
	tick(2)
	var t=s.traffic
	var cars=t.lots+t.cars+[t.delivery]
	var codes={}
	var seen={}
	for n in 899:
		var letters=LABEL.digits(n)
		var registration=LABEL.label(letters)
		check(letters.x>=10 and letters.y>=10 and letters.x<36 and letters.y<36 and not codes.has(registration),"Nummernkreis "+registration)
		codes[registration]=true
	for item in cars:
		var id=item.finish.registration
		check(not seen.has(id),"Doppeltes Schild "+id)
		seen[id]=true
		if item==t.selection:
			check(id=="SN NW 21","Dienstwagen")
		else:
			var glyph=item.finish.body.get_shader_parameter("kennung")
			check(glyph==LABEL.digits(item.serial) and id==LABEL.label(glyph),"Material "+str(item.serial))
	check(t.delivery.finish.registration=="B KT 43" and seen.size()==328,"Komplette Fahrzeugliste")
	for day in 2:
		for n in range(-1,4):
			scenario(day,n)
	print("Kennzeichen ",ok," bestanden · ",failed," Fehler · ",seen.size()," Fahrzeuge · 10 Kontrollen")
	quit(1 if failed>0 else 0)

func scenario(day:int,n:int):
	g.day=day
	g.start()
	b.pos=Vector2(14.638,14.14)
	s.guest_at=s.HIDE
	s.change(5,"clear")
	tick(2)
	s.cargo_case=maxi(0,n)
	s.cargo_error=n>=0
	var label=str(day)+"/"+str(n)
	check(s.phase=="check" and s.prompt()[0]=="cargo","Anmeldung "+label)
	var start=s.cargo_data()
	var ref=[s.cargo_no,("10:30" if day==0 else "21:30"),"B KT 43"]
	check(start.vehicle==ref[2],"Wagen am Tor")
	for i in 3:
		check((start.order[i]!=ref[i])==(n==3 and i==2),"Bestellung "+label)
		check((start.paper[i]!=start.order[i])==(n==i),"Lieferschein "+label)
	g.save_current()
	var archive=g.savegame.duplicate(true)
	check(s.valid_snapshot(archive),"Dienststand")
	archive.lieferfall=4
	check(not s.valid_snapshot(archive),"Lieferfall ungültig")
	archive.erase("lieferfall")
	archive.reklamiert="falsch"
	check(not s.valid_snapshot(archive),"Reklamation ungültig")
	archive.erase("reklamiert")
	check(s.resume(archive) and not s.cargo_noted and s.cargo_case==0,"Älterer Stand")
	g.resume_saved()
	tick(1)
	check(s.phase=="check" and s.cargo_data()==start and not s.big_open,"Laden "+label)
	g.key_press(KEY_E)
	check(g.display_mode=="cargo","Sprechanlage "+label)
	var original=s.score
	var count=s.issues
	if n>=0:
		g.command("accept")
		check(s.score==original-6 and s.issues==count+1 and s.cargo_noted and not s.big_open and s.phase=="check" and g.display_mode=="cargo","Unvollständig "+label)
		g.resume_saved()
		tick(1)
		g.key_press(KEY_E)
		g.command("accept")
		check(g.display_mode=="cargo" and s.score==original-6 and s.issues==count+1 and s.cargo_data()==start,"Einmaliger Abzug "+label)
	var prior=s.book.size()
	g.command("cargohelp")
	g.command("cargohelp")
	check(s.book.size()==prior+int(n>=0) and s.cargo_verified==(n>=0) and not s.big_open,"Rückruf "+label)
	var corrected=s.cargo_data()
	check(corrected.order==ref and corrected.paper==ref,"Abgleich "+label)
	g.resume_saved()
	tick(2)
	check(s.cargo_data()==corrected and s.phase=="check" and s.cargo_verified==(n>=0) and s.cargo_noted==(n>=0),"Korrektur bleibt "+label)
	g.key_press(KEY_E)
	g.command("accept")
	check(s.phase=="approved" and g.display_mode=="spiel" and not s.big_open and s.prompt()[0]=="big","Auftrag "+label)
	check(not s.cargo_choice(0) and s.score==original-(6 if n>=0 else 0),"Nur einmal bestätigen")
	g.resume_saved()
	tick(1)
	g.key_press(KEY_E)
	tick(1)
	check(s.phase=="enter" and s.big_open,"E öffnet nach dem Laden "+label)
