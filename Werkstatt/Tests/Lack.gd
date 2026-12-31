extends SceneTree
# Unfallschäden, Spielstand und die gemeinsame Fernfarbe dreier Wagen.
var b
var s
var t
var g
var checks=0
var bad=0
func _initialize():call_deferred("go")
func check(v:bool,msg:String):
	checks+=1
	if not v:
		bad+=1
		if bad<12:print("FEHLER ",msg)
func paint(key:String,p):
	p.reset()
	p.impact(Vector2(.52,-1.993),Vector2.DOWN,1.53)
	check(p.dents.is_empty(),key+" Berührung")
	p.impact(p.front,Vector2.DOWN,11.,.1)
	check(p.dents.size()==1 and p.condition==Vector4(1.,.0,1.,1.),key+" Scheinwerfer rechts")
	check(p.body.get_shader_parameter("zustand")==p.condition,key+" Material")
	var copy=p.dents.duplicate()
	p.impact(p.front,Vector2.DOWN,6.12)
	check(p.dents==copy,key+" kleine Beule überlagert keine große")
	p.impact(Vector2(-p.rear.x,p.rear.y),Vector2.UP,12.,-.48)
	check(p.condition==Vector4(1.,.0,.0,1.),key+" Rückleuchte links")
	p.impact(Vector2(-.87,-.33),Vector2.RIGHT,.96,8.3)
	check(p.dents.size()==3 and p.marks[2].y<-.45 and p.marks[2].w<.05,key+" Schramme bei geringer Normalkraft")
	for pos in [Vector2(-.87,.53),Vector2(.87,-.614),Vector2(.87,.628)]:
		p.impact(pos,Vector2(-signf(pos.x),0.),7.65)
	check(p.dents.size()==6 and p.body.get_shader_parameter("anzahl")==6,key+" sechs Stellen")
	var all_points=p.dents.duplicate()
	p.impact(Vector2(.0,2.),Vector2.UP,2.81)
	check(p.dents==all_points,key+" schwächster Kontakt")
	p.impact(Vector2(.0,2.),Vector2.UP,11.)
	check(p.dents.size()==6 and p.dents[2].y==2.,key+" stärkeren Kontakt aufnehmen")
	if p.far:
		check(p.far.get_shader_parameter("anzahl")==6 and p.far.get_shader_parameter("zustand")==p.condition,key+" Fernstufe")
func geometry():
	var k=g.k
	var f=k.flotte
	var base=0
	var dense=0
	var names=["wagen","dienst"]
	for i in 5:
		for prefix in ["verkehr","kolonne","parknah"]:
			names.append(prefix+str(i))
	for key in names:
		var low=k.meshes[key]
		var high=f.split_shells.get(low)
		check(high!=null and high!=low,key+" zweite Stufe")
		if not high:continue
		check(f.smooth_shells[high]==low,key+" Rückweg")
		check(high.get_surface_count()==low.get_surface_count(),key+" Oberflächen")
		for n in low.get_surface_count():
			check(low.surface_get_material(n)==high.surface_get_material(n),key+" gleiche Fenster und Lacke")
		var nlo=low.surface_get_array_index_len(0)
		var nhi=high.surface_get_array_index_len(0)
		base+=nlo/3
		dense+=nhi/3
		check(nlo>0 and nlo<nhi and nhi<nlo*3,key+" zusätzliches Blech nur im Nahbereich")
		check(low.get_aabb().is_equal_approx(high.get_aabb()),key+" gleiche Außenmaße")
		var p=t.lots[6].finish
		check(p.shell(low)==low and p.shell(high)==low,key+" glatt bleibt einfach")
		p.impact(p.front,Vector2.DOWN,1.3,9.)
		check(p.shell(low)==low and p.shell(high)==low,key+" reine Kratzer bleiben einfach")
		p.impact(p.front,Vector2.DOWN,9.3)
		check(p.shell(low)==high and p.shell(high)==high,key+" nach Kontakt")
		p.reset()
	print(names.size()," Karosserien, Dreiecke ",base," → ",dense)

func go():
	g=load("res://code/Spiel.gd").new()
	g.test_only=true
	root.add_child(g)
	seed(176)
	s=g.s
	t=s.traffic
	b=g.b
	b.test_commands=true
	g.start()
	for i in 4:g._physics_process(1./60.)
	geometry()
	var samples={}
	for c in t.cars+t.lots:
		if not samples.has(c.key):samples[c.key]=c
	var friend=t.lots[7]
	var paint_before=friend.finish.far
	var twin=t.lots.filter(func(c):return c!=friend and c.finish.far==paint_before)[0]
	var glass_template=g.k.flotte.materials.getoent
	check(not friend.finish.window and friend.model.get_active_material(1)==glass_template,"unberührtes Parkglas")
	friend.finish.impact(friend.finish.front,Vector2.DOWN,11.)
	var lens=friend.finish.window
	check(lens!=null and lens!=glass_template and friend.model.get_active_material(1)==lens,"Glas nach Unfall im Stand")
	check(lens!=null and lens.get_shader_parameter("anzahl")==1 and lens.get_shader_parameter("zustand")==friend.finish.condition,"beschädigte Abdeckung im Stand")
	check(twin.model.get_active_material(1)==glass_template and twin.finish.window==null,"kein Glasschaden beim zweiten Wagen")
	b.pos=friend.pos+b.right(friend.yaw)*1.3
	t.refresh(b.pos,true)
	check(friend in t.close_lots and friend.model.get_active_material(1)==lens,"beschädigte Abdeckung in der Nähe")
	t.rest_lot(friend)
	check(friend.model.get_active_material(1)==lens,"beschädigte Abdeckung bleibt")
	b.pos=Vector2(7.23,16.08)
	t.refresh(b.pos,true)
	check(friend.finish.far!=paint_before and twin.finish.far==paint_before and twin.finish.dents.is_empty(),"keine geteilte Delle")
	check(friend.far_model.get_surface_override_material(0)==friend.finish.far,"neue Fernfarbe")
	for key in samples:
		if key!="dienst":paint(key,samples[key].finish)
	paint("dienst",t.active.finish)
	var upper=g.k.flotte.split_shells[g.k.meshes.wagen]
	check(b.body.mesh==upper and t.active.model.mesh==upper,"sichtbares Modell und Standmodell")
	check(b.body.get_surface_override_material(0)==t.active.finish.body and b.body.get_surface_override_material(1)==t.active.finish.window,"eigene Scheibe und Lack")
	b.lights=true
	b.update_visuals()
	check(absf(b.beams.light_energy-1.695)<.01 and b.beams.rotation.y>.08,"gerichtetes Abblendlicht")
	check(b.road_light.mat.get_shader_parameter("zustand")==Vector4(1.,.0,.0,1.),"Lichtkegel")
	check(b.lamp_halos.material_override.get_shader_parameter("intakt")==Vector2.RIGHT,"Lichtschein")
	var p=t.active.finish
	var data=s.snapshot()
	check(s.resume(data.duplicate(true)),"Schicht laden")
	check(b.body.mesh==upper,"geladene Delle")
	check(p.dents==data.dents and p.marks==data.spuren,"Druck und Schleifspuren speichern")
	check(p.condition==Vector4(1.,.0,.0,1.),"Lampen bleiben aus")
	var old=data.duplicate(true)
	old.erase("spuren")
	old.dents=old.dents.slice(0,2)
	check(s.resume(old) and p.dents.size()==2 and p.condition==Vector4(1.,.0,.0,1.),"Früherer Spielstand")
	var wrong=data.duplicate(true)
	wrong.dents=["Farbwert",Vector4(1.,0.,NAN,.06),Vector4(.43,1.8,.85,0.),Vector4(46.,2.,.08,.04)]
	check(s.resume(wrong) and p.dents.is_empty(),"Fehlerhafte Daten")
	g.start()
	b.update_visuals()
	check(t.lots.all(func(c):return c.finish.dents.is_empty() and c.finish.condition==Vector4.ONE),"Lack und Leuchten erneuert")
	check(b.road_light.power==Vector4.ONE and b.beams.light_energy>3.38,"Licht wiederhergestellt")
	check(b.body.mesh==g.k.meshes.wagen,"einfaches Modell nach Neustart")
	var own=t.active
	p.impact(p.front,Vector2.DOWN,10.)
	for key in samples:
		if key=="dienst":continue
		var candidate=samples[key]
		candidate.speed=.0
		b.pos=candidate.pos+b.right(candidate.yaw)*1.387
		var low=g.k.meshes["verkehr"+key]
		var high=g.k.flotte.split_shells[low]
		check(t.switch_to(candidate) and b.body.mesh==low,key+" umsteigen")
		check(b.body not in p.views and b.body in candidate.finish.views,key+" nur eine Karosserie")
		var paintwork=candidate.finish
		paintwork.impact(paintwork.front,Vector2.DOWN,8.35)
		check(b.body.mesh==high and b.body.get_surface_override_material(1)==paintwork.window,key+" Scheibe bleibt")
		check(t.switch_to(own) and b.body.mesh==upper,key+" in den Dienstwagen zurück")
		if candidate in t.cars:t.detail_for(candidate,4.,.0)
		check(candidate.model.get_active_material(1)==paintwork.window,key+" Glas nach Aussteigen")
		paintwork.reset()
		check(b.body.mesh==upper and b.body in p.views and b.body not in paintwork.views,key+" kein Übertrag")
	var park=t.lots[9]
	b.pos=park.pos+b.right(park.yaw)*1.3
	t.refresh(b.pos,true)
	check(t.switch_to(park),"geparktes Fahrzeug übernehmen")
	park.finish.impact(park.finish.front,Vector2.DOWN,10.)
	check(t.switch_to(own) and park.model.get_active_material(1)==park.finish.window,"Glasschaden nach Rückgabe")
	print("Lack ",checks-bad," bestanden · ",bad," Fehler")
	g.queue_free()
	await process_frame
	await process_frame
	quit(0 if bad==0 else 1)
