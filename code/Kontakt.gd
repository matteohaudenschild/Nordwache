extends RefCounted
# Von der Fahrspur gelöste Fahrzeuge. Lineare und Winkelgeschwindigkeit werden
# nach dem Stoß in derselben Unterteilung wie beim eigenen Fahrzeug abgebaut.
var loose=[]
var lanes=preload("res://code/Vorbeifahrt.gd").new()
var rebuild_grid:=false
func reset():
	loose.clear()
	lanes.reset()
	rebuild_grid=false

func begin_tick():
	for c in loose:
		c.slide_origin=c.pos
		c.slide_yaw=c.yaw

func shove(car,delta:Vector2,turn:float):
	if not car in loose:
		loose.append(car)
		lanes.block(car)
		car.slide_origin=car.pos
		car.slide_yaw=car.yaw
		car.drift=car.velocity()
		car.spin=car.rotation_rate()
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

# Die vier abgerundeten Ecken sind Kreisbögen. Vorne und hinten können
# sie unterschiedliche Radien haben. Beide bleiben innerhalb der Karosserie.
static func reach(side:Vector2,axis:Vector2,width:float,length:float,radii:Vector2,outward:Vector2)->float:
	var f=outward.dot(axis)
	var r=radii.x if f>0. else radii.y
	return (width-r)*absf(side.dot(outward))+(length-r)*absf(f)+r

# Kreis gegen gerundete Außenhaut, auch für den Weg zwischen zwei Stoßfängern.
static func near_body(d:Vector2,axis:Vector2,width:float,length:float,radii:Vector2,body:float)->bool:
	var v=d.dot(axis)
	var u=absf(d.cross(axis))
	if absf(v)>=length+body or u>=width+body:return false
	var r=radii.x if v>0. else radii.y
	var dx=maxf(0.,u-width+r)
	var dz=maxf(0.,absf(v)-length+r)
	return dx*dx+dz*dz<(r+body)*(r+body)

# Hebelarm des auf die Kontakttangente projizierten Stützpunkts.
static func corner(side:Vector2,axis:Vector2,width:float,length:float,radii:Vector2,outward:Vector2)->Vector2:
	var f=outward.dot(axis)
	var r=radii.x if f>0. else radii.y
	return signf(outward.dot(side))*side*(width-r)+signf(f)*axis*(length-r)

# Liefert Normale von B nach A, Eindringtiefe und Kontaktpunkt längs der
# Tangente. Die teureren Tests zwischen den Kreisbögen laufen nur nach den
# vier Achsentests. Gerade Flanken und Wände behalten ihre volle Reichweite.
static func manifold(delta:Vector2,side:Vector2,axis:Vector2,width:float,length:float,across:Vector2,along:Vector2,w:float,l:float,radii:=Vector2.ZERO,other:=Vector2.ZERO)->Vector4:
	var normal=Vector2.ZERO
	var depth=INF
	for a in [side,axis,across,along]:
		var projection:float=delta.dot(a)
		var n:Vector2=a if projection>0. else -a
		if absf(projection)>=width*absf(a.dot(side))+length*absf(a.dot(axis))+w*absf(a.dot(across))+l*absf(a.dot(along)):return Vector4.ZERO
		var penetration=reach(side,axis,width,length,radii,-n)+reach(across,along,w,l,other,n)-absf(projection)
		if penetration<=0.:return Vector4.ZERO
		if penetration<depth:
			depth=penetration
			normal=n
	if radii!=Vector2.ZERO or other!=Vector2.ZERO:
		# Für den Übergang von einer Flanke zur nächsten ist auch die Verbindung
		# der beiden Bogenmittelpunkte eine mögliche Trennachse.
		for fa in [-1.,1.]:
			var ra:float=radii.x if fa>0. else radii.y
			var nose:Vector2=delta+axis*(fa*(length-ra))
			for sa in [-1.,1.]:
				var center:Vector2=nose+side*(sa*(width-ra))
				var u=center.dot(across)
				var v=center.dot(along)
				var rb=other.x if v>0. else other.y
				var x=absf(u)-w+rb
				var z=absf(v)-l+rb
				# Im Bereich einer Kante reicht der obige Achsentest.
				if x<=0. or z<=0.:continue
				var toward:Vector2=across*(signf(u)*x)+along*(signf(v)*z)
				if toward.dot(axis)*fa>0. or toward.dot(side)*sa>0.:continue
				var size=toward.length()
				var overlap=ra+rb-size
				if overlap<=0.:return Vector4.ZERO
				# Am Übergang zu einer Geraden unterscheiden sich die
				# Tiefen oft nur um ein Rundungsbit. Der Kreisbogen liefert
				# dort die stetige Normale, auch bei vertauschter Reihenfolge.
				if overlap<depth+.000002 and size>.000001:
					depth=overlap
					normal=toward/size
	var tangent=normal.orthogonal()
	var offset=-tangent.dot(delta)
	var lo=maxf(-reach(side,axis,width,length,radii,-tangent),offset-reach(across,along,w,l,other,-tangent))
	var hi=minf(reach(side,axis,width,length,radii,tangent),offset+reach(across,along,w,l,other,tangent))
	var lever=(lo+hi)*.5
	if absf(normal.dot(side))<.998 and absf(normal.dot(axis))<.998:
		lever=clampf(tangent.dot(corner(side,axis,width,length,radii,-normal)),lo,hi)
	elif absf(normal.dot(across))<.998 and absf(normal.dot(along))<.998:
		lever=clampf(offset+tangent.dot(corner(across,along,w,l,other,normal)),lo,hi)
	if absf(lever)<.115:lever=0.
	return Vector4(normal.x,normal.y,depth,lever)

# Ein fester Kontakt übt seine Kraft dort aus, wo Stoßfänger oder
# Karosserie die Fläche berühren. Am schrägen Rand dreht der Wagen ein,
# statt die vollständige seitliche Geschwindigkeit zu verlieren.
func solid_impulse(car,n:Vector2,arm:Vector2,curb:=false):
	var a=arm.cross(n)
	var speed=-car.drift.dot(n)-a*car.spin
	if speed<=0.:return
	var restitution=.073 if speed>1.3 and not curb else .008
	var impulse=(1.+restitution)*speed/(1.+a*a/car.moment)
	var tangent=n.orthogonal()
	var lever=arm.cross(tangent)
	var skid=car.drift.dot(tangent)+lever*(car.spin+impulse*a/car.moment)
	var bound=impulse*(.136 if curb else .236)
	var friction=clampf(-skid/(1.+lever*lever/car.moment),-bound,bound)
	var change=n*impulse+tangent*friction
	car.drift+=change
	car.spin=clampf(car.spin+arm.cross(change)/car.moment,-1.62,1.62)
	if speed>.48:car.bump(n,impulse)
	if speed>2.65 and not curb:car.dent(arm,n,speed)

func solid(car,p:Vector2,axis:Vector2,side:Vector2,rect:Rect2)->Vector2:
	var d=p-rect.get_center()
	if absf(d.x)>2.6+.5*rect.size.x or absf(d.y)>2.6+.5*rect.size.y:return p
	var frame=manifold(d,side,axis,car.width,car.extent,Vector2.RIGHT,Vector2.UP,rect.size.x*.5,rect.size.y*.5,car.radii)
	if frame.z<=0.:return p
	var n=Vector2(frame.x,frame.y)
	var hit=n.orthogonal()*frame.w-n*reach(side,axis,car.width,car.extent,car.radii,-n)
	solid_impulse(car,n,hit)
	return p+n*(frame.z+.0002)

# Nächste Bordsteinkante für alle vier Reifen und alle Fahrzeugtypen.
# XY ist die Normale zur Fahrbahnmitte, Z der Abstand von der Mitte.
static func road_edge(b,p:Vector2)->Vector3:
	var nearest=INF
	var normal=Vector2.ZERO
	for z in b.ZS:
		var d=p.y-z
		if absf(d)<nearest:
			nearest=absf(d)
			normal=Vector2(0.,-signf(d))
	for x in b.XS:
		if p.y< -116. and absf(x)<34.:continue
		if p.y>98. and p.y<174. and not x in b.BRIDGES:continue
		var d=p.x-x
		if absf(d)<nearest:
			nearest=absf(d)
			normal=Vector2(-signf(d),0.)
	# Vor der Einfahrt ist der Bordstein abgesenkt.
	if p.y<19.35 and p.y> -3.4 and p.x>12. and p.x<23.:
		var inset=maxf(absf(p.x-17.73)-3.225,-2.8-p.y)
		if inset<nearest-5.973:
			nearest=5.973+inset
			normal=Vector2.RIGHT*signf(17.73-p.x) if absf(p.x-17.73)-3.225> -2.8-p.y else Vector2.DOWN
	return Vector3(normal.x,normal.y,nearest)

# Die Felge sitzt hinter dem Stoßfänger. Erst die Reifen auf der
# zugewandten Seite drücken gegen den Bordstein. An der abgesenkten
# Einfahrt und an den Kreuzungen gibt es keine unsichtbare Kante.
func roadway(b,car,p:Vector2,axis:Vector2,side:Vector2)->Vector2:
	for wheel in b.k.flotte.hubs[car.key]:
		var arm=side*wheel.x-axis*wheel.z
		var edge=road_edge(b,p+arm)
		if edge.z<5.89:continue
		var n=Vector2(edge.x,edge.y)
		var nose=absf(n.dot(axis))
		var depth=edge.z+.19*nose+.102*absf(n.dot(side))-6.192
		if depth<=0.:continue
		if nose>.994 or nose<.006:arm=n*arm.dot(n)
		solid_impulse(car,n,arm,true)
		p+=n*(minf(depth,.21)+.0001)
	var edge:Vector4=b.motor.world_edges
	for outward in [Vector2.RIGHT,Vector2.LEFT,Vector2.UP,Vector2.DOWN]:
		var border=maxf(outward.x*edge.x,outward.x*edge.z)+maxf(outward.y*edge.y,outward.y*edge.w)
		var extent=reach(side,axis,car.width,car.extent,car.radii,outward)
		var depth=p.dot(outward)+extent-border
		if depth>0.:
			solid_impulse(car,-outward,outward*extent)
			p-=outward*(depth+.0001)
	return p

func person(car,p:Vector2,axis:Vector2,side:Vector2,at:Vector2,radius:float)->Vector2:
	if p.distance_squared_to(at)>8.6:return p
	var frame=manifold(p-at,side,axis,car.width,car.extent,Vector2.RIGHT,Vector2.UP,radius,radius,car.radii,Vector2(radius,radius))
	if frame.z<=0.:return p
	var n=Vector2(frame.x,frame.y)
	var hit=n.orthogonal()*frame.w-n*reach(side,axis,car.width,car.extent,car.radii,-n)
	solid_impulse(car,n,hit,true)
	return p+n*(minf(frame.z,.22)+.0002)

func surfaces(b,car,p:Vector2,yaw:float)->Vector2:
	var side=b.right(yaw)
	var axis=b.forward(yaw)
	p=roadway(b,car,p,axis,side)
	var tile=Vector2i((p/b.CELL).floor())
	for z in range(tile.y-1,tile.y+2):
		for h in range(tile.x-1,tile.x+2):
			for i in b.grid.get(Vector2i(h,z),[]):
				p=solid(car,p,axis,side,b.obstacles[i])
	for rect in b.dynamic_boxes:p=solid(car,p,axis,side,rect)
	if not b.driving:p=person(car,p,axis,side,b.pos,.283)
	p=person(car,p,axis,side,b.guest_pos,.29)
	for walker in b.walkers:p=person(car,p,axis,side,walker,.235)
	return p

func transfer(car,other,p:Vector2,axis:Vector2,side:Vector2)->Vector2:
	if car==other or p.distance_squared_to(other.pos)>27.:return p
	var frame=manifold(p-other.pos,side,axis,car.width,car.extent,Vector2(-other.axis.y,other.axis.x),other.axis,other.width,other.extent,car.radii,other.radii)
	if frame.z==0.:return p
	var normal=Vector2(frame.x,frame.y)
	var tangent=normal.orthogonal()
	p+=normal*(frame.z+.0002)
	var size=reach(side,axis,car.width,car.extent,car.radii,-normal)
	var a=tangent*frame.w-normal*size
	var b=p+a-other.pos
	var rel:Vector2=car.drift-other.velocity()-a.orthogonal()*car.spin+b.orthogonal()*other.rotation_rate()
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
	# Beim Aussteigen bleibt das aktuelle Fahrzeug vom Verkehrsindex ausgenommen.
	# Sein geparkter Stellvertreter nimmt hier die Impulse anderer Wagen an.
	if not b.driving and t.active:p=transfer(car,t.active,p,axis,right)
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
	if not b.driving and b.traffic.active:
		var parked=b.traffic.active
		parked.pos=b.car_pos
		parked.yaw=b.car_angle
		parked.axis=b.forward(b.car_angle)
		b.motor.effective_grip=.756 if b.k.wetter and b.k.wetter.regen else 1.
	for j in range(loose.size()-1,-1,-1):
		var car=loose[j]
		var p:Vector2=car.pos+dt*car.drift
		var yaw:float=wrapf(car.yaw-dt*car.spin,-PI,PI)
		p=surfaces(b,car,p,yaw)
		var prior=p
		p=resolve(b,car,p,yaw)
		if p!=prior:p=surfaces(b,car,p,yaw)
		if Vector2i((p/b.traffic.CELL).floor())!=Vector2i((car.pos/b.traffic.CELL).floor()):rebuild_grid=true
		if car.park:car.park.pushed(b,car,p,yaw)
		car.pos=p
		car.slide_moved=true
		car.yaw=yaw
		car.axis=b.forward(yaw)
		car.model.position=b.xyz(p,car.suspension)
		car.model.rotation.y=yaw
		if car.far_model:car.far_model.transform=car.model.transform
		if car==b.traffic.active and not b.driving:
			b.car_pos=p
			b.car_angle=yaw
			b.car.position=b.xyz(p)
			b.car.rotation.y=yaw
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
