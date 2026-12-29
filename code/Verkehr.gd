extends Node3D
# Geschlossene Fahrspuren mit tangentialen Kurven. Die Ecken sind Kreisbögen,
# so dass die Fahrzeuge beim Abbiegen nicht seitwärts über den Bordstein rutschen.
class Wagen:
	var model:MeshInstance3D
	var route:Curve2D
	var leader
	var origin:=0.
	var at:=0.
	var length:=0.
	var requested:=0.
	var speed:=0.
	var pos:=Vector2.ZERO
	var axis:=Vector2.RIGHT
	var key:=""
	var detail:=false
	var wheels=[]
	var roll:=0.

var cars=[]
var b
var k
var enabled:=false
var sound:AudioStreamPlayer3D
var nearest:=INF

func setup(world,player):
	k=world
	b=player
	path(-220.,-198.,220.,248.,11,9.12,.071)
	path(-123.,-116.,123.,98.,7,7.37,.185)
	path(-33.,-33.16,33.,20.88,2,5.63,.346)
	path(-123.,98.,33.,174.,4,7.85,.083)
	path(-123.,174.,123.,248.,5,7.22,.114)
	sound=AudioStreamPlayer3D.new()
	add_child(sound)
	sound.stream=preload("res://audio/rollen.wav")
	sound.max_distance=38.
	sound.unit_size=3.4
	sound.volume_db=-18.
	sound.attenuation_filter_cutoff_hz=7200.
	reset()

func path(x0:float,z0:float,x1:float,z1:float,n:int,speed:float,phase:float):
	var r=6.01
	var shift=-1.84 if x0< -200. else 1.84
	var curve=Curve2D.new()
	curve.bake_interval=.28
	var corners=[Vector2(x0+shift,z0+shift),Vector2(x1-shift,z0+shift),Vector2(x1-shift,z1-shift),Vector2(x0+shift,z1-shift)]
	if shift<0.:corners.reverse()
	for i in 4:
		var p=corners[i]
		var a=p.direction_to(corners[(i+3)%4])
		var z=p.direction_to(corners[(i+1)%4])
		curve.add_point(p+a*r,Vector2.ZERO,-a*.55228475*r)
		curve.add_point(p+z*r,-z*.55228475*r,Vector2.ZERO)
	curve.add_point(curve.get_point_position(0))
	var first=cars.size()
	for i in n:
		var item=Wagen.new()
		item.key=str((cars.size()+i/2)%4)
		item.model=k.put("parkauto"+item.key,Vector3.ZERO,0.,self)
		item.model.layers=17
		item.model.name="Stadtverkehr"+str(cars.size())
		item.model.visibility_range_end=121.
		item.route=curve
		item.length=curve.get_baked_length()
		item.origin=item.length*fposmod(phase+float(i)/n,1.)
		item.requested=speed
		item.leader=first+(i+1)%n
		cars.append(item)

func reset():
	enabled=false
	visible=false
	if sound:sound.stop()
	b.street_cars.clear()
	for car in cars:
		car.at=car.origin
		car.speed=car.requested
		sample(car)
		car.model.visible=false

func sample(car):
	car.pos=car.route.sample_baked(car.at)
	var after=car.route.sample_baked(fposmod(car.at+.157,car.length))
	var before=car.route.sample_baked(fposmod(car.at-.157,car.length))
	car.axis=before.direction_to(after)

func ensure_clear():
	for car in cars:
		for i in 6:
			if car.pos.distance_squared_to(b.pos)>44. and car.pos.distance_squared_to(b.car_pos)>44.:break
			car.at=fposmod(car.at+14.2,car.length)
			sample(car)

func limit(car,obstacle:Vector2,extra:float,side:float)->float:
	var to=obstacle-car.pos
	var f=to.dot(car.axis)
	var x=absf(car.axis.cross(to))
	if f< -1.6 or x>side:return 100.
	var gap=maxf(0.,f-2.67-extra)
	return sqrt(gap*8.371)

func run(dt:float):
	if not b.free_mode:
		if enabled:reset()
		return
	if not enabled:
		enabled=true
		visible=true
		ensure_clear()
	var player=b.where()
	b.street_cars.clear()
	var local=null
	nearest=1000.
	var direction=b.forward(b.car_angle)
	for car in cars:
		var throttled=car.requested
		var forward_gap=fposmod(cars[car.leader].at-car.at,car.length)
		if forward_gap<13.:
			throttled=minf(throttled,sqrt(maxf(forward_gap-5.73,0.)*8.2))
		var d=car.pos.distance_squared_to(player)
		if d<654.:
			if not b.driving:throttled=minf(throttled,limit(car,b.pos,.42,1.643))
			for j in [-1,0,1]:
				throttled=minf(throttled,limit(car,b.car_pos+direction*j*1.14,1.1,2.1))
		if d<nearest:
			local=car
			nearest=d
		if car.pos.distance_squared_to(b.car_pos)<467. and not b.driving and d>=654.:
			throttled=minf(throttled,limit(car,b.car_pos,2.33,2.52))
		var next=car.route.sample_baked(fposmod(car.at+5.25,car.length))
		if car.axis.dot(car.pos.direction_to(next))<.988:throttled=minf(throttled,4.52)
		car.speed=move_toward(car.speed,throttled,dt*(10.74 if throttled<car.speed else 2.88))
		car.at=fposmod(car.at+car.speed*dt,car.length)
		sample(car)
		car.model.visible=d<15200.
		if car.model.visible:
			var close=d<(864. if car.detail else 637.)
			if close!=car.detail:
				car.detail=close
				if close and car.wheels.is_empty():
					for x in [-.779,.779]:
						for z in [-1.269,1.211]:
							var wheel=k.put("rad",Vector3(x,.321,z),PI if x<0 else 0.,car.model)
							car.wheels.append(wheel)
				for m in car.wheels:m.visible=close
				car.model.mesh=k.meshes[("verkehr" if close else "parkauto")+car.key]
			if close:
				car.roll=wrapf(car.roll-dt*car.speed/.317,-PI,PI)
				for j in 4:car.wheels[j].rotation.x=car.roll*(-1. if j<2 else 1.)
			car.model.position=b.xyz(car.pos)
			car.model.rotation.y=atan2(-car.axis.x,-car.axis.y)
		if d<205.:b.street_cars.append(car)
	if local!=null and local.speed>.3:
		sound.global_position=b.xyz(local.pos,.394)
		sound.pitch_scale=.738+local.speed*.0836
		sound.volume_db=-24.5+minf(local.speed,8.2)
		if not sound.playing:sound.play()
	elif sound.playing:sound.stop()
