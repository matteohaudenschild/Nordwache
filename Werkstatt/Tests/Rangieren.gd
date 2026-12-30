extends SceneTree
# Abstände vom jeweiligen Stoßfänger, Instrumente, Fahrzeug- und Gangwechsel.
const TYPES=["dienst","0","1","2","3","4"]
var score:=0
var problems:=0
var b
var o
var display
var label:=""
func _initialize():call_deferred("go")
func check(v:bool,msg:String):
	if v:score+=1
	else:
		print("FEHLER ",label," ",msg)
		problems+=1

func target(distance:float,across:=0.,ahead:=true):
	var length=(b.motor.half_length+distance+.234)*(1. if ahead else -1.)
	b.walkers.clear()
	b.walkers.append(b.car_pos+Vector2(length,across))
	o.update(b,.1)

func trial(id:int):
	label=TYPES[id]
	b.select_car(label)
	b.car_pos=Vector2(-16.,19.08)
	b.car_angle=-PI*.5
	b.enter()
	b.cockpit=true
	b.motor.gear=3
	b.motor.rpm=2658.
	b.speed=12.35
	b.update_visuals()
	var gauge=b.k.materials.instrumente
	var suffix="" if not id else label
	check(b.seats.mesh==b.k.meshes["cockpit"+suffix] and b.steering.mesh==b.k.meshes["lenkrad"+suffix],"eigener Innenraum")
	check(gauge.get_shader_parameter("modell")==id,"eigene Skalen")
	check(b.needles[0].visible==(id!=3) and b.needles[1].visible==(id!=3),"Zeiger")
	check(gauge.get_shader_parameter("tempo")==44. and gauge.get_shader_parameter("stufe")==3.,"Tempo und Gang")
	check(gauge.get_shader_parameter("messwerte").distance_to(Vector2(2658.,44.46))<.001,"Drehzahl und Tachowert")
	target(.22)
	check(not o.front and not o.scan_front and o.closest==5.,"in Fahrt keine Rangierwarnung")
	b.speed=2.61
	target(.21)
	check(not o.scan_front,"obere Geschwindigkeitsschwelle")
	b.speed=.62
	var side=b.motor.half_width*.7
	target(.36,-side)
	check(o.front and display.get_shader_parameter("vorne"),"vordere Anzeige aktiv")
	check(absf(o.range_left-.36)<.001 and o.range_right>3.5,"Sensor links")
	target(.58,side)
	check(absf(o.range_right-.58)<.001 and o.range_left>3.5,"Sensor rechts")
	target(.97)
	check(absf(o.range_center-.97)<.001 and o.range_right>3.5 and o.range_left>3.5,"Sensor Mitte")
	check(display.get_shader_parameter("abstand").distance_to(Vector3(5.,.97,5.))<.001,"drei getrennte Zonen")
	b.speed=2.69
	target(1.81)
	check(o.front,"Warnung flackert nicht an der Schwelle")
	target(2.11)
	check(not o.front and not display.get_shader_parameter("vorne"),"frei rangiert")
	target(1.81)
	check(not o.front,"Abstand zum Wiedereinschalten")
	b.speed=1.
	target(1.38)
	check(o.front,"neue Warnung")
	b.speed=3.12
	o.update(b,.1)
	check(not o.scan_front and not o.front and o.closest==5.,"Warnung erlischt beim Anfahren")
	b.speed=0.
	b.handbrake=true
	b.update_visuals()
	check(gauge.get_shader_parameter("stufe")==0.,"Parkstellung")
	b.handbrake=false
	b.motor.gear=1
	b.walkers.clear()
	var gate=Rect2(b.car_pos+Vector2(b.motor.half_length+.27,-2.),Vector2(.16,4.))
	b.dynamic_boxes.append(gate)
	o.update(b,.1)
	check(o.front and display.get_shader_parameter("abstand").distance_to(Vector3.ONE*.27)<.001,"Schranke über alle drei Zonen")
	b.motor.lock=.32
	b.motor.gear=-1
	b.speed=-.47
	b.update_visuals()
	o.update(b,.02)
	check(o.previous and not o.front and display.get_shader_parameter("zurueck") and not display.get_shader_parameter("vorne"),"Rückfahrkamera hat Vorrang")
	check(o.closest>3.5,"Schranke vorne ignoriert")
	check(gauge.get_shader_parameter("stufe")==-1. and gauge.get_shader_parameter("tempo")==2.,"R und absoluter Tachowert")
	var size=Vector3(b.motor.half_width,b.motor.wheelbase,b.motor.half_length+.08-b.motor.rear_dist)
	check(display.get_shader_parameter("abmessungen").distance_to(size)<.001,"Spurweite und Überhang")
	check(absf(display.get_shader_parameter("lenkung")-.32)<.001,"Hilfslinien folgen der Lenkung")
	b.dynamic_boxes.pop_back()
	target(.41,-side,false)
	check(absf(o.range_left-.41)<.001 and o.range_right>3.5,"Sensor hinten links")
	target(.32,side,false)
	check(absf(o.range_right-.32)<.001 and o.range_left>3.5,"Sensor hinten rechts")
	b.speed=0.
	if id%2==0:
		b.motor.gear=1
		target(.61)
	check(b.leave()=="" and not o.front and not o.scan_front and not o.previous and o.closest==5.,"Ausstieg löscht beide Anzeigen")
	b.walkers.clear()

func go():
	var g=load("res://code/Spiel.gd").new()
	g.test_only=true
	root.add_child(g)
	seed(86)
	b=g.b
	o=b.optics
	display=g.k.materials.bordfunk
	b.test_commands=true
	b.commands=Vector2.ZERO
	g.start(true)
	g._physics_process(1./60.)
	b.street_cars=[]
	b.walkers.clear()
	b.dynamic_boxes.clear()
	b.guest_pos=Vector2(500.,500.)
	var chart=g.navigator
	check(chart.trip(0.)=="0 m" and chart.trip(6.7)=="7 m","Meteranzeige")
	check(chart.trip(999.49)=="999 m" and chart.trip(999.51)=="1,00 km" and chart.trip(1239.)=="1,24 km","Kilometeranzeige")
	for i in TYPES.size():trial(i)
	print("Rangieren ",score," bestanden · ",problems," Fehler")
	g.queue_free()
	await process_frame
	await process_frame
	quit(0 if problems==0 and score==164 else 1)
