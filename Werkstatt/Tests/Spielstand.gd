extends SceneTree
var errors=[]
var score=0
var g
var b
var s
func _initialize():
	call_deferred("go")
func check(v:bool,msg:String):
	if v:score+=1
	else:
		print("FEHLER ",msg)
		errors.append(msg)
func update(n:int):
	for j in n:g._physics_process(1./60.)
func go():
	g=load("res://code/Spiel.gd").new()
	g.test_only=true
	root.add_child(g)
	seed(114)
	s=g.s
	b=g.b
	b.test_commands=true
	g.start()
	update(3)
	for file in OS.get_cmdline_user_args():
		var f=FileAccess.open(file,FileAccess.READ)
		check(f!=null,"Teststand öffnen")
		if not f:continue
		var data=f.get_var(false)
		f.close()
		g.select_save(file)
		check(g.savegame==data and not g.save_recovered,"Geprüfte Originalfassung")
		var result=s.resume(data.duplicate(true))
		check(result,"Version 2 laden")
		if result:
			check(s.duty==data.duty and s.score==data.score and b.driving==data.driving,"Dienststand übernommen")
			print("Version ",data.version," Stand ",s.duty," · Position begehbar ",b.space(b.pos,.279)," · Auto frei ",b.clearance(b.car_pos,b.car_angle))
			check(s.free_mode==false,"Dienst bleibt erhalten")
			update(60)
			g.save_current()
			var keep=g.savegame.duplicate(true)
			g.start(true)
			update(4)
			g.save_current()
			check(keep==g.savegame,"Freier Modus überschreibt den Stand nicht")
			g.resume_saved()
			check(g.display_mode=="spiel" and s.duty==keep.duty and b.pos.distance_to(keep.pos)<.5,"Fortsetzen")
	g.start()
	update(3)
	var before=s.snapshot().duplicate(true)
	check(s.resume(before.duplicate(true)),"Normaler Dienststand")
	for omit in ["phase","pos","hazard_id","duty","car_pos","visits"]:
		var broken=before.duplicate(true)
		broken.erase(omit)
		check(not s.resume(broken),"Unvollständiger Stand "+omit)
	var bad=before.duplicate(true)
	bad.visits[0].typ=521
	check(not s.resume(bad),"Ungültiger Besucher")
	bad=before.duplicate(true)
	bad.pitch=NAN
	check(not s.resume(bad),"Ungültiger Blickwinkel")
	s.traffic.active.finish.impact(Vector2(.69,-1.7),Vector2.DOWN,9.13)
	b.motor.spin[1]=-2.38
	g.save_current()
	var name="probe-nord-"+str(OS.get_process_id())+"-"+str(Time.get_ticks_usec())+".sav"
	var test_file=OS.get_environment("TEMP").path_join(name)
	if not test_file.is_absolute_path():test_file=OS.get_user_data_dir().path_join(name)
	assert(not FileAccess.file_exists(test_file))
	g.write_save(test_file)
	check(FileAccess.file_exists(test_file) and not g.save_failed,"Schreiben")
	g.write_save(test_file)
	check(FileAccess.file_exists(test_file+".bak") and not g.save_failed,"Sicherung")
	var backup=FileAccess.get_sha256(test_file+".bak")
	var f=FileAccess.open(test_file,FileAccess.WRITE)
	f.store_var({"version":2,"duty":1},false)
	f.close()
	g.select_save(test_file)
	check(g.can_resume and g.save_recovered,"Laden aus Sicherung")
	g.resume_saved()
	check(s.traffic.active.finish.dents.size()==1,"Delle geladen")
	check(absf(b.motor.spin[1]+2.38)<.001,"Radstellung geladen")
	g.write_save(test_file)
	check(not g.save_failed and not g.save_recovered and FileAccess.get_sha256(test_file+".bak")==backup,"Letzte Sicherung bleibt erhalten")
	g.select_save(test_file)
	check(g.can_resume and not g.save_recovered,"Neuer gültiger Stand")
	for tail in ["",".bak",".tmp",".ungueltig"]:
		if FileAccess.file_exists(test_file+tail):DirAccess.remove_absolute(test_file+tail)
	print("Spielstand ",score," bestanden · ",errors.size()," Fehler")
	g.queue_free()
	await process_frame
	await process_frame
	quit(0 if errors.is_empty() else 1)
