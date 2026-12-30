extends SceneTree
# Tasten und Controller getrennt, gleichzeitig und überkreuz testen.
var g
var b
var failures:=0
var checks:=0
func _initialize():call_deferred("go")
func expect(ok:bool,msg:String):
	checks+=1
	if not ok:
		failures+=1
		print("FEHLER ",msg)
func code(idx,pressed:bool):
	var e=InputEventKey.new()
	e.keycode=idx
	e.physical_keycode=idx
	e.pressed=pressed
	Input.parse_input_event(e)
func axis(idx,x):
	var e=InputEventJoypadMotion.new()
	e.device=14
	e.axis=idx
	e.axis_value=x
	g._input(e)
func step(n:int,rate:float):
	for j in n:b.step(1./rate)

func both(rate:float,signum:int,layout:int,level:float)->float:
	var start:=Vector2(-3.,20.88)
	b.reset()
	b.car_pos=start
	b.car_angle=-PI*.5
	b.free_mode=true
	b.enter()
	b.handbrake=false
	b.speed=signum*4.8
	b.motor.gear=signum
	var label="%d Hz %d Anordnung %d Druck %.2f " % [int(rate),signum,layout,level]
	var w=1. if signum>0 else level
	var s=1. if signum<0 else level
	if layout in [0,2]:code(KEY_W,true)
	else:axis(JOY_AXIS_TRIGGER_RIGHT,w)
	if layout in [0,3]:code(KEY_S,true)
	else:axis(JOY_AXIS_TRIGGER_LEFT,s)
	Input.flush_buffered_events()
	step(roundi(.267*rate),rate)
	var first:float=absf(b.speed)
	var lamps:bool=b.slowing
	expect(lamps and first<4.2 and b.throttle==0.,label+"Bremse hat Vorrang")
	step(roundi(1.724*rate),rate)
	var covered=start.distance_to(b.car_pos)
	if rate==60.:print(label,"v ",first," nach Halt ",b.speed," Licht ",lamps," Weg ",covered)
	expect(absf(b.speed)<.002 and b.motor.gear==signum,label+"Hält den gewählten Gang")
	expect(b.motor.reverse_wait==.0 and b.slowing,label+"Kein Zählen zum Richtungswechsel")
	if signum<0:
		code(KEY_W,false)
		axis(JOY_AXIS_TRIGGER_RIGHT,.0)
	else:
		code(KEY_S,false)
		axis(JOY_AXIS_TRIGGER_LEFT,.0)
	Input.flush_buffered_events()
	step(roundi(.48*rate),rate)
	expect(b.speed*signum>.48 and not b.slowing,label+"Lösen")
	code(KEY_W,false)
	code(KEY_S,false)
	axis(JOY_AXIS_TRIGGER_RIGHT,.0)
	axis(JOY_AXIS_TRIGGER_LEFT,.0)
	Input.flush_buffered_events()
	return covered

func go():
	g=load("res://code/Spiel.gd").new()
	g.test_only=true
	root.add_child(g)
	seed(32)
	b=g.b
	g.start(true)
	for rate in [30.,60.,120.]:
		for dir in [1,-1]:
			var reference=both(rate,dir,0,1.)
			for layout in [1,2,3]:
				expect(absf(both(rate,dir,layout,1.)-reference)<.04,"Bremsweg wie Tastatur")
			var half=both(rate,dir,1,.54)
			expect(half>reference*1.52 and half<reference*2.08,"Analoger Bremsweg")
	print("Pedale ",checks-failures," bestanden · ",failures," Fehler")
	g.queue_free()
	await process_frame
	await process_frame
	quit(0 if failures==0 else 1)
