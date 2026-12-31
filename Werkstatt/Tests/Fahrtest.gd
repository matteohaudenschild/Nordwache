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
	print("Plätze ",t.lots.size()," unterwegs ",t.cars.size())
	check(t.lots.size()>265,"Plätze")
	for i in 5:
		g.start(true)
		update(2)
		var c=t.cars.filter(func(m):return m.key==str(i))[0]
		b.pos=c.pos-b.right(c.yaw)*1.61
		b.yaw=c.yaw-PI*.5
		t.refresh(b.pos,true)
		t.detail_for(c,3.,.1)
		check(c.driver and c.driver.visible,"Fahrer "+str(i))
		print("Probe ",i," ",b.pos," ",c.pos," ",b.space(b.pos,.3)," gewählt ",s.prompt()," ",t.nearby_car().serial if t.nearby_car() else "nil"," statt ",c.serial," ",c.key," ",c.speed)
		var v=c.speed
		g.key_press(KEY_E)
		check(not b.driving and c.yielding>0.,"Anhalten "+str(i)+" "+str(s.prompt()))
		for j in 229:
			if c.speed<.0001:break
			update(1)
		check(c.speed<.001,"Stillstand "+str(i))
		print("Weg bis Stopp ",i," ",v," m/s ",b.pos.distance_to(c.pos))
		b.pos=c.pos-b.right(c.yaw)*1.61
		b.yaw=c.yaw-PI*.5
		t.refresh(b.pos,true)
		check(t.nearby_car()==c,"Auswahl "+str(i))
		g.key_press(KEY_E)
		check(b.driving and b.car_key==str(i) and t.active==c and t.selection.model.visible,"Wechsel "+str(i))
		check(not c.model.visible and not (c in b.street_cars),"Gegenstück "+str(i))
		check(b.body.get_surface_override_material(0)==c.finish.body,"Lack und Kennzeichen "+str(i))
		c.finish.impact(Vector2(.52,-1.993),Vector2.DOWN,10.)
		check(c.finish.dents.size()==1,"Blech "+str(i))
		g.kit.hit.chip(b.body,b.body.global_transform*Vector3(.723,.686,.41),Vector3.RIGHT,false)
		var seal=g.kit.hit.marks.back()
		var offset=seal.transform
		var prev=b.car_pos
		b.commands=Vector2(0.,1.)
		# Bei besetzten Wagen beginnt der Beschleunigungstest erst,
		# wenn beide Füße über der Schwelle sind.
		var frames=0
		while t.handover.waiting() and frames<132:
			update(1)
			frames+=1
		check(frames<132 and b.car_pos.distance_to(prev)<.031,"Stillstand beim Tausch "+str(i))
		while b.boarding.waiting(b) and frames<169:
			update(1)
			frames+=1
		check(frames<169 and b.car_pos.distance_to(prev)<.031,"Stillstand bis zum Fahrersitz "+str(i))
		update(40)
		b.commands=Vector2.ZERO
		check(b.car_pos.distance_to(prev)>.17,"Gas "+str(i))
		g.key_press(KEY_E)
		check(b.driving,"Tür während der Fahrt gesperrt "+str(i))
		b.handbrake=true
		update(41)
		b.handbrake=false
		g.key_press(KEY_E)
		check(not b.driving,"Ausstieg "+str(i))
		b.pos=t.selection.pos+Vector2(0,1.56)
		t.refresh(b.pos,true)
		g.key_press(KEY_E)
		check(b.driving and b.car_key=="dienst" and t.active==t.selection,"Rückkehr "+str(i))
		check(c.model.visible,"Abstellen "+str(i))
		check(seal.get_parent()==c.model and seal.transform==offset,"Spur erhalten "+str(i))
		check(c.finish.dents.size()==1 and c.finish.body.get_shader_parameter("falte").w>.1,"Delle erhalten "+str(i))
		check(b.body.get_surface_override_material(0)==t.selection.finish.body,"Dienstlack "+str(i))
	g.start(true)
	update(1)
	for original in t.cars:
		check(original.finish.dents.is_empty(),"Reparatur "+str(original.serial))
	var lot=t.lots[7]
	b.pos=lot.pos+b.right(lot.yaw)*1.69
	b.yaw=lot.yaw+PI*.5
	t.refresh(b.pos,true)
	g.key_press(KEY_E)
	check(t.active==lot,"Privat-Parkplatz")
	check(b.driving and not lot.model.visible and not lot.far_model.visible and not lot.far_model.get_meta("fern").is_visible_in_tree(),"Alle drei Detailstufen entfernt")
	g.start(true)
	update(1)
	check(lot.model.visible and lot.far_model.visible and lot.model.position==lot.original.origin,"Neustart")
	for i in 5:
		var c=t.cars.filter(func(m):return m.key==str(i))[0]
		var test_pos=Vector2(1.02,19.37)
		c.align(test_pos,-PI*.5)
		c.model.visible=true
		t.detail_for(c,2.,.17)
		var npc=c.driver
		var point:Vector3=npc.suit.global_transform*npc.suit.get_bone_global_pose(4).origin
		var origin=point+Vector3(0,.224,-2.613)
		var hit=g.kit.hit
		var item=hit.cast(origin,point-origin,7.)
		print("Prüfung ",i," ",item.get("name","leer")," ",point)
		check(item.get("person")==npc,"Insasse "+str(i)+" "+str(item.get("name","leer")))
		var door=hit.cast(origin-Vector3.UP*.66,point-origin,7.)
		check(door.get("person")==null and door.get("node")==c.model,"Karosserie "+str(i))
		var block=hit.cast(origin,point-origin,7.,.1)
		check(block.get("person")==null,"Glas "+str(i))
		if item.get("person")==npc:
			for n in 3:
				var p=hit.cast(origin,point-origin,7.)
				hit.execute(p,false,origin)
			check(npc.dead,"Figur "+str(i))
			check(item.has("fenster"),"Fensterkontakt "+str(i))
		c.model.visible=false
	g.start(true)
	update(2)
	for i in 5:
		g.start(true)
		update(3)
		var c=t.cars.filter(func(m):return m.key==str(i))[0]
		c.align(Vector2(17.,19.08),PI*.5)
		c.model.visible=true
		b.pos=Vector2(7.43,21.)
		b.pitch=-.085
		b.yaw=atan2(b.pos.x-c.pos.x,b.pos.y-c.pos.y)
		t.refresh(b.pos,true)
		var selection=t.nearby_car()
		check(selection==c,"Anhaltesignal "+str(i))
		g.key_press(KEY_E)
		check(c.yielding>0. and not b.driving,"Signal aus Entfernung "+str(i))
		c.speed=0.
		g.key_press(KEY_E)
		check(not b.driving,"Kein Versetzen aus der Ferne "+str(i))
		var blocker=t.lots[3]
		var old=blocker.pos
		var heading=blocker.yaw
		blocker.align(Vector2(12.13,20.11),-.2)
		t.rebuild()
		t.refresh(b.pos,true)
		check(t.nearby_car()!=c,"Verdeckt durch parkendes Auto "+str(i))
		blocker.align(old,heading)
		t.rebuild()
		t.refresh(b.pos,true)
		check(t.nearby_car()==c,"Wieder freie Sicht "+str(i))
		b.dynamic_boxes.append(Rect2(Vector2(12.137,18.),Vector2(.044,5.)))
		check(t.nearby_car()!=c,"Verdeckt hinter Tor "+str(i))
		b.dynamic_boxes.pop_back()
		b.pos=c.pos+b.right(c.yaw)*1.71
		t.refresh(b.pos,true)
		b.dynamic_boxes.append(Rect2(Vector2(13.,17.769),Vector2(7.7,.05)))
		check(t.nearby_car()!=c,"Kein Einstieg durch den Zaun "+str(i))
		b.dynamic_boxes.pop_back()
		g.key_press(KEY_E)
		check(b.driving and t.active==c,"Herangewunken und eingestiegen "+str(i))
		check(t.dismounted.size()==1+int(c.guest_id>0),"Beide Türen frei "+str(i))
		if not t.dismounted.is_empty():
			var a=t.dismounted[0]
			var start:Vector2=a.flat()
			check(c.distance(start)>.3 and c.distance(start)<.95,"Start an der Tür "+str(i))
			var eye:Vector3=b.camera.global_position
			update(35)
			check(b.transfer==0. and eye.distance_to(b.camera.global_position)>.08,"Kamera beim Einstieg "+str(i))
			var steps=0
			if a.emerging:
				check(start.distance_to(a.flat())<.005,"Stehen vor dem ersten Schritt "+str(i))
				while a.emerging and steps<70:
					update(1)
					steps+=1
				check(steps<70 and not a.emerging,"Ausstieg beendet "+str(i))
				update(32)
			check(start.distance_to(a.flat())>.42 and start.distance_to(a.flat())<1.012,"Erster Schritt "+str(i))
			update(260)
			check(not b.road(a.flat(),0.),"Gehweg erreicht "+str(i))
			g.key_press(KEY_E)
			var after=b.camera.position
			update(32)
			check(not b.driving and b.transfer==0. and after.distance_to(b.camera.position)>.17,"Kamera beim Ausstieg "+str(i))
	print("Prüfungen ",score," Fehler ",errors.size())
	g.queue_free()
	await process_frame
	await process_frame
	quit(0 if errors.is_empty() else 1)
