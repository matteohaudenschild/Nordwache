extends SceneTree
# Eigener Wagen an einer Wand. Für den Drehweg zählt die tatsächliche
# Verschiebung der Radnabe bis zum Kontakt, nicht das Tempo nach dem Stoß.
const K=preload("res://code/Kontakt.gd")
const WALL=Rect2(-7.,14.,.12,14.)
const START=Vector2(-11.,20.88)
var b
var passed:=0
var failed:=0
var samples:=0
func _initialize():call_deferred("go")
func check(v:bool,msg:String):
	if v:passed+=1
	else:
		print("FEHLER ",msg)
		failed+=1
func rim(w:Node3D,i:int)->Vector2:
	var right=w.global_basis.x
	return Vector2(right.x,right.z)*(-1. if i<2 else 1.)
func spin(w:Node3D,i:int)->float:
	var right=rim(w,i)
	var up=w.global_basis.y
	return atan2(right.x*up.z-right.y*up.x,up.y)
func wall(key:String,tilt:float,signum:float,angle:float,full:bool):
	b.select_car(key)
	b.car_pos=START
	b.car_angle=-PI*.5+tilt+(PI if signum<0. else .0)
	b.enter()
	b.cockpit=false
	b.motor.gear=-1 if signum<0. else 1
	b.speed=(10.61 if signum>0. else 5.1)*signum
	b.commands=Vector2(angle,signum if full else 0.)
	b.update_visuals()
	b.update_view(.0)
	var positions=[]
	var angles=[]
	var dirs=[]
	for i in 4:
		var w=b.wheels[i]
		positions.append(b.plane(w.global_position))
		angles.append(spin(w,i))
		dirs.append(rim(w,i))
	var worst:=0.
	var before:=0.
	var when:=0
	var hard:=0
	var travel:=.0
	var nearest:=INF
	var variation:=.0
	var heading:=.0
	var base:=.0
	var r=120.
	for j in 362:
		var pos=b.car_pos
		var yaw=b.car_angle
		var prior:Vector2=b.motor.drive_unit.speed_delta
		b.step(1./r)
		var tip=K.reach(b.right(b.car_angle),b.forward(b.car_angle),b.motor.half_width,b.motor.half_length,b.motor.radii,Vector2.RIGHT)
		nearest=minf(nearest,WALL.position.x-b.car_pos.x-tip)
		if b.collided:hard+=1
		var travel_at:float=pos.distance_to(b.car_pos)
		travel+=travel_at
		if j>250:
			variation+=travel_at
			heading+=absf(angle_difference(yaw,b.car_angle))
			base=maxf(base,absf(b.speed))
		for i in 4:
			var w=b.wheels[i]
			var p=b.plane(w.global_position)
			var a=spin(w,i)
			var side=rim(w,i)
			var f:Vector2=(dirs[i]+side).normalized().orthogonal()
			var used=angle_difference(angles[i],a)
			var covered:float=(p-positions[i]).dot(f)
			# Die angetriebene Vorderachse läuft um das Integral ihres
			# Umfangsschlupfs weiter, die Hinterräder rollen frei.
			var drive=.0
			if i%2==0 and b.motor.drive_unit.pull>.0:
				drive=.5*(prior[i>>1]+b.motor.drive_unit.speed_delta[i>>1])*signum/r
			var slip=absf(used*b.motor.radius+covered+drive)*r
			if hard==0:before=maxf(before,slip)
			if slip>worst:
				worst=slip
				when=j
			positions[i]=p
			angles[i]=a
			dirs[i]=side
			samples+=1
	var title="%s %d %.3f %.3f %s"%[key,int(signum),tilt,angle,"Gas" if full else "frei"]
	if OS.get_cmdline_user_args().has("alle") or key=="dienst":
		print("%s · Drehfehler %.5f vor %.5f bei %d Ticks, Abstand %.4f, Weg %.3f, zuletzt %.4f/%.3f, v %.4f, Treffer %d"%[title,worst,before,when,nearest,travel,variation,rad_to_deg(heading),base,hard])
	check(worst<.003,title+" Abrollweg")
	check(absf(nearest)<.001,title+" Anschlag")
	check(hard==1,title+" ein Aufprall")
	if tilt==.0 and angle==.0:
		check(variation<.002 and heading<.001 and base<.002,title+" Stillstand bei anliegendem Stoßfänger")

func go():
	var g=load("res://code/Spiel.gd").new()
	g.test_only=true
	root.add_child(g)
	seed(78)
	b=g.b
	b.test_commands=true
	g.start(true)
	b.obstacles.clear()
	b.dynamic_boxes.clear()
	b.dynamic_boxes.append(WALL)
	b.build_grid()
	b.walkers.clear()
	b.street_cars.clear()
	b.guest_pos=Vector2(500.,500.)
	for id in ["dienst","0","1","2","3","4"]:
		for s in [1.,-1.]:
			wall(id,0.,s,0.,true)
			wall(id,.29,s,.0,false)
			wall(id,-.19,s,.63,false)
			wall(id,.115,s,.232,true)
	print("Radkontakt ",passed," bestanden · ",failed," Fehler · ",samples," Radmessungen")
	g.queue_free()
	await process_frame
	await process_frame
	quit(0 if failed==0 and passed==156 and samples==69504 else 1)
