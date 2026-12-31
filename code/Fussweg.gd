extends RefCounted

# Der Weg eines Kreises gegen eine gerundete Fahrzeugkontur entspricht
# dem Weg seines Mittelpunktes gegen die um den Radius erweiterte Kontur.
# Je Kontur vier Geraden und vier Kreisbögen, auch bei schrägen Wagen.
const RADIUS=.282
const SKIN=.00026
const AXES=[-1.,1.]
var closest:=1.00001
var normal:=Vector2.ZERO
var overlap:=.0
var origin:=Vector2.ZERO
var travel:=Vector2.ZERO
var wall:=Vector2.ZERO
var contacts:=0

func accept(t:float,n:Vector2,depth:=.0):
	if t<.0 or t>1. or t>closest:return
	if depth<=.0 and travel.dot(n)>=-.0000001:return
	if t==closest and depth<=overlap:return
	normal=n
	overlap=depth
	closest=t

func cast(center:Vector2,side:Vector2,axis:Vector2,w:float,l:float,rounding:Vector2,body:=RADIUS):
	var d=origin-center
	var p=Vector2(d.dot(side),d.dot(axis))
	var v=Vector2(travel.dot(side),travel.dot(axis))
	var bounds=Vector2(w+body,l+body)
	if absf(p.x)>bounds.x+absf(v.x) or absf(p.y)>bounds.y+absf(v.y):return
	# Auch ein anderer Akteur kann sich während des Schritts nähern.
	var r=rounding.x if p.y>0. else rounding.y
	var end=Vector2(w-r,l-r)
	var arm=p-p.clamp(-end,end)
	if arm.length_squared()<(r+body)*(r+body):
		var length=arm.length()
		if length>.00001:
			accept(.0,(side*arm.x+axis*arm.y)/length,r+body-length)
		else:
			var margin=bounds-p.abs()
			var i=int(margin.y<margin.x)
			var n=side if i==0 else axis
			accept(.0,n if p[i]>=0. else -n,margin[i])
		return
	if v.length_squared()<.0000000001:return
	if absf(v.x)>.0000001:
		var s=-signf(v.x)
		var t=(s*bounds.x-p.x)/v.x
		var longitudinal=p.y+v.y*t
		if longitudinal>=-l+rounding.y and longitudinal<=l-rounding.x:accept(t,side*s)
	if absf(v.y)>.0000001:
		var s=-signf(v.y)
		var t=(s*bounds.y-p.y)/v.y
		var lateral=p.x+v.x*t
		if absf(lateral)<=w-(rounding.x if s>0. else rounding.y):accept(t,axis*s)
	var square=v.length_squared()
	for sz in AXES:
		var bend=rounding.x if sz>0. else rounding.y
		var radius=body+bend
		if radius<=.0 or sz*p.y+absf(v.y)<l-bend:continue
		for sx in AXES:
			if sx*p.x+absf(v.x)<w-bend:continue
			var corner=Vector2(sx*(w-bend),sz*(l-bend))
			var diff=p-corner
			var start=diff.dot(v)
			if start>=.0:continue
			# Stabile kleinere Nullstelle der Gleichung |diff+t*v|²=r².
			var c=diff.length_squared()-radius*radius
			var det=start*start-square*c
			if det<.0:continue
			var t=c/(sqrt(det)-start)
			if t<.0 or t>closest:continue
			var tip=diff+v*t
			if tip.x*sx<-.00001 or tip.y*sz<-.00001:continue
			accept(t,(tip.x*side+tip.y*axis).normalized())

func box(rect:Rect2,radius:=.0):
	var extent=rect.size*.5
	var mid=rect.position+extent
	var d=(origin-mid).abs()
	if d.x>extent.x+RADIUS+absf(travel.x) or d.y>extent.y+RADIUS+absf(travel.y):return
	cast(mid,Vector2.RIGHT,Vector2.DOWN,extent.x,extent.y,Vector2(radius,radius))

func boundary(b):
	var pad=b.CITY.grow(-RADIUS)
	var target=origin+travel
	if target.x<pad.position.x and travel.x<.0:accept((pad.position.x-origin.x)/travel.x,Vector2.RIGHT)
	if target.x>pad.end.x and travel.x>.0:accept((pad.end.x-origin.x)/travel.x,Vector2.LEFT)
	if target.y<pad.position.y and travel.y<.0:accept((pad.position.y-origin.y)/travel.y,Vector2.DOWN)
	if target.y>pad.end.y and travel.y>.0:accept((pad.end.y-origin.y)/travel.y,Vector2.UP)
	if absf(origin.y-136.)>17.22+RADIUS+absf(travel.y):return
	var west=pad.position.x-1.
	for bridge in b.BRIDGES:
		var east=bridge-8.38+RADIUS
		cast(Vector2((west+east)*.5,136.),Vector2.RIGHT,Vector2.DOWN,(east-west)*.5,17.22+RADIUS,Vector2.ZERO,.0)
		west=bridge+8.38-RADIUS
	var end=pad.end.x+1.
	cast(Vector2((west+end)*.5,136.),Vector2.RIGHT,Vector2.DOWN,(end-west)*.5,17.22+RADIUS,Vector2.ZERO,.0)

func find(b):
	closest=1.00001
	overlap=.0
	normal=Vector2.ZERO
	boundary(b)
	var tile=Vector2i((origin/b.CELL).floor())
	for i in b.grid.get(tile,[]):
		if i<b.k.heights.size() and b.k.heights[i]<=b.climb_limit():continue
		box(b.obstacles[i],b.k.circles.get(b.obstacles[i],.0))
	for rect in b.dynamic_boxes:box(rect)
	b.entry.cast(self)
	if b.traffic and b.traffic.handover.car:b.traffic.handover.cast(self)
	if origin.distance_squared_to(b.guest_pos)<2.:
		cast(b.guest_pos,Vector2.RIGHT,Vector2.DOWN,.271,.271,Vector2(.271,.271))
	if origin.distance_squared_to(b.car_pos)<14.:
		var m=b.motor
		cast(b.car_pos,b.right(b.car_angle),b.forward(b.car_angle),m.half_width,m.half_length,m.radii)
	for car in b.street_cars:
		if origin.distance_squared_to(car.pos)>14.:continue
		cast(car.pos,Vector2(-car.axis.y,car.axis.x),car.axis,car.width,car.extent,car.radii)

func advance(b,dt:float):
	wall=Vector2.ZERO
	contacts=0
	var parts=clampi(ceili(b.velocity.length()*dt/.45),1,20)
	var max_push=dt*2.88
	for slice in parts:
		var remaining=dt/parts
		for iteration in 5:
			origin=b.pos
			travel=b.velocity*remaining
			find(b)
			if closest>1.:
				b.pos+=travel
				break
			var push=minf(overlap,max_push)
			b.pos+=travel*closest+normal*(push+SKIN)
			max_push-=push
			remaining*=1.-closest
			var toward=b.velocity.dot(normal)
			if toward<.0:b.velocity-=normal*toward
			wall=normal
			contacts+=1
			if overlap>push:
				if toward>.0:b.pos+=normal*toward*remaining
				break
			if remaining<.000001 or b.velocity.is_zero_approx():break
