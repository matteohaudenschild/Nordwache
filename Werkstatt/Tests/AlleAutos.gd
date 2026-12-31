extends SceneTree
const LABEL=preload("res://code/Kennzeichen.gd")
var g
var b
var s
var t
var errors=[]
var active=0
var walk=0
var transit=0

func _initialize():
	call_deferred("go")
func approach(car)->bool:
	for side in [-1,1]:
		for longitudinal in [.242,-.302,.684,-.863,1.204]:
			for radius in [1.587,1.816,1.394,2.1]:
				b.pos=car.pos+b.right(car.yaw)*side*radius+b.forward(car.yaw)*longitudinal
				b.yaw=atan2(b.pos.x-car.pos.x,b.pos.y-car.pos.y)
				b.pitch=-.19
				t.refresh(b.pos,true)
				if not b.space(b.pos,.301):continue
				var action=s.prompt()
				if t.nearby_car()!=car or action.is_empty() or action[0]!="car":continue
				return true
	return false
func frames(n:int):
	for j in n:g._physics_process(1./60.)
func attempt(car):
	g.start(true)
	frames(1)
	if not approach(car):
		errors.append("Keine freie Tür bei "+str(car.serial)+" "+str(car.pos))
		return
	if car in t.cars:
		if not car.stopped():
			g.key_press(KEY_E)
			if car.yielding<=0.:
				errors.append("Anhalten "+str(car.serial))
				return
			# Bis zum tatsächlichen Stillstand prüfen, auch bei einer
			# früh erteilten Aufforderung auf freier Fahrbahn.
			for j in 298:
				if car.speed<.0001:break
				frames(1)
			if not car.stopped() or not approach(car):
				errors.append("Anfahrt "+str(car.serial)+" "+str(car.pos))
				return
		transit+=1
	else:walk+=1
	g.key_press(KEY_E)
	if not b.driving or t.active!=car:
		errors.append("Übernahme "+str(car.serial)+" "+str(car.pos))
		return
	var id=LABEL.SERVICE if car==t.selection else LABEL.label(LABEL.digits(car.serial))
	if b.body.get_surface_override_material(0)!=car.finish.body or car.finish.registration!=id:
		errors.append("Fahrzeugkennung nach Übernahme "+str(car.serial))
	active+=1
	var before=b.car_pos
	b.commands=Vector2.ZERO
	frames(8)
	if b.car_pos.distance_to(before)>.164:
		errors.append("Federung "+str(car.serial)+" "+str(before)+" -> "+str(b.car_pos))
	g.key_press(KEY_E)
	if b.driving:
		errors.append("Aussteigen "+str(car.serial)+" "+str(b.car_pos))
	elif not b.space(b.pos,.24):
		errors.append("Tür blockiert "+str(car.serial)+" "+str(b.pos))
func go():
	g=load("res://code/Spiel.gd").new()
	g.test_only=true
	root.add_child(g)
	seed(9473)
	b=g.b
	s=g.s
	t=s.traffic
	b.test_commands=true
	b.commands=Vector2.ZERO
	g.start(true)
	frames(1)
	var list=t.lots+t.cars
	print("PARK ",t.lots.size()," STRASSE ",t.cars.size()," SUMME ",list.size())
	for car in list:attempt(car)
	if active!=list.size() or walk!=t.lots.size() or transit!=t.cars.size():errors.append("Zähler")
	for line in errors:print("FEHLER ",line)
	print("Plätze ",walk," Unterwegs ",transit," E ",active," Ausnahmen ",errors.size())
	quit(0 if errors.is_empty() else 1)
