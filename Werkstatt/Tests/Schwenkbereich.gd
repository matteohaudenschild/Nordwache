extends SceneTree
# Türwinkel, Bewegung gegen Nachbarwagen und tatsächliche Spielereingaben.
var g
var b
var k
var t
var s
var n:=0
var bad:=0
var runs:=0
var min_stop:=INF
var max_stop:=.0
var shadow_error:=.0
var sound=[]
var shadow_points:=0
const LEAF=preload("res://code/Tuerraum.gd")

func _initialize():call_deferred("go")
func check(v:bool,msg:String):
	if v:n+=1
	else:
		print("FEHLER ",msg)
		bad+=1

func stand(c,sign_x:float,r:=2.147,along:=-.642):
	var own=c==t.active
	var dir=b.right(b.car_angle if own else c.yaw)*sign_x
	var axis=b.forward(b.car_angle if own else c.yaw)
	b.pos=(b.car_pos if own else c.pos)+dir*r+axis*along
	b.yaw=atan2(dir.x,dir.y)
	b.pitch=-.337
	b.altitude=b.support(b.pos,.282)
	b.update_view(.0)

func step(dt:float,seconds:float):
	for j in roundi(seconds/dt):
		b.step(dt)
		runs+=1

func shadow(c,side,tag):
	var pair=b.door_shadows
	var id=0 if c.key=="dienst" else int(c.key)
	var a=c.finish.swing[int(side>.0)]
	check(pair.slot==1 and pair.lights[0].visible and pair.contacts[0].visible,tag+"Schatten sichtbar")
	var pose=b.body.global_transform if c==t.active else c.model.global_transform
	var at=Vector3(c.finish.joint.x*side,.0,c.finish.joint.y)
	var shape=pair.lights[0]
	check(shape.mesh==k.flotte.doors[id][int(side>.0)],tag+"Türseite")
	if not shape.mesh:return
	var pts:PackedVector3Array=shape.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for p in pts:
		var expected=pose*(at+(p-at).rotated(Vector3.UP,side*a))
		shadow_error=maxf(shadow_error,expected.distance_to(shape.to_global(p)))
		shadow_points+=1
	check(shadow_error<.000021,tag+"Schatten beim Schwenken")
	var light=k.sun.shadow_enabled
	k.sun.shadow_enabled=false
	pair.render(b)
	check(not shape.visible and pair.contacts[0].visible,tag+"ohne direktes Licht")
	k.sun.shadow_enabled=light
	pair.render(b)

func basics():
	g.start(true)
	g._physics_process(1./60.)
	var c=t.active
	stand(c,-1.)
	t.refresh(b.pos,true)
	var panel=s.prompt()
	s.tone.connect(func(key):
		if key in ["griff","schloss"]:sound.append(key)
	)
	check(panel.size()>=4 and panel[3]=="door","Türhinweis am Dienstwagen "+str(panel))
	g.key_press(KEY_C)
	check(b.entry.held and b.entry.opening and b.entry.door.side<0.,"C öffnet die linke Tür")
	step(1./60.,.84)
	check(c.finish.swing.x>1.04 and c.finish.swing.y==.0,"Tür geht auf "+str(c.finish.swing))
	var rot=c.finish.body.get_shader_parameter("tueren")
	check(rot.y<-.8 and rot.w==.0 and c.finish.window.get_shader_parameter("tueren")==rot,"Lack und Fenster folgen der Tür")
	panel=s.prompt()
	check(panel.size()>=4 and panel[3]=="close","Hinweis zum Schließen "+str(panel))
	g.key_press(KEY_C)
	step(1./60.,.89)
	check(not b.entry.held and c.finish.swing==Vector2.ZERO,"C schließt wieder")
	check(sound==["griff","schloss"],"Türgeräusche "+str(sound))
	check(b.door_shadows.slot==0,"Kein offener Türschatten")
	# Direkt an der Außenhaut stehen. Der Schwenkbereich berührt
	# die Spielfigur und darf diese weder versetzen noch einklemmen.
	stand(c,-1.,1.24,.02)
	var before=b.pos
	g.key_press(KEY_C)
	step(1./60.,.916)
	check(b.entry.held and b.entry.blocked==2 and b.pos.distance_to(before)<.0008 and c.finish.swing.x<.18,"Klemmschutz beim Öffnen "+str([b.entry.blocked,b.pos.distance_to(before),c.finish.swing]))
	stand(c,-1.)
	step(1./60.,.922)
	check(c.finish.swing.x>1.08,"Freigabe nach Zurücktreten")
	stand(c,-1.,1.51,-.18)
	var spot=b.pos
	g.key_press(KEY_C)
	step(1./60.,.926)
	check(b.entry.held and b.entry.blocked==2 and b.pos.distance_to(spot)<.001 and c.finish.swing.x>.18,"Klemmschutz beim Schließen "+str([b.entry.blocked,b.pos.distance_to(spot),c.finish.swing]))
	stand(c,-1.)
	step(1./60.,.922)
	check(c.finish.swing==Vector2.ZERO,"Nach Spieler wieder zu")
	g.key_press(KEY_C)
	step(1./60.,.817)
	var door=b.entry.door
	var norm=door.normal
	var from=door.centre+norm*.586
	b.pos=from
	b.yaw=atan2(norm.x,norm.y)
	b.commands=Vector2.DOWN
	step(1./60.,.225)
	b.commands=Vector2.ZERO
	check((b.pos-door.centre).dot(norm)>.362 and b.pos.distance_to(from)>.06 and not b.entry.near(b.pos,.282),"Spieler stößt an Tür "+str([(b.pos-door.centre).dot(norm),b.pos.distance_to(from)]))
	g.start(true)
	check(c.finish.swing==Vector2.ZERO and not b.entry.held,"Schichtwechsel")
	stand(c,1.)
	t.refresh(b.pos,true)
	var e=InputEventJoypadButton.new()
	e.device=14
	e.button_index=JOY_BUTTON_X
	e.pressed=true
	g._input(e)
	e.pressed=false
	g._input(e)
	check(b.entry.held and b.entry.door.side>.0,"X öffnet die Beifahrertür")
	b.pad.preferred=false
	b.entry.reset()

func obstacle(c,side,rate):
	var tag=str([c.key,side,rate])+" "
	var dt=1./rate
	b.entry.reset()
	b.velocity=Vector2.ZERO
	b.walkers.clear()
	b.street_cars.clear()
	b.dynamic_boxes.clear()
	b.car_pos=Vector2(-16.,22.74)
	b.car_angle=-PI*.5
	c.align(b.car_pos,b.car_angle)
	stand(c,side,2.14,-.502 if c.key!="4" else .19)
	var dir=b.right(b.car_angle)*side
	var point=b.car_pos+dir*(c.width+.615)
	var wall=Rect2(point-Vector2(1.91,.068),Vector2(3.82,.136))
	b.dynamic_boxes.append(wall)
	var request=b.entry.toggle(b,c)
	check(request,tag+"Tür gewählt")
	step(dt,.9)
	var d=b.entry.door
	if not request:return
	shadow(c,side,tag)
	var stop=d.angle
	min_stop=minf(min_stop,stop)
	max_stop=maxf(max_stop,stop)
	check(stop>.19 and stop<1.014 and b.entry.blocked==1,tag+"Wand "+str(stop))
	check(not d.rect(b,wall),tag+"vor Hindernis")
	d.pose(stop+.0014)
	check(d.rect(b,wall),tag+"höchstens 1,4 mrad Luft")
	d.pose(stop)
	b.dynamic_boxes.clear()
	step(dt,.913)
	check(d.angle>1.05,tag+"weiter nach Freigabe")
	shadow(c,side,tag)
	var other=t.lots.filter(func(a):return a!=c and a.key=="0")[0]
	var loc=other.pos
	var angle=other.yaw
	other.align(b.car_pos+dir*(c.width+.613+other.width),b.car_angle)
	b.street_cars.append(other)
	b.entry.reset()
	stand(c,side,c.width+.306,-(c.finish.joint.y+d.length*2.+.665))
	check(b.space(b.pos,.282),tag+"zwischen zwei Wagen")
	check(b.entry.toggle(b,c),tag+"Nachbar")
	step(dt,.964)
	check(b.entry.blocked==1 and d.angle>.12 and d.angle<1.04 and d.collision(b)==0,tag+"Nachbar hält Tür an "+str([d.angle,b.entry.blocked,d.collision(b),b.pos]))
	other.align(loc,angle)
	b.street_cars.clear()
	b.entry.reset()

func garage():
	for name in ["dienst","0","1","2","3","4"]:
		var list=t.lots.filter(func(m):return m.key==name)
		if list.is_empty():
			list=t.cars.filter(func(m):return m.key==name)
			list[0].stationary=true
			list[0].speed=.0
		var car=list[0]
		if car!=t.active:
			check(t.switch_to(car),"Wechsel "+name)
		for side in [-1.,1.]:
			for rate in [30.,60.,144.]:obstacle(car,side,rate)
		check(car.finish.swing==Vector2.ZERO,"Zurücksetzen "+name)
	g.start(true)
	b.car_angle=-PI*.5
	b.car_pos=s.TRUCK_GATE+Vector2(.0,1.937)
	t.active.align(b.car_pos,b.car_angle)
	stand(t.active,-1.,2.14,-.68)
	b.dynamic_boxes.clear()
	b.street_cars.clear()
	b.walkers.clear()
	check(b.entry.toggle(b,t.active),"Zufahrt")
	step(1./60.,.944)
	stand(t.active,-1.,2.927,-.693)
	check(s.gate_occupied(true) and not b.touches_car(s.TRUCK_GATE,.416) and b.entry.occupies(b,Rect2(s.TRUCK_GATE-Vector2(3.46,.415),Vector2(6.92,.83))),"Zufahrt durch Tür belegt "+str(b.entry.door.angle))
	b.entry.reset()

func go():
	g=load("res://code/Spiel.gd").new()
	g.test_only=true
	root.add_child(g)
	seed(86)
	b=g.b
	s=g.s
	t=s.traffic
	k=g.k
	b.test_commands=true
	b.commands=Vector2.ZERO
	basics()
	garage()
	print("%d Schattenpunkte · größte Abweichung %.4f mm"%[shadow_points,shadow_error*1000.])
	print("%d Physikschritte · Winkel %.5f bis %.5f rad"%[runs,min_stop,max_stop])
	print("Schwenkbereich ",n," bestanden · ",bad," Fehler")
	g.queue_free()
	await process_frame
	await process_frame
	quit(1 if bad>0 else 0)
