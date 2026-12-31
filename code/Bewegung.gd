extends Node3D
const JOUNCE=preload("res://code/Federweg.gd")
# Positionen in der Draufsicht liegen in der XZ-Ebene. Längen in Metern.
const PARK=preload("res://code/Parkstand.gd")
var settle_time:=.0
var door_shadows=preload("res://code/Tuerschatten.gd").new()
var dashboard=preload("res://code/Armaturen.gd").new()
var panel:MeshInstance3D
var boarding=preload("res://code/Umstieg.gd").new()
var entry=preload("res://code/Einstieg.gd").new()
var stride_path=preload("res://code/Fussweg.gd").new()
const ROAD=preload("res://code/Fahrgrund.gd")
const STEP=.157
var terrain_lag:=.0
const CONTACT=preload("res://code/Kontakt.gd")
const SPAWN=Vector2(2.59,21.32)
const STELLPLATZ=Vector2(8.43,16.31)
const VEHICLE_RADIUS=.897
const PHILIPP=Vector2(12.16,8.48)
var k
var motor=preload("res://code/Fahrwerk.gd").new()
var traffic
var traces=preload("res://code/Radrillen.gd").new()
var car_key:="dienst"
var fov_offset:=0
var shake:=2
var steer_speed:=100
var invert:=false
var body_shell:=Node3D.new()
var parked_keys=[]
var driver
var driver_hold:=0.
var previous_pos:=SPAWN
var previous_angle:=-PI*.5
var previous_height:=0.
var last_place:=STELLPLATZ
var look_grace:=0.
var coyote:=0.
var indicators=preload("res://code/Blinker.gd").new()
var optics=preload("res://code/Fahrblick.gd").new()
var chase_dist:=5.82
var chase_angle:=-PI*.5
var previous_bob:=0.
var graphics_track:=false
# Die Physik läuft unabhängig von der Monitorfrequenz. Diese Werte stammen
# alle aus demselben vorigen Zustand, einschließlich der Innenansicht.
var previous_chase:=0.
var previous_range:=0.
var previous_tilt:=Vector3.ZERO
var previous_nudge:=Vector2.ZERO
var previous_lock:=0.
var previous_rack:=.0
var previous_wipe:=0.
var previous_spin:=PackedFloat32Array([0.,0.,0.,0.])
var previous_lift:=PackedFloat32Array([0.,0.,0.,0.])
var previous_pressure:=PackedFloat32Array([.0082,.0082,.0082,.0082])
var previous_needles:=Vector2.ZERO
const RIM=preload("res://code/Lenksaeule.gd")
const TRANSFER:=.394
var transfer:=0.
var door_side:=-1.
var last_visual_mode:=0
var view_distance:=0.
var last_launch:=0.
var camera:=Camera3D.new()
var torch:=SpotLight3D.new()
var car:=Node3D.new()
var floor_shadow=preload("res://code/Bodenschatten.gd").new()
var exterior_shadow:MeshInstance3D
var body:MeshInstance3D
var brake_lights:MeshInstance3D
var seat_delta:=Vector3.ZERO
var lamp_halos:MeshInstance3D
var road_light=preload("res://code/Fahrlicht.gd").new()
var speed_display:=-1
var gear_display:=-10
var lamp_display:=-1
var seats:MeshInstance3D
var mirrors:=SubViewport.new()
var rear_cam:=Camera3D.new()
var mirror_touch=preload("res://code/Spiegelkontakt.gd").new()
var flanks=preload("res://code/Spiegelpaar.gd").new()
var mirror_wait:=0.0
var hands=[]
var gloves=[]
var sleeves=[]
var last_grip:=INF
var last_release:=.0
var needles=[]
var cabin_quality:=1
var windshield:MeshInstance3D
var wipers=[]
var sweep:=.0
var sweep_index:=0
var previous_sweep_index:=0
var rain_time:=.0
var rain_flow:=Vector4.ZERO
var rain_delta:=Vector4.ZERO
var rain_tick:=.0
var wiper_base=Basis(Vector3.RIGHT,.977)
var last_drop:=-1.
var steering:MeshInstance3D
var beams:=SpotLight3D.new()
var wheels: Array[MeshInstance3D]=[]
var pos:=SPAWN
var car_pos:=STELLPLATZ
var yaw:=-.304
var pitch:=-.045
var car_angle:=-PI*.5
var driving:=false
var cockpit:=true
var speed:=0.0
var steer:=0.0
var turn_wheel:=0.0
var handbrake:=false
var lights:=false
var torch_on:=false
var car_look:=0.0
var car_pitch:=0.0
var look_delay:=0.0
var walk_amount:=0.0
var walk_phase:=0.0
var odometer:=0.0
var step_count:=0
var throttle:=0.
var slowing:=false
var sens:=1.0
var dynamic_boxes: Array[Rect2]=[]
var walkers:Array[Vector2]=[]
var guest_pos:=Vector2(500,500)
var obstacles: Array[Rect2]=[]
var collided:=false
var auto_stop:=0.0
var collision_timer:=0.0
var paused:=false
var zoom:=false
var free_mode:=false
var stop_cause:=""
var pad=preload("res://code/Gamepad.gd").new()
var test_commands:=false
var commands:=Vector2.ZERO
var hide_hands:=false
# Straßenachsen der erfundenen Stadt. Der Kanal wird an vier Stellen überquert.
const XS=[-220.,-123.,-33.,33.,123.,220.]
const ZS=[-198.,-116.,-33.16,20.88,98.,174.,248.]
const BRIDGES=[-220.,-123.,33.,220.]
const CITY=Rect2(-231.,-209.,462.,468.)
const CELL=12.0
const SCHRITT=2.88
const SPRINT=6.55
const GRAVITY=19.75
var grid:Dictionary={}
var altitude:=0.
var upspeed:=0.
var grounded:=true
var landing:=0.
var jump_buffer:=0.
var run_amount:=0.
var run_held:=false
var duck_held:=false
var bend:=.0
var duck:=.0
const DIP=.541
var velocity:=Vector2.ZERO
var land_count:=0
var aim_kick:=0.
var aim_yaw:=0.
var armed:=false
var aim_ready:=false
var crouch:=0.
var street_cars=[]
var parked_list=[]
var district_camera:=false
func build_grid():
	grid.clear()
	for i in obstacles.size():
		var rect=obstacles[i].grow(1.13)
		var a=Vector2i((rect.position/CELL).floor())
		var z=Vector2i((rect.end/CELL).floor())
		for y in range(a.y,z.y+1):
			for x in range(a.x,z.x+1):
				var tile=Vector2i(x,y)
				if not tile in grid:grid[tile]=[]
				grid[tile].append(i)

func support(p:Vector2,r:float) -> float:
	var floor_y=ROAD.level(p)
	var tile=Vector2i((p/CELL).floor())
	for i in grid.get(tile,[]):
		if i<k.heights.size() and k.heights[i]<=.873 and in_box(p,r,obstacles[i]):
			floor_y=maxf(floor_y,k.heights[i])
	return floor_y

func reset_walk():
	coyote=0.
	altitude=0.
	terrain_lag=.0
	upspeed=0.
	landing=0.
	jump_buffer=0.
	grounded=true
	land_count=0
	run_amount=0.
	walk_amount=0.
	aim_kick=0.
	aim_yaw=0.
	velocity=Vector2.ZERO
	run_held=false
	duck_held=false
	pad.crouched=false
	bend=.0
	duck=.0

func jump():
	if not driving:
		pad.crouched=false
		jump_buffer=.116

func road(p:Vector2,r:float)->bool:
	if p.x< -226.+r or p.x>226.-r or p.y< -204.+r or p.y>254.-r:return false
	for z in ZS:
		if absf(p.y-z)<=5.99-r:return true
	for x in XS:
		if absf(p.x-x)>5.99-r:continue
		if p.y< -116. and absf(x)<34.:continue
		if p.y>98. and p.y<174. and not x in BRIDGES:continue
		return true
	# Die Hoffahrt gehört zum zentralen Block.
	return p.x>=14.5+r and p.x<=20.96-r and p.y>=-2.8+r and p.y<21.1


func xyz(p:Vector2,h:=0.0) -> Vector3:
	return Vector3(p.x,h,p.y)

func plane(p:Vector3) -> Vector2:
	return Vector2(p.x,p.z)

func forward(a:float) -> Vector2:
	return Vector2(-sin(a),-cos(a))

func right(a:float) -> Vector2:
	return Vector2(cos(a),-sin(a))

func where() -> Vector2:
	return car_pos if driving else pos

func build(world):
	k=world
	add_child(traces)
	traces.create()
	obstacles=k.obstacles.duplicate()
	add_child(camera)
	camera.near=.042
	camera.far=224.
	camera.cull_mask=11
	camera.fov=73
	camera.current=true
	camera.add_child(torch)
	torch.position=Vector3(.171,-.12,-.091)
	torch.light_energy=3.0
	torch.light_color=Color("f6f7ed")
	torch.spot_range=23.0
	torch.spot_angle=24
	torch.spot_angle_attenuation=2.24
	torch.spot_attenuation=.88
	torch.visible=false
	add_child(car)
	car.add_child(body_shell)
	body=k.put("wagen",Vector3.ZERO,0.,body_shell)
	# Ebene 256 zeigt den eigenen Wagen in Fenstern und auf nasser Straße.
	# Im Cockpit übernimmt die Außenhaut der beiden Seitenspiegel.
	body.layers|=flanks.LAYER
	lamp_halos=k.flotte.lamps(body,"dienst")
	lamp_halos.layers|=flanks.LAYER
	motor.setup(car_key,k.flotte.hubs[car_key])
	for center in k.flotte.hubs["dienst"]:
		wheels.append(k.put("rad",center,PI if center.x<0. else 0.,car))
	brake_lights=k.put("bremslicht",Vector3.ZERO,0.,body_shell)
	floor_shadow.install(k,car,"dienst")
	road_light.build(k,car,"dienst",true)
	seats=k.put("cockpit",Vector3.ZERO,0.,body_shell)
	panel=k.put("armaturen",Vector3.ZERO,0.,seats)
	k.put("dachkonsole",Vector3.ZERO,0.,seats)
	k.put("konsole",Vector3(.019,.034,.052),.0,seats)
	dashboard.build(self)
	door_shadows.build(self)
	steering=k.put("lenkrad",Vector3(-.377,.835,-.252),0.,seats)
	for j in 2:
		var s=j*2-1
		var joint=Node3D.new()
		seats.add_child(joint)
		joint.position=steering.position
		gloves.append(k.put("hand_l" if j==0 else "hand_r",Vector3(s*.183,.03,.004),0.,joint))
		sleeves.append(k.put("aermel",steering.position,0.,seats))
		hands.append(joint)
		var needle=k.put("nadel",Vector3(-.48258594 if j==0 else -.27141406,.845,-.393),0.,seats)
		needle.scale=Vector3.ONE*.92
		needles.append(needle)
	windshield=k.put("frontscheibe",Vector3.ZERO,0.,seats)
	windshield.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for offset in [-.724,-.024]:
		var blade=k.put("wischer",Vector3(offset,.905,-1.046),0.,seats)
		blade.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wipers.append(blade)
	k.cabin_shadows(car)
	exterior_shadow=k.car_shadow(car,"0")
	body.set_meta("wurfschatten",exterior_shadow)
	add_mirrors()
	car.add_child(beams)
	beams.position=Vector3(0,.68,-2.16)
	beams.light_color=Color("fff3e1")
	beams.rotation.x=-.17
	beams.light_energy=3.39
	beams.spot_range=23.5
	beams.spot_angle=38
	beams.spot_angle_attenuation=1.073
	beams.visible=false
	parked(Vector2(-10.23,16.328),-PI*.5)
	parked(Vector2(15.85,-37.72),PI*.5)
	parked(Vector2(-37.69,-13.5),PI)
	parked(Vector2(37.59,1.35),0)
	build_grid()
	update_visuals()
	update_view(0.0)

func parked(p:Vector2,a:float):
	var key=str(parked_list.size()%4)
	parked_keys.append(key)
	var civil=k.put("parknah"+key,xyz(p),a)
	civil.name="zivil"
	parked_list.append(civil)
	k.car_image(civil,key)
	civil.visibility_range_end=108.
func select_car(key:String):
	car_key=key
	seat_delta={
		"dienst":Vector3.ZERO,"0":Vector3.ZERO,"1":Vector3(.007,.012,-.032),
		"2":Vector3(.0,-.013,-.024),"3":Vector3(-.011,.142,-.013),
		"4":Vector3(-.104,.356,-.632)}[key]
	seats.position=seat_delta
	var accents={"dienst":"b9d1da","0":"bcc4cc","1":"cec3b1","2":"a8b8ce","3":"b5bebd","4":"a9b0bf"}
	for label in ["velours","zierleiste"]:
		k.materials[label].set_shader_parameter("farbton",Color(accents[key]))
	var suffix="" if key=="dienst" else key
	seats.mesh=k.meshes["cockpit"+suffix]
	panel.mesh=k.meshes["armaturen"+suffix]
	steering.mesh=k.meshes["lenkrad"+suffix]
	last_grip=INF
	k.materials.instrumente.set_shader_parameter("modell",0 if key=="dienst" else int(key)+1)
	for needle in needles:needle.visible=key!="2"
	for glass in ["spiegel_l","spiegel_r"]:
		k.materials[glass].set_shader_parameter("aussenspiegel",.861 if key=="4" else (.606 if key=="3" else .485))
	k.materials.lenker.albedo_texture=load("res://art/lenker.png") if key=="dienst" else load("res://art/neutral.png")
	var anchors=k.flotte.hubs[key]
	motor.setup(key,anchors)
	if traffic and traffic.active and traffic.active.key==key:motor.tyres=traffic.active.tyres
	indicators.reset()
	body.mesh=k.meshes["wagen" if key=="dienst" else "verkehr"+key]
	body.name="wagen" if key=="dienst" else "zivil"
	lamp_halos.mesh=k.flotte.glare(key)
	road_light.fit(k,key)
	floor_shadow.select(k,key)
	exterior_shadow.mesh=k.meshes["profil"+("0" if key=="dienst" else key)]
	for i in wheels.size():
		wheels[i].position=anchors[i]
		wheels[i].mesh=k.meshes["rad" if key=="dienst" else "rad"+key]
	turn_wheel=0.
	beams.position=Vector3(0,.68,-motor.half_length-.124)
	steer=0.
	speed=0.
	throttle=0.
	slowing=false
	handbrake=false
	auto_stop=0.
	stop_cause=""
	collision_timer=0.
	last_place=car_pos
	previous_angle=car_angle
	chase_angle=car_angle


func reset():
	mirror_touch.reset()
	boarding.clear()
	dashboard.clear()
	door_shadows.clear()
	entry.reset()
	settle_time=.0
	traces.reset()
	transfer=0.
	reset_walk()
	select_car("dienst")
	cockpit=true
	sweep=0.
	sweep_index=0
	previous_wipe=.0
	rain_time=0.
	rain_flow=Vector4.ZERO
	rain_delta=Vector4.ZERO
	rain_tick=.0
	last_drop=-1.
	look_delay=0.
	car_look=0.
	car_pitch=0.
	collided=false
	mirror_wait=0.
	chase_dist=5.82
	driver_hold=0.
	graphics_track=false
	pos=SPAWN
	altitude=support(pos,.282)
	car_pos=STELLPLATZ
	yaw=-.304
	pitch=-.092
	driving=false
	speed=0
	steer=0
	odometer=0
	step_count=0
	walk_phase=0
	car_angle=-PI*.5
	motor.settle_at(self)
	handbrake=false
	lights=k.night>.5 or k.wetter.regen
	torch_on=false
	zoom=false
	auto_stop=0
	dynamic_boxes.clear()
	walkers.clear()
	update_visuals()
	update_view(0.0)

func look(m:Vector2):
	if invert:m.y=-m.y
	if driving:
		car_look=clampf(car_look-.00265*m.x*sens,-1.62 if cockpit else -PI,1.62 if cockpit else PI)
		car_pitch=clampf(car_pitch-.00227*m.y*sens,-.48,.4)
		look_delay=1.35
	else:
		var ratio:float=.52 if zoom else 1.0
		yaw=wrapf(yaw-.00243*m.x*sens*ratio,-PI,PI)
		pitch=clampf(pitch-.0023*m.y*sens*ratio,-1.37,1.36)

func in_box(p:Vector2,r:float,rect:Rect2) -> bool:
	var edge:=rect.end
	if p.x<rect.position.x-r or p.x>edge.x+r or p.y<rect.position.y-r or p.y>edge.y+r:return false
	var radius:float=k.circles.get(rect,.0)
	if radius>.0:return p.distance_squared_to(rect.get_center())<(radius+r)*(radius+r)
	return p.distance_squared_to(p.clamp(rect.position,edge)) < r*r

func space(p:Vector2,r:float,vehicle:=false) -> bool:
	if vehicle:
		if not road(p,r):return false
	else:
		if not CITY.grow(-r).has_point(p):return false
		if absf(p.y-136.)<17.22+r:
			var bridge=false
			for axis in BRIDGES:
				if absf(p.x-axis)<8.38-r:bridge=true
			if not bridge:return false
		if touches_car(p,r) or entry.near(p,r):return false
	if p.distance_squared_to(guest_pos)<(r+.271)*(r+.271):return false
	for car in street_cars:
		var v=p-car.pos
		if CONTACT.near_body(v,car.axis,car.width,car.extent,car.radii,r):return false
	var tile=Vector2i((p/CELL).floor())
	for i in grid.get(tile,[]):
		if not vehicle and i<k.heights.size() and k.heights[i]<=climb_limit():continue
		if in_box(p,r,obstacles[i]):return false
	for rect in dynamic_boxes:
		if in_box(p,r,rect):return false
	return true

func touches_car(p:Vector2,r:float) -> bool:
	return CONTACT.near_body(p-car_pos,forward(car_angle),motor.half_width,motor.half_length,motor.radii,r)

func clearance(p:Vector2,a:float) -> bool:
	var offset:=forward(a)*1.153
	return space(p,VEHICLE_RADIUS,true) and space(p+offset,VEHICLE_RADIUS,true) and space(p-offset,VEHICLE_RADIUS,true)

func climb_limit()->float:
	return minf(.873,altitude+(STEP if grounded else .04))

func walk_step(goal:Vector2,rate:float,rushing:bool,dt:float):
	if grounded:coyote=.081
	else:coyote=maxf(0.,coyote-dt)
	velocity=velocity.move_toward(goal,dt*(rate if grounded else 11.4))
	if (grounded or coyote>.0) and jump_buffer>0.:
		coyote=0.
		grounded=false
		upspeed=5.9
		jump_buffer=0.
	jump_buffer=maxf(0.,jump_buffer-dt)
	landing*=exp(-dt*12.7)
	var old_height=altitude
	altitude+=dt*(upspeed-.5*GRAVITY*dt)
	upspeed-=GRAVITY*dt
	var prev=pos
	stride_path.advance(self,dt)
	var floor_y=support(pos,.282)
	# Die Sohlen folgen dem Belag sofort. Knie und Oberkörper fangen einen
	# Absatz ab. Kleine Absenkungen starten keinen Sprung oder Landeton.
	if upspeed<=0. and (altitude<=floor_y or (grounded and floor_y>=old_height-STEP)):
		if grounded:
			terrain_lag=clampf(terrain_lag+floor_y-old_height,-STEP,STEP)
		elif upspeed< -2.35:
			landing=clampf(-upspeed*.0097,.017,.089)
			land_count+=1
		altitude=floor_y
		upspeed=0.
		grounded=true
	else:grounded=false
	terrain_lag*=exp(-dt*15.78)
	var moved:=pos.distance_to(prev)
	run_amount=lerpf(run_amount,float(rushing and moved>.0001),1.-exp(-dt*8.15))
	walk_amount=lerpf(walk_amount,float(grounded and moved>.0001),1.-exp(-dt*12.))
	if grounded:walk_phase+=moved*(2.03 if rushing else 3.18+1.482*duck)
	step_count=int(walk_phase/PI)

func step(dt:float,sync_traffic:=true):
	if driving:
		previous_chase=chase_angle
		previous_range=chase_dist
		previous_tilt=Vector3(motor.pitch,motor.heave,motor.roll)
		previous_nudge=motor.nudge
		previous_lock=motor.lock
		previous_rack=motor.rack_speed
		previous_needles=Vector2(motor.rpm,speed)
		for i in 4:
			previous_spin[i]=motor.spin[i]
			previous_lift[i]=motor.hub_shift[i]
			previous_pressure[i]=ROAD.STATIC+motor.rest[i]-motor.hub_shift[i]
	previous_wipe=sweep
	previous_sweep_index=sweep_index
	previous_pos=pos
	transfer=maxf(0.,transfer-dt)
	entry.tick(self,dt)
	if traffic and traffic.handover.car:traffic.handover.tick(self,dt)
	previous_height=altitude-terrain_lag-landing-DIP*duck
	previous_angle=car_angle
	last_place=car_pos
	previous_bob=walk_phase
	graphics_track=true
	collided=false
	if not driving:
		if sweep>.0:park_wipers(dt)
		if motor.tyres.leaking and motor.tyres.tick(dt):
			motor.settle_at(self,true)
			if traffic and traffic.active and traffic.active.park:
				traffic.active.park.sag(motor.tyres.sink)
		collision_timer=maxf(0.,collision_timer-dt)
		auto_stop=maxf(0.,auto_stop-dt)
	var wish:=commands
	motor.pedal_hold=.0
	if not test_commands:
		var positive:=float(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP))
		var negative:=float(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN))
		wish=Vector2(float(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT))-float(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)),positive-negative)
		handbrake=Input.is_key_pressed(KEY_SPACE) or pad.handbrake
		if pad.device>=0:
			pad.update(self,dt)
			var axes=pad.move_axis(driving)
			if absf(wish.x)<.001:wish.x=axes.x
			if driving:
				positive=maxf(positive,pad.gas)
				negative=maxf(negative,pad.brake)
			elif absf(wish.y)<.001:wish.y=axes.y
		if driving:wish.y=motor.pedals(speed,positive,negative)
	if driving:
		if boarding.waiting(self):
			var keep=handbrake
			handbrake=true
			drive(Vector2.ZERO,dt)
			handbrake=keep
		else:drive(wish,dt)
	else:
		if settle_time>.0:
			settle_time=maxf(.0,settle_time-dt)
			motor.suspension(minf(dt,.04),.0)
		var fast=run_held if test_commands else (Input.is_key_pressed(KEY_SHIFT) or pad.running)
		var rushing=fast and not zoom and wish.length_squared()>.04
		var low=duck_held if test_commands else (pad.crouched or Input.is_key_pressed(KEY_CTRL))
		if rushing:pad.crouched=false
		var crouch=low and not rushing and jump_buffer<=.0 and grounded
		# Beim Blick durch ein Seitenfenster die Augenhöhe mit einer
		# weichen Kurve verstellen. Die Fußposition bleibt unverändert.
		bend=move_toward(bend,1. if crouch else .0,dt*(3.46 if grounded else 6.18))
		duck=smoothstep(.0,1.,bend)
		var pace=lerpf(1.63 if zoom else SCHRITT,1.161,duck)
		var goal=(right(yaw)*wish.x+forward(yaw)*wish.y).limit_length(1.)*(SPRINT if rushing else pace)
		var rate=40.5 if goal.is_zero_approx() else (33.4 if rushing else 34.8)
		var slices=clampi(ceili(dt*119.99),1,12)
		for j in slices:walk_step(goal,rate,rushing,dt/slices)
	if sync_traffic:mirror_touch.step(self,dt)
	boarding.tick(self,dt,wish.y)
	traces.step(self,dt)
	optics.update(self,dt)
	update_visuals()
	if sync_traffic:update_view(dt)

func wiper_rate()->float:
	return .596+minf(.225,absf(speed)*.016) if k.wetter.regen else .792

func park_wipers(dt:float):
	# Auf dem begonnenen Hub bis zum Endschalter weiterlaufen. Auch
	# bei niedrigen Bildraten kann kein kleines Zeitfenster verpasst werden.
	sweep+=dt*.792
	if sweep>=1.:
		sweep=.0
		sweep_index=0

func drive(wish:Vector2,dt:float):
	if k.wetter.regen:
		sweep+=dt*wiper_rate()
		if sweep>=1.:
			sweep_index=(sweep_index+1)%3
			sweep=fposmod(sweep,1.)
		rain_time=fposmod(rain_time+dt,1080.)
		# Bei schneller Fahrt ziehen die Tropfen an den Seiten nach hinten.
		# Auf der geneigten Frontscheibe wirkt die Strömung der Schwerkraft
		# entgegen. Beim Wechsel in den Rückwärtsgang bleibt die Lage stetig.
		var pressure=smoothstep(.15,24.3,absf(speed))
		var drift=clampf(motor.lateral_g,-.8,.8)
		var pulse=.84+.16*sin(TAU*.65*rain_time)
		rain_tick=dt
		rain_delta=Vector4((-.0021+.035*drift)*dt,pulse*(.063-.157*pressure)*dt,-speed*.0091*dt,(pressure-rain_flow.w)*(1.-exp(-dt*5.7)))
		rain_flow+=rain_delta
		for i in 3:rain_flow[i]=fposmod(rain_flow[i],1.)
	elif sweep>.0:park_wipers(dt)
	else:sweep_index=0
	look_delay-=dt
	if look_delay<0. and abs(speed)>.45:
		car_look=lerpf(car_look,0.,1.-exp(-dt*4.9))
		car_pitch=lerpf(car_pitch,0.,1.-exp(-dt*4.9))
	motor.drive(self,wish,dt)
	indicators.step(self,dt)
	chase_angle=lerp_angle(chase_angle,car_angle,1.-exp(-dt*8.46))

func leave_wheels():
	var pose=PARK.new()
	pose.capture(self)
	if traffic and traffic.active and traffic.active.key==car_key:
		traffic.active.park=pose
	var body_pose=Vector3(motor.pitch,motor.heave,motor.roll)
	var rates=Vector3(motor.pitch_speed,motor.heave_speed,motor.roll_speed)
	motor.reset()
	pose.resume(self)
	motor.pitch=body_pose.x
	motor.heave=body_pose.y
	motor.roll=body_pose.z
	motor.pitch_speed=rates.x
	motor.heave_speed=rates.y
	motor.roll_speed=rates.z
	settle_time=1.05

func enter(settle:=false):
	if settle:boarding.begin(self,true)
	else:boarding.clear()
	entry.reset()
	if traffic and traffic.active:traffic.contact.lanes.remove(traffic.active)
	traces.pause()
	transfer=TRANSFER if settle and not boarding.active else 0.
	reset_walk()
	motor.reset()
	motor.settle_at(self)
	chase_angle=car_angle
	chase_dist=5.82
	look_delay=0.
	graphics_track=false
	throttle=0.
	handbrake=false
	slowing=false
	driving=true
	if traffic and traffic.active:
		# Bereits laufende Wischer beim Fahrertausch nicht versetzen.
		var paint=traffic.active.finish
		sweep=maxf(.0,paint.last_hub)
		sweep_index=maxi(0,int(paint.last_tail))
		previous_wipe=sweep
		previous_sweep_index=sweep_index
	car_look=boarding.saved_look.x if boarding.returning else .0
	car_pitch=boarding.saved_look.y if boarding.returning else .0
	walk_amount=0.
	torch_on=false
	zoom=false
	speed=0.
	steer=0.
	settle_time=.0
	if traffic and traffic.active and traffic.active.park:
		if settle and traffic.active.key==car_key:traffic.active.park.resume(self)
		traffic.active.park=null
	pos=car_pos
	update_visuals()
	update_view(0.)

func stopped()->bool:
	return absf(speed)<=.52 and absf(motor.lateral)<=.65

func brake_key()->String:
	if speed>0.:return "LT" if pad.preferred else "S"
	return "RT" if pad.preferred else "W"

func leave(settle:=false) -> String:
	if not stopped():
		if absf(speed)<=.52:return "Bitte warten, bis der Wagen nicht mehr rutscht."
		return "Erst anhalten. Mit "+brake_key()+" bis zum Stillstand bremsen."
	var spot=boarding.exit_point(self)
	if spot.z==.0:return "Beide Türen sind blockiert. Fahr ein Stück weiter."
	door_side=spot.z
	boarding.outward=Vector3(spot.x,.0,spot.y)
	if settle:boarding.begin(self,false,door_side)
	else:boarding.clear()
	transfer=TRANSFER if settle and not boarding.active else 0.
	pos=Vector2(spot.x,spot.y)
	altitude=support(pos,.282)
	terrain_lag=.0
	yaw=boarding.saved_yaw if boarding.returning else car_angle+door_side*.65
	pitch=boarding.saved_pitch if boarding.returning else -.13
	if boarding.returning:boarding.restore_stance(self)
	speed=0.
	driving=false
	if traffic and traffic.active:
		traffic.active.align(car_pos,car_angle)
		traffic.contact.lanes.block(traffic.active)
	graphics_track=false
	throttle=0.
	slowing=false
	handbrake=false
	leave_wheels()
	indicators.reset()
	traces.pause()
	auto_stop=0.
	update_visuals()
	update_view(0.)
	return ""

# Die Arme reichen jeweils vom Handgelenk zu einem festen Punkt am Ellenbogen.
# Beim starken Einschlagen greift erst die eine, dann die andere Hand um.
func hold(turn:float,velocity:float):
	var release=smoothstep(.32,8.5,absf(velocity)*motor.steering_ratio)
	if absf(turn-last_grip)<.00034 and absf(last_release-release)<.0009:return
	last_release=release
	last_grip=turn
	steering.rotation=Vector3(-.314,0.,turn)
	for j in 2:
		var s=float(j*2-1)
		var slide=sin(RIM.stage(turn,s)*PI)*release
		var held=RIM.hold(turn,s)
		var joint=hands[j]
		joint.rotation=Vector3(-.314,0.,held)
		var hand=gloves[j]
		# Beim Umsetzen über das flache Segment dem echten Querschnitt
		# folgen. Der Kranz kann sich dabei um mehrere Umdrehungen drehen.
		var phi=held-turn+(.151 if s>.0 else PI-.151)
		var dy=sin(phi)
		var dx=cos(phi)
		var flat=RIM.FLAT[car_key]
		var lift=flat*maxf(.0,-dy-.63)*.187
		var tilt=flat*smoothstep(.479,.783,-dy)
		var change=atan2(dx*dy*tilt,1.-dx*dx*tilt)
		var offset=Vector2(.0,lift).rotated(turn-held)
		var grip=Vector2(s*.187,.0).rotated(.151*s)
		hand.position=Vector3(grip.x+offset.x+.009*s*slide,grip.y+offset.y,.005*slide)
		# Beim Hochführen den Ellenbogen mitnehmen. Die Hand dreht
		# sich um die Tangente des Kranzes, nicht um die Lenksäule.
		var at=joint.transform*hand.position
		var reach=smoothstep(.011,.201,at.y-steering.position.y)
		var elbow=Vector3(steering.position.x+s*(.296-.072*reach),.563+.224*reach,.158)
		var base=Basis(Vector3.BACK,s*.151+change)
		var toward=base.transposed()*(joint.transform.basis.transposed()*(elbow-at))
		var twist=clampf(atan2(toward.x,toward.z)-s*.296,-1.03,1.03)*.798
		hand.basis=base*Basis(Vector3.UP,twist+.04*s*slide)
		var grip_tf=steering.transform.affine_inverse()*(joint.transform*hand.transform)
		var rot=grip_tf.basis.transposed()
		hand.set_instance_shader_parameter("umgriff",Vector4(slide,s,flat,.021 if car_key=="3" else .017))
		hand.set_instance_shader_parameter("griff_x",Vector4(rot.x.x,rot.x.y,rot.x.z,grip_tf.origin.x))
		hand.set_instance_shader_parameter("griff_y",Vector4(rot.y.x,rot.y.y,rot.y.z,grip_tf.origin.y))
		var wrist=joint.transform*(hand.transform*Vector3(s*.022,-.029,.069))
		var line=elbow-wrist
		var basis=Basis.looking_at(-line.normalized(),Vector3.UP).scaled_local(Vector3(1.,1.,line.length()))
		sleeves[j].transform=Transform3D(basis,wrist)
func update_visuals():
	if not driving and (optics.previous or optics.scan_front):optics.update(self,0.)
	car.position=xyz(car_pos)
	car.rotation.y=car_angle
	body_shell.rotation=Vector3(motor.pitch,0.,motor.roll)
	body_shell.position=JOUNCE.offset(body_shell.basis,motor.heave,motor.axle_height[0])
	var inside:=driving and cockpit
	body.visible=not inside
	seats.visible=inside
	if not inside:flanks.hide()
	beams.visible=lights
	lamp_halos.visible=lights and not inside
	torch.visible=torch_on and not driving
	windshield.visible=inside and (k.wetter.regen or cabin_quality>0)
	if inside and (sweep!=last_drop or k.wetter.regen):
		var angle=.021+1.515*(.5-.5*cos(TAU*sweep))
		for blade in wipers:blade.basis=wiper_base*Basis(Vector3.BACK,angle)
		last_drop=sweep
		k.materials.tropfen.set_shader_parameter("hub",sweep)
		k.materials.tropfen.set_shader_parameter("offset",rain_time)
		k.materials.tropfen.set_shader_parameter("lauf",rain_flow)
		k.materials.tropfen.set_shader_parameter("fein",cabin_quality>0)
	brake_lights.visible=not inside and driving and car_key=="dienst" and slowing
	road_light.shine(k,lights,driving and (slowing or absf(speed)<.09),driving and motor.gear<0)
	if traffic and traffic.active:
		var bulbs:Vector4=traffic.active.finish.condition
		if bulbs!=road_light.power:
			road_light.condition(k,lamp_halos,bulbs)
			beams.light_energy=3.39*.5*(bulbs.x+bulbs.y)
			beams.rotation.y=(bulbs.x-bulbs.y)*.092
		beams.visible=lights and (bulbs.x+bulbs.y)>.001
		brake_lights.visible=brake_lights.visible and (bulbs.z+bulbs.w)>1.5
		road_light.limit(traffic,traffic.active,car_pos,forward(car_angle))
		var limit=road_light.reach.y
		beams.spot_range=23.5 if limit>18.91 else minf(23.5,limit+2.3)
		traffic.active.finish.wheel(motor.lock)
		traffic.active.finish.wipe(sweep_index+sweep if (driving and k.wetter.regen) or sweep>.0 else -1.)
		traffic.active.finish.state(driving or lights,lights,driving and (slowing or absf(speed)<.09),indicators.outside(self),driving and motor.gear<0)
	if inside:hold(-motor.lock*motor.steering_ratio,motor.rack_speed)
	if inside:
		needles[0].rotation.z=2.095-motor.rpm*.00052375
		needles[1].rotation.z=2.095-absf(speed)*.07542
		var kmh=roundi(absf(speed)*3.6)
		var stage:int=0 if handbrake and absf(speed)<.05 else motor.gear
		var display=k.materials.instrumente
		display.set_shader_parameter("messwerte",Vector2(motor.rpm,absf(speed)*3.6))
		display.set_shader_parameter("asr",motor.drive_unit.lamp)
		display.set_shader_parameter("reifen",motor.tyres.alarm)
		if speed_display!=kmh:
			speed_display=kmh
			display.set_shader_parameter("tempo",float(kmh))
		if gear_display!=stage:
			gear_display=stage
			display.set_shader_parameter("stufe",float(stage))
		if lamp_display!=int(lights):
			lamp_display=int(lights)
			display.set_shader_parameter("licht",lights)
	for i in wheels.size():
		var wheel=wheels[i]
		wheel.rotation.y=(PI if i<2 else 0.)+motor.wheel_yaw(i)
		wheel.rotation.x=motor.spin[i]*(-1 if i<2 else 1)
		wheel.position.y=motor.axle_height[i]+motor.hub_shift[i]
		wheel.set_instance_shader_parameter("achse",ROAD.axis(i,motor.rest[i]-motor.hub_shift[i]))
		wheel.layers=flanks.LAYER if inside else (flanks.LAYER|1)
	floor_shadow.axle(motor.rest,motor.wheel_yaw(0),motor.wheel_yaw(2))

func interpolate_car(t:float,tilt:Vector3):
	body_shell.rotation=Vector3(tilt.x,0.,tilt.z)
	body_shell.position=JOUNCE.offset(body_shell.basis,tilt.y,motor.axle_height[0])
	var turn=lerpf(previous_lock,motor.lock,t)
	if traffic and traffic.active:traffic.active.finish.wheel(turn)
	if cockpit:
		hold(-turn*motor.steering_ratio,lerpf(previous_rack,motor.rack_speed,t))
		# Analoge Zeiger, ihr Schatten und der digitale Drehzahlbogen teilen
		# sich auch zwischen zwei Physiktakten exakt dasselbe Wertepaar.
		var rpm=lerpf(previous_needles.x,motor.rpm,t)
		var kmh=absf(lerpf(previous_needles.y,speed,t))*3.6
		needles[0].rotation.z=2.095-rpm*.00052375
		needles[1].rotation.z=2.095-kmh*.02095
		k.materials.instrumente.set_shader_parameter("messwerte",Vector2(rpm,kmh))
		if sweep!=previous_wipe:
			var phase=fposmod(lerp_angle(previous_wipe*TAU,sweep*TAU,t)/TAU,1.)
			var angle=.021+1.515*(.5-.5*cos(TAU*phase))
			for blade in wipers:blade.basis=wiper_base*Basis(Vector3.BACK,angle)
			k.materials.tropfen.set_shader_parameter("hub",phase)
			if k.wetter.regen:
				k.materials.tropfen.set_shader_parameter("offset",rain_time-rain_tick*(1.-t))
				k.materials.tropfen.set_shader_parameter("lauf",rain_flow-rain_delta*(1.-t))
			last_drop=phase
	if traffic and traffic.active and sweep!=previous_wipe:
		var run=previous_sweep_index+previous_wipe+t*fposmod(sweep-previous_wipe,1.)
		var parked=sweep==.0 and t>=1. and (not driving or not k.wetter.regen)
		traffic.active.finish.wipe(-1. if parked else fposmod(run,3.))
	var level=Vector4.ZERO
	for i in wheels.size():
		var wheel=wheels[i]
		wheel.rotation.y=(PI if i<2 else 0.)+motor.wheel_yaw(i,turn)
		wheel.rotation.x=lerp_angle(previous_spin[i],motor.spin[i],t)*(-1 if i<2 else 1)
		wheel.position.y=motor.axle_height[i]+lerpf(previous_lift[i],motor.hub_shift[i],t)
		var pressure=lerpf(previous_pressure[i]-ROAD.STATIC,motor.rest[i]-motor.hub_shift[i],t)
		wheel.set_instance_shader_parameter("achse",ROAD.axis(i,pressure))
		level[i]=wheel.position.y-motor.axle_height[i]+pressure+ROAD.DROP
	floor_shadow.write(level,Vector2(motor.wheel_yaw(0,turn),motor.wheel_yaw(2,turn)))

func update_view(dt:float,alpha:=1.):
	if dt==0.:
		graphics_track=false
		car.position=xyz(car_pos)
		car.rotation.y=car_angle
	var t:float=alpha if graphics_track else 1.
	mirror_touch.render(self,t)
	entry.render(t)
	traces.spray.render(t)
	var anchor=last_place.lerp(car_pos,t)
	var view_yaw=lerp_angle(previous_angle,car_angle,t)
	var feet=previous_pos.lerp(pos,t)
	var stride=lerpf(previous_bob,walk_phase,t)
	var head_up=lerpf(previous_height,altitude-terrain_lag-landing-DIP*duck,t)
	var tilt=Vector3(motor.pitch,motor.heave,motor.roll)
	if driving and t<1.:
		tilt=previous_tilt.lerp(tilt,t)
		interpolate_car(t,tilt)
	if driving or (graphics_track and (last_place!=car_pos or previous_angle!=car_angle)):
		car.position=xyz(anchor)
		car.rotation.y=view_yaw

	# Kurzes Einfedern nach dem Platzwechsel. Eingaben bleiben durchgehend aktiv.
	var rest=clampf((transfer+(1.-t)/60.)/TRANSFER,0.,1.) if transfer>0. else 0.
	var motion_factor:float=[0.,.39,1.][shake]
	var ease=rest*rest*(3.-2.*rest)*motion_factor
	var settle=sin(PI*rest)*rest*motion_factor
	var fov:float=72.5+fov_offset
	if driving:
		if cockpit:
			var shake_xz=previous_nudge.lerp(motor.nudge,t)
			var offset=Vector3(shake_xz.x,.46*tilt.y-1.11*shake_xz.y*shake_xz.y,-shake_xz.y)*motion_factor
			offset+=Vector3(-.113*ease,.069*ease-.092*settle,.097*ease)
			camera.position=car.to_global(Vector3(-.373,1.143,.138)+seat_delta+offset)
			camera.rotation=Vector3(-.141+car_pitch+(.59*tilt.x-.314*shake_xz.y)*motion_factor-.073*ease-.025*settle,view_yaw+car_look+.129*ease,.59*tilt.z*motion_factor+.042*ease)
			fov=76.+fov_offset
			flanks.fold(self)
			if dt==0. or alpha==1.:flanks.refresh(self,dt)
			if alpha==1.:mirror_wait-=dt
			if dt==0. or (alpha==1. and mirror_wait<=0.):
				var parking:bool=motor.gear<0
				# In R braucht man das echte Pflaster, die Schilder und das
				# Rückfahrlicht. Auf niedriger Stufe bleibt die Spiegelkulisse.
				var visible_layers=[228|1024,164|1024|2048,11][cabin_quality] if parking else 228
				if rear_cam.cull_mask!=visible_layers:rear_cam.cull_mask=visible_layers
				rear_cam.global_position=car.to_global(Vector3(0.,1.24,motor.half_length+.08))
				rear_cam.global_rotation=Vector3(-.375,view_yaw+PI,0.)
				mirrors.render_target_update_mode=SubViewport.UPDATE_ONCE
				mirror_wait=[.079,.049,.032][cabin_quality] if parking else [.178,.101,.056][cabin_quality]
		else:
			if alpha==1.:optics.follow(self,dt)
			var rotation_view=lerp_angle(previous_chase,chase_angle,t) if graphics_track else car_angle
			var dir=forward(rotation_view+car_look)
			# Vor Wänden sofort heranholen, beim Loslassen weich ausfahren.
			var gap=minf(chase_dist,lerpf(previous_range,chase_dist,t))
			var behind=anchor-dir*gap
			var high=1.-smoothstep(.77,4.6,gap)
			var height=lerpf(2.94-car_pitch*3.6,4.62,high)+.64*float(car_key=="4")
			camera.position=xyz(behind,height)
			camera.look_at(xyz(anchor+dir*.932,.911))
			fov=62.+.64*fov_offset+smoothstep(3.,21.,absf(speed))*3.4*motion_factor+high*6.2
	else:
		var head:Vector2=feet+right(yaw)*sin(stride)*.014*walk_amount*motion_factor
		head-=right(car_angle)*door_side*.166*ease
		camera.position=xyz(head,1.68+head_up+(.017+.012*run_amount-.008*duck)*sin(stride*2.)*walk_amount*motion_factor-.235*ease+.056*settle)
		camera.rotation=Vector3(pitch+aim_kick-.08*ease,yaw+aim_yaw+.145*door_side*ease,-(.0041+.002*run_amount)*sin(stride)*walk_amount*motion_factor-.042*door_side*ease)
		fov+=run_amount*5.25*motion_factor
		if zoom: fov=50. if armed else 41.
	if alpha==1.:camera.fov=lerpf(camera.fov,fov,1.-exp(-dt*14.)) if dt>0 else fov

	boarding.render(self,t)
	if traffic and traffic.handover.car:traffic.handover.render(self,t)
	dashboard.render(self)
	door_shadows.render(self)

func add_mirrors():
	# Die Rückfahrkamera und der Innenspiegel teilen sich ein Panorama.
	# Auf der kleinsten Stufe liefert es auch die beiden seitlichen Bilder.
	mirrors.size=Vector2i(448,256)
	mirrors.render_target_update_mode=SubViewport.UPDATE_DISABLED
	mirrors.render_target_clear_mode=SubViewport.CLEAR_MODE_ALWAYS
	mirrors.disable_3d=false
	add_child(mirrors)
	mirrors.add_child(rear_cam)
	rear_cam.current=true
	rear_cam.fov=83.
	rear_cam.far=66.
	rear_cam.cull_mask=228
	rear_cam.near=.127
	var texture=mirrors.get_texture()
	k.materials.bordfunk.set_shader_parameter("rueckbild",texture)
	for j in 3:
		var mat=k.materials[["spiegel_l","spiegel","spiegel_r"][j]]
		mat.set_shader_parameter("spiegelbild",texture)
		mat.set_shader_parameter("seite",float(j-1))
		mat.set_shader_parameter("ausschnitt",Vector2([1.,.917,.446][j],-[.446,.835,.446][j]))
	flanks.build(self)
