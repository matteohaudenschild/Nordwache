extends SceneTree
var g
var b
var s
var t
var errors=[]
var score=0
func _initialize():
	call_deferred("go")
func check(v:bool,msg:String):
	if v:score+=1
	else:
		print("FEHLER ", msg)
		errors.append(msg)
func update(n:int):
	for j in n:g._physics_process(1./60.)
func go():
	var scr=load("res://code/Spiel.gd")
	if scr==null or not scr.can_instantiate():
		quit(1)
		return
	g=scr.new()
	g.test_only=true
	root.add_child(g)
	seed(9473)
	b=g.b
	s=g.s
	t=s.traffic
	b.test_commands=true
	b.commands=Vector2.ZERO
	g.start(true)
	update(1)
	var passengers=t.cars.filter(func(c):return c.guest_id>0)
	check(passengers.size()==20,"Gemischte Belegung")
	check(passengers.all(func(c):return c.guest_id!=c.npc_id),"Verschiedene Figuren")
	check(g.k.streets.get_width()==576 and g.k.streets.get_height()==384 and g.k.streets.get_layers()==250,"Umgebungsbilder")
	var count_before=0
	var count_after=0
	for i in 5:
		var low=g.k.meshes["profil"+str(i)]
		var regular=g.k.meshes["parkauto"+str(i)]
		var n=low.surface_get_array_index_len(0)
		var prev=regular.surface_get_array_index_len(0)
		count_after+=n/3
		count_before+=prev/3
		check(n>0 and n%3==0 and n<prev*.16,"Polygonzahl "+str(i))
		var aabb=low.get_aabb()
		var shape=g.k.meshes["parknah"+str(i)].get_aabb()
		check(absf(aabb.size.z-shape.size.z)<.18 and absf(aabb.size.x-shape.size.x)<.22 and absf(aabb.size.y-shape.size.y)<.13,"Abmessungen "+str(i))
		var c=passengers.filter(func(v):return v.key==str(i))[0]
		var name=" [%s]"%c.key
		for other in t.cars:other.model.visible=false
		c.align(Vector2(1.02,19.37),-PI*.5)
		c.model.visible=true
		t.detail_for(c,3.,.1)
		var driver=c.driver
		var rider=c.passenger
		check(driver.is_visible_in_tree() and rider.is_visible_in_tree(), "Beide Sitze"+name)
		check(driver.seat.x<-.28 and rider.seat.x>.28,"Seiten"+name)
		check(driver.belt.skin==driver.suit.actor.skin and rider.belt.mesh!=driver.belt.mesh,"Gurtführung"+name)
		check(c.model.mesh==g.k.meshes["verkehr"+c.key],"Detailmodell"+name)
		var error:=.0
		for j in 17:
			var steering=(j-8)*.081
			driver.pose(steering)
			for side in [-1.,1.]:
				var id=7 if side>0. else 13
				var palm=driver.suit.transform*driver.suit.get_bone_global_pose(id)*driver.palm_offset(side)
				error=maxf(error,palm.distance_to(driver.grip(side,steering)))
		print("Abstand zum Lenkrad ",c.key," ",snappedf(error*1000.,.01)," mm")
		check(error<.032,"Lenkradkontakt"+name)
		driver.pose(0.)
		var h=g.kit.hit
		var focus:Vector3=rider.suit.global_transform*rider.suit.get_bone_global_pose(4).origin
		var p:Vector3=focus+Vector3(.0,.194,2.52)
		var ray=focus-p
		var touch=h.cast(p,ray,7.)
		check(touch.get("person")==rider and touch.has("fenster"),"Beifahrer hinter Glas"+name)
		var door=h.cast(p-Vector3.UP*.66,ray,7.)
		check(door.get("person")==null and door.get("node")==c.model,"Beifahrertür"+name)
		var stop=h.cast(p,ray,7.,.1)
		check(stop.get("person")==null,"Scheibe blockt Schlag"+name)
		var hp=driver.vitality
		for j in 3:
			var shot=h.cast(p,ray,7.)
			h.execute(shot,false,p)
			if j==0:check(c.injured() and not rider.dead,"Getrennte Reaktion"+name)
		check(rider.dead and hp==driver.vitality and not driver.dead,"Getrennte Zustände"+name)
		t.detail_for(c,15400.,.1)
		check(c.model.mesh==low and not driver.visible and not rider.visible,"Fernansicht"+name)
		t.detail_for(c,3.,.1)
		check(c.passenger==rider and rider.dead and driver.vitality==hp,"Sitz nach Wechsel"+name)
		g.start(true)
		update(3)
		check(not rider.dead and rider.vitality==100. and driver.vitality==100.,"Neue Schicht"+name)
		c.align(Vector2(17.,19.08),PI*.5)
		c.model.visible=true
		t.detail_for(c,3.,.1)
		c.speed=0.
		b.pos=c.pos+b.right(c.yaw)*1.71
		t.refresh(b.pos,true)
		var pop=s.population.size()
		g.key_press(KEY_E)
		check(b.driving and t.active==c and t.dismounted.size()==2,"Wagenwechsel"+name)
		if t.dismounted.size()!=2:continue
		var a=t.dismounted[0]
		var r=t.dismounted[1]
		for pair in [[driver,a],[rider,r]]:
			var seat=pair[0].suit
			var foot=pair[1].outfit
			check(foot!=null and seat.style==foot.style and foot.style>0,"Kleidung beim Aussteigen"+name)
			if not foot:continue
			check(foot.id==seat.id and (not foot.badge or not foot.badge.visible),"Identität, kein Besucherausweis"+name)
			for idx in [1,3]:
				var src=seat.actor.get_surface_override_material(idx)
				var dst=foot.actor.get_surface_override_material(idx)
				var attr="ziel" if idx==1 else "pigment"
				check(src!=null and dst!=null and src.get_shader_parameter(attr)==dst.get_shader_parameter(attr),"Farben "+str(idx)+name)
		check(a.flat().distance_to(r.flat())>.6 and not rider.visible,"Türen ohne Überlappung"+name)
		update(350)
		check(not b.road(a.flat(),0.) and not b.road(r.flat(),0.),"Beide auf dem Gehweg"+name)
		g.start(true)
		update(1)
		check(s.population.size()==pop and t.dismounted.is_empty(),"Keine doppelten Personen"+name)
	print("Dreiecke für fünf Modelle ",count_before," / ",count_after)
	print("Mitfahrt ",score," bestanden · ",errors.size()," Fehler")
	g.queue_free()
	await process_frame
	await process_frame
	quit(0 if errors.is_empty() else 1)
