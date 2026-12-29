extends RefCounted
# Von der Fahrspur gelöste Fahrzeuge. Lineare und Winkelgeschwindigkeit werden
# nach dem Stoß in derselben Unterteilung wie beim eigenen Fahrzeug abgebaut.
var loose=[]
var rebuild_grid:=false
func reset():
	loose.clear()
	rebuild_grid=false

func shove(car,delta:Vector2,turn:float):
	if not car in loose:
		loose.append(car)
		car.drift=car.axis*car.speed
		car.speed=0.
		car.interrupted=not car.stationary
		car.braking=true
		car.last_pos=car.pos
		car.last_yaw=car.yaw
	car.drift=(car.drift+delta).limit_length(18.)
	car.spin=clampf(car.spin+turn,-1.62,1.62)
	car.collision_hold=maxf(3.2,car.collision_hold)

func touches(p:Vector2,axis:Vector2,side:Vector2,w:float,l:float,other)->bool:
	var delta:Vector2=p-other.pos
	if delta.length_squared()>27.:return false
	var orth=Vector2(-other.axis.y,other.axis.x)
	for n in [axis,side,other.axis,orth]:
		if absf(delta.dot(n))>=absf(axis.dot(n))*l+absf(side.dot(n))*w+absf(other.axis.dot(n))*other.extent+absf(orth.dot(n))*other.width:return false
	return true

# Liefert Normale, Überdeckung und Hebelarm des Kontakts auf beiden Rechtecken.
# Wir projizieren die gemeinsame Fläche auf die Tangente der flachsten Trennung.
static func manifold(delta:Vector2,side:Vector2,axis:Vector2,width:float,length:float,across:Vector2,along:Vector2,w:float,l:float)->Vector4:
	var normal=Vector2.ZERO
	var depth=INF
	for a in [side,axis,across,along]:
		var projection:float=delta.dot(a)
		var r=width*absf(a.dot(side))+length*absf(a.dot(axis))
		var r2=w*absf(a.dot(across))+l*absf(a.dot(along))
		var penetration=r+r2-absf(projection)
		if penetration<=0.:return Vector4.ZERO
		if penetration<depth:
			depth=penetration
			normal=a if projection>0. else -a
	var tangent=normal.orthogonal()
	var offset=-tangent.dot(delta)
	var width_a=absf(side.dot(tangent))*width+absf(axis.dot(tangent))*length
	var width_b=absf(across.dot(tangent))*w+absf(along.dot(tangent))*l
	var lo=maxf(-width_a,offset-width_b)
	var hi=minf(width_a,offset+width_b)
	var lever=(lo+hi)*.5
	if absf(normal.dot(side))<.998 and absf(normal.dot(axis))<.998:
		var corner=-signf(normal.dot(side))*side*width-signf(normal.dot(axis))*axis*length
		lever=clampf(tangent.dot(corner),lo,hi)
	elif absf(normal.dot(across))<.998 and absf(normal.dot(along))<.998:
		var vertex=signf(normal.dot(across))*across*w+signf(normal.dot(along))*along*l
		lever=clampf(offset+tangent.dot(vertex),lo,hi)
	if absf(lever)<.115:lever=0.
	return Vector4(normal.x,normal.y,depth,lever)

func limits(b,car,p:Vector2,yaw:float)->bool:
	var side=b.right(yaw)
	var axis=b.forward(yaw)
	var a=axis*car.extent
	var x=side*car.width
	for point in [p+a+x,p+a-x,p-a+x,p-a-x]:
		if not b.road(point,0.):return false
	var tile=Vector2i((p/b.CELL).floor())
	for z in range(tile.y-1,tile.y+2):
		for h in range(tile.x-1,tile.x+2):
			for i in b.grid.get(Vector2i(h,z),[]):
				var rect:Rect2=b.obstacles[i]
				var d:Vector2=p-rect.get_center()
				if absf(d.x)>2.6+.5*rect.size.x or absf(d.y)>2.6+.5*rect.size.y:continue
				if absf(d.x)>absf(a.x)+absf(x.x)+.5*rect.size.x or absf(d.y)>absf(a.y)+absf(x.y)+.5*rect.size.y:continue
				if absf(d.dot(axis))>car.extent+.5*axis.abs().dot(rect.size):continue
				if absf(d.dot(side))>car.width+.5*side.abs().dot(rect.size):continue
				return false
	for rect in b.dynamic_boxes:
		if b.in_box(p,car.width,rect) or b.in_box(p+a*.63,car.width,rect) or b.in_box(p-a*.63,car.width,rect):return false
	for walker in b.walkers:
		var r=walker-p
		if absf(r.dot(axis))<car.extent+.23 and absf(r.dot(side))<car.width+.23:return false
	return true

func transfer(car,other,p:Vector2,axis:Vector2,side:Vector2)->Vector2:
	if car==other or p.distance_squared_to(other.pos)>27.:return p
	var frame=manifold(p-other.pos,side,axis,car.width,car.extent,Vector2(-other.axis.y,other.axis.x),other.axis,other.width,other.extent)
	if frame.z==0.:return p
	var normal=Vector2(frame.x,frame.y)
	var tangent=normal.orthogonal()
	p+=normal*(frame.z+.0002)
	var size=car.width*absf(normal.dot(side))+car.extent*absf(normal.dot(axis))
	var a=tangent*frame.w-normal*size
	var b=p+a-other.pos
	var rel:Vector2=car.drift-other.drift-other.axis*other.speed-a.orthogonal()*car.spin+b.orthogonal()*other.spin
	var speed=-rel.dot(normal)
	if speed<=0.:return p
	var ratio:float=car.mass/other.mass if speed>.72 or not other.drift.is_zero_approx() else 0.
	var an=a.cross(normal)
	var bn=b.cross(normal)
	var norm_mass=1.+an*an/car.moment+ratio*(1.+bn*bn/other.moment)
	var impulse=speed*(1.008 if speed<1.6 else 1.074)/norm_mass
	var at=a.cross(tangent)
	var bt=b.cross(tangent)
	var along_mass=1.+at*at/car.moment+ratio*(1.+bt*bt/other.moment)
	var tangent_speed=rel.dot(tangent)+impulse*(an*at/car.moment+ratio*bn*bt/other.moment)
	var rub=clampf(-tangent_speed/along_mass,-.284*impulse,.284*impulse)
	var change=normal*impulse+tangent*rub
	car.drift+=change
	car.spin=clampf(car.spin+a.cross(change)/car.moment,-1.62,1.62)
	if ratio>0.:
		shove(other,-change*ratio,-b.cross(change)*ratio/other.moment)
		car.bump(normal,impulse)
		other.bump(-normal,impulse*ratio)
		if speed>2.65:
			other.dent(b,-normal,speed)
			car.dent(a,normal,speed)
	return p

func resolve(b,car,p:Vector2,yaw:float)->Vector2:
	var right=b.right(yaw)
	var axis=b.forward(yaw)
	var t=b.traffic
	if p.distance_squared_to(b.where())<88.:
		for other in b.street_cars:p=transfer(car,other,p,axis,right)
	else:
		# Eine lange Auslaufstrecke kann die Umgebung des Fahrers verlassen.
		for other in t.cars:
			if other!=t.active:p=transfer(car,other,p,axis,right)
		for other in t.lots:
			if other!=t.active:p=transfer(car,other,p,axis,right)
		if t.delivery and t.delivery!=t.active and t.delivery.model.visible:p=transfer(car,t.delivery,p,axis,right)
	return p

func step(b,dt:float):
	if loose.is_empty():return
	for j in range(loose.size()-1,-1,-1):
		var car=loose[j]
		car.last_pos=car.pos
		car.last_yaw=car.yaw
		var p:Vector2=car.pos+dt*car.drift
		var yaw:float=wrapf(car.yaw-dt*car.spin,-PI,PI)
		if not limits(b,car,p,yaw):
			yaw=car.yaw
			if not limits(b,car,p,yaw):
				var z=Vector2(car.pos.x,p.y)
				var x=Vector2(p.x,car.pos.y)
				if absf(car.drift.x)>.02 and limits(b,car,x,yaw):
					p=x
					car.drift.y=0.
				elif absf(car.drift.y)>.02 and limits(b,car,z,yaw):
					p=z
					car.drift.x=0.
				else:
					p=car.pos
					car.drift=Vector2.ZERO
				car.spin*=.26
		p=resolve(b,car,p,yaw)
		if Vector2i((p/b.traffic.CELL).floor())!=Vector2i((car.pos/b.traffic.CELL).floor()):rebuild_grid=true
		car.pos=p
		car.yaw=yaw
		car.axis=b.forward(yaw)
		car.model.position=b.xyz(p,car.suspension)
		car.model.rotation.y=yaw
		if car.far_model:car.far_model.transform=car.model.transform
		var retardation:float=(8.86 if car.stationary else 6.01)*b.motor.effective_grip
		car.drift=car.drift.move_toward(Vector2.ZERO,dt*retardation)
		car.spin=move_toward(car.spin,0.,dt*2.35)
		if car.drift.is_zero_approx() and car.spin==0.:
			loose.remove_at(j)
			rebuild_grid=true
	if rebuild_grid:
		rebuild_grid=false
		b.traffic.rebuild()
		b.traffic.refresh(b.where(),true)
