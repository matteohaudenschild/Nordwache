extends RefCounted

# Rollgeometrie des Verkehrs. Die Radmitten kommen aus demselben
# Blender-Modell wie die Achsen des selbst gefahrenen Wagens.
const JOUNCE=preload("res://code/Federweg.gd")
const ROAD=preload("res://code/Fahrgrund.gd")
var contact:=PackedFloat32Array([0.,0.,0.,0.])
var spring_pose:=Vector3.ZERO
var spring_old:=Vector3.ZERO
var spring_rate:=Vector3.ZERO
var aligned:=false
var hubs:Array
var rear:float
var base:float
var radius:float
var steer:=PackedFloat32Array([0.,0.,0.,0.])
var last_steer:=PackedFloat32Array([0.,0.,0.,0.])
var spin:=PackedFloat32Array([0.,0.,0.,0.])
var spin_step:=PackedFloat32Array([0.,0.,0.,0.])
var travel:=0.
var sine:=0.
var lean:=Vector2.ZERO
var old_lean:=Vector2.ZERO
var rate:=Vector2.ZERO
var load_side:=0.
var max_lock:=0.
var throttle:=0.
var deceleration:=.0
var stop_light:=0.

# Ein Profil pro Route. Die Wegstrecken stammen aus genau der Kurve,
# die auch zum Platzieren der Autos abgetastet wird.
class Bend:
	# Die Fahrspur wird über 3,30 m gemittelt. Die Integrale für Gerade
	# und Kreis schließen mit gleicher Krümmung an. So schlägt das Lenkrad
	# am Übergang allmählich ein und läuft nach dem Bogen wieder zurück.
	const HALF=1.65
	var start:Vector2
	var end:Vector2
	var incoming:Vector2
	var outgoing:Vector2
	var radius:float
	var length:float
	var k:float
	var inner:float

	func _init(path:Curve2D,i:int,r:float,span:float):
		start=path.get_point_position(2*i)
		end=path.get_point_position(2*i+1)
		incoming=path.get_point_out(2*i).normalized()
		outgoing=-path.get_point_in(2*i+1).normalized()
		radius=r
		length=span
		k=(PI*.5)/length
		inner=r*sin(HALF*k)/(HALF*k)

	func edge(s:float)->Vector2:
		var w=s+HALF
		var h=s-HALF
		var u=(radius*(1.-cos(w*k))/k-h*h*.5)/(2.*HALF)
		var v=(w-sin(w*k)/k)*radius/(2.*HALF)
		return Vector2(u,v)

	func point(s:float)->Vector2:
		if s<HALF:
			var p=edge(s)
			return start+incoming*p.x+outgoing*p.y
		if s>length-HALF:
			var p=edge(length-s)
			return end-outgoing*p.x-incoming*p.y
		return start+incoming*(inner*sin(s*k))+outgoing*(radius-inner*cos(s*k))

class Profile:
	var turns:=PackedVector2Array()
	var bends:Array[Bend]=[]
	var radius:=0.
	func _init(path:Curve2D,r:float):
		radius=r
		for i in 4:
			var start=path.get_closest_offset(path.get_point_position(2*i)) if i else 0.
			var end=path.get_closest_offset(path.get_point_position(2*i+1))
			turns.append(Vector2(start,end-start))
			bends.append(Bend.new(path,i,r,end-start))

	func point(car,at:float)->Vector2:
		for i in turns.size():
			var s:float=at-turns[i].x
			if s>turns[i].y+Bend.HALF:s-=car.length
			if s>=-Bend.HALF:return bends[i].point(s)
		return car.route.sample_baked(at)

	func limit(car,wet:bool,dt:float)->float:
		var top:float=car.requested
		var distance:float=car.at+car.speed*dt
		for turn in turns:
			var ahead:float=turn.x-distance
			if ahead < -turn.y-.46:ahead+=car.length
			if ahead>30.:continue
			# Die Geschwindigkeit ergibt sich aus der Querbeschleunigung.
			# Eine S-Kurve verteilt die Bremsarbeit über den Anfahrweg.
			var v2=radius*(2.37 if wet else 3.19)
			var difference=top*top-v2
			if difference<=0.:return top
			var approach=maxf(3.2,difference*.75/(2.03 if wet else 2.45))
			return sqrt(v2+difference*smoothstep(0.,approach,ahead-.59))
		return top

func accelerate(car,request:float,dt:float):
	var speed:float=car.speed
	if request>speed:
		var target=minf(2.58,sqrt(8.9*(request-speed)))
		throttle=move_toward(throttle,target,4.55*dt)
		car.speed=minf(request,speed+dt*throttle)
	else:
		throttle=0.
		car.speed=maxf(request,speed-dt*10.74)
	deceleration=maxf(.0,(speed-car.speed)/dt)
	if car.speed<speed-.33*dt or car.speed<.18:stop_light=.19
	else:stop_light=maxf(0.,stop_light-dt)
	car.braking=stop_light>0.

func setup(centers:Array,lock:float):
	hubs=centers
	rear=hubs[1].z
	base=rear-hubs[0].z
	radius=hubs[0].y-.006
	max_lock=lock

func reset():
	deceleration=.0
	throttle=0.
	stop_light=0.
	steer.fill(0.)
	last_steer.fill(0.)
	spin.fill(0.)
	spin_step.fill(0.)
	lean=Vector2.ZERO
	old_lean=Vector2.ZERO
	rate=Vector2.ZERO
	travel=0.
	sine=0.
	load_side=0.
	aligned=false
	spring_rate=Vector3.ZERO

func sample_road(center:Vector2,direction:Vector2):
	var side=Vector2(-direction.y,direction.x)
	for i in 4:
		var hub:Vector3=hubs[i]
		contact[i]=ROAD.contact(center+side*hub.x-direction*hub.z)

func rise(car,dt:float):
	if not car.detail:
		aligned=false
		return
	sample_road(car.pos,car.axis)
	if car.tyres.active:
		for i in 4:contact[i]-=car.tyres.sink[i]
	var target=ROAD.seats(contact,base,hubs[2].x-hubs[0].x)
	if not aligned:
		spring_pose=target
		spring_rate=Vector3.ZERO
		aligned=true
	spring_old=spring_pose
	var count=clampi(ceili(dt*89.),1,10)
	var h=dt/count
	for j in count:
		spring_rate+=((target-spring_pose)*111.-spring_rate*14.75)*h
		spring_pose+=spring_rate*h

func move(car,end:Vector2,v0:float,dt:float,nearby:bool):
	# Der Mittelpunkt bleibt auf seiner Verkehrsspur. Die Hinterachse
	# folgt ihm ohne Seitenversatz. Bei einer Drehung um d ist die seitliche
	# Verschiebung der Radmitte in der mittleren Fahrtrichtung 2*r*sin(d/2).
	var offset:Vector2=end-car.pos
	var old:Vector2=car.axis
	var dx:=old.dot(offset)
	var dy:=old.cross(offset)
	var turn:=2.*atan2(dy,2.*rear+dx)
	if absf(turn)<.000003:turn=0.
	var direction:=old if turn==0. else old.rotated(turn).normalized()
	car.pos=end
	car.axis=direction
	car.yaw=atan2(-direction.x,-direction.y)
	if not nearby:
		aligned=false
		return
	rise(car,dt)
	var medium:=(direction+old).normalized()
	sine=2.*sin(turn*.5)
	travel=medium.dot(offset)
	if travel>.00017:car.steering=clampf(atan2(base*sine,travel),-max_lock,max_lock)
	var forward_load=clampf((car.speed-v0)/(dt*9.81),-.99,.62)
	load_side=clampf(turn*(car.speed+v0)/(19.62*dt),-.86,.86)
	suspend(Vector2(forward_load*.037,load_side*.056),dt)
	roll()

func suspend(target:Vector2,dt:float):
	old_lean=lean
	# Die Federung reagiert auf die Beschleunigung und beruhigt sich im Stand.
	var split=2 if dt>.036 else 1
	var sub=dt/split
	for i in split:
		rate+=((target-lean)*118.-rate*15.3)*sub
		lean+=rate*sub

# Auch nach einem Stoß rollen die Räder weiter. Sie bleiben beim
# seitlichen Rutschen auf ihrem letzten Lenkwinkel.
func coast(car,dt:float):
	rise(car,dt)
	load_side=0.
	if not lean.is_zero_approx() or not rate.is_zero_approx():suspend(Vector2.ZERO,dt)
	else:
		old_lean=Vector2.ZERO
		lean=Vector2.ZERO
	if not car.slide_moved:
		spin_step.fill(0.)
		return
	car.slide_moved=false
	var step=angle_difference(car.slide_yaw,car.yaw)
	var axis:Vector2=car.axis.rotated(step*.5)
	var offset:Vector2=car.pos-car.slide_origin
	var turn=-2.*sin(step*.5)
	var advance=axis.dot(offset)
	var sideways=axis.cross(offset)
	for j in 4:
		var wheel:Vector3=hubs[j]
		last_steer[j]=steer[j]
		var along=advance-wheel.x*turn
		var across=sideways-wheel.z*turn
		spin_step[j]=-(along*cos(steer[j])-across*sin(steer[j]))/radius
		spin[j]=wrapf(spin[j]+spin_step[j],-PI,PI)

func roll():
	for j in 4:
		var wheel:Vector3=hubs[j]
		var along=travel-wheel.x*sine
		var across=(rear-wheel.z)*sine
		last_steer[j]=steer[j]
		if along>.00008 and j%2==0:
			steer[j]=clampf(-atan2(across,along),-max_lock-.115,max_lock+.115)
		spin_step[j]=-sqrt(along*along+across*across)/radius
		spin[j]=wrapf(spin[j]+spin_step[j],-PI,PI)

func present(car,t:float,center:=Vector2(INF,INF)):
	if not is_finite(center.x):center=car.pos
	if car.park and car.stationary:
		car.park.show(car,center)
		return
	if car.wheels.size()!=4 or not car.detail:return
	var f=clampf(t,0.,1.)
	var heading:float=car.model.rotation.y
	sample_road(center,Vector2(-sin(heading),-cos(heading)))
	var surface=contact
	if car.tyres.active:
		surface=contact.duplicate()
		for i in 4:
			contact[i]-=car.tyres.sink[i]
			car.wheels[i].set_instance_shader_parameter("achse",ROAD.axis(i,car.tyres.sink[i]))
	var plane=spring_old.lerp(spring_pose,f) if aligned else ROAD.seats(contact,base,hubs[2].x-hubs[0].x)
	var angle=old_lean.lerp(lean,f)+Vector2(plane.x,plane.z)
	var smooth=JOUNCE.passive(car.key,hubs,contact,Vector3(angle.x,car.suspension+plane.y,angle.y+car.lean))
	var local=Basis.from_euler(Vector3(smooth.x,.0,smooth.z))
	var offset=JOUNCE.offset(local,smooth.y,hubs[0].y)
	car.model.rotation=Vector3(smooth.x,heading,smooth.z)
	car.model.position=Vector3(center.x,0.,center.y)+offset.rotated(Vector3.UP,heading)
	# Die Achsen tragen die Räder weiter senkrecht zur Straße.
	var upright=local.transposed()
	if car.shadow:car.shadow.axle(surface,lerpf(last_steer[0],steer[0],f),lerpf(last_steer[2],steer[2],f))
	for i in 4:
		var yaw=lerpf(last_steer[i],steer[i],f)+(PI if i<2 else 0.)
		var x=(spin[i]+spin_step[i]*(t-1.))*(-1. if i<2 else 1.)
		var wheel=Basis.from_euler(Vector3(x,yaw,0.))
		car.wheels[i].transform=Transform3D(upright*wheel,upright*(hubs[i]+Vector3.UP*contact[i]-offset))
