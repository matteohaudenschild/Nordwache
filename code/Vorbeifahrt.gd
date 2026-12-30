extends RefCounted
# Vorbeifahren auf geraden, einsehbaren Abschnitten. Das Hindernis kann aus
# einem Unfall oder einem Fahrzeugwechsel stammen. Die Richtung der Spur
# und die Lage des Wagens werden unabhängig voneinander bestimmt.
const BEGIN=18.6
const FULL=5.61
const RAMP=BEGIN-FULL
const END=BEGIN+.2

class Passage:
	var serial:int
	var along:float
	var mid:Vector2
	var axis:Vector2
	var left:Vector2
	var offset:float
	var reach:float
	var across:float
	var lane:float
	var clear:bool
	func distance(car)->float:
		return fposmod(along-car.at+50.,car.length)-50.
	func shape(at:float)->float:
		var x=clampf((BEGIN-absf(at))/RAMP,0.,1.)
		return offset*x*x*x*(10.+x*(6.*x-15.))
	func project(length:float,at:float)->float:
		# Mit dem tatsächlichen Bogenweg rechnen. Andernfalls nimmt das
		# Tempo beim Ausscheren zu, obwohl der Motor nicht beschleunigt.
		var x=clampf((BEGIN-absf(at-.5*length))/RAMP,0.,1.)
		var slope=offset*30.*x*x*(1.-x)*(1.-x)/RAMP
		return length/sqrt(1.+slope*slope)

class Obstacle:
	var pos:=Vector2(INF,INF)
	var axis:=Vector2.ZERO
	var by_route:Dictionary={}
	func locate(t,c,other)->Passage:
		if pos!=other.pos or axis!=other.axis:
			pos=other.pos
			axis=other.axis
			by_route.clear()
		if by_route.has(c.route):return by_route[c.route]
		var item=Passage.new()
		item.serial=other.serial
		item.along=c.route.get_closest_offset(pos)
		var path=t.profiles[c.route]
		item.mid=path.point(c,item.along)
		var a=path.point(c,fposmod(item.along-.36,c.length))
		var z=path.point(c,fposmod(item.along+.36,c.length))
		item.axis=a.direction_to(z)
		item.left=item.axis.orthogonal()
		var forward=absf(item.axis.dot(axis))
		var side=absf(item.left.dot(axis))
		item.reach=other.extent*forward+other.width*side
		item.across=other.extent*side+other.width*forward
		item.lane=(pos-item.mid).dot(item.left)
		# Nur ausscheren, wenn beide Rampen vollständig zwischen zwei
		# Kreuzungen liegen. In Kurven und an Überwegen wird gewartet.
		var x_axis=absf(item.axis.x)>.99999
		item.clear=x_axis or absf(item.axis.y)>.99999
		var grid=t.b.XS if x_axis else t.b.ZS
		var mid=item.mid.x if x_axis else item.mid.y
		for center in grid:
			if absf(center-mid)<28.8:item.clear=false
		if item.clear:
			for dir in [-1.,1.]:
				var p=path.point(c,fposmod(item.along+dir*22.,c.length))
				if p.distance_to(item.mid+item.axis*(dir*22.))>.055:item.clear=false
		by_route[c.route]=item
		return item

var parked:Dictionary={}
var passing:Dictionary={}

func reset():
	parked.clear()
	passing.clear()

func block(c):
	passing.erase(c.serial)
	if not parked.has(c):parked[c]=Obstacle.new()

func remove(c):
	passing.erase(c.serial)
	parked.erase(c)

func in_lane(p:Passage,at:Vector2,width:float)->bool:
	var delta=at-p.mid
	var side=delta.dot(p.left)
	return absf(delta.dot(p.axis))<END+width+1.5 and side> -width and side<p.offset+width

func is_clear(t,c,obstacle,p:Passage)->bool:
	for held in passing.values():
		if held.mid.distance_squared_to(p.mid)<1936.:return false
	if obstacle!=t.active and in_lane(p,t.b.car_pos,2.52):return false
	if not t.b.driving and in_lane(p,t.b.pos,1.67):return false
	for walker in t.b.walkers:
		if in_lane(p,walker,1.5):return false
	for other in parked:
		if other!=obstacle and in_lane(p,other.pos,2.61):return false
	for other in t.cars:
		if other==obstacle or other==c or other==t.active or other.stationary or other.interrupted:continue
		var d=other.pos-p.mid
		if d.length_squared()>13456.:continue
		var along=d.dot(p.axis)
		var side=d.dot(p.left)
		if side< -2.4 or side>p.offset+2.96:continue
		var approach=other.axis.dot(p.axis)
		if approach<-.61:
			if along<= -END-3.:continue
			var speed=maxf(other.requested,other.speed)
			var target=4.18 if t.k.wetter.regen else 4.92
			var until_clear=(p.distance(c)+END+.76)/target+1.23+maxf(.0,target-c.speed)*.214
			# Hat der Gegenverkehr bereits vor Rot angehalten, kommt er erst
			# nach der Freigabe zur Engstelle. Für die Anfahrt wird dennoch
			# vom ersten Meter an seine volle Reisegeschwindigkeit angesetzt.
			var red=t.lights.red_wait(other,t.played)
			if red+maxf(.0,along-END-5.)/maxf(.1,speed)<until_clear:return false
		elif along> -END-3. and along<END+4.:return false
	return true

func speed_at(distance:float,brake:float,dt:float)->float:
	var half_step=brake*.25*dt
	return sqrt(half_step*half_step+brake*maxf(0.,distance))-half_step

func approach(t,c,request:float,wet:bool,dt:float)->float:
	var target=4.18 if wet else 4.92
	var brake=5.62 if wet else 7.09
	var current=passing.get(c.serial)
	if current and current.distance(c)< -END:
		passing.erase(c.serial)
		current=null
	for id in passing:
		if id==c.serial:continue
		var p:Passage=passing[id]
		var d=c.pos-p.mid
		if d.length_squared()>2500. or c.axis.dot(p.axis)>-.82:continue
		# Auch ein Fahrzeug, das erst jetzt aus einer Querstraße kommt,
		# darf nicht in eine schon begonnene Vorbeifahrt einfahren.
		var along=d.dot(p.axis)
		if along>0. and absf(d.dot(p.left)-p.offset)<2.57:
			request=minf(request,speed_at(along-END-4.1,brake,dt))
	for other in parked:
		if other==c or (current and current.serial==other.serial):continue
		if c.pos.distance_squared_to(other.pos)>1444.:continue
		var plan:Passage=parked[other].locate(t,c,other)
		var gap=plan.distance(c)
		if gap< -1. or gap>36.:continue
		var clearance=c.width+plan.across+.38
		if absf(plan.lane)>clearance:continue
		var room=plan.lane+plan.across+1.636
		if not current and plan.clear and gap>BEGIN-.1 and room<3.19 and other.stopped():
			plan.offset=room
			if gap<33.7 and is_clear(t,c,other,plan):
				current=plan
				passing[c.serial]=current
			else:
				request=minf(request,speed_at(gap-BEGIN-.59,brake,dt))
		else:
			request=minf(request,speed_at(gap-c.extent-plan.reach-.925,brake,dt))
	if current:
		var gap=current.distance(c)
		request=minf(request,sqrt(target*target+(5.04 if wet else 5.38)*maxf(0.,gap-BEGIN-1.6)))
		c.indication=-1 if gap>FULL else (1 if gap<1.6 else 0)
	return request

func move(c,path,step:float)->Vector2:
	var plan:Passage=passing[c.serial]
	step=plan.project(step,plan.distance(c))
	c.at=fposmod(c.at+step,c.length)
	return path.point(c,c.at)+plan.left*plan.shape(plan.distance(c))
