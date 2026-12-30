extends SceneTree
# Hauptscheinwerfer, Bremslicht, Hindernisse und Fahrzeugwechsel.
var score:=0
var problems:=0
func _initialize():call_deferred("go")
func check(v:bool,msg:String):
	if v:score+=1
	else:
		print("FEHLER ",msg)
		problems+=1
func go():
	var g=load("res://code/Spiel.gd").new()
	g.test_only=true
	root.add_child(g)
	seed(86)
	var b=g.b
	var k=g.k
	var t=g.s.traffic
	b.test_commands=true
	b.commands=Vector2.ZERO
	g.start(true)
	g._physics_process(1./60.)
	var all=t.cars
	var c=all[0]
	var z=all[4]
	t.cars=[c,z]
	t.nearby.clear()
	b.car_pos=Vector2(-18.,21.)
	var origin=Vector2(-6.,19.04)
	c.align(origin,-PI*.5)
	c.model.visible=true
	z.align(origin+Vector2(8.,0.),-PI*.5)
	z.model.visible=true
	c.braking=false
	k.wetter.regen=false
	k.set_time(0.)
	t.detail_for(c,64.,1./60.)
	var light=c.road_light
	check(not light.visible and not c.front_lights.visible,"Lichtfläche tagsüber aus")
	k.set_time(1.)
	t.detail_for(c,64.,1./60.)
	check(light.visible and c.front_lights.visible,"Abblendlicht in der Nacht")
	check(absf(light.reach.y-(8.-z.extent))<.002,"Licht reicht bis zum stehenden Wagen")
	z.align(origin+Vector2(8.,0.),0.)
	for i in 4:t.detail_for(c,64.,1./60.)
	check(absf(light.reach.y-(8.-z.width))<.002,"Seitlich begrenzte Lichtfläche")
	z.align(origin+Vector2(8.,3.68),PI*.5)
	for i in 4:t.detail_for(c,64.,1./60.)
	check(light.reach.y>=18.99,"Gegenfahrbahn bleibt getrennt")
	var gate=Rect2(origin+Vector2(5.,-2.7),Vector2(.16,5.4))
	b.dynamic_boxes.append(gate)
	for i in 4:t.detail_for(c,64.,1./60.)
	check((light.reach-Vector3(5.,5.,5.)).length()<.001,"Geschlossene Schranke")
	b.dynamic_boxes.pop_back()
	c.braking=true
	k.wetter.regen=true
	k.set_time(1.)
	t.detail_for(c,64.,1./60.)
	check(light.last==Vector4(1.,1.,1.,1.),"Bremsen auf nasser Straße")
	t.detail_for(c,3420.,1./60.)
	check(not light.visible,"Fernstufe schaltet ab")
	t.cars=all
	k.wetter.regen=true
	g.day=0
	g.start(true)
	check(b.lights,"Auch beim Schichtstart im Regen ist das Licht an")
	b.enter()
	b.lights=true
	b.handbrake=false
	b.slowing=false
	k.wetter.regen=true
	k.set_time(0.)
	for id in ["dienst","0","1","2","3","4"]:
		b.select_car(id)
		b.speed=4.
		b.motor.gear=1
		b.update_visuals()
		var on=b.road_light
		check(on.key==id and on.visible and on.last.w==0.,"Abblendlicht "+id)
		check(is_equal_approx(on.mat.get_shader_parameter("vorne").x,k.flotte.OPTIK[id].x),"Leuchtenabstand "+id)
		b.speed=-1.3
		b.motor.gear=-1
		b.update_visuals()
		check(on.last.w==2.,"Rückfahrscheinwerfer "+id)
		b.slowing=true
		b.update_visuals()
		check(on.last.w==3.,"Bremslicht beim Rückwärtsfahren "+id)
		b.slowing=false
	print("Fahrlicht ",score," bestanden · ",problems," Fehler")
	g.queue_free()
	await process_frame
	await process_frame
	quit(0 if problems==0 and score==33 else 1)
