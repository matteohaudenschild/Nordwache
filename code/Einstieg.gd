extends RefCounted
const LEAF=preload("res://code/Tuerraum.gd")
var door=LEAF.new()
var held:=false
var opening:=false
var previous:=.0
var rate:=.0
var pause:=.0
var blocked:=0
var notice:=false

func reset():
	if door.car:door.car.finish.doors(Vector2.ZERO)
	door.car=null
	door.angle=.0
	held=false
	opening=false
	previous=.0
	rate=.0
	pause=.0
	blocked=0
	notice=false

func toggleable(b,c)->bool:
	if b.traffic and b.traffic.handover.car and b.traffic.handover.car==c:return false
	if not c or not c.stationary or not c.stopped() or b.driving or not b.grounded:return false
	var own:bool=c==b.traffic.active
	var at:Vector2=b.car_pos if own else c.pos
	var facing:Vector2=b.forward(b.car_angle) if own else c.axis
	var delta:Vector2=b.pos-at
	var longitudinal:float=-delta.dot(facing)-c.finish.joint.y
	var idx=0 if c.key=="dienst" else int(c.key)
	if c==door.car and held:return delta.length_squared()<15.
	return absf(delta.cross(facing))>.764 and longitudinal>-.502 and longitudinal<LEAF.LENGTH[idx]+1.063

func toggle(b,c):
	if not toggleable(b,c):return false
	if not held or door.car!=c:
		reset()
		var own:bool=c==b.traffic.active
		var at:Vector2=b.car_pos if own else c.pos
		var yaw:float=b.car_angle if own else c.yaw
		var side=signf((b.pos-at).dot(b.right(yaw)))
		var model=b.body if own else c.model
		b.k.flotte.windshield(c.finish,model)
		door.base(b,c,side)
		door.pose(.0)
		held=true
	opening=not opening
	notice=false
	pause=.0
	blocked=0
	if opening and door.angle<.053:b.traffic.service.tone.emit("griff")
	return true

func cast(sweep):
	if held:door.cast(sweep)

func occupies(b,zone:Rect2)->bool:
	return held and door.angle>.001 and door.rect(b,zone)

func near(p:Vector2,r:float)->bool:
	return held and door.angle>.001 and door.near(p,r)

func tick(b,dt:float):
	if not held:return
	var c=door.car
	if b.driving or not c.stopped() or not c.stationary:
		reset()
		return
	previous=door.angle
	door.base(b,c,door.side)
	door.pose(previous)
	var d=b.pos.distance_squared_to(door.pivot)
	if d>31.:
		reset()
		return
	if d>10.9 or (opening and door.angle>.2 and door.collision(b,false,.53)!=0):opening=false
	var goal:float=LEAF.LIMIT[door.model] if opening else .0
	if absf(goal-previous)<.00001:
		if not opening:reset()
		return
	if pause>.0:
		pause=maxf(pause-dt,.0)
		return
	var diff=goal-previous
	var limit_speed=minf(3.12,sqrt(33.54*absf(diff)))
	rate=move_toward(rate,signf(diff)*limit_speed,dt*17.115)
	var target=clampf(previous+rate*dt,.0,LEAF.LIMIT[door.model])
	if diff*(goal-target)<.0:target=goal
	door.allowed(b,target,true,.34 if opening else .0)
	if absf(target-door.angle)>.00001:
		rate=.0
		pause=.079
		var last=door.angle
		door.pose(target)
		blocked=door.collision(b,true,.34 if opening else .0)
		door.pose(last)
		if not notice:
			notice=true
			b.traffic.service.hint("Geh einen Schritt aus dem Schwenkbereich." if blocked==2 else "Die Tür stößt an ein Hindernis.")
	else:
		blocked=0
		if door.angle<=.00001 and not opening and rate<.0:
			b.traffic.service.tone.emit("schloss")
			reset()
		elif absf(door.angle-goal)<.00001:rate=.0

func render(t:float):
	if held:
		var a=lerpf(previous,door.angle,t)
		door.car.finish.doors(Vector2(a,.0) if door.side<0. else Vector2(.0,a))
