extends Node3D
# Positionen in der Draufsicht liegen in der XZ-Ebene. Längen in Metern.
const SPAWN=Vector2(2.59,21.32)
const STELLPLATZ=Vector2(8.43,16.31)
const VEHICLE_RADIUS=.897
const PHILIPP=Vector2(12.16,8.48)
var k
var camera:=Camera3D.new()
var torch:=SpotLight3D.new()
var car:=Node3D.new()
var body:MeshInstance3D
var brake_lights:MeshInstance3D
var seats:MeshInstance3D
var mirrors:=SubViewport.new()
var rear_cam:=Camera3D.new()
var mirror_wait:=0.0
var hands=[]
var needles=[]
var cabin_quality:=1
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
var guest_pos:=Vector2(500,500)
var obstacles: Array[Rect2]=[]
var collided:=false
var auto_stop:=0.0
var collision_timer:=0.0
var paused:=false
var zoom:=false
var free_mode:=false
var stop_cause:=""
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
	var floor_y=0.
	var tile=Vector2i((p/CELL).floor())
	for i in grid.get(tile,[]):
		if i<k.heights.size() and k.heights[i]<=.873 and in_box(p,r,obstacles[i]):
			floor_y=maxf(floor_y,k.heights[i])
	return floor_y

func reset_walk():
	altitude=0.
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

func jump():
	if not driving:jump_buffer=.116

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
	body=k.put("wagen",Vector3.ZERO,0.,car)
	for x in [-.779,.779]:
		for z in [-1.269,1.211]:
			wheels.append(k.put("rad",Vector3(x,.321,z),PI if x<0 else 0.,car))
	brake_lights=k.put("bremslicht",Vector3.ZERO,0.,car)
	seats=k.put("cockpit",Vector3.ZERO,0.,car)
	steering=k.put("lenkrad",Vector3(-.386,.837,-.289),0.,seats)
	for j in 2:
		var s=j*2-1
		var joint=Node3D.new()
		seats.add_child(joint)
		joint.position=steering.position
		k.put("hand_l" if j==0 else "hand_r",Vector3(s*.183,.03,.004),0.,joint)
		hands.append(joint)
		needles.append(k.put("nadel",Vector3(-.465 if j==0 else -.292,.847,-.395),0.,seats))
	add_mirrors()
	car.add_child(beams)
	beams.position=Vector3(0,.68,-2.16)
	beams.light_color=Color("fff1d2")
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
	var civil=k.put("zivil",xyz(p),a)
	parked_list.append(civil)
	for x in [-.779,.779]:
		for z in [-1.269,1.211]: k.put("rad",Vector3(x,.321,z),PI if x<0 else 0.,civil)
	var dims=Vector2(4.086,1.776) if abs(sin(a))>.5 else Vector2(1.776,4.086)
	obstacles.append(Rect2(p-.5*dims,dims))

func reset():
	reset_walk()
	pos=SPAWN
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
	handbrake=false
	lights=k.night>.5
	torch_on=false
	zoom=false
	auto_stop=0
	dynamic_boxes.clear()
	update_visuals()
	update_view(0.0)

func look(m:Vector2):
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
		if touches_car(p,r):return false
	if p.distance_squared_to(guest_pos)<(r+.271)*(r+.271):return false
	for car in street_cars:
		var v=p-car.pos
		if absf(v.dot(car.axis))<2.11+r and absf(v.cross(car.axis))<.926+r:return false
	var tile=Vector2i((p/CELL).floor())
	for i in grid.get(tile,[]):
		if not vehicle and i<k.heights.size() and k.heights[i]<=minf(.873,altitude+.04):continue
		if in_box(p,r,obstacles[i]):return false
	for rect in dynamic_boxes:
		if in_box(p,r,rect):return false
	return true

func touches_car(p:Vector2,r:float) -> bool:
	var local_p:=(p-car_pos).rotated(car_angle)
	return in_box(local_p,r,Rect2(-.936,-2.08,1.872,4.115))

func clearance(p:Vector2,a:float) -> bool:
	var offset:=forward(a)*1.153
	return space(p,VEHICLE_RADIUS,true) and space(p+offset,VEHICLE_RADIUS,true) and space(p-offset,VEHICLE_RADIUS,true)

func step(dt:float):
	collided=false
	collision_timer=maxf(0.,collision_timer-dt)
	auto_stop=maxf(0.,auto_stop-dt)
	var wish:=commands
	if not test_commands:
		wish=Vector2(float(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT))-float(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)),float(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP))-float(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)))
		handbrake=Input.is_key_pressed(KEY_SPACE)
	if driving:
		drive(wish,dt)
	else:
		var fast=run_held if test_commands else Input.is_key_pressed(KEY_SHIFT)
		var rushing=fast and not zoom and wish.length_squared()>.04
		var goal=(right(yaw)*wish.x+forward(yaw)*wish.y).limit_length(1.)*(SPRINT if rushing else (1.63 if zoom else SCHRITT))
		velocity=goal if grounded else velocity.move_toward(goal,dt*11.4)
		if grounded and jump_buffer>0.:
			grounded=false
			upspeed=5.9
			jump_buffer=0.
		jump_buffer=maxf(0.,jump_buffer-dt)
		landing*=exp(-dt*12.7)
		upspeed-=GRAVITY*dt
		altitude+=upspeed*dt
		var delta_pos=velocity*dt
		var prev=pos
		if space(pos+Vector2(delta_pos.x,0),.282):pos.x+=delta_pos.x
		else:velocity.x=0.
		if space(pos+Vector2(0,delta_pos.y),.282):pos.y+=delta_pos.y
		else:velocity.y=0.
		var floor_y=support(pos,.282)
		if altitude<=floor_y and upspeed<=0.:
			if not grounded and upspeed< -2.35:
				landing=clampf(-upspeed*.014,.02,.128)
				land_count+=1
			altitude=floor_y
			upspeed=0.
			grounded=true
		else:grounded=false
		var moved:=pos.distance_to(prev)
		run_amount=lerpf(run_amount,float(rushing and moved>.0001),1.-exp(-dt*8.15))
		walk_amount=lerpf(walk_amount,float(grounded and moved>.0001),1.-exp(-dt*12.))
		if grounded:walk_phase+=moved*(2.03 if rushing else 3.18)
		step_count=int(walk_phase/PI)
	update_visuals()
	update_view(dt)

func drive(wish:Vector2,dt:float):
	look_delay-=dt
	if look_delay<0. and abs(speed)>.45:
		car_look=lerpf(car_look,0.,1.-exp(-dt*4.9))
		car_pitch=lerpf(car_pitch,0.,1.-exp(-dt*4.9))
	var turning:float=wish.x
	steer=move_toward(steer,turning,dt*(3.23 if turning!=0. else 4.7))
	throttle=wish.y
	slowing=handbrake or (speed*throttle<-.01)
	var accel:float=4.68 if throttle>0 else 3.65
	var max_speed:float=(14.45 if free_mode else 9.6) if throttle>0 else -4.18
	if handbrake:
		speed=move_toward(speed,0.,dt*14.)
	elif throttle==0.:
		speed=move_toward(speed,0.,dt*(1.55+.021*speed*speed))
	elif slowing:
		speed=move_toward(speed,0.,dt*8.46)
	else:
		speed=move_toward(speed,max_speed,dt*accel)
	var length:=speed*dt
	# Kinematisches Einspurmodell mit Hinterachsbezug
	var rad:float=-steer*lerpf(.589,.38,clampf(absf(speed)/9.6,0.,1.))
	var turn:float=length*tan(rad)/2.48
	var heading:=wrapf(car_angle+turn,-PI,PI)
	var rear:=car_pos-forward(car_angle)*1.211
	var target:=rear+forward(car_angle+turn*.5)*length+forward(heading)*1.211
	if absf(length)>.00001:
		if clearance(target,heading):
			car_pos=target
			car_angle=heading
			turn_wheel=wrapf(turn_wheel-length/.317,-PI,PI)
			odometer+=absf(length)
		else:
			if collision_timer<=0. and absf(speed)>1.77:
				collided=true
				collision_timer=2.
			auto_stop=.95
			speed=0.
	pos=car_pos

func enter():
	reset_walk()
	driving=true
	car_look=0.
	car_pitch=0.
	walk_amount=0.
	torch_on=false
	zoom=false
	speed=0.
	steer=0.
	pos=car_pos
	update_visuals()
	update_view(0.)

func leave() -> String:
	if absf(speed)>.52:return "Bitte erst anhalten. Halte die Leertaste zum Bremsen."
	var h:=right(car_angle)
	for side in [-1.,1.]:
		for off in [0.,-.75,.7]:
			var p=car_pos+side*h*1.526+forward(car_angle)*off
			if space(p,.289):
				pos=p
				yaw=car_angle+side*.65
				pitch=-.13
				speed=0.
				driving=false
				auto_stop=0.
				update_visuals()
				update_view(0.)
				return ""
	return "Beide Türen sind blockiert. Fahr ein Stück weiter."

func update_visuals():
	car.position=xyz(car_pos)
	car.rotation.y=car_angle
	var inside:=driving and cockpit
	body.visible=not inside
	seats.visible=inside
	beams.visible=lights
	torch.visible=torch_on and not driving
	brake_lights.visible=not inside and driving and (slowing or absf(speed)<.09)
	steering.rotation=Vector3(-.314,0.,-steer*1.18)
	for joint in hands:joint.rotation=Vector3(-.314,0.,-steer*.648)
	needles[0].rotation.z=1.98-absf(speed)*.331-absf(throttle)*.41
	needles[1].rotation.z=2.095-absf(speed)*.386
	for i in wheels.size():
		var wheel=wheels[i]
		wheel.rotation.y=(PI if i<2 else 0.)+(-steer*.46 if i%2==0 else 0.)
		wheel.rotation.x=turn_wheel*(-1 if i<2 else 1)
		wheel.visible=not inside

func update_view(dt:float):
	var fov:float=72.5
	if driving:
		if cockpit:
			camera.position=car.to_global(Vector3(-.373,1.17,.193))
			camera.rotation=Vector3(-.141+car_pitch,car_angle+car_look,0.)
			fov=74.
			mirror_wait-=dt
			if dt==0. or mirror_wait<=0.:
				rear_cam.global_position=car.to_global(Vector3(-.085,1.31,2.117))
				rear_cam.global_rotation=Vector3(-.135,car_angle+PI,0.)
				mirrors.render_target_update_mode=SubViewport.UPDATE_ONCE
				mirror_wait=[.349,.173,.1][cabin_quality]
		else:
			var dir=forward(car_angle+car_look)
			var behind=car_pos-dir*5.82
			var height=2.94-car_pitch*3.6
			camera.position=xyz(behind,height)
			camera.look_at(xyz(car_pos+dir*.932,.911))
			fov=62.
	else:
		var head:=pos+right(yaw)*sin(walk_phase)*.016*walk_amount
		camera.position=xyz(head,1.68+altitude-landing+(.021+.015*run_amount)*sin(walk_phase*2.)*walk_amount)
		camera.rotation=Vector3(pitch+aim_kick,yaw+aim_yaw,-(.0056+.003*run_amount)*sin(walk_phase)*walk_amount)
		fov+=run_amount*5.25
		if zoom: fov=50. if armed else 41.
	camera.fov=lerpf(camera.fov,fov,1.-exp(-dt*14.)) if dt>0 else fov

func add_mirrors():
	mirrors.size=Vector2i(418,135)
	mirrors.render_target_update_mode=SubViewport.UPDATE_DISABLED
	mirrors.render_target_clear_mode=SubViewport.CLEAR_MODE_ALWAYS
	mirrors.disable_3d=false
	add_child(mirrors)
	mirrors.add_child(rear_cam)
	rear_cam.current=true
	rear_cam.fov=52.
	rear_cam.far=66.
	rear_cam.cull_mask=5
	rear_cam.near=.127
	var texture=mirrors.get_texture()
	for j in 3:
		var mat=k.materials[["spiegel_l","spiegel","spiegel_r"][j]]
		mat.albedo_texture=texture
		mat.uv1_scale=Vector3(-[.446,.835,.446][j],.912,1.)
		mat.uv1_offset=Vector3([1.,.917,.446][j],.047,0.)
