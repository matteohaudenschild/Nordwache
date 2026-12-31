extends RefCounted
const ROAD=preload("res://code/Fahrgrund.gd")
# Von der Fahrspur gelöste Fahrzeuge. Lineare und Winkelgeschwindigkeit werden
# nach dem Stoß in derselben Unterteilung wie beim eigenen Fahrzeug abgebaut.
var loose=[]
var lanes=preload("res://code/Vorbeifahrt.gd").new()
var rebuild_grid:=false
var interval:=.0
var rain:=false
# Pro Teilschritt steht jedem gebremsten Wagen nur ein Reibungsbudget zur
# Verfügung, auch wenn ihn zwei andere Fahrzeuge gleichzeitig berühren.
var support:={}
func reset():
	interval=.0
	support.clear()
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
	car.jolt(delta,turn)
	car.drift+=delta
	car.spin+=turn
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
# Strecke auf dem Strahl o + v*t. Kamera, Licht und Sichtprüfung benutzen
# denselben Kreis. Der Richtungsvektor muss keine Einheitslänge haben.
static func circle_range(o:Vector2,v:Vector2,radius:float,low:=.0,high:=1.)->float:
	var a=v.length_squared()
	if a<1.e-10:return low if o.length_squared()<=radius*radius else INF
	var across=o.cross(v)
	var disc=a*radius*radius-across*across
	if disc<0.:return INF
	var mid=-o.dot(v)
	var width=sqrt(maxf(.0,disc))
	if mid+width<low*a or mid-width>high*a:return INF
	return maxf(low,(mid-width)/a)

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

# Unterstützte Fläche entlang der Tangente. Bei schrägem Kontakt bleibt ein
# Punkt des Eckbogens, bei fast parallelem Kontakt eine belastbare Flanke.
# Die dritte Komponente gibt deren Neigung in Richtung der Tangente an.
static func patch(side:Vector2,axis:Vector2,w:float,l:float,r:Vector2,outward:Vector2,t:Vector2)->Vector3:
	var x=outward.dot(side)
	var z=outward.dot(axis)
	if absf(x)<.108:
		var radius=r.x if z>0. else r.y
		var center=signf(z)*(l-radius)*axis.dot(t)
		var half_size=(w-radius)*absf(side.dot(t))
		return Vector3(center-half_size,center+half_size,x*signf(side.dot(t)))
	if absf(z)<.108:
		var near=signf(x)*side.dot(t)
		var a=near*(w-r.x)+axis.dot(t)*(l-r.x)
		var b=near*(w-r.y)-axis.dot(t)*(l-r.y)
		return Vector3(minf(a,b),maxf(a,b),z*signf(axis.dot(t)))
	var point=t.dot(corner(side,axis,w,l,r,outward))
	return Vector3(point,point,.0)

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
	var a=patch(side,axis,width,length,radii,-normal,tangent)
	var b=patch(across,along,w,l,other,normal,tangent)
	var lo=maxf(a.x,offset+b.x)
	var hi=minf(a.y,offset+b.y)
	var lever=(lo+hi)*.5
	if hi>lo:
		# Auf dem geraden Blech verteilt sich die Last. Mit wachsendem
		# Anstellwinkel wandert ihr Schwerpunkt stetig zum Bogen.
		var incline=a.z+b.z
		var limit=clampf(.097/(hi-lo),.028,.105)
		lever+=signf(incline)*.5*(hi-lo)*smoothstep(.0,limit,absf(incline))
	if absf(lever)<.0001:lever=0.
	return Vector4(normal.x,normal.y,depth,lever)

# Gekoppelte Impulsgleichung im lokalen Bezugssystem der Kontaktfläche.
# kn, kt und cross sind die Einträge von J M⁻¹ Jᵀ, relativ zur ersten
# Masse. Die Reibung beeinflusst auch die Geschwindigkeit in Normalenrichtung.
# Zunächst haften lassen. Reicht die Haftung nicht, löst die zweite Gleichung
# die Normalkraft noch einmal mit |jt| = mu * jn auf der Kegelgrenze.
# Stoßfänger geben im Schritttempo nur wenig Energie zurück. Beim
# Verformen der Karosserie fällt der elastische Anteil wieder ab.
# Eine durchgehende Kurve für Spieler, Verkehr und Folgekontakte.
static func rebound(v:float,curb:=false)->float:
	if curb:return .008
	return .008+smoothstep(1.2,2.72,v)*(.087-.034*smoothstep(7.5,20.,v))

static func impulse_pair(speed:float,skid:float,kn:float,kt:float,cross:float,e:float,mu:float)->Vector2:
	if speed<=0.:return Vector2.ZERO
	var target=(1.+e)*speed
	var jt=-(skid*kn+cross*target)/maxf(.00001,kn*kt-cross*cross)
	var jn=(target-cross*jt)/kn
	if absf(jt)>mu*jn:
		var ratio=mu*signf(jt)
		jn=target/maxf(.00001,kn+ratio*cross)
		jt=ratio*jn
	return Vector2(jn,jt)

# Beide Stoßpartner sehen dasselbe Gleichungssystem. X/Y sind die
# Geschwindigkeitsänderungen am ersten Fahrzeug entlang Normalen und
# Tangente. Z/W enthalten die Gegenimpulse, abzüglich Bodenhaftung.
func couple(v:float,skid:float,a:float,t:float,moment:float,b:float,u:float,other,ratio:float)->Vector4:
	var kn=1.+a*a/moment
	var kt=1.+t*t/moment
	var cross=a*t/moment
	var e=rebound(v)
	var q:float=ratio/other.moment
	var j=impulse_pair(v,skid,kn+ratio+b*b*q,kt+ratio+u*u*q,cross+b*u*q,e,.238)
	var received=j*ratio
	if interval>.0 and other.stopped() and (other.stationary or other.interrupted or other.braking):
		# Bei ruhenden Rädern zunächst den Stützimpuls für einen festen
		# Anschlag bestimmen. Auch sein Moment muss auf die Straße.
		var held=impulse_pair(v,skid,kn,kt,cross,e,.238)
		var torque=b*held.x+u*held.y
		var required=ratio*sqrt(held.length_squared()+torque*torque/other.moment)
		var limit=(8.86 if other.stationary else 6.01)*interval
		if rain:limit*=ROAD.traction(ROAD.pool(other.pos),.0)
		var remaining=maxf(.0,limit-support.get(other,.0))
		var weight=minf(1.,remaining/maxf(.0000001,required))
		# Bei einem harten Stoß ist die Berührung kürzer als der Takt.
		# Solche Wagen rutschen vom nächsten Schritt an auf ihren Reifen.
		weight*=1.-smoothstep(limit,4.*limit,required)
		if weight>.0:
			support[other]=limit-remaining+weight*required
			j=j.lerp(held,weight)
			received*=1.-weight
	return Vector4(j.x,j.y,received.x,received.y)

# Ein fester Kontakt übt seine Kraft dort aus, wo Stoßfänger oder
# Karosserie die Fläche berühren. Am schrägen Rand dreht der Wagen ein,
# statt die vollständige seitliche Geschwindigkeit zu verlieren.
func solid_impulse(car,n:Vector2,arm:Vector2,curb:=false):
	var a=arm.cross(n)
	var speed=-car.drift.dot(n)-a*car.spin
	if speed<=0.:return
	var restitution=rebound(speed,curb)
	var tangent=n.orthogonal()
	var lever=arm.cross(tangent)
	var skid=car.drift.dot(tangent)+lever*car.spin
	var pair=impulse_pair(speed,skid,1.+a*a/car.moment,1.+lever*lever/car.moment,a*lever/car.moment,restitution,.136 if curb else .238)
	var impulse=pair.x
	var change=n*impulse+tangent*pair.y
	var turn=arm.cross(change)/car.moment
	car.jolt(change,turn)
	car.drift+=change
	car.spin+=turn
	if speed>.48:car.bump(n,impulse)
	if not curb and (speed>2.65 or absf(skid)>1.3):car.dent(arm,n,speed,skid)

func solid(car,p:Vector2,axis:Vector2,side:Vector2,rect:Rect2,circle:=.0)->Vector2:
	var d=p-rect.get_center()
	if absf(d.x)>2.6+.5*rect.size.x or absf(d.y)>2.6+.5*rect.size.y:return p
	var frame=manifold(d,side,axis,car.width,car.extent,Vector2.RIGHT,Vector2.UP,rect.size.x*.5,rect.size.y*.5,car.radii,Vector2(circle,circle))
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
	var hubs=b.k.flotte.hubs[car.key]
	for i in hubs.size():
		var wheel:Vector3=hubs[i]
		var arm=side*wheel.x-axis*wheel.z
		var edge=road_edge(b,p+arm)
		if edge.z<5.89:continue
		var n=Vector2(edge.x,edge.y)
		var nose=absf(n.dot(axis))
		var depth=edge.z+.19*nose+.102*absf(n.dot(side))-6.192
		if depth<=0.:continue
		var closing=-car.drift.dot(n)-car.spin*arm.cross(n)
		car.tyres.pinch(i,closing)
		if nose>.99998:car.tyres.pinch(i^2,closing)
		elif nose<.00012:car.tyres.pinch(i^1,closing)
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
				p=solid(car,p,axis,side,b.obstacles[i],b.k.circles.get(b.obstacles[i],.0))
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
	var ratio:float=car.mass/other.mass
	var an=a.cross(normal)
	var bn=b.cross(normal)
	var at=a.cross(tangent)
	var bt=b.cross(tangent)
	var skid=rel.dot(tangent)
	var pair=couple(speed,skid,an,at,car.moment,bn,bt,other,ratio)
	var change=normal*pair.x+tangent*pair.y
	var turn=a.cross(change)/car.moment
	car.jolt(change,turn)
	car.drift+=change
	car.spin+=turn
	var pushed=-normal*pair.z-tangent*pair.w
	if not pushed.is_zero_approx():shove(other,pushed,b.cross(pushed)/other.moment)
	if speed>.48:
		car.bump(normal,pair.x)
		other.bump(-normal,pair.z)
	if speed>2.65 or absf(skid)>1.3:
		other.dent(b,-normal,speed,skid)
		car.dent(a,normal,speed,skid)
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

# Beim Rutschen bremsen alle Aufstandspunkte längs ihrer tatsächlichen
# Bewegung. Der Lastanteil jeder Achse bezieht sich auf den Modellursprung.
# Nie mehr Reibimpuls verwenden, als den Aufstandspunkt zum Stillstand bringt.
static func ground_drag(car,hubs:Array,dt:float,wet:bool):
	var limit=(8.86 if car.stationary else 6.01)*dt
	if absf(car.spin)<.00001 and not wet:
		car.spin=.0
		car.drift=car.drift.move_toward(Vector2.ZERO,limit)
		return
	var side=Vector2(-car.axis.y,car.axis.x)
	var fraction=hubs[1].z/(hubs[1].z-hubs[0].z)
	var change=Vector2.ZERO
	var torque=.0
	for i in 4:
		var arm:Vector2=side*hubs[i].x-car.axis*hubs[i].z
		var share:float=.5*(fraction if i%2==0 else 1.-fraction)
		var velocity=car.drift-arm.orthogonal()*car.spin
		var capacity=1./(1.+arm.length_squared()/car.moment)
		var resistance=limit
		if wet:resistance*=ROAD.traction(ROAD.pool(car.pos+arm),velocity.length())
		var j:Vector2=-velocity*share*minf(capacity,resistance/maxf(.000001,velocity.length()))
		change+=j
		torque+=arm.cross(j)
	car.drift+=change
	car.spin+=torque/car.moment
	if car.drift.length_squared()+car.spin*car.spin*car.moment<.000016:
		car.drift=Vector2.ZERO
		car.spin=.0

func step(b,dt:float):
	interval=dt
	rain=b.k.wetter and b.k.wetter.regen
	if not support.is_empty():support.clear()
	if loose.is_empty():return
	if not b.driving and b.traffic.active:
		var parked=b.traffic.active
		parked.pos=b.car_pos
		parked.yaw=b.car_angle
		parked.axis=b.forward(b.car_angle)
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
		ground_drag(car,b.k.flotte.hubs[car.key],dt,b.k.wetter and b.k.wetter.regen)
		if car.drift.is_zero_approx() and car.spin==0.:
			loose.remove_at(j)
			rebuild_grid=true
	if rebuild_grid:
		rebuild_grid=false
		b.traffic.rebuild()
		b.traffic.refresh(b.where(),true)
