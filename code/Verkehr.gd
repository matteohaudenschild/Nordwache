extends Node3D
signal swapped(old_vehicle,new_vehicle)
# Geschlossene Fahrspuren mit tangentialen Kurven. Die Ecken sind Kreisbögen,
# so dass die Fahrzeuge beim Abbiegen nicht seitwärts über den Bordstein rutschen.
const PERSON=preload("res://code/Insasse.gd")
const FAHRWERK=preload("res://code/Fahrwerk.gd")
const LABEL={"0":"Kompaktwagen","1":"Kombi","2":"Limousine","3":"SUV","4":"Transporter","dienst":"Dienstwagen"}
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
	var slide_origin:=Vector2.ZERO
	var slide_yaw:=0.
	var last_pos:=Vector2.ZERO
	var last_yaw:=0.
	var yaw:=0.
	var lag:=0.
	var elapsed:=1./60.
	var braking:=false
	var finish
	var shadow
	var front_lights
	func dress(k):
		finish=k.flotte.paint(serial,key)
		model.set_surface_override_material(0,finish.body if stationary or detail else finish.far)
		if not stationary:front_lights=k.flotte.lamps(model,key)
		if far_model:
			far_model.set_surface_override_material(0,finish.far)
			far_model.get_meta("fern").set_surface_override_material(0,finish.far)
		if finish.far and model.has_meta("spiegelbild"):
			model.get_meta("spiegelbild").set_surface_override_material(0,finish.far)
		if key!="dienst":
			shadow=k.put("standschatten",Vector3.ZERO,0.,model)
			shadow.scale=Vector3(width/.886,1.,extent/2.05)
			shadow.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			shadow.visibility_range_end=27.
	func dent(hit:Vector2,n:Vector2,v:float):
		var side=Vector2(-axis.y,axis.x)
		finish.impact(Vector2(hit.dot(side),-hit.dot(axis)),Vector2(n.dot(side),-n.dot(axis)),v)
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
	func reset_motion():
		lag=0.
		elapsed=1./60.
		drift=Vector2.ZERO
		spin=0.
		interrupted=false
		braking=false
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
		model.position=Vector3(p.x,0.,p.y)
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
var dismounted=[]
var footpaths={}
var contact=preload("res://code/Kontakt.gd").new()
var junctions=preload("res://code/Kreuzung.gd").new()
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
	lights.setup(k,b,cars)
	junctions.setup(cars,b,lights)
	for m in k.close_cars:
		park_car(m[0],m[1],m[2])
	for i in b.parked_list.size():
		park_car(b.parked_list[i],null,b.parked_keys[i])
	# Der Dienstwagen erhält eine freie Instanz, wenn sein Fahrer umsteigt.
	var own=k.put("wagen",b.xyz(b.STELLPLATZ),-PI*.5)
	k.put("standschatten",Vector3.ZERO,0.,own)
	for center in k.flotte.hubs.dienst:
		k.put("rad",center,PI if center.x<0. else 0.,own).cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	selection=park_car(own,null,"dienst")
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
	reset()

func create_delivery():
	delivery=Wagen.new()
	delivery.key="4"
	delivery.serial=63
	delivery.npc_id=2
	delivery.bounds()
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
	if service.free_mode:
		if delivery.model.visible and not delivery.stationary:
			delivery.interrupted=true
			delivery.speed=0.
		return
	var before:bool=delivery.model.visible
	delivery.model.visible=show
	if not show:return
	if not before:
		delivery.stationary=false
		delivery.interrupted=false
		delivery.align(Vector2(17.743,z),0.)
		delivery.driver.reset()
		delivery.driver.visible=true
		delivery.finish.reset()
		delivery.speed=0.
	var dz:float=z-delivery.pos.y
	delivery.last_pos=delivery.pos
	delivery.pos.y=z
	delivery.model.position=b.xyz(delivery.pos)
	delivery.speed=absf(dz*60.)
	delivery.front_lights.visible=k.night>.24 or k.wetter.regen
	delivery.braking=delivery.speed<.21
	delivery.finish.state(true,k.night>.24 or k.wetter.regen,delivery.braking,2 if delivery.interrupted else 0,dz>.0001)
	if dz!=0.:
		var r:float=k.flotte.hubs["4"][0].y
		delivery.roll=wrapf(delivery.roll+dz/r,-PI,PI)
		for j in 4:delivery.wheels[j].rotation.x=delivery.roll*(-1. if j<2 else 1.)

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
		item.origin=item.length*fposmod(phase+float(i)/n,1.)
		item.requested=speed
		item.leader=first+(i+1)%n
		item.dress(k)
		cars.append(item)

func park_car(model,far,key:String):
	var item=Wagen.new()
	item.model=model
	item.far_model=far
	item.original=model.transform
	item.key=key
	item.serial=100+lots.size()
	item.bounds()
	item.stationary=true
	item.dress(k)
	lots.append(item)
	return item

func reset():
	contact.reset()
	for item in close_lots.keys():rest_lot(item)
	check_lots=Vector2(1.e7,1.e7)
	if delivery:
		delivery.reset_motion()
		delivery.model.visible=false
		delivery.taken=false
		delivery.yielding=0.
		delivery.finish.reset()
	enabled=false
	visible=false
	active=selection
	b.body.set_surface_override_material(0,active.finish.body)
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
		car.reset_motion()
		car.stationary=true
		car.taken=false
		car.suspension=0.
		car.lean=0.
		car.collision_hold=0.
		car.align(b.plane(car.original.origin),car.original.basis.get_euler().y)
		car.show_car(car!=active)
	for car in cars:
		car.finish.reset()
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
	car.pos=car.route.sample_baked(car.at)
	var after=car.route.sample_baked(fposmod(car.at+.157,car.length))
	var before=car.route.sample_baked(fposmod(car.at-.157,car.length))
	car.axis=before.direction_to(after)
	car.yaw=atan2(-car.axis.x,-car.axis.y)

func ensure_clear():
	for car in cars:
		if car.stationary or car.interrupted or car==active:continue
		for i in 6:
			if car.pos.distance_squared_to(b.pos)>44. and car.pos.distance_squared_to(b.car_pos)>44.:break
			car.at=fposmod(car.at+14.2,car.length)
			sample(car)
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
	item.model.mesh=k.meshes["parknah"+item.key]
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
			wheel.rotation=Vector3(0.,PI if j<2 else 0.,0.)
			wheel.visible=true
		close_lots[item]=set_wheels
		item.model.mesh=k.meshes["verkehr"+item.key]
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
	if b.touches_car(b.pos,1.42) and service.valid_access(b.car_pos) and view_clear(active,b.car_pos-b.pos):
		best=active
		closest=b.pos.distance_to(b.car_pos)-.98
	for car in b.street_cars:
		var distance=car.distance(b.pos)
		if distance>closest or not service.valid_access(car.pos):continue
		if car.speed>.53 and distance>1.316:continue
		if not view_clear(car,car.pos-b.pos):continue
		closest=distance
		best=car
	if best or absf(b.pitch)>.65:return best
	# Ein sichtbares Fahrzeug lässt sich auch vom Gehweg aus heranwinken.
	# In ein stehendes Fahrzeug steigt man weiterhin nur an der Tür ein.
	var direction=b.forward(b.yaw)
	var aim=13.0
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
			if blocked(b.pos-rect.get_center(),delta,rect.size*.5):return false
	return true

func message(car)->String:
	var desc=LABEL[car.key]
	if not car.stopped():return desc+" anhalten"
	if car!=active and not car.stationary and car.distance(b.pos)>1.47:return "Zur Tür gehen · "+desc
	if not b.free_mode and car!=selection:return desc+" übernehmen  ·  Freies Spiel"
	return "In den "+desc+" steigen" if car.key!="2" else "In die Limousine steigen"

func dismount(car,person):
	if not person:return
	person.visible=false
	if person.dead:return
	# Start an der Tür. Bis zum Gehweg muss die ganze Strecke begehbar sein.
	var p:Vector2=car.pos
	var end:Vector2=p
	var best:=INF
	for side in [1.,-1.]:
		var dir:Vector2=b.right(car.yaw)*side
		for off in [.22,-.72,.87]:
			var entry:Vector2=car.pos+dir*(car.width+.517)+car.axis*off
			var target:Vector2=entry
			if not b.space(entry,.297):continue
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
		a.build(k,person.signed_id,p,atan2(p.x-car.pos.x,p.y-car.pos.y))
		if end.distance_to(p)>.16:footpaths[a]=end
		a.lod(b.where())
		a.vitality=person.vitality
		service.population.append(a)
		dismounted.append(a)

func step_away(a,player:Vector2,dt:float):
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
			if a.go(goal,1.52,dt):footpaths.erase(a)
			return
	elif player.distance_squared_to(a.flat())<130.:
		a.face(player,dt)
	a.update(dt)

func switch_to(next)->bool:
	if not next:return false
	if next==active:return active.stopped()
	if not next.stopped() or (not next.stationary and next.distance(b.pos)>1.47):
		next.yielding=14.
		return false
	if not next.stationary:
		junctions.release(next)
		dismount(next,next.driver)
		dismount(next,next.passenger)
	active.align(b.car_pos,b.car_angle)
	active.stationary=true
	active.taken=true
	active.speed=0.
	active.suspension=0.
	active.lean=0.
	active.show_car(true)
	active.finish.state(false,false,false,0,false)
	if active.front_lights:active.front_lights.visible=false
	if active.driver:active.driver.visible=false
	if active.passenger:active.passenger.visible=false
	swapped.emit(active,next)
	active=next
	active.stationary=true
	active.taken=true
	active.speed=0.
	active.show_car(false)
	b.car_pos=active.pos
	b.car_angle=active.yaw
	b.select_car(active.key)
	b.body.set_surface_override_material(0,active.finish.body)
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
		if close and car.wheels.is_empty():
			for center in k.flotte.hubs[car.key]:
				var wheel=k.put("rad"+car.key,center,PI if center.x<0. else 0.,car.model)
				wheel.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				car.wheels.append(wheel)
		for m in car.wheels:
			m.visible=close
			if close:m.mesh=k.meshes[("rad" if full else "rollen")+car.key]
		var shape=("verkehr" if full else "kolonne") if close else ("profil" if distant else "parkauto")
		car.model.mesh=k.meshes[shape+car.key]
		car.model.set_surface_override_material(0,car.finish.body if close else car.finish.far)
	if close:
		var side=car.indication if not car.stationary else 0
		if car.yielding>.1 or car.collision_hold>.1 or car.interrupted or car.injured():side=2
		car.finish.state(not car.stationary,(k.night>.3 or k.wetter.regen) and not car.stationary,car.braking and not car.stationary,side,false)
		var r:float=k.flotte.hubs[car.key][0].y
		car.roll=wrapf(car.roll-dt*(car.speed+car.drift.dot(car.axis))/r,-PI,PI)
		for j in 4:
			car.wheels[j].rotation.x=car.roll*(-1. if j<2 else 1.)
			if j%2==0:car.wheels[j].rotation.y=(PI if j<2 else 0.)-car.steering
		if not car.stationary and not car.driver:
			car.driver=PERSON.new()
			car.model.add_child(car.driver)
			car.driver.create(k,car.npc_id)
			car.driver.place(car.key)
		if not car.stationary and car.guest_id>0 and not car.passenger:
			car.passenger=PERSON.new()
			car.model.add_child(car.passenger)
			car.passenger.create(k,car.guest_id,false,true)
			car.passenger.place(car.key)
		if not car.stationary:
			var across:float=.057*car.steering*car.speed*car.speed
			if car.driver:car.driver.tick(dt,d,car.steering*2.,car.speed,across)
			if car.passenger:car.passenger.tick(dt,d,0.,car.speed,across)
	if car.driver:car.driver.visible=close and not car.stationary
	if car.passenger:car.passenger.visible=close and not car.stationary
	if car.front_lights:car.front_lights.visible=(k.night>.24 or k.wetter.regen) and not car.stationary

func simulate(car,d:float,dt:float):
	car.last_pos=car.pos
	car.last_yaw=car.yaw
	car.yielding=maxf(0.,car.yielding-dt)
	car.collision_hold=maxf(0.,car.collision_hold-dt)
	if car.stationary or car.interrupted:
		junctions.release(car)
		if d<630.:car.speed=0.
		return
	var request:float=lights.speed_limit(car,car.requested,k.wetter.regen)
	if car.yielding>.0 or car.collision_hold>.0 or car.injured():request=0.
	var leader=cars[car.leader]
	if not leader.stationary:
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
	if d<785. and not b.driving:request=minf(request,limit(car,b.pos,.42,1.58))
	if car.pos.distance_squared_to(b.car_pos)<732.:
		var heading=b.forward(b.car_angle)
		for j in [-1,0,1]:
			request=minf(request,limit(car,b.car_pos+heading*j*1.14,1.1,2.1))
	if d<2500.:
		for other in cars:
			if car==other or other==active or car.pos.distance_squared_to(other.pos)>276.:continue
			var offset:Vector2=other.pos-car.pos
			if offset.dot(car.axis)<0.:continue
			var alignment=absf(car.axis.dot(other.axis))
			if alignment<.86 and other.speed>.2 and car.serial<other.serial:continue
			if alignment>.87 and car.axis.dot(other.axis)<0. and absf(car.axis.cross(offset))>2.26:continue
			request=minf(request,limit(car,other.pos,other.extent,2.11 if alignment>.87 else 3.38))
		for other in nearby:
			if other.taken and other!=active and other.pos.distance_squared_to(car.pos)<325.:
				request=minf(request,limit(car,other.pos,other.extent,2.08))
	request=junctions.approach(car,request,k.wetter.regen)
	var ahead=car.route.sample_baked(fposmod(car.at+5.25,car.length))
	var angle=car.axis.angle_to(car.pos.direction_to(ahead))
	if absf(angle)>.155:request=minf(request,4.52)
	car.steering=lerpf(car.steering,clampf(angle,-.432,.432),1.-exp(-dt*7.42))
	car.braking=request<car.speed-.23 or car.speed<.18
	car.speed=move_toward(car.speed,request,dt*(10.74 if request<car.speed else 2.88))
	car.at=fposmod(car.at+car.speed*dt,car.length)
	sample(car)

func run(dt:float):
	if not b.driving and not contact.loose.is_empty():
		contact.begin_tick()
		var slices=clampi(ceili(dt*119.99),1,12)
		for j in slices:contact.step(b,dt/slices)
	var player:Vector2=b.where()
	if b.driver:
		b.driver.visible=b.driving and not b.cockpit
		if b.driver.visible:b.driver.tick(dt,33.,b.motor.lock,b.speed,b.motor.lateral_g)
	for a in dismounted:
		a.visible=a.flat().distance_squared_to(player)<2450.
		if a.visible and not a.dead:step_away(a,player,dt)
	if delivery and delivery.model.visible and delivery!=active:
		delivery.yielding=maxf(0.,delivery.yielding-dt)
		if delivery.driver.visible:delivery.driver.tick(dt,player.distance_squared_to(delivery.pos),0.,-delivery.speed if service.phase=="back" else delivery.speed)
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
		car.lag=0.
		simulate(car,d,car.elapsed)
		if d<nearest and not car.stationary and car.speed>.3:
			local=car
			nearest=d
		car.model.visible=d<15200.
		if car.model.visible:
			detail_for(car,d,car.elapsed)
			car.model.position=b.xyz(car.pos,car.suspension)
			car.model.rotation=Vector3(0.,car.yaw,car.lean+.046*car.steering)
		car.suspension=move_toward(car.suspension,0.,car.elapsed*.254)
		car.lean=lerpf(car.lean,0.,1.-exp(-car.elapsed*6.))
	for car in nearby:
		if car!=active and (car.lean!=0. or car.suspension!=0.):
			car.suspension=move_toward(car.suspension,0.,dt*.254)
			car.lean=move_toward(car.lean,0.,dt*.354)
			car.model.position.y=car.suspension
			car.model.rotation.z=car.lean
	refresh(player)
	if local!=null and nearest<1546. and audible:
		sound.global_position=b.xyz(local.pos,.394)
		sound.pitch_scale=.738+local.speed*.0836
		sound.volume_db=-24.5+minf(local.speed,8.2)
		if not sound.playing:sound.play()
	elif sound.playing:sound.stop()

func render_frame(t:float):
	if not enabled:return
	# Beim Stoß zwischen dem Beginn und dem Ende des gesamten Physikschritts
	# interpolieren. Ein einzelner Teilschritt wäre nur halb so lang.
	for car in contact.loose:
		if car==active or not car.model.visible:continue
		car.model.position=b.xyz(car.slide_origin.lerp(car.pos,t),car.suspension)
		car.model.rotation.y=lerp_angle(car.slide_yaw,car.yaw,t)
		if car.far_model:car.far_model.transform=car.model.transform
	for car in cars:
		if car==active or not car.model.visible or car.stationary or car.interrupted:continue
		var delta:float=car.lag-(1.-t)*interval
		if car.detail and car.speed>.02:
			var radius:float=k.flotte.hubs[car.key][0].y
			var spin=car.roll-car.speed*delta/radius
			for i in car.wheels.size():car.wheels[i].rotation.x=spin*(-1. if i<2 else 1.)
		if delta>.0:
			# Bis zu 50 ms entlang des letzten Tangentenvektors fortschreiben.
			car.model.position=b.xyz(car.pos+car.axis*car.speed*delta,car.suspension)
			car.model.rotation.y=car.yaw+angle_difference(car.last_yaw,car.yaw)*delta/car.elapsed
		else:
			var u=clampf(1.+delta/car.elapsed,0.,1.)
			car.model.position=b.xyz(car.last_pos.lerp(car.pos,u),car.suspension)
			car.model.rotation.y=lerp_angle(car.last_yaw,car.yaw,u)
