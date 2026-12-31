extends Node3D
signal swapped(old_vehicle,new_vehicle)
# Geschlossene Fahrspuren mit tangentialen Kurven. Die Ecken sind Kreisbögen,
# so dass die Fahrzeuge beim Abbiegen nicht seitwärts über den Bordstein rutschen.
const ROAD=preload("res://code/Fahrgrund.gd")
const PARK=preload("res://code/Parkstand.gd")
const PERSON=preload("res://code/Insasse.gd")
const FOLGE=preload("res://code/Spurfolge.gd")
const FAHRWERK=preload("res://code/Fahrwerk.gd")
const LABEL={"0":"Kompaktwagen","1":"Kombi","2":"Limousine","3":"SUV","4":"Transporter","dienst":"Dienstwagen"}
class Wagen:
	var track
	var park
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
	var full:=false
	var distant:=false
	var wheels=[]
	var roll:=0.
	var width:=.89
	var extent:=2.05
	var radii:=Vector2.ZERO
	var driver
	var passenger
	var guest_id:=0
	var npc_id:=1
	var far_model
	var original:=Transform3D.IDENTITY
	var stationary:=false
	var taken:=false
	var yielding:=0.
	var halt
	var window_travel:=Vector2.ZERO
	var release_time:=.0
	var conversation:=.0
	var counter:=.0
	var window_side:=0
	var collision_hold:=0.
	var suspension:=0.
	var lean:=0.
	var steering:=0.
	var indication:=0
	var indicator:=false
	var serial:=-1
	var drift:=Vector2.ZERO
	var spin:=0.
	var interrupted:=false
	var mass:=1300.
	var moment:=1.6
	var slide_moved:=false
	var slide_origin:=Vector2.ZERO
	var slide_yaw:=0.
	var last_pos:=Vector2.ZERO
	var last_yaw:=0.
	var yaw:=0.
	var lag:=0.
	var elapsed:=1./60.
	var braking:=false
	var reverse:=false
	var yellow:=0
	var finish
	var tyres=preload("res://code/Reifendruck.gd").new()
	var shadow
	var front_lights
	var road_light
	func dress(k):
		tyres.setup(key,k.flotte.hubs[key])
		finish=k.flotte.paint(serial,key)
		finish.views.append(model)
		if far_model:
			finish.views.append(far_model)
			finish.views.append(far_model.get_meta("fern"))
		if model.has_meta("spiegelbild"):finish.views.append(model.get_meta("spiegelbild"))
		model.set_surface_override_material(0,finish.body if stationary or detail else finish.far)
		if not stationary:
			front_lights=k.flotte.lamps(model,key)
			road_light=preload("res://code/Fahrlicht.gd").new()
			road_light.build(k,model,key)
		if far_model:
			far_model.set_surface_override_material(0,finish.far)
			far_model.get_meta("fern").set_surface_override_material(0,finish.far)
		if finish.far and model.has_meta("spiegelbild"):
			model.get_meta("spiegelbild").set_surface_override_material(0,finish.far)
		shadow=preload("res://code/Bodenschatten.gd").new()
		shadow.install(k,model,key)
	func dent(hit:Vector2,n:Vector2,v:float,skid:=.0):
		var side=Vector2(-axis.y,axis.x)
		var where=Vector2(hit.dot(side),-hit.dot(axis))
		var inward=Vector2(n.dot(side),-n.dot(axis))
		tyres.impact(where,inward,v)
		finish.impact(where,inward,v,skid)
	func jolt(delta:Vector2,turn:float):
		if stationary:return
		var local=Vector2(axis.dot(delta),axis.cross(delta))
		if driver:driver.tug(local,turn)
		if passenger:passenger.tug(local,turn)
	func bump(n:Vector2,impulse:float):
		lean=clampf(n.cross(axis)*impulse*.012,-.107,.107)
		suspension=-minf(.046,impulse*.0052)
		collision_hold=4.2
	func bounds():
		radii=FAHRWERK.RADII[key]
		width=FAHRWERK.MODES[key][1]
		extent=FAHRWERK.MODES[key][2]
		mass=FAHRWERK.MODES[key][0]
		moment=.31*(width*width+extent*extent)
	func clear_parking(k):
		if park:
			if shadow:shadow.clear()
			for i in wheels.size():
				wheels[i].transform=Transform3D(Basis(Vector3.UP,PI if i<2 else .0),k.flotte.hubs[key][i])
				wheels[i].set_instance_shader_parameter("achse",ROAD.axis(i))
		park=null
	func reset_motion():
		lag=0.
		halt=null
		window_travel=Vector2.ZERO
		release_time=.0
		conversation=.0
		counter=.0
		window_side=0
		slide_moved=false
		elapsed=1./60.
		drift=Vector2.ZERO
		spin=0.
		interrupted=false
		reverse=false
		yellow=0
		braking=false
	# Die Tangente der Bahn weicht in der Kurve von der Karosserieachse
	# ab. Für den Stoß zählen Translation und Drehung am Kontaktpunkt.
	func velocity()->Vector2:
		if speed<=0.:return drift
		var moved=pos-last_pos
		if moved.length_squared()>.0000001 and absf(moved.length()-speed*elapsed)<.013:
			return moved/elapsed+drift
		return axis*(-speed if reverse else speed)+drift
	func rotation_rate()->float:
		if not track or speed<=0.:return spin
		return spin+clampf(angle_difference(yaw,last_yaw)/elapsed,-1.62,1.62)
	func occupied()->bool:
		return not stationary and not taken and (not driver or not driver.dead)
	func injured()->bool:
		return (driver and driver.vitality<100.) or (passenger and passenger.vitality<100.)
	func stopped()->bool:
		return (stationary or speed<.58) and drift.is_zero_approx() and spin==0.
	func distance(p:Vector2)->float:
		var v=p-pos
		var longitudinal=maxf(0.,absf(v.dot(axis))-extent)
		var lateral=maxf(0.,absf(v.cross(axis))-width)
		return sqrt(longitudinal*longitudinal+lateral*lateral)
	func show_car(enable:bool):
		model.visible=enable
		if far_model:far_model.visible=enable
	func align(p:Vector2,a:float):
		pos=p
		axis=Vector2(-sin(a),-cos(a))
		yaw=a
		last_pos=pos
		last_yaw=yaw
		model.position=Vector3(p.x,ROAD.contact(p),p.y)
		model.rotation=Vector3(0.,a,0.)
		if far_model:far_model.transform=model.transform

var cars=[]
var lots=[]
var selection
var delivery
var service
var active
var bins={}
var nearby=[]
var close_lots={}
var spare_wheels=[]
var check_lots:=Vector2(1.e7,1.e7)
var last_detail:=-1
var handover=preload("res://code/Platztausch.gd").new()
var dismounted=[]
var footpaths={}
var contact=preload("res://code/Kontakt.gd").new()
var junctions=preload("res://code/Kreuzung.gd").new()
var zebra=preload("res://code/Ueberweg.gd").new()
var lights=preload("res://code/Ampel.gd").new()
var played:=0.
var frame:=0
var interval:=1./60.
var previous_tile:=Vector2i(-200,-200)
var previous_key:=""
var activated:=false
const CELL=22.
var b
var k
var enabled:=false
var sound:AudioStreamPlayer3D
var audible:=preload("res://code/Funk.gd").has_output()
var nearest:=INF
var stop_lines={}
var profiles={}
func add_crossings(paths:Array):
	stop_lines.clear()
	for car in cars:
		var route:Curve2D=car.route
		if stop_lines.has(route):continue
		var distances=[]
		for line in paths:
			var center:Vector2=(line[0]+line[1])*.5
			var offset=route.get_closest_offset(center)
			var p=route.sample_baked(offset)
			var edge=Geometry2D.get_closest_point_to_segment(p,line[0],line[1])
			if p.distance_to(edge)>2.7:
				distances.append(-1.)
				continue
			distances.append(route.get_closest_offset(edge))
		stop_lines[route]=distances

func setup(world,player,shift):
	service=shift
	k=world
	b=player
	b.traffic=self
	path(-220.,-198.,220.,248.,11,9.12,.071,true)
	path(-123.,-116.,123.,98.,7,7.37,.185)
	path(-33.,-33.16,33.,20.88,2,5.63,.346)
	path(-123.,98.,33.,174.,4,7.85,.083)
	path(-123.,174.,123.,248.,5,7.22,.114)
	# Gegenrichtung vor dem Objekt, Zubringer und die beiden äußeren Ufer.
	path(-123.,-116.,123.,20.88,7,8.52,.092,true)
	path(-220.,20.88,-123.,174.,4,8.08,.063)
	path(123.,20.88,220.,98.,3,7.77,.321)
	path(123.,-198.,220.,-116.,2,8.11,.437)
	path(-220.,-33.16,-33.,20.88,3,7.83,.216)
	path(33.,-33.16,220.,20.88,3,7.56,.258)
	zebra.setup(k.crosswalks)
	lights.setup(k,b,cars)
	junctions.setup(cars,b,lights)
	for m in k.close_cars:
		park_car(m[0],m[1],m[2])
	for i in b.parked_list.size():
		park_car(b.parked_list[i],null,b.parked_keys[i])
	# Der Dienstwagen erhält eine freie Instanz, wenn sein Fahrer umsteigt.
	var own=k.put("wagen",b.xyz(b.STELLPLATZ),-PI*.5)
	selection=park_car(own,null,"dienst")
	for center in k.flotte.hubs.dienst:
		var wheel=k.put("rad",center,PI if center.x<0. else 0.,own)
		wheel.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wheel.set_instance_shader_parameter("achse",ROAD.axis(selection.wheels.size()))
		selection.wheels.append(wheel)
	k.car_image(own,"dienst")
	b.driver=PERSON.new()
	b.body_shell.add_child(b.driver)
	b.driver.create(k,0,true)
	b.driver.place("dienst")
	b.driver.visible=false
	sound=AudioStreamPlayer3D.new()
	add_child(sound)
	sound.stream=preload("res://audio/rollen.wav")
	sound.max_distance=38.
	sound.unit_size=3.4
	sound.volume_db=-18.
	sound.attenuation_filter_cutoff_hz=7200.
	# Schicht.setup stellt den Fuhrpark nach den Fußwegrouten auf.

func create_delivery():
	delivery=Wagen.new()
	delivery.key="4"
	delivery.serial=63
	delivery.npc_id=2
	delivery.bounds()
	delivery.track=FOLGE.new()
	delivery.track.setup(k.flotte.hubs["4"],FAHRWERK.MODES["4"][4])
	delivery.model=k.put("parkauto4",Vector3(17.743,0.,50.))
	delivery.model.name="Lieferwagen"
	delivery.model.visible=false
	delivery.dress(k)
	delivery.finish.body.set_shader_parameter("lackfarbe",Color("d4d7da"))
	k.car_image(delivery.model,"4")
	delivery.model.get_meta("spiegelbild").set_surface_override_material(0,delivery.finish.far)
	detail_for(delivery,5.,0.)
	return delivery.model

func delivery_update(show:bool,z:float):
	if not delivery or active==delivery:return
	var van=delivery
	if service.free_mode:
		if van.model.visible and not van.stationary and not van.interrupted:
			# Beim Wechsel ins freie Spiel ausrollen und die Warnblinker
			# einschalten. Eine echte Kollision hat den Impuls bereits gesetzt.
			if van.speed>.001:contact.shove(van,Vector2.ZERO,.0)
			van.interrupted=true
			van.speed=.0
		return
	var before:bool=van.model.visible
	van.model.visible=show
	if not show:return
	if not before:
		van.stationary=false
		van.interrupted=false
		van.align(Vector2(17.743,z),0.)
		van.driver.reset()
		van.driver.visible=true
		van.finish.reset()
		van.tyres.clear()
		van.speed=.0
	if van.stationary or van.interrupted:return
	var dt:float=maxf(.0001,service.ramp.interval)
	var dz:float=z-van.pos.y
	var old_speed:float=van.speed
	var signed:float=-old_speed if van.reverse else old_speed
	van.elapsed=dt
	van.last_pos=van.pos
	van.last_yaw=van.yaw
	van.pos.y=z
	van.model.position=b.xyz(van.pos)
	van.speed=absf(dz/dt)
	van.reverse=dz>.0001 or (service.phase=="back" and dz>-.0001 and z<=service.ramp.BAY)
	van.front_lights.visible=k.night>.24 or k.wetter.regen
	van.braking=van.speed<.085 or van.speed<old_speed-.085*dt
	van.road_light.condition(k,van.front_lights,van.finish.condition)
	van.road_light.shine(k,van.front_lights.visible,van.braking,van.reverse)
	van.road_light.limit(self,van,van.pos,van.axis)
	van.finish.wipe(fposmod(played*.643,1.) if k.wetter.regen else -1.)
	van.finish.state(true,van.front_lights.visible,van.braking,0,van.reverse)
	var track=van.track
	var acceleration=clampf((-dz/dt-signed)/dt,-7.,6.)
	track.rise(van,dt)
	track.suspend(Vector2(acceleration*.00446,.0),dt)
	track.spin_step.fill(dz/track.radius)
	van.roll=wrapf(van.roll+dz/track.radius,-PI,PI)
	track.spin.fill(van.roll)
	track.present(van,1.)
	if b.traces.spray.rain:b.traces.spray.traffic(b,van,van.pos.distance_squared_to(b.where()))
	if service.duty>=6:
		# Der Fahrer verlässt das abgestellte Fahrzeug. Die Ladebucht
		# liegt vollständig außerhalb der durchgehenden Fahrspuren.
		if before:dismount(van,van.driver)
		van.driver.visible=false
		van.park=PARK.new()
		van.park.take(b,van)
		van.stationary=true
		van.park.show(van)
		van.front_lights.visible=false
		van.road_light.visible=false
		van.finish.wipe(-1.)
		van.finish.state(false,false,false,0,false)

func delivery_after_hit(van,dt:float):
	van.suspension=move_toward(van.suspension,0.,dt*.254)
	van.lean=move_toward(van.lean,0.,dt*.354)
	van.model.position=b.xyz(van.pos,van.suspension)
	van.model.rotation.y=van.yaw
	if van.stationary:
		if van.park:van.park.show(van)
		return
	van.reverse=false
	van.braking=true
	van.front_lights.visible=k.night>.24 or k.wetter.regen
	van.road_light.condition(k,van.front_lights,van.finish.condition)
	van.road_light.shine(k,van.front_lights.visible,true,false)
	if van.front_lights.visible:van.road_light.limit(self,van,van.pos,van.axis)
	van.finish.wipe(fposmod(played*.643,1.) if k.wetter.regen else -1.)
	van.finish.state(true,van.front_lights.visible,true,2,false)
	van.track.coast(van,dt)
	van.track.present(van,1.)

func path(x0:float,z0:float,x1:float,z1:float,n:int,speed:float,phase:float,reverse:=false):
	var r=9.124 if reverse else 6.01
	var shift=-1.84 if reverse else 1.84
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
	profiles[curve]=FOLGE.Profile.new(curve,r)
	var first=cars.size()
	for i in n:
		var item=Wagen.new()
		item.key=str((cars.size()+int(i/2.))%5)
		item.serial=cars.size()
		item.npc_id=1+((cars.size()*7+4)%5)
		# Auf verschiedenen Strecken sitzt gelegentlich eine zweite Person
		# neben dem Fahrer. Die Belegung bleibt bis zum Schichtende gleich.
		if (item.serial*7+4)%13<5:item.guest_id=1+(item.npc_id+1+item.serial%3)%5
		item.bounds()
		item.model=k.put("parkauto"+item.key,Vector3.ZERO,0.,self)
		item.model.layers=1
		k.car_image(item.model,item.key)
		item.model.name="Stadtverkehr"+str(cars.size())
		item.model.visibility_range_end=121.
		item.route=curve
		item.length=curve.get_baked_length()
		item.track=FOLGE.new()
		item.track.setup(k.flotte.hubs[item.key],FAHRWERK.MODES[item.key][4])
		item.origin=item.length*fposmod(phase+float(i)/n,1.)
		item.requested=speed
		item.leader=first+(i+1)%n
		item.dress(k)
		cars.append(item)

func park_car(model,far,key:String):
	var item=Wagen.new()
	item.model=model
	item.far_model=far
	# Auch die ruhende Startpose enthält die Höhe des Fahrbahnbelags.
	model.position.y=ROAD.contact(b.plane(model.position))
	item.original=model.transform
	item.key=key
	item.serial=100+lots.size()
	item.bounds()
	item.stationary=true
	item.dress(k)
	lots.append(item)
	return item

func reset():
	handover.reset()
	zebra.reset()
	contact.reset()
	for item in close_lots.keys():rest_lot(item)
	check_lots=Vector2(1.e7,1.e7)
	if delivery:
		delivery.reset_motion()
		delivery.roll=0.
		delivery.track.reset()
		delivery.suspension=.0
		delivery.lean=.0
		delivery.collision_hold=.0
		delivery.speed=.0
		delivery.clear_parking(k)
		for i in 4:
			delivery.wheels[i].set_instance_shader_parameter("achse",ROAD.axis(i))
			delivery.wheels[i].transform=Transform3D(Basis(Vector3.UP,PI if i<2 else .0),k.flotte.hubs["4"][i])
		delivery.model.visible=false
		delivery.taken=false
		delivery.yielding=0.
		delivery.finish.reset()
		delivery.tyres.clear()
	enabled=false
	visible=false
	if active:active.finish.views.erase(b.body)
	active=selection
	b.motor.tyres=active.tyres
	active.finish.views.append(b.body)
	active.finish.shade()
	b.body.mesh=active.finish.shell(b.body.mesh)
	b.body.set_surface_override_material(0,active.finish.body)
	k.flotte.windshield(active.finish,b.body)
	played=0.
	frame=0
	lights.reset()
	if sound:sound.stop()
	for actor in dismounted:
		service.population.erase(actor)
		actor.visible=false
		actor.queue_free()
	dismounted.clear()
	footpaths.clear()
	if b.driver:
		b.driver.reset()
		b.driver.place("dienst")
	for car in lots:
		car.finish.reset()
		car.tyres.clear()
		car.clear_parking(k)
		car.reset_motion()
		car.stationary=true
		car.taken=false
		car.suspension=0.
		car.lean=0.
		car.collision_hold=0.
		car.align(b.plane(car.original.origin),car.original.basis.get_euler().y)
		car.show_car(car!=active)
	# Beim Neustart kann der zuvor aktive Dienstwagen einen Platten
	# gehabt haben. Auch die Naben auf die unbelastete Stellung setzen.
	b.motor.settle_at(b)
	for car in cars:
		car.finish.reset()
		if car.tyres.active:
			for i in car.wheels.size():car.wheels[i].set_instance_shader_parameter("achse",ROAD.axis(i))
		car.tyres.clear()
		car.park=null
		car.reset_motion()
		car.taken=false
		car.stationary=false
		car.at=car.origin
		car.speed=car.requested
		car.yielding=0.
		car.collision_hold=0.
		car.suspension=0.
		car.lean=0.
		car.roll=0.
		car.track.reset()
		car.steering=0.
		if car.driver:car.driver.reset()
		if car.passenger:car.passenger.reset()
		sample(car)
		car.last_pos=car.pos
		car.last_yaw=car.yaw
		car.model.visible=false
	junctions.reset(cars)
	rebuild()
	refresh(b.where(),true)

func sample(car):
	var profile=profiles[car.route]
	car.pos=profile.point(car,car.at)
	var before=profile.point(car,fposmod(car.at-2.*car.track.rear,car.length))
	car.axis=before.direction_to(car.pos)
	car.yaw=atan2(-car.axis.x,-car.axis.y)

func ensure_clear():
	for car in cars:
		if car.stationary or car.interrupted or car==active:continue
		for i in 6:
			if car.pos.distance_squared_to(b.pos)>44. and car.pos.distance_squared_to(b.car_pos)>44.:break
			car.at=fposmod(car.at+14.2,car.length)
			sample(car)
		# Beim Einstieg in die Welt fahren einige Wagen bereits im Bogen
		# oder stehen vor einer roten Ampel.
		var speed=profiles[car.route].limit(car,k.wetter.regen,0.)
		car.speed=lights.speed_limit(car,speed,k.wetter.regen)
		car.last_pos=car.pos
		car.last_yaw=car.yaw
	junctions.reset(cars)

func rebuild():
	bins.clear()
	previous_tile=Vector2i(-200,-200)
	for car in lots:
		if car==active:continue
		var tile=Vector2i((car.pos/CELL).floor())
		if not tile in bins:bins[tile]=[]
		bins[tile].append(car)

# Nur die nächsten Stellplätze benötigen getrennte Radmodelle. Beim Weitergehen
# wird derselbe Radsatz an einem anderen Fahrzeug wiederverwendet.
func rest_lot(item):
	for m in close_lots[item]:m.visible=false
	spare_wheels.append(close_lots[item])
	close_lots.erase(item)
	item.wheels=[]
	item.model.mesh=item.finish.shell(k.meshes["parknah"+item.key])
	item.model.set_surface_override_material(0,item.finish.body)

func approach_lots(player:Vector2):
	check_lots=player
	last_detail=k.detail_level
	var limit:float=[4.81,7.83,13.41][last_detail]
	for item in close_lots.keys():
		if item==active or player.distance_squared_to(item.pos)>(limit+1.29)*(limit+1.29):
			rest_lot(item)
	for item in nearby:
		if item==active or item.key=="dienst" or item in close_lots:continue
		if player.distance_squared_to(item.pos)>limit*limit:continue
		var hubs=k.flotte.hubs[item.key]
		var mesh=k.meshes["rad"+item.key]
		var set_wheels:Array=[]
		if not spare_wheels.is_empty():set_wheels=spare_wheels.pop_back()
		else:
			for i in 4:
				var tire=MeshInstance3D.new()
				tire.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				set_wheels.append(tire)
		for j in 4:
			var wheel=set_wheels[j]
			if not wheel.get_parent():item.model.add_child(wheel)
			elif wheel.get_parent()!=item.model:wheel.reparent(item.model,false)
			wheel.layers=item.model.layers
			wheel.mesh=mesh
			wheel.position=hubs[j]
			wheel.set_instance_shader_parameter("achse",ROAD.axis(j))
			wheel.rotation=Vector3(0.,PI if j<2 else 0.,0.)
			wheel.visible=true
		close_lots[item]=set_wheels
		item.wheels=set_wheels
		if not item.park:
			item.park=PARK.new()
			item.park.take(b,item)
		if item.tyres.active:item.park.sag(item.tyres.sink)
		item.park.show(item)
		item.model.mesh=item.finish.shell(k.meshes["verkehr"+item.key])
		item.model.set_surface_override_material(0,item.finish.body)

func refresh(player:Vector2,force:=false):
	var tile=Vector2i((player/CELL).floor())
	if previous_tile!=tile or force:
		previous_tile=tile
		nearby.clear()
		for y in range(tile.y-1,tile.y+2):
			for x in range(tile.x-1,tile.x+2):
				nearby.append_array(bins.get(Vector2i(x,y),[]))
	if force or last_detail!=k.detail_level or check_lots.distance_squared_to(player)>.85:
		approach_lots(player)
	b.street_cars.clear()
	if delivery and delivery!=active and delivery.model.visible and delivery.pos.distance_squared_to(player)<256.:
		b.street_cars.append(delivery)
	for car in nearby:
		if car!=active and car.pos.distance_squared_to(player)<256.:b.street_cars.append(car)
	if enabled:
		for car in cars:
			if car!=active and car.pos.distance_squared_to(player)<256.:b.street_cars.append(car)

func nearby_car():
	var best=null
	var closest=1.47
	var aimed=false
	var direction=b.forward(b.yaw)
	# Beim Griff an eine Tür zählt zuerst die Blickrichtung. Steht der
	# Spieler zwischen zwei Autos, darf die nähere Tür hinter seinem Rücken
	# weder die andere Tür noch ein Haltezeichen vom Gehweg aus überstimmen.
	if b.touches_car(b.pos,1.42) and service.valid_access(b.car_pos) and view_clear(active,b.car_pos-b.pos):
		var origin:Vector2=(b.pos-b.car_pos).rotated(b.car_angle)
		var half=Vector2(b.motor.half_width,b.motor.half_length)
		best=active
		closest=(origin.abs()-half).max(Vector2.ZERO).length()
		aimed=blocked(origin,direction.rotated(b.car_angle)*4.76,half)
	for car in b.street_cars:
		var distance=car.distance(b.pos)
		if distance>1.47 or (car.speed>.53 and distance>1.316):continue
		if not service.valid_access(car.pos):continue
		var focus=blocked((b.pos-car.pos).rotated(car.yaw),direction.rotated(car.yaw)*4.76,Vector2(car.width,car.extent))
		if (aimed and not focus) or (aimed==focus and distance>closest):continue
		if not view_clear(car,car.pos-b.pos):continue
		closest=distance
		best=car
		aimed=focus
	if aimed or absf(b.pitch)>.65:return best
	# Ein sichtbares Fahrzeug lässt sich auch vom Gehweg aus heranwinken.
	# In ein stehendes Fahrzeug steigt man weiterhin nur an der Tür ein.
	var aim=15.45
	for car in b.street_cars:
		if car.stationary or car.taken or car.interrupted:continue
		if car.stopped() and car.yielding<=0.:continue
		var delta:Vector2=car.pos-b.pos
		var z=direction.dot(delta)
		if z<1.6 or z>aim or absf(direction.cross(delta))>1.161+.077*z:continue
		if absf(1.63+tan(b.pitch)*z-.997)>1.38 or not service.valid_access(car.pos):continue
		if not view_clear(car,delta):continue
		best=car
		aim=z
	return best

# Separierende Achsen eines endlichen Sichtstrahls mit einer Box. Selbst
# schmale Gitterstäbe zwischen zwei Rasterzellen werden damit berücksichtigt.
func blocked(p:Vector2,v:Vector2,half:Vector2)->bool:
	var centre=p+v*.5
	if absf(centre.x)>half.x+absf(v.x)*.5 or absf(centre.y)>half.y+absf(v.y)*.5:return false
	return absf(centre.cross(v))<=half.x*absf(v.y)+half.y*absf(v.x)

func view_clear(car,delta:Vector2)->bool:
	if car!=active and blocked((b.pos-b.car_pos).rotated(b.car_angle),delta.rotated(b.car_angle),Vector2(b.motor.half_width,b.motor.half_length)):return false
	for other in b.street_cars:
		if other!=car and blocked((b.pos-other.pos).rotated(other.yaw),delta.rotated(other.yaw),Vector2(other.width,other.extent)):return false
	for rect in b.dynamic_boxes:
		if blocked(b.pos-rect.get_center(),delta,rect.size*.5):return false
	var n=maxi(1,ceili(delta.length()/1.9))
	var previous=Vector2i(-999,-999)
	for i in range(n+1):
		var tile=Vector2i(((b.pos+delta*float(i)/n)/b.CELL).floor())
		if previous==tile:continue
		previous=tile
		for id in b.grid.get(tile,[]):
			if id>=k.heights.size() or k.heights[id]<=.86:continue
			var rect:Rect2=b.obstacles[id]
			var radius:float=k.circles.get(rect,.0)
			if radius>.0:
				if is_finite(contact.circle_range(b.pos-rect.get_center(),delta,radius)):return false
			elif blocked(b.pos-rect.get_center(),delta,rect.size*.5):return false
	return true

func can_release(car)->bool:
	return car and car!=active and not car.stationary and not car.interrupted and car.yielding>.0 and not car.injured()

func release_signal()->bool:
	if b.driving:return false
	var car=nearby_car()
	if not can_release(car):return false
	car.yielding=.0
	car.halt=null
	car.release_time=.61 if car.speed<.24 else .0
	car.conversation=.0
	if car.driver:car.driver.respond=false
	if car.passenger:car.passenger.respond=false
	return true

func window_tick(car,dt:float):
	if car.release_time>.0:car.release_time=maxf(.0,car.release_time-dt)
	var delivery_note:bool=car==delivery and service.duty==5 and service.phase=="check"
	var waiting:bool=(car.yielding>.0 or delivery_note) and not car.stationary and not car.interrupted and not b.driving and not car.injured()
	var close:bool=waiting and car.speed<.18 and (b.pos.distance_squared_to(car.pos)<37.21 or delivery_note)
	if close:
		car.conversation+=dt
		# Bei schrägem Blick durch die Frontscheibe die zuletzt benutzte
		# Seite halten. Erst klar neben der zweiten Tür die Seite wechseln.
		var side:float=car.axis.cross(b.pos-car.pos)
		if car.window_side==0 or absf(side)>.84:
			var next=1 if side>.0 else -1
			if next!=car.window_side:
				car.window_side=next
				car.counter=.0
		car.counter+=dt
		if car.conversation>14.:car.conversation=14.
	else:
		car.conversation=.0
		car.counter=.0
		car.window_side=0
	var goal=Vector2.ZERO
	if close and car.counter>.172:
		if car.window_side<0:goal.x=1.
		else:goal.y=1.
	var rate=(.644 if car.key=="4" else .842)*dt
	var stage:Vector2=car.window_travel
	stage.x=move_toward(stage.x,goal.x,rate)
	stage.y=move_toward(stage.y,goal.y,rate)
	if stage!=car.window_travel:
		car.window_travel=stage
		car.finish.lower(Vector2(smoothstep(.0,1.,stage.x),smoothstep(.0,1.,stage.y)))
	if car.driver:car.driver.acknowledge=car.conversation

func message(car)->String:
	var desc=LABEL[car.key]
	if can_release(car) and not car.stopped():return desc+" hält an"
	if not car.stopped():return desc+" anhalten"
	if car!=active and not car.stationary and car.distance(b.pos)>1.47:return "Zur Tür gehen · "+desc
	if not b.free_mode and car!=selection:return desc+" übernehmen  ·  Freies Spiel"
	return "In den "+desc+" steigen" if car.key!="2" else "In die Limousine steigen"

func dismount(car,person,change:=false):
	if not person:return
	person.visible=false
	if person.dead:return
	# Start an der Tür. Bis zum Gehweg muss die ganze Strecke begehbar sein.
	var p:Vector2=car.pos
	var end:Vector2=p
	var best:=INF
	var plan=handover.route(self,car,person.passenger) if change else []
	if not plan.is_empty():
		p=plan[0]
		end=plan[1]
		best=.0
	else:
		for side in [1.,-1.]:
			var dir:Vector2=b.right(car.yaw)*side
			for off in [.22,-.72,.87]:
				var entry:Vector2=car.pos+dir*(car.width+.517)+car.axis*off
				var target:Vector2=entry
				if not b.space(entry,.297) or (not b.driving and b.pos.distance_squared_to(entry)<.378):continue
				var occupied:=false
				for other in dismounted:
					if other.flat().distance_squared_to(entry)<.392:
						occupied=true
						break
				if occupied:continue
				for i in range(1,28):
					var point=entry+dir*(i*.276)
					if not b.space(point,.296):break
					target=point
					if not b.road(point,-.46):break
				var weight=entry.distance_to(target)+(.32 if (side<0.)==person.passenger else 0.)
				# Vor dem Aussteigen den Weg zum Gehweg auch gegen die Person
				# am Schalter prüfen, damit die freie Tür bevorzugt wird.
				if not b.driving and Geometry2D.get_closest_point_to_segment(b.pos,entry,target).distance_squared_to(b.pos)<.58:weight+=5.
				for other in dismounted:
					if footpaths.get(other,other.flat()).distance_squared_to(target)<.504:weight+=4.
				if b.road(target,-.12):weight+=16.-1.64*entry.distance_to(target)
				if weight<best:
					best=weight
					p=entry
					end=target
	if best<INF:
		var a=preload("res://code/Figur.gd").new()
		add_child(a)
		a.style=person.suit.style
		var yaw=atan2(p.x-car.pos.x,p.y-car.pos.y)
		if not plan.is_empty():yaw=car.yaw+PI*.5*plan[2].side
		a.build(k,person.signed_id,p,yaw)
		if end.distance_to(p)>.16:footpaths[a]=end
		a.lod(b.where())
		a.vitality=person.vitality
		service.population.append(a)
		dismounted.append(a)
		if not plan.is_empty() and a.outfit:handover.take(a,person,plan)

func step_away(a,player:Vector2,dt:float):
	if a.emerging:return
	if footpaths.has(a):
		var goal:Vector2=footpaths[a]
		var point:Vector2=a.flat().move_toward(goal,.372)
		var clear=not b.touches_car(point,.241) and (b.driving or player.distance_to(point)>.61)
		if clear:
			for car in b.street_cars:
				if car.distance(point)<.278:
					clear=false
					break
		if clear:
			if a.go(goal,1.635,dt):footpaths.erase(a)
			return
	elif player.distance_squared_to(a.flat())<130.:
		a.face(player,dt)
	a.update(dt)

func switch_to(next)->bool:
	if not next:return false
	if next==active:return active.stopped()
	if not next.stopped() or (not next.stationary and next.distance(b.pos)>1.47):
		if not next.stationary and not next.interrupted:
			if next!=delivery and next.yielding<=.0:
				next.halt=preload("res://code/Anhalteweg.gd").new()
				next.halt.begin(next,b.pos,k.wetter.regen)
			next.yielding=14.
			next.release_time=.0
		return false
	handover.reset()
	if not next.stationary:
		next.park=PARK.new()
		next.park.take(b,next)
		junctions.release(next)
		dismount(next,next.driver,true)
		dismount(next,next.passenger,true)
	active.align(b.car_pos,b.car_angle)
	if active.track:
		active.track.reset()
		active.steering=0.
		active.track.present(active,1.)
	active.stationary=true
	active.taken=true
	active.reset_motion()
	active.yielding=0.
	active.collision_hold=0.
	active.speed=0.
	active.suspension=0.
	active.lean=0.
	if active.park:active.park.show(active)
	active.show_car(true)
	active.finish.state(false,false,false,0,false)
	active.finish.lower(Vector2.ZERO)
	active.finish.wipe(-1.)
	if active.front_lights:active.front_lights.visible=false
	if active.road_light:active.road_light.visible=false
	if active.driver:active.driver.visible=false
	if active.passenger:active.passenger.visible=false
	contact.lanes.block(active)
	contact.lanes.remove(next)
	swapped.emit(active,next)
	active.finish.views.erase(b.body)
	active=next
	active.halt=null
	active.yielding=.0
	active.release_time=.0
	active.conversation=.0
	active.stationary=true
	active.taken=true
	active.speed=0.
	active.show_car(false)
	b.car_pos=active.pos
	b.car_angle=active.yaw
	b.select_car(active.key)
	active.finish.views.append(b.body)
	active.finish.shade()
	b.body.mesh=active.finish.shell(b.body.mesh)
	b.body.set_surface_override_material(0,active.finish.body)
	k.flotte.windshield(active.finish,b.body)
	b.driver.place(active.key)
	rebuild()
	refresh(b.where(),true)
	return true

func limit(car,obstacle:Vector2,extra:float,side:float)->float:
	var to=obstacle-car.pos
	var f=to.dot(car.axis)
	var x=absf(car.axis.cross(to))
	if f< -1.6 or x>side:return 100.
	var gap=maxf(0.,f-car.extent-.54-extra)
	return sqrt(gap*8.371)

func detail_for(car,d:float,dt:float):
	var reach=[25.,35.,54.][k.detail_level]
	var close=d<reach*reach*(1.17 if car.detail else .92)
	var full_reach:float=[5.86,9.54,16.19][k.detail_level]
	var full=close and d<full_reach*full_reach*(1.234 if car.full else .94)
	var outer=k.PROFILE_FROM[k.detail_level]
	var distant=not close and d>outer*outer*(.947 if car.distant else 1.055)
	if close!=car.detail or distant!=car.distant or full!=car.full:
		car.full=full
		car.distant=distant
		car.detail=close
		if not close and car.track:car.track.aligned=false
		if close and car.wheels.is_empty():
			for center in k.flotte.hubs[car.key]:
				var wheel=k.put("rad"+car.key,center,PI if center.x<0. else 0.,car.model)
				wheel.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				wheel.set_instance_shader_parameter("achse",ROAD.axis(car.wheels.size()))
				car.wheels.append(wheel)
		for m in car.wheels:
			m.visible=close
			if close:m.mesh=k.meshes[("rad" if full else "rollen")+car.key]
		var shape=("verkehr" if full else "kolonne") if close else ("profil" if distant else "parkauto")
		car.model.mesh=car.finish.shell(k.meshes[shape+car.key])
		car.model.set_surface_override_material(0,car.finish.body if close else car.finish.far)
		if close:k.flotte.windshield(car.finish,car.model)
	if close:
		var side=car.indication if not car.stationary else 0
		if car.yielding>.1 or car.collision_hold>.1 or car.interrupted or (not car.stationary and car.injured()):side=2
		if not car.stationary:car.finish.wheel(car.steering)
		car.finish.wipe(fposmod(played*(.613+(car.serial%8)*.026)+car.serial*.137,3.) if k.wetter.regen and not car.stationary else -1.)
		car.finish.state(not car.stationary,(k.night>.3 or k.wetter.regen) and not car.stationary,car.braking and not car.stationary,side,false)
		if not car.stationary and not car.driver:
			car.driver=PERSON.new()
			car.model.add_child(car.driver)
			car.driver.create(k,car.npc_id,false,false,preload("res://code/Garderobe.gd").choose(car.serial))
			car.driver.place(car.key)
		if not car.stationary and car.guest_id>0 and not car.passenger:
			car.passenger=PERSON.new()
			car.model.add_child(car.passenger)
			car.passenger.create(k,car.guest_id,false,true,preload("res://code/Garderobe.gd").choose(car.serial,true))
			car.passenger.place(car.key)
		if not car.stationary:
			var across:float=car.track.load_side if car.track else 0.
			var velocity=car.drift.dot(car.axis) if car.interrupted else car.speed
			var respond:bool=car.yielding>.01 and not b.driving
			if car.driver:
				car.driver.respond=respond
				car.driver.tick(dt,d,car.steering,velocity,across)
			if car.passenger:
				car.passenger.respond=respond
				car.passenger.tick(dt,d,0.,velocity,across)
	if car.driver:car.driver.visible=close and not car.stationary
	if car.passenger:car.passenger.visible=close and not car.stationary
	if car.front_lights:
		car.front_lights.visible=(k.night>.24 or k.wetter.regen) and not car.stationary
		if d<3050. and not car.stationary:
			car.road_light.condition(k,car.front_lights,car.finish.condition)
			car.road_light.shine(k,car.front_lights.visible,car.braking,false)
			if car.front_lights.visible:car.road_light.limit(self,car,car.pos,car.axis)
		else:car.road_light.visible=false

func simulate(car,d:float,dt:float):
	car.last_pos=car.pos
	car.last_yaw=car.yaw
	if car.yielding>.0 or car.release_time>.0 or car.window_travel!=Vector2.ZERO or car.conversation>.0:
		car.yielding=maxf(0.,car.yielding-dt)
		if car.yielding<=.0:car.halt=null
		window_tick(car,dt)
	car.collision_hold=maxf(0.,car.collision_hold-dt)
	if car.stationary or car.interrupted:
		junctions.release(car)
		car.speed=0.
		if d<4096. and car.track:car.track.coast(car,dt)
		return
	var request:float=lights.speed_limit(car,car.requested,k.wetter.regen,dt)
	if car.yielding>.0:
		request=minf(minf(car.speed,request),car.halt.sample(dt)) if car.halt else .0
	if car.release_time>.0 or car.collision_hold>.0 or car.injured():request=0.
	var leader=cars[car.leader]
	# Nach einem Wechsel oder Stoß ist die alte Streckenkoordinate frei.
	# Den nächsten fahrenden Wagen derselben Runde als Vordermann nehmen.
	while leader!=car and (leader.stationary or leader.interrupted):
		leader=cars[leader.leader]
	if leader!=car:
		var forward_gap=fposmod(leader.at-car.at,car.length)
		if forward_gap<14.:request=minf(request,sqrt(maxf(forward_gap-5.73,0.)*8.2))
	if delivery and delivery!=active and delivery.model.visible:
		request=minf(request,limit(car,delivery.pos,delivery.extent,3.54))
	if absf(car.pos.x)<65. and absf(car.pos.y)<68.:
		# Auf den Abstand zur Haltelinie längs der Kurve bremsen. Ein bereits
		# passierter Überweg blockiert den Wagen beim Herausfahren nicht.
		for i in service.reserved:
			var at:float=stop_lines[car.route][i]
			if at<0.:continue
			var left=fposmod(at-car.at,car.length)
			if left<24.:request=minf(request,sqrt(maxf(0.,left-car.extent-1.947)*8.07))
	for a in dismounted:
		if a.visible and not a.dead:request=minf(request,limit(car,a.flat(),.39,1.52))
	if not b.driving:
		if zebra.active and d<1280.:request=zebra.approach(car,request,k.wetter.regen,dt)
		if d<785.:request=minf(request,limit(car,b.pos,.42,1.58))
	if car.pos.distance_squared_to(b.car_pos)<732. and (b.driving or not contact.lanes.parked.has(active)):
		var heading=b.forward(b.car_angle)
		for j in [-1,0,1]:
			request=minf(request,limit(car,b.car_pos+heading*j*1.14,1.1,2.1))
	if d<2500.:
		for other in cars:
			if car==other or other==active or other.stationary or other.interrupted or car.pos.distance_squared_to(other.pos)>276.:continue
			var offset:Vector2=other.pos-car.pos
			if offset.dot(car.axis)<0.:continue
			var alignment=absf(car.axis.dot(other.axis))
			if alignment<.86 and other.speed>.2 and car.serial<other.serial:continue
			if alignment>.87 and car.axis.dot(other.axis)<0. and absf(car.axis.cross(offset))>2.26:continue
			request=minf(request,limit(car,other.pos,other.extent,2.11 if alignment>.87 else 3.38))
	request=junctions.approach(car,request,k.wetter.regen)
	var lanes=contact.lanes
	if not lanes.parked.is_empty() or not lanes.passing.is_empty():
		request=lanes.approach(self,car,request,k.wetter.regen,dt)
	var v0:float=car.speed
	var profile=profiles[car.route]
	request=minf(request,profile.limit(car,k.wetter.regen,dt))
	car.track.accelerate(car,request,dt)
	var destination:Vector2
	if lanes.passing.has(car.serial):
		destination=lanes.move(car,profile,car.speed*dt)
	else:
		car.at=fposmod(car.at+car.speed*dt,car.length)
		destination=profile.point(car,car.at)
	car.track.move(car,destination,v0,dt,d<4096.)

func vent(car,dt:float):
	if not car.tyres.tick(dt):return
	if car.park:
		car.park.sag(car.tyres.sink)
		car.park.show(car)

func run(dt:float):
	if not b.driving and not contact.loose.is_empty():
		contact.begin_tick()
		var slices=clampi(ceili(dt*119.99),1,12)
		for j in slices:contact.step(b,dt/slices)
	var player:Vector2=b.where()
	if active and active.window_travel!=Vector2.ZERO:window_tick(active,dt)
	if b.driver:
		b.driver.visible=b.driving and not b.cockpit and not handover.waiting() and (not b.boarding.active or b.boarding.stage>=b.boarding.SEATED)
		if b.driver.visible:b.driver.tick(dt,33.,b.motor.lock,b.speed,b.motor.lateral_g,b.motor.harness)
	for a in dismounted:
		a.visible=a.flat().distance_squared_to(player)<2450.
		if a.visible and not a.dead:step_away(a,player,dt)
	if delivery and delivery.model.visible and delivery!=active:
		if delivery.tyres.leaking:vent(delivery,dt)
		delivery.yielding=maxf(0.,delivery.yielding-dt)
		window_tick(delivery,dt)
		if delivery.interrupted or delivery.stationary:delivery_after_hit(delivery,dt)
		if delivery.driver.visible:
			delivery.driver.respond=(delivery.yielding>.01 or delivery.conversation>.0) and not b.driving
			delivery.driver.tick(dt,player.distance_squared_to(delivery.pos),0.,delivery.drift.dot(delivery.axis) if delivery.interrupted else (-delivery.speed if delivery.reverse else delivery.speed))
	if not service.active:
		refresh(player)
		return
	if not enabled:
		enabled=true
		visible=true
		ensure_clear()
	played+=dt
	frame+=1
	interval=dt
	lights.tick(played)
	lights.watch(b,service,dt)
	zebra.watch(b)
	var splashing=b.traces.spray.rain
	var local=null
	nearest=1000.
	for car in cars:
		if car==active:continue
		var d=car.pos.distance_squared_to(player)
		# Im Nahbereich läuft jede Achse im Physiktakt. Weiter entfernte
		# Fahrzeuge teilen sich versetzt die Zeit bis zur nächsten Berechnung.
		var period:=1 if d<2809. else (2 if d<9216. else 4)
		car.lag+=dt
		if period>1 and (frame+car.serial)%period!=0 and car.lag<.074:continue
		car.elapsed=car.lag
		if car.tyres.leaking:vent(car,car.elapsed)
		car.lag=0.
		simulate(car,d,car.elapsed)
		if splashing and d<529.:b.traces.spray.traffic(b,car,d)
		if d<nearest and not car.stationary and car.speed>.3:
			local=car
			nearest=d
		car.model.visible=d<15200.
		if car.model.visible:
			detail_for(car,d,car.elapsed)
			car.model.position=b.xyz(car.pos,car.suspension)
			car.model.rotation=Vector3(0.,car.yaw,car.lean)
			if car.detail:car.track.present(car,1.)
			else:car.model.position.y+=ROAD.contact(car.pos)
		car.suspension=move_toward(car.suspension,0.,car.elapsed*.254)
		car.lean=lerpf(car.lean,0.,1.-exp(-car.elapsed*6.))
	for car in nearby:
		if car!=active and car.tyres.leaking:vent(car,dt)
		if car!=active and (car.lean!=0. or car.suspension!=0.):
			car.suspension=move_toward(car.suspension,0.,dt*.254)
			car.lean=move_toward(car.lean,0.,dt*.354)
			car.model.position.y=car.suspension+ROAD.contact(car.pos)
			car.model.rotation.z=car.lean
			if car.park:car.park.show(car)
	refresh(player)
	if local!=null and nearest<1546. and audible:
		sound.global_position=b.xyz(local.pos,.394)
		sound.pitch_scale=.738+local.speed*.0836
		sound.volume_db=-24.5+minf(local.speed,8.2)
		if not sound.playing:sound.play()
	elif sound.playing:sound.stop()

func render_frame(t:float):
	if not enabled:return
	if delivery and delivery!=active and delivery.model.visible and not delivery.stationary and not delivery.interrupted:
		delivery.model.position=b.xyz(delivery.last_pos.lerp(delivery.pos,t))
		delivery.track.present(delivery,t,b.plane(delivery.model.position))
	# Beim Stoß zwischen dem Beginn und dem Ende des gesamten Physikschritts
	# interpolieren. Ein einzelner Teilschritt wäre nur halb so lang.
	for car in contact.loose:
		if car==active or not car.model.visible:continue
		car.model.position=b.xyz(car.slide_origin.lerp(car.pos,t),car.suspension)
		car.model.rotation.y=lerp_angle(car.slide_yaw,car.yaw,t)
		if car.track and car.detail:car.track.present(car,t,b.plane(car.model.position))
		elif car.park:car.park.show(car,b.plane(car.model.position))
		if car.far_model:car.far_model.transform=car.model.transform
	for car in cars:
		if car==active or not car.model.visible or car.stationary or car.interrupted:continue
		var delta:float=car.lag-(1.-t)*interval
		if delta>.0:
			# Bis zu 50 ms entlang des letzten Tangentenvektors fortschreiben.
			car.model.position=b.xyz(car.pos+car.velocity()*delta,car.suspension)
			car.model.rotation.y=car.yaw+angle_difference(car.last_yaw,car.yaw)*delta/car.elapsed
		else:
			var u=clampf(1.+delta/car.elapsed,0.,1.)
			car.model.position=b.xyz(car.last_pos.lerp(car.pos,u),car.suspension)
			car.model.rotation.y=lerp_angle(car.last_yaw,car.yaw,u)
		if car.detail:car.track.present(car,1.+delta/car.elapsed,b.plane(car.model.position))
		else:car.model.position.y+=ROAD.contact(car.pos)
