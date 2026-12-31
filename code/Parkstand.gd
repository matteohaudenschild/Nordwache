extends RefCounted
# Von der Karosserie unabhängig ausgerichtete Radnaben. Beim Fahrzeugwechsel
# bleibt der Stand beim Auto, auch wenn seine Nahansicht ausgelagert wird.
const JOUNCE=preload("res://code/Federweg.gd")
const ROAD=preload("res://code/Fahrgrund.gd")
var hub_shift:=PackedFloat32Array([0.,0.,0.,0.])
var rest:=PackedFloat32Array([0.,0.,0.,0.])
var hubs:Array
var spin:=PackedFloat32Array([0.,0.,0.,0.])
var lift:=PackedFloat32Array([0.,0.,0.,0.])
var yaw:=PackedFloat32Array([0.,0.,0.,0.])
var lock:=.0
var input:=.0
var pitch:=.0
var heave:=.0
var roll:=.0
var radius:=.31
var sink:=Vector4.ZERO

func settle():
	var track:float=hubs[2].x-hubs[0].x
	var base:float=hubs[1].z-hubs[0].z
	var ground=rest
	if sink!=Vector4.ZERO:
		ground=rest.duplicate()
		for i in 4:ground[i]-=sink[i]
	var angles=ROAD.seats(ground,base,track)
	pitch=angles.x
	heave=angles.y
	roll=angles.z

func sag(amount:Vector4):
	sink=amount
	for i in 4:hub_shift[i]=rest[i]-sink[i]
	settle()

func capture(b):
	var motor=b.motor
	sink=motor.tyres.sink
	hubs=b.k.flotte.hubs[b.car_key]
	radius=motor.radius
	spin=motor.spin.duplicate()
	lift=motor.lift.duplicate()
	hub_shift=motor.hub_shift.duplicate()
	rest=motor.rest.duplicate()
	lock=motor.lock
	input=b.steer
	for i in 4:yaw[i]=motor.wheel_yaw(i)
	settle()

func take(b,car):
	hubs=b.k.flotte.hubs[car.key]
	sink=car.tyres.sink
	radius=hubs[0].y-.006
	if car.track:
		spin=car.track.spin.duplicate()
		lock=car.steering
		input=signf(lock)*pow(minf(1.,absf(lock)/car.track.max_lock),1./1.236)
	else:spin.fill(car.roll)
	place(b,car.pos,car.yaw)

func place(b,p:Vector2,heading:float):
	var side=b.right(heading)
	var nose=b.forward(heading)
	for i in 4:
		var hub:Vector3=hubs[i]
		var point=p+side*hub.x-nose*hub.z
		lift[i]=b.motor.ground_height(b,point,side,nose)
		rest[i]=ROAD.contact(point,lift[i])
		hub_shift[i]=rest[i]-sink[i]
	settle()

func resume(b):
	var motor=b.motor
	b.steer=input
	motor.lock=lock
	motor.hold_lock=absf(lock)>.001
	motor.spin=spin.duplicate()
	motor.lift=lift.duplicate()
	motor.hub_shift=hub_shift.duplicate()
	motor.rest=rest.duplicate()
	motor.pitch=pitch
	motor.heave=heave
	motor.roll=roll

func show(car,center:=Vector2(INF,INF)):
	if car.wheels.size()!=4 or (car.track and not car.detail):return
	if not is_finite(center.x):center=car.pos
	var heading:float=car.model.rotation.y
	var p=JOUNCE.passive(car.key,hubs,hub_shift,Vector3(pitch,heave+car.suspension,roll+car.lean))
	var local=Basis.from_euler(Vector3(p.x,.0,p.z))
	var offset=JOUNCE.offset(local,p.y,hubs[0].y)
	car.model.rotation=Vector3(p.x,heading,p.z)
	car.model.position=Vector3(center.x,0.,center.y)+offset.rotated(Vector3.UP,heading)
	var inverse=local.transposed()
	if car.shadow:car.shadow.axle(rest,yaw[0],yaw[2])
	for i in 4:
		var rim=Basis.from_euler(Vector3(spin[i]*(-1 if i<2 else 1),yaw[i]+(PI if i<2 else 0.),0.))
		car.wheels[i].transform=Transform3D(inverse*rim,inverse*(hubs[i]+Vector3.UP*hub_shift[i]-offset))
		car.wheels[i].set_instance_shader_parameter("achse",ROAD.axis(i,rest[i]-hub_shift[i]))

func pushed(b,car,p:Vector2,heading:float):
	# Bei angezogener Feststellbremse bleiben die Hinterräder blockiert.
	# Die Vorderachse rollt nur um die Projektion des Stoßwegs in Lenkrichtung.
	var turn=angle_difference(heading,car.yaw)
	var axis:Vector2=car.axis.rotated(turn*.5)
	var delta=p-car.pos
	var along=axis.dot(delta)
	var across=axis.cross(delta)
	var chord=2.*sin(turn*.5)
	for i in 4:
		var hub:Vector3=hubs[i]
		if i%2==0:
			var d=(along-chord*hub.x)*cos(yaw[i])-(across-chord*hub.z)*sin(yaw[i])
			spin[i]=wrapf(spin[i]-d/(radius-.781*sink[i]),-PI,PI)
	place(b,p,heading)
	if car==b.traffic.active and not b.driving:
		resume(b)
