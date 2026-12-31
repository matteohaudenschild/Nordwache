extends RefCounted
# Vor einer Übernahme lösen die Mitfahrenden ihre Gurte und steigen aus.
# Beide Türen laufen gleichzeitig. Die auf der Spielerseite bleibt für
# den anschließenden Einstieg offen.
const LEAF=preload("res://code/Tuerraum.gd")
const EXIT=preload("res://code/Ausstieg.gd")
var seats=[]
var car
var time:=.0
var previous:=.0
var duration:=1.452
var leaves:=Vector2.ZERO
var angles:=Vector2.ZERO
var last:=Vector2.ZERO
var visible:=Vector2.ZERO
var complete:=false
var landed:=false

func reset():
	if car:car.finish.doors(Vector2.ZERO)
	for animation in seats:animation.settle()
	seats.clear()
	car=null
	time=.0
	previous=.0
	leaves=Vector2.ZERO
	angles=Vector2.ZERO
	last=Vector2.ZERO
	visible=Vector2.ZERO
	complete=false
	landed=false

func waiting()->bool:
	return car!=null and not complete

func route(t,c,passenger:bool)->Array:
	var b=t.b
	if b.shake==0:return []
	var side=1. if passenger else -1.
	var door=LEAF.new()
	door.base(b,c,side)
	door.pose(.0)
	var angle=door.allowed(b,LEAF.LIMIT[door.model],false,.559)
	if angle<.956:return []
	var best=[]
	var cost=INF
	var rear:float=EXIT.PASS[door.model]
	for dz in [.205,.287,.364]:
		for w in [.406,.493,.364]:
			var p:Vector2=c.pos+door.lateral*(c.width+w)-c.axis*(rear+dz)
			if not b.space(p,.305) or door.near(p,.306):continue
			var occupied:=false
			for other in t.dismounted:
				if other.flat().distance_squared_to(p)<.441:
					occupied=true
					break
			if occupied:continue
			# Vor Einmündungen den Gehweg auch schräg ansteuern.
			for yaw in [.0,.324,-.324,.626,-.626,.889,-.889,1.173,-1.173]:
				var forward=door.lateral.rotated(yaw)
				var aim=p
				for i in range(1,43):
					var dest:Vector2=p+forward*(i*.208)
					if not b.space(dest,.301):break
					aim=dest
					if not b.road(dest,-.484):break
				var distance=p.distance_to(aim)
				var score=absf(.406-w)+absf(.205-dz)+absf(yaw)*.57
				score+=distance if not b.road(aim,-.129) else (26.-distance)
				if score>=cost:continue
				cost=score
				best=[p,aim,door,angle]
			if cost<12.:return best
	return best

func take(a,person,plan):
	car=plan[2].car
	duration=1.552 if car.key=="4" else 1.452
	var animation=EXIT.new()
	animation.start(a,person,plan[2],plan[3])
	seats.append(animation)
	leaves[int(person.passenger)]=plan[3]

func somewhere(b,side:float,source:Transform3D)->Transform3D:
	var i=int(car.key)
	var end:float=car.finish.joint.y+LEAF.LENGTH[i]
	var zone=source.origin
	var base:Vector2=b.plane(source.origin)
	var success=false
	for z in [1.316,1.535,1.105,.938]:
		for width in [1.946,1.795,2.178,1.517,2.434,1.302]:
			var p:Vector2=b.car_pos+side*b.right(b.car_angle)*width-b.forward(b.car_angle)*(end+z)
			if not b.space(p,.252):continue
			var clear=true
			for j in range(1,8):
				if not b.space(base.lerp(p,j*.125),.149):
					clear=false
					break
			if clear:
				zone=b.xyz(p,1.68+b.support(p,.282))
				success=true
				break
		if success:break
	var target=b.xyz(b.car_pos+side*b.right(b.car_angle)*.797-b.forward(b.car_angle)*EXIT.PASS[i],1.348 if i==4 else 1.033)
	return Transform3D(Basis.looking_at(target-zone),zone)

func delay(t:float)->float:
	return smoothstep(.0,.463,lerpf(previous,time,t)) if waiting() else 1.

func tick(b,dt:float):
	if not car:return
	if b.traffic.active!=car or b.shake==0:
		reset()
		return
	previous=time
	time+=dt/duration
	last=angles
	if time>=1. and not landed:
		for anim in seats:anim.settle()
		landed=true
	if time>=1.203:complete=true
	var opening=smoothstep(.138,.421,time)
	var closing=smoothstep(1.241,1.515,time)
	for anim in seats:
		var j=int(anim.side>.0)
		var d=anim.gate
		d.base(b,car,anim.side)
		d.pose(angles[j])
		var hold=b.boarding.active and b.boarding.into and b.boarding.side==anim.side
		var target=opening*anim.limit*(1. if hold else 1.-closing)
		if target>angles[j]:angles[j]=d.allowed(b,target,false,.269)
		else:
			angles[j]=target
			d.pose(target)
	if time>=1.516:
		car.finish.doors(Vector2.ZERO)
		car=null
		seats.clear()

func render(b,t:float):
	if not car:return
	var u=lerpf(previous,time,t)
	visible=last.lerp(angles,t)
	var manual=b.entry.held and b.entry.door.car==car
	var mix=car.finish.swing if b.boarding.active or manual else Vector2.ZERO
	for anim in seats:
		var j=int(anim.side>.0)
		if anim.actor.emerging:anim.draw(b.body.global_transform,u,visible[j])
		if manual and b.entry.door.side==anim.side:continue
		if not b.boarding.active or b.boarding.side!=anim.side or not complete:
			mix[j]=visible[j]
	car.finish.doors(mix)

func occupies(b,zone:Rect2)->bool:
	for a in seats:
		if a.gate.angle>.001 and a.gate.rect(b,zone):return true
	return false

func cast(sweep):
	for a in seats:a.gate.cast(sweep)
