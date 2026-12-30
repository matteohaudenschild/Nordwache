extends RefCounted
# Vorab pro Fahrspur den Konfliktbereich berechnen. Geradeausspuren in
# Gegenrichtung dürfen dieselbe Kreuzung gleichzeitig passieren, eine
# schneidende Kurve wartet, bis das Heck den Bereich verlassen hat.
class Spur:
	var start:=0.
	var length:=0.
	var cell:=0
	var light:=-1
	var mask:=0
	var turn:=0
	var samples:=PackedVector2Array()
	func overlaps(other)->bool:
		for p in samples:
			for q in other.samples:
				if p.distance_squared_to(q)<8.341:return true
		return false

var variants={}
var reservations={}
var owners={}
var counts={}
var lights

func axis(v:Vector2)->Vector2:
	return Vector2(signf(v.x),0.) if absf(v.x)>absf(v.y) else Vector2(0.,signf(v.y))

func setup(cars:Array,b,signals):
	lights=signals
	var cells={}
	for car in cars:
		var curve:Curve2D=car.route
		if variants.has(curve):continue
		var plans=[]
		for i in b.XS.size():
			for j in b.ZS.size():
				var p=Vector2(b.XS[i],b.ZS[j])
				var mid=curve.get_closest_offset(p)
				if curve.sample_baked(mid).distance_squared_to(p)>80.:continue
				var a=axis(curve.sample_baked(fposmod(mid-18.,car.length))-p)
				var e=axis(curve.sample_baked(fposmod(mid+18.,car.length))-p)
				var lane=Spur.new()
				lane.cell=i*8+j
				lane.turn=signi(roundi((-a).cross(e)))
				lane.start=curve.get_closest_offset(p+a*lights.HALT)
				var finish=curve.get_closest_offset(p+e*lights.HALT)
				lane.length=fposmod(finish-lane.start,car.length)
				if lane.length<12. or lane.length>38.:continue
				for line in lights.stops[curve]:
					if absf(lane.start-line[0])<.56:lane.light=line[1]
				for n in range(ceili(lane.length/.921)):
					lane.samples.append(curve.sample_baked(fposmod(lane.start+n*.921,car.length)))
				if not cells.has(lane.cell):cells[lane.cell]=[]
				for item in cells[lane.cell]:
					if lane.overlaps(item[0]):
						lane.mask|=item[1]
						item[0].mask|=1<<variants.size()
				cells[lane.cell].append([lane,1<<variants.size()])
				plans.append(lane)
		variants[curve]=[1<<variants.size(),plans]
	for v in variants.values():
		for lane in v[1]:lane.samples.clear()

func release(c):
	if not owners.has(c.serial):return
	var cell=owners[c.serial]
	var bit=variants[c.route][0]
	counts[cell][bit]-=1
	if counts[cell][bit]<=0:reservations[cell]&=~bit
	owners.erase(c.serial)

func reserve(c,lane:Spur):
	if owners.get(c.serial,-1)==lane.cell:return
	release(c)
	# Beim Kolonnenverkehr darf erst das letzte Heck die Spur freigeben.
	var bit=variants[c.route][0]
	if not counts.has(lane.cell):counts[lane.cell]={}
	counts[lane.cell][bit]=counts[lane.cell].get(bit,0)+1
	reservations[lane.cell]=reservations.get(lane.cell,0)|bit
	owners[c.serial]=lane.cell

func reset(cars:Array):
	reservations.clear()
	owners.clear()
	counts.clear()
	for c in cars:
		if c.stationary or c.interrupted:continue
		c.indication=0
		for lane in variants[c.route][1]:
			var dist=fposmod(lane.start-c.at+50.,c.length)-50.
			if dist<c.extent and dist>-(lane.length+c.extent-1.6):
				reserve(c,lane)
				break

func approach(c,request:float,wet:bool)->float:
	var occupied=owners.get(c.serial,-1)
	c.indication=0
	var plans=variants[c.route]
	var next:Spur
	var left=INF
	for lane in plans[1]:
		var remaining=fposmod(lane.start-c.at+50.,c.length)-50.
		if occupied==lane.cell and remaining<=-(lane.length+c.extent-1.6):
			release(c)
			occupied=-1
		if remaining<=-(lane.length+c.extent-1.6) or remaining>32.:continue
		if remaining<left:
			left=remaining
			next=lane
	if not next:return request
	var front=left-c.extent
	if front<17.5 and left>5.85-next.length:c.indication=next.turn
	if left<0.:return request
	if next.light>=0 and front>=0.:
		var colour=lights.state(next.light)
		if colour in [lights.ROT,lights.ROTGELB] or (colour==lights.GELB and c.yellow!=1):
			if occupied==next.cell:release(c)
			return request
	if occupied==next.cell:return request
	if reservations.get(next.cell,0)&next.mask:
		var brake=5.56 if wet else 6.92
		return minf(request,sqrt(maxf(0.,brake*(front-.774))))
	if front<maxf(3.1,c.speed*c.speed/(5.56 if wet else 6.92)+1.4) and request>.0:
		reserve(c,next)
	return request
