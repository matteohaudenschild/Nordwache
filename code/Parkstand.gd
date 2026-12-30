extends RefCounted
# Von der Karosserie unabhängig ausgerichtete Radnaben. Beim Fahrzeugwechsel
# bleibt der Stand beim Auto, auch wenn seine Nahansicht ausgelagert wird.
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

func settle():
	var track:float=hubs[2].x-hubs[0].x
	var base:float=hubs[1].z-hubs[0].z
	heave=(lift[0]+lift[1]+lift[2]+lift[3])*.25
	roll=(lift[2]+lift[3]-lift[0]-lift[1])/(track*2.)
	pitch=(lift[0]+lift[2]-lift[1]-lift[3])/(base*2.)

func capture(b):
	var motor=b.motor
	hubs=b.k.flotte.hubs[b.car_key]
	radius=motor.radius
	spin=motor.spin.duplicate()
	lift=motor.lift.duplicate()
	lock=motor.lock
	input=b.steer
	for i in 4:yaw[i]=motor.wheel_yaw(i)
	settle()

func take(b,car):
	hubs=b.k.flotte.hubs[car.key]
	radius=hubs[0].y-.006
	if car.track:
		spin=car.track.spin.duplicate()
		lock=car.steering
		input=signf(lock)*pow(minf(1.,absf(lock)/car.track.max_lock),1./1.236)
	else:spin.fill(car.roll)

func resume(b):
	var motor=b.motor
	b.steer=input
	motor.lock=lock
	motor.hold_lock=absf(lock)>.001
	motor.spin=spin.duplicate()
	motor.lift=lift.duplicate()
	motor.pitch=pitch
	motor.heave=heave
	motor.roll=roll

func show(car):
	if car.wheels.size()!=4 or (car.track and not car.detail):return
	var angle=Vector3(pitch,0.,roll+car.lean)
	car.model.rotation=Vector3(pitch,car.model.rotation.y,angle.z)
	car.model.position.y=heave+car.suspension
	var inverse=Basis.from_euler(angle).transposed()
	var offset=Vector3.UP*car.model.position.y
	if car.shadow:car.shadow.transform=Transform3D(inverse*car.footprint,-(inverse*offset))
	for i in 4:
		var rim=Basis.from_euler(Vector3(spin[i]*(-1 if i<2 else 1),yaw[i]+(PI if i<2 else 0.),0.))
		car.wheels[i].transform=Transform3D(inverse*rim,inverse*(hubs[i]+Vector3.UP*lift[i]-offset))

func pushed(b,car,p:Vector2,heading:float):
	# Bei angezogener Feststellbremse bleiben die Hinterräder blockiert.
	# Die Vorderachse rollt nur um die Projektion des Stoßwegs in Lenkrichtung.
	var turn=angle_difference(heading,car.yaw)
	var axis:Vector2=car.axis.rotated(turn*.5)
	var delta=p-car.pos
	var along=axis.dot(delta)
	var across=axis.cross(delta)
	var chord=2.*sin(turn*.5)
	var dir:Vector2=b.forward(heading)
	var side:Vector2=b.right(heading)
	for i in 4:
		var hub:Vector3=hubs[i]
		if i%2==0:
			var d=(along-chord*hub.x)*cos(yaw[i])-(across-chord*hub.z)*sin(yaw[i])
			spin[i]=wrapf(spin[i]-d/radius,-PI,PI)
		var point=p+side*hub.x-dir*hub.z
		lift[i]=b.motor.ground_height(b,point,side,dir)
	settle()
	if car==b.traffic.active and not b.driving:
		resume(b)
