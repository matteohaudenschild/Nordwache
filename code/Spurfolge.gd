extends RefCounted

# Rollgeometrie des Verkehrs. Die Radmitten kommen aus demselben
# Blender-Modell wie die Achsen des selbst gefahrenen Wagens.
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
	if not nearby:return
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

func present(car,t:float):
	if car.park and car.stationary:
		car.park.show(car)
		return
	if car.wheels.size()!=4 or not car.detail:return
	var f=clampf(t,0.,1.)
	var angle=old_lean.lerp(lean,f)
	var z:float=angle.y+car.lean
	car.model.rotation=Vector3(angle.x,car.model.rotation.y,z)
	# Das Gehäuse darf wanken. Radaufstand und Radsturz bleiben dabei
	# unabhängig von der Karosserie. Die Gegenrotation wirkt nur auf die Räder.
	var upright=Basis.from_euler(Vector3(angle.x,0.,z)).transposed()
	var offset=Vector3.UP*car.model.position.y
	if car.shadow:car.shadow.transform=Transform3D(upright*car.footprint,-(upright*offset))
	for i in 4:
		var yaw=lerpf(last_steer[i],steer[i],f)+(PI if i<2 else 0.)
		var x=(spin[i]+spin_step[i]*(t-1.))*(-1. if i<2 else 1.)
		var wheel=Basis.from_euler(Vector3(x,yaw,0.))
		car.wheels[i].transform=Transform3D(upright*wheel,upright*(hubs[i]-offset))
