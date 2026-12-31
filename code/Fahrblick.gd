extends RefCounted
const CONTACT=preload("res://code/Kontakt.gd")
# Kameraführung und Einparkhilfe benutzen dieselben Hindernisse wie die Karosserie.
var old_tile:=Vector2i(-200,-200)
var blocks: Array[int]=[]
var range_left:=5.
var range_center:=5.
var range_right:=5.
var scan_delay:=0.
var previous:=false
var front:=false
var scan_front:=false
var model:=""
var last_turn:=0.
var closest:=5.

func collect(b,p:Vector2):
	var tile=Vector2i((p/b.CELL).floor())
	if tile==old_tile:return
	old_tile=tile
	blocks.clear()
	for z in range(tile.y-1,tile.y+2):
		for x in range(tile.x-1,tile.x+2):
			for i in b.grid.get(Vector2i(x,z),[]):
				if not i in blocks:blocks.append(i)

func clip_box(a:Vector3,z:Vector3,box:Rect2,height:float,m:float)->float:
	var rect=box.grow(.225)
	if rect.end.x<minf(a.x,z.x) or rect.position.x>maxf(a.x,z.x) or rect.end.y<minf(a.z,z.z) or rect.position.y>maxf(a.z,z.z):return m
	var bounds=AABB(Vector3(rect.position.x,-.4,rect.position.y),Vector3(rect.size.x,height+.61,rect.size.y))
	var hit=bounds.intersects_segment(a,z)
	if hit!=null:return minf(m,maxf(.36,Vector2(hit.x-a.x,hit.z-a.z).length()-.134))
	return m

func clip_round(a:Vector3,z:Vector3,box:Rect2,height:float,m:float)->float:
	var end=height+.21
	var h=z.y-a.y
	var r=box.size.x*.5+.225
	if minf(a.y,z.y)>end:return m
	var from=(end-a.y)/h if a.y>end else .0
	var to=(end-a.y)/h if z.y>end else 1.
	var o=Vector2(a.x,a.z)-box.get_center()
	var v=Vector2(z.x-a.x,z.z-a.z)
	var at=CONTACT.circle_range(o,v,r,from,to)
	if not is_finite(at):return m
	return minf(m,maxf(.36,v.length()*at-.134))

func follow(b,dt:float):
	var head:Vector2=b.car_pos
	collect(b,head)
	var length=5.82+.66*smoothstep(4.,22.,absf(b.speed))+.36*float(b.car_key=="4")
	var aim:Vector2=b.forward(b.chase_angle+b.car_look)
	var height=2.94-b.car_pitch*3.6+.64*float(b.car_key=="4")
	var a:Vector3=b.xyz(head,1.28)
	var z:Vector3=b.xyz(head-aim*length,height)
	var limit=length
	for j in blocks:
		var h:float=b.k.heights[j] if j<b.k.heights.size() else 9.
		if h<=1.:continue
		var rect:Rect2=b.obstacles[j]
		if rect in b.k.circles:limit=clip_round(a,z,rect,h,limit)
		else:limit=clip_box(a,z,rect,h,limit)
	for rect in b.dynamic_boxes:limit=clip_box(a,z,rect,3.8,limit)
	for item in b.street_cars:
		if head.distance_squared_to(item.pos)>86.:continue
		var h=2.41 if item.key=="4" else 1.62
		var bound=Vector2(item.width,item.extent)
		var start=(head-item.pos).rotated(item.yaw)
		var end=(head-item.pos-aim*length).rotated(item.yaw)
		limit=clip_box(b.xyz(start,a.y),b.xyz(end,z.y),Rect2(-bound,2.*bound),h,limit)
	if dt==0. or b.chase_dist>limit:b.chase_dist=limit
	else:b.chase_dist=lerpf(b.chase_dist,limit,1.-exp(-dt*5.415))

# Abstand ab der Stoßstange. Jede der drei Zonen deckt ein Drittel des
# Wagens ab. Anders als bei der Kamera braucht der Sensor keinen Vorabstand.
# Projektion quer und längs zum Strahl sowie auf beide Hindernisachsen.
func measure(start:Vector2,travel:Vector2,radius:float,rect:Rect2,best:float)->float:
	var angle=travel.orthogonal()
	var delta=rect.get_center()-start
	var half=rect.size*.5
	if absf(delta.dot(angle))>half.dot(angle.abs())+radius:return best
	var ext=half+angle.abs()*radius
	var along=delta.dot(travel)
	var span=half.dot(travel.abs())
	var near=maxf(.0,along-span)
	var far=minf(minf(best,3.58),along+span)
	if near>far:return best
	for i in 2:
		if absf(travel[i])<.00001:
			if absf(delta[i])>ext[i]:return best
		else:
			var a=(delta[i]-ext[i])/travel[i]
			var z=(delta[i]+ext[i])/travel[i]
			near=maxf(near,minf(a,z))
			far=minf(far,maxf(a,z))
			if near>far:return best
	return near

func measure_round(start:Vector2,travel:Vector2,radius:float,center:Vector2,r:float,best:float)->float:
	var d=center-start
	var side=maxf(.0,absf(d.cross(travel))-radius)
	if side>r:return best
	var length=d.dot(travel)
	var band=sqrt(maxf(.0,r*r-side*side))
	if length+band<.0 or length-band>3.58:return best
	return minf(best,maxf(.0,length-band))

func scan(b,offset:float,ahead:=false)->float:
	var travel:Vector2=b.forward(b.car_angle) if ahead else -b.forward(b.car_angle)
	var orig=b.car_pos+offset*b.right(b.car_angle)+travel*b.motor.half_length
	var radius:float=b.motor.half_width/3.+.013
	var limit=5.
	for j in blocks:
		var rect:Rect2=b.obstacles[j]
		if rect in b.k.circles:
			limit=measure_round(orig,travel,radius,rect.get_center(),rect.size.x*.5,limit)
		else:limit=measure(orig,travel,radius,rect,limit)
	for rect in b.dynamic_boxes:limit=measure(orig,travel,radius,rect,limit)
	for walker in b.walkers:
		if orig.distance_squared_to(walker)>19.:continue
		limit=measure_round(orig,travel,radius,walker,.234,limit)
	if b.guest_pos.distance_squared_to(orig)<=19.:
		limit=measure_round(orig,travel,radius,b.guest_pos,.29,limit)
	for item in b.street_cars:
		if orig.distance_squared_to(item.pos)>48.:continue
		var dim=Vector2(item.width,item.extent)
		limit=measure((orig-item.pos).rotated(item.yaw),travel.rotated(item.yaw),radius,Rect2(-dim,dim*2.),limit)
	return limit

func update(b,dt:float):
	var enabled:bool=b.driving and b.motor.gear<0
	var display=b.k.materials.bordfunk
	var creep=b.driving and not enabled and absf(b.speed)<(2.94 if scan_front else 2.48)
	if creep!=scan_front or model!=b.car_key:
		scan_front=creep
		model=b.car_key
		scan_delay=0.
	if front and not creep:
		front=false
		display.set_shader_parameter("vorne",false)
	if previous!=enabled:
		previous=enabled
		display.set_shader_parameter("zurueck",enabled)
		if enabled:
			display.set_shader_parameter("abmessungen",Vector3(b.motor.half_width,b.motor.wheelbase,b.motor.half_length+.08-b.motor.rear_dist))
			b.mirror_wait=0.
		scan_delay=0.
	if not enabled and not creep:
		closest=5.
		return
	if enabled and absf(b.motor.lock-last_turn)>.003:
		last_turn=b.motor.lock
		display.set_shader_parameter("lenkung",last_turn)
	scan_delay-=dt
	if scan_delay>0.:return
	scan_delay=.071
	collect(b,b.car_pos)
	range_left=scan(b,-(2./3.)*b.motor.half_width,creep)
	range_right=scan(b,(2./3.)*b.motor.half_width,creep)
	range_center=scan(b,0.,creep)
	closest=minf(range_left,minf(range_right,range_center))
	var show=creep and closest<(1.99 if front else 1.61)
	if show!=front:
		front=show
		display.set_shader_parameter("vorne",front)
	if enabled or front:display.set_shader_parameter("abstand",Vector3(range_left,range_center,range_right))
