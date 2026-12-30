extends RefCounted
# Fahrdynamik auf dem ebenen Straßennetz. Vorwärts und rechts sind fahrzeuglokal.
# Lenkhilfe, Übersetzung, Luftwiderstand und Auslegung der Federung nach
# Godot Easy Vehicle Physics (MIT, siehe Lizenzen.txt), an XZ und SI angepasst.
const CONTACT=preload("res://code/Kontakt.gd")
const RATIOS=[3.68,2.13,1.42,1.03,.82,.68]
# Aus den Silhouetten der Blender-Modelle auf Höhe der Stoßfänger.
# Je Karosserie der vordere und der hintere Radius in Metern.
const RADII={"dienst":Vector2(.395,.277),"0":Vector2(.387,.269),"1":Vector2(.376,.228),
	"2":Vector2(.469,.269),"3":Vector2(.342,.218),"4":Vector2(.321,.087)}
var radii:=Vector2(.395,.277)
const MODES={
	"dienst":[1315.,.900,2.069,265.,.632,.56,2.09,.312,.33],
	"0":[1175.,.900,2.063,208.,.639,.58,2.04,.297,.31],
	"1":[1540.,.880,2.181,308.,.596,.56,2.23,.292,.36],
	"2":[1455.,.876,2.206,285.,.605,.54,2.15,.269,.34],
	"3":[1745.,.887,2.164,324.,.577,.555,2.62,.341,.41],
	"4":[2150.,.973,2.291,332.,.546,.587,3.47,.378,.42]}
var mass:=1315.
var half_width:=.886
var half_length:=2.04
var torque:=265.
var max_lock:=.632
var front_load:=.56
var area:=2.09
var drag:=.312
var body_h:=.33
var wheelbase:=2.60
var radius:=.316
var rear_dist:=1.38
var track:=1.54
var inertia:=1.82
var angular:=0.
var lateral:=0.
var lock:=0.
var hold_lock:=false
var pedal:=0.
var foot_brake:=0.
var gear:=1
var rpm:=810.
var shift_time:=0.
var reverse_wait:=0.
var rolling:=0.
var lateral_g:=0.
var longitudinal_g:=0.
var slide:=0.
var kick:=0.
var nudge:=Vector2.ZERO
var roll:=0.
var pitch:=0.
var heave:=0.
var roll_speed:=0.
var pitch_speed:=0.
var heave_speed:=0.
var spring:=105.
var damping:=13.6
var effective_grip:=1.
var surface_load:=0.
var front_braking:=0.
var saturation:=0.
var contact_wait:=0.
var skid_after_hit:=false
var origin_tile:=Vector2i(-200,-200)
var nearby=[]
var forward:=Vector2.UP
var right:=Vector2.RIGHT
var motion:=Vector2.ZERO
var world_edges:=Vector4(-226.,-204.,226.,254.)
var grooves:=0.
var scuff:=0.
var impact_speed:=0.
var knock:=0
var tick_strength:=0.
var tick_time:=0.
# Reihenfolge aus dem Blender-Rig: vorn links, hinten links, vorn rechts, hinten rechts.
var lift:=PackedFloat32Array([0.,0.,0.,0.])
var spin:=PackedFloat32Array([0.,0.,0.,0.])
var axle_pos:=PackedVector2Array([Vector2.ZERO,Vector2.ZERO,Vector2.ZERO,Vector2.ZERO])
var axle_height:=PackedFloat32Array([0.,0.,0.,0.])
var odometry:=0.
var response:=0.
var brake_latch:=0.
var pedal_hold:=0.
var protect:=false

func setup(key:String,hubs:Array):
	var m=MODES[key]
	radii=RADII[key]
	mass=m[0]
	half_width=m[1]
	half_length=m[2]
	torque=m[3]
	max_lock=m[4]
	front_load=m[5]
	area=m[6]
	drag=m[7]
	body_h=m[8]
	wheelbase=hubs[1].z-hubs[0].z
	radius=hubs[0].y-.006
	rear_dist=hubs[1].z
	track=hubs[2].x-hubs[0].x
	for i in 4:
		axle_pos[i]=Vector2(hubs[i].x,-hubs[i].z)
		axle_height[i]=hubs[i].y
	inertia=.31*(half_width*half_width+half_length*half_length)
	# Federrate und kritische Dämpfung eines Viertelfahrzeugs in N/m und Ns/m.
	var weight=mass*.25
	var k=weight*9.81/(.165*clampf(body_h+.198,.47,.66))
	spring=k/weight
	damping=2.*.688*sqrt(k*weight)/weight
	reset()

func reset():
	angular=0.
	lateral=0.
	lock=0.
	hold_lock=false
	pedal=0.
	foot_brake=0.
	gear=1
	rpm=810.
	shift_time=0.
	reverse_wait=0.
	rolling=0.
	lateral_g=0.
	surface_load=0.
	front_braking=0.
	saturation=0.
	longitudinal_g=0.
	slide=0.
	kick=0.
	nudge=Vector2.ZERO
	roll=0.
	pitch=0.
	heave=0.
	roll_speed=0.
	pitch_speed=0.
	heave_speed=0.
	contact_wait=0.
	skid_after_hit=false
	grooves=0.
	scuff=0.
	impact_speed=0.
	tick_strength=0.
	tick_time=0.
	lift.fill(0.)
	spin.fill(0.)
	response=0.
	brake_latch=0.
	pedal_hold=0.
	protect=false
	odometry=0.
	origin_tile=Vector2i(-200,-200)

func ratio(g:int)->float:
	if g>0:return RATIOS[g-1]*3.89
	if g<0:return -3.32*3.89
	return 0.

func wheel_yaw(i:int,angle:=INF)->float:
	if not is_finite(angle):angle=lock
	if i%2==1 or absf(angle)<.0005:return 0.
	# Unterschiedliche Winkel der beiden Vorderräder in der Kurve (Ackermann).
	return -atan(wheelbase/(wheelbase/tan(angle)+(-.5 if i>=2 else .5)*track))

# Was gerade als Bremspedal dient, hängt von der Fahrtrichtung ab.
# Bei Überlappung bleibt die Bremse dosierbar. Der Richtungswechsel
# beginnt erst mit der einzelnen Gegeneingabe bei stehendem Auto.
func pedals(v:float,positive:float,negative:float)->float:
	if positive>.0 and negative>.0:
		var backward:=v<0. if absf(v)>.021 else gear<0
		pedal_hold=positive if backward else negative
		return .0
	pedal_hold=.0
	return positive-negative

func engine(b,wish:Vector2,dt:float)->float:
	var v=absf(b.speed)
	var input=clampf(wish.y,-1.,1.)
	var changing=input*b.speed<-.001 or (input*gear<0 and v<.21)
	if input==0. or b.handbrake:reverse_wait=0.
	if changing:
		if v<.001:
			b.speed=0.
			reverse_wait+=dt
			if reverse_wait>=.267 and not b.handbrake and not protect:
				gear=-1 if input<0. else 1
				shift_time=.116
				reverse_wait=0.
		else:reverse_wait=0.
	elif v<.12 and input==0. and gear>1:gear=1
	b.throttle=0. if b.handbrake or changing or protect else input
	pedal=move_toward(pedal,absf(b.throttle),dt*(4.73 if absf(b.throttle)>pedal else 10.9))
	foot_brake=move_toward(foot_brake,absf(input) if changing else pedal_hold,dt*10.4)
	b.slowing=b.handbrake or pedal_hold>.02 or foot_brake>.07 or brake_latch>0. or protect
	shift_time=maxf(0.,shift_time-dt)
	brake_latch=maxf(0.,brake_latch-dt)
	var coupled=v*absf(ratio(gear))*9.5493/radius
	if gear>0 and shift_time<=.0:
		if coupled>2940.+930.*pedal and gear<RATIOS.size():
			gear+=1
			shift_time=.22
		elif gear>1 and coupled<1250.+370.*pedal:
			gear-=1
			shift_time=.145
	var target_rpm=maxf(807.+6.*sin(odometry),coupled)
	target_rpm=maxf(target_rpm,824.+pedal*(1416. if v<4.2 else 900.))
	rpm=lerpf(rpm,clampf(target_rpm,790.,5920.),1.-exp(-dt*12.7))
	var drag_force=.5*1.225*v*v*area*drag
	var resistance=drag_force/mass+.148+(.531+.039*v)*(1.-pedal)
	var engine_curve=clampf(1.-pow((rpm-2950.)/5360.,2.),.38,1.)
	var tractive=torque*absf(ratio(gear))*.873*engine_curve/(radius*mass)
	tractive*=1.-.72*sin(PI*clampf(shift_time/.22,0.,1.))
	# Zugkraft wird durch Vorderachslast und Haftung begrenzt.
	tractive=minf(tractive,effective_grip*(front_load*9.81-maxf(0.,longitudinal_g)*1.61))
	var limiter=(22.2 if b.free_mode else 9.56) if gear>0 else 5.38
	tractive*=1.-smoothstep(limiter-2.85,limiter,v)
	var initial:float=b.speed
	front_braking=0.
	if b.handbrake or changing or foot_brake>.02 or protect:
		# Betriebsbremse mit ABS. Rollwiderstand und Schleppmoment sind im
		# Reifenbudget enthalten, die Luftkraft greift an der Karosserie an.
		var turn=clampf(absf(lateral_g)/effective_grip,0.,.94)
		var allowance=sqrt(maxf(.226,1.-.889*turn*turn))
		var mu=effective_grip
		var pedal_brake=1. if protect else foot_brake
		var air=drag_force/mass
		var stop=maxf(resistance,9.81*mu*.945*allowance*pedal_brake+air)
		var transfer=(body_h+.147)/wheelbase*signf(initial)
		var load=clampf(front_load+transfer*stop/9.81,.26,.82)
		front_braking=clampf(load+.023,.32,.827)
		if b.handbrake:
			# Die Handbremse sperrt nur die Hinterachse. Ihre Radlast nimmt
			# beim Vorwärtsbremsen ab. Die gesuchte Verzögerung steht auf
			# beiden Seiten der Lastgleichung und wird direkt aufgelöst.
			var slide_mu=mu*lerpf(.807,.883,mu)
			var rear_side=lateral-angular*wheelbase*front_load
			var fraction=maxf(1.,v)/Vector2(maxf(1.,v),rear_side).length()
			slide_mu*=fraction
			var front_pull=(stop-resistance)*front_braking
			var combined=(resistance+front_pull+slide_mu*9.81*(1.-front_load))/(1.+slide_mu*transfer)
			stop=maxf(resistance,minf(combined,9.81*mu*.948+air))
			front_braking=clampf(front_pull/maxf(.001,stop-resistance),0.,1.)
		b.speed=move_toward(b.speed,0.,dt*stop)
		pedal=0.
	else:
		if v<limiter:b.speed+=signf(gear)*dt*tractive*pedal
		b.speed=move_toward(b.speed,0.,dt*resistance)
	surface_load=(absf(b.speed)-absf(initial))/dt+minf(resistance,absf(initial)/dt)
	longitudinal_g=lerpf(longitudinal_g,(b.speed-initial)/(dt*9.81),1.-exp(-dt*11.))
	return (b.speed+initial)*.5

func steering(b,input:float,dt:float):
	var v=absf(b.speed)
	# Mit dem Lenkrad in Parkstellung einsteigen. Die Zentrierung greift
	# erst beim Anrollen oder bei einer tatsächlichen Lenkbewegung.
	if hold_lock:
		if v<.081 and absf(input)<.017:return
		hold_lock=false
	var counter=signf(input)!=signf(b.steer) or absf(input)<absf(b.steer)
	var rate=(5.28 if counter else 3.38)/maxf(1.,.823+v*.0464)
	b.steer=move_toward(b.steer,input,dt*rate*.01*b.steer_speed)
	var adjusted=pow(absf(b.steer),1.236)*signf(b.steer)
	var moving=clampf(atan(wheelbase*10.19/(v*v+.52)),.088,max_lock)
	var max_angle=lerpf(max_lock,moving,smoothstep(3.,10.,v))
	var correction=(1.-absf(adjusted))*clampf(atan2(lateral,maxf(v,1.)),-.26,.26)*.45
	if b.speed<0.:correction=0.
	lock=lerpf(lock,max_angle*adjusted+correction,1.-exp(-dt*21.))

# Nach einem Seitenaufprall gleiten die Reifen auch bei null Tachoanzeige.
# Pro Achse wird nur der Impuls aufgebracht, den die verbleibende Haftung
# zulässt. Ein Impuls kann die Quergeschwindigkeit am Rad nie umkehren.
func slide_after_hit(b,dt:float,tofront:float,torear:float,front:float,rear:float):
	var c=cos(lock)
	var s=sin(lock)
	var front_arm=tofront*c
	var slip_f=(lateral+angular*tofront)*c-b.speed*s
	var jf=clampf(-slip_f/(1.+front_arm*front_arm/inertia),-front*dt,front*dt)
	angular+=jf*front_arm/inertia
	b.speed-=jf*s
	lateral+=jf*c
	var slip_r=lateral-angular*torear
	var jr=clampf(-slip_r/(1.+torear*torear/inertia),-rear*dt,rear*dt)
	angular-=jr*torear/inertia
	lateral+=jr
	# Beim Drehen der Karosserie bleiben Betrag und Weltrichtung des Impulses erhalten.
	var local=Vector2(b.speed,lateral).rotated(-angular*dt)
	b.speed=local.x
	lateral=local.y
	var slip=maxf(absf(slip_f),absf(slip_r))
	var blend=1.-exp(-dt*12.)
	lateral_g=lerpf(lateral_g,clampf((jf*c+jr)/(dt*9.81),-1.,1.),blend)
	slide=lerpf(slide,clampf(slip*.13,.0,.54),blend)
	saturation=lerpf(saturation,clampf(slip*.19,.0,1.),blend)
	if slip<.163 or (contact_wait<=0. and absf(b.speed)>5.75 and absf(lateral)<1.39):
		skid_after_hit=false

func tires(b,v:float,dt:float):
	# Niedriges Tempo: geometrisches Einspurmodell. Ab Schrittgeschwindigkeit
	# werden die Schräglaufwinkel beider Achsen und ihre Radlasten berücksichtigt.
	var speed=absf(v)
	var tofront=wheelbase*(1.-front_load)
	var torear=wheelbase*front_load
	var desired=v*tan(lock)/wheelbase
	var stable=smoothstep(1.82,5.75,speed) if v>0. else 0.
	var grip=9.81*effective_grip
	var w=clampf(front_load-longitudinal_g*(body_h+.147)/wheelbase,.3,.78)
	var a_front=lock-atan2(lateral+angular*tofront,maxf(2.4,speed))
	var a_rear=-atan2(lateral-angular*torear,maxf(2.4,speed))
	var front=grip*w*tanh(10.43*a_front)
	var rear=grip*(1.-w)*tanh(12.13*a_rear)
	if b.handbrake:
		# Gleitender Hinterreifen. Seine Kraft wirkt gegen die Bewegung der
		# Aufstandsfläche, statt der Spur des Felgenbetts zu folgen.
		var rear_side=lateral-angular*torear
		var sliding=-grip*(1.-w)*.858*rear_side/Vector2(maxf(1.,speed),rear_side).length()
		rear=lerpf(rear,sliding,smoothstep(2.4,6.1,speed))
	# Kamm-Kreis je Achse. Beim Beschleunigen zieht die Vorderachse,
	# beim Verzögern verschiebt sich der Bremsanteil mit der Radlast.
	var demand=surface_load
	var distribution=1. if demand>0. else front_braking
	var limit_f=grip*w
	var limit_r=grip*(1.-w)
	var fx=clampf(demand*distribution,-.948*limit_f,.964*limit_f)
	var rx=clampf(demand*(1.-distribution),-.932*limit_r,.957*limit_r)
	var available_f=sqrt(maxf(0.,limit_f*limit_f-fx*fx))
	var available_r=sqrt(maxf(0.,limit_r*limit_r-rx*rx))
	if skid_after_hit:
		slide_after_hit(b,dt,tofront,torear,available_f,available_r)
		return
	var excess_force=maxf(0.,absf(front)-available_f)+maxf(0.,absf(rear)-available_r)
	saturation=lerpf(saturation,excess_force/grip,1.-exp(-dt*17.))
	front=clampf(front,-available_f,available_f)
	rear=clampf(rear,-available_r,available_r)
	var acc=front*cos(lock)+rear
	var yaw_acc=(front*cos(lock)*tofront-rear*torear)/inertia
	var slip=clampf(absf(a_front)+absf(a_rear)-.099+.39*saturation,0.,.53)
	slide=lerpf(slide,stable*slip,1.-exp(-dt*8.))
	# Beim Rangieren verläuft die Geschwindigkeit entlang des Rollbogens.
	# Die Projektion im Trägheitsmaß nimmt die Drehenergie aus der Bewegung.
	var curve=tan(lock)/wheelbase
	var cross=curve*rear_dist
	var roll_v=(b.speed+lateral*cross+angular*curve*inertia)/(1.+cross*cross+curve*curve*inertia)
	if b.speed*roll_v<=0.:roll_v=0.
	var relax=1.-exp(-dt*29.)
	var guided=Vector2(b.speed,lateral).lerp(Vector2(roll_v,roll_v*cross),relax)
	var guided_yaw=lerpf(angular,roll_v*curve,relax)
	# Die Kraft am gelenkten Vorderrad wirkt quer zum Rad, also auch in
	# Fahrzeuglängsrichtung. Die Achsen drehen sich im selben Zeitschritt mit.
	var new_yaw=angular+yaw_acc*dt
	var rolling_speed=Vector2(b.speed-front*sin(lock)*dt,lateral+acc*dt)
	rolling_speed=rolling_speed.rotated(-dt*.5*(angular+new_yaw))
	var blend=guided.lerp(rolling_speed,stable)
	b.speed=blend.x
	lateral=blend.y
	angular=lerpf(guided_yaw,new_yaw,stable)
	# Leichte Stabilitätskontrolle bei Lastwechseln.
	var excess=maxf(0.,absf(angular)-maxf(.39,absf(desired)+.055))
	angular=move_toward(angular,desired,dt*excess*(3.46 if b.handbrake else 8.76))
	angular=clampf(angular,-1.7,1.7)
	lateral=clampf(lateral,-3.82,3.82)
	if speed<.044 and contact_wait<=0.:
		lateral=move_toward(lateral,0.,dt*5.2)
		angular=move_toward(angular,0.,dt*4.4)
	lateral_g=lerpf(lateral_g,clampf(lerpf(desired*v,acc,stable)/9.81,-1.,1.),1.-exp(-dt*9.))

func bounce(b,n:Vector2,depth:float,hit:Vector2,other=null,curb:=false):
	if depth<=0.:return
	b.car_pos+=n*(minf(depth,.22)+.0001)
	var arm:float=hit.cross(n)
	var relative=motion
	var approach=motion.dot(n)+arm*angular
	var point=hit-n*CONTACT.reach(right,forward,half_width,half_length,radii,-n)
	var arm_b:=0.
	var tangent=n.orthogonal()
	var lever_b:=0.
	if other!=null:
		arm_b=(b.car_pos+point-other.pos).cross(n)
		var local_other=b.car_pos+point-other.pos
		lever_b=local_other.cross(tangent)
		relative-=other.velocity()-local_other.orthogonal()*other.rotation_rate()
		approach=relative.dot(n)+arm*angular
	if approach>=0.:return
	var intensity=-approach
	var elasticity=.095 if intensity>1.3 and not curb else .008
	var denom=1.+arm*arm/inertia
	var transfer:=0.
	if other!=null and (intensity>1.38 or not other.drift.is_zero_approx()):
		transfer=mass/other.mass
		denom+=transfer*(1.+arm_b*arm_b/other.moment)
	var impulse=-approach*(1.+elasticity)/denom
	# Nur die Normalkomponente umkehren. Die Tangente verliert etwas Tempo.
	if not curb and intensity>.035 and absf(motion.dot(tangent))>1.3:
		scuff=maxf(scuff,clampf(absf(motion.dot(tangent))*.061+.12*intensity,.0,1.))
	var lever=point.cross(tangent)
	var inv=1.+lever*lever/inertia
	var slip=relative.dot(tangent)+lever*angular+impulse*arm*lever/inertia
	if transfer>0.:
		inv+=transfer*(1.+lever_b*lever_b/other.moment)
		slip+=impulse*transfer*arm_b*lever_b/other.moment
	var friction=clampf(-slip/inv,-impulse*.238,impulse*.238)
	var change=n*impulse+tangent*friction
	motion+=change
	if transfer>0.:
		var pushed=-change*transfer
		var spin=(b.car_pos+point-other.pos).cross(pushed)/other.moment
		b.traffic.contact.shove(other,pushed,spin)
	angular=clampf(angular+point.cross(change)/inertia,-1.06,1.06)
	if not curb and intensity>.55 and absf(motion.dot(right)-angular*rear_dist)>1.08:
		skid_after_hit=true
	if intensity>.48:
		contact_wait=.216
		var strength=clampf(intensity/10.,0.,1.)
		var local_n=Vector2(right.dot(n),forward.dot(n))
		nudge+=local_n*strength*.066
		kick=maxf(kick,strength)
		roll_speed+=local_n.x*strength*.46
		pitch_speed+=local_n.y*strength*.645
		heave_speed+=strength*(.181 if curb else .293)
	if intensity>1.72 and b.collision_timer<=0.:
		impact_speed=intensity
		b.collided=true
		b.collision_timer=.78
		b.auto_stop=.84
		b.stop_cause="Bordsteinkontakt" if curb else ("Fahrzeugkontakt" if other!=null else "Hindernis")
		brake_latch=.35
		if not curb and intensity>2.65 and b.traffic and b.traffic.active:
			b.traffic.active.finish.impact(Vector2(point.dot(right),-point.dot(forward)),Vector2(n.dot(right),-n.dot(forward)),intensity)
			if other!=null:other.dent(b.car_pos+point-other.pos,-n,intensity)
		if other!=null:other.bump(n,impulse)
	elif intensity>.28 and curb:
		grooves=maxf(grooves,.74)
	if intensity>2.9:
		pedal=0.
		foot_brake=.37

func box(b,center:Vector2,side:Vector2,dir:Vector2,width:float,length:float,other=null,circle:=0.):
	var delta:Vector2=b.car_pos-center
	if absf(delta.x)>2.7+absf(side.x)*width+absf(dir.x)*length or absf(delta.y)>2.7+absf(side.y)*width+absf(dir.y)*length:return
	var edge:Vector2=other.radii if other!=null else Vector2(circle,circle)
	var frame=CONTACT.manifold(delta,right,forward,half_width,half_length,side,dir,width,length,radii,edge)
	if frame.z<=0.:return
	var n=Vector2(frame.x,frame.y)
	bounce(b,n,frame.z,n.orthogonal()*frame.w,other)

func ground_height(b,p:Vector2,side:Vector2,dir:Vector2)->float:
	var edge=CONTACT.road_edge(b,p)
	if edge.z<5.24:return .0
	var normal=Vector2(edge.x,edge.y)
	return .038*smoothstep(5.566,5.977,edge.z+.19*absf(normal.dot(dir))+.102*absf(normal.dot(side)))

func tread(b,arm:Vector2,i:int):
	var p:Vector2=b.car_pos+arm
	var edge=CONTACT.road_edge(b,p)
	var nearest=edge.z
	var normal=Vector2(edge.x,edge.y)
	if nearest<5.24:
		lift[i]=0.
		return
	var nose=absf(normal.dot(forward))
	var outer=nearest+.19*nose+.102*absf(normal.dot(right))
	var height=.038*smoothstep(5.566,5.977,outer)
	var rise=height-lift[i]
	lift[i]=height
	if rise>.00001:
		var arm_n=arm.cross(normal)
		var incoming=-(motion.dot(normal)+angular*arm_n)
		if incoming>0.:
			var fraction=.5*(front_load if i%2==0 else 1.-front_load)
			# Ein Teil der Bewegungsenergie hebt die Last am Rad an.
			var lost=incoming-sqrt(maxf(0.,incoming*incoming-19.62*rise*fraction))
			var reaction=lost/(1.+arm_n*arm_n/inertia)
			motion+=normal*reaction
			angular+=arm_n*reaction/inertia
			grooves=maxf(grooves,minf(.95,incoming*.103))
			heave_speed+=minf(rise*1.28,.036)
			if tick_time<=0. and incoming>1.04:
				tick_time=.143
				tick_strength=clampf(incoming*.115,.13,1.)
				knock+=1
	if outer>6.192:
		# Bei frontaler, symmetrischer Anfahrt teilen sich zwei Reifen die Last.
		if nose>.994 or nose<.006:arm=normal*arm.dot(normal)
		bounce(b,normal,outer-6.192,arm,null,true)

func axle_contact(b):
	for i in 4:
		var p=axle_pos[i]
		tread(b,right*p.x+forward*p.y,i)
	# Die äußeren Spielgrenzen und Brüstungen sind feste Begrenzungen.
	var ext_x=absf(forward.x)*half_length+absf(right.x)*half_width
	var ext_z=absf(forward.y)*half_length+absf(right.y)*half_width
	var at:Vector2=b.car_pos
	if at.x-ext_x<world_edges.x:bounce(b,Vector2.RIGHT,world_edges.x-at.x+ext_x,Vector2.ZERO)
	if at.x+ext_x>world_edges.z:bounce(b,Vector2.LEFT,at.x+ext_x-world_edges.z,Vector2.ZERO)
	if at.y-ext_z<world_edges.y:bounce(b,Vector2.DOWN,world_edges.y-at.y+ext_z,Vector2.ZERO)
	if at.y+ext_z>world_edges.w:bounce(b,Vector2.UP,at.y+ext_z-world_edges.w,Vector2.ZERO)

func contacts(b):
	var tile=Vector2i((b.car_pos/b.CELL).floor())
	if origin_tile!=tile:
		origin_tile=tile
		nearby.clear()
		for y in range(tile.y-1,tile.y+2):
			for x in range(tile.x-1,tile.x+2):
				for index in b.grid.get(Vector2i(x,y),[]):
					if not index in nearby:nearby.append(index)
	axle_contact(b)
	for i in nearby:
		var rect:Rect2=b.obstacles[i]
		var d:Vector2=b.car_pos-rect.get_center()
		if absf(d.x)>2.64+.5*rect.size.x or absf(d.y)>2.64+.5*rect.size.y:continue
		box(b,rect.get_center(),Vector2.RIGHT,Vector2.UP,.5*rect.size.x,.5*rect.size.y)
	for rect in b.dynamic_boxes:
		box(b,rect.get_center(),Vector2.RIGHT,Vector2.UP,.5*rect.size.x,.5*rect.size.y)
	if b.guest_pos.distance_squared_to(b.car_pos)<8.6:box(b,b.guest_pos,Vector2.RIGHT,Vector2.UP,.29,.29,null,.29)
	for p in b.walkers:
		if p.distance_squared_to(b.car_pos)<8.6:box(b,p,Vector2.RIGHT,Vector2.UP,.235,.235,null,.235)
	for other in b.street_cars:
		if other.pos.distance_squared_to(b.car_pos)>29.:continue
		box(b,other.pos,Vector2(-other.axis.y,other.axis.x),other.axis,other.width,other.extent,other)

func suspension(dt:float,v:float):
	var curb=grooves*.011+(lift[0]+lift[1]+lift[2]+lift[3])*.25
	var lean=(lift[2]+lift[3]-lift[0]-lift[1])/(track*2.)
	var tilt=(lift[0]+lift[2]-lift[1]-lift[3])/(wheelbase*2.)
	var surface=sin(odometry*2.83)+sin(odometry*3.13)*.44+sin(odometry*6.28)*.24
	var target=surface*minf(1.,v*.16)*.0032+curb
	heave_speed+=dt*(spring*(target-heave)-damping*heave_speed)
	heave=clampf(heave+heave_speed*dt,-.055,.074)
	var roll_target=clampf(lean+lateral_g*(.021+.121*body_h),-.087,.087)
	roll_speed+=dt*(spring*1.18*(roll_target-roll)-damping*roll_speed)
	roll=clampf(roll+dt*roll_speed,-.104,.104)
	pitch_speed+=dt*(spring*(tilt+longitudinal_g*(.019+.077*body_h)-pitch)-damping*pitch_speed)
	pitch=clampf(pitch+dt*pitch_speed,-.113,.113)
	grooves*=exp(-dt*13.)
	kick*=exp(-dt*6.73)
	nudge*=exp(-dt*11.41)

# Das eigene Fahrzeug kann stehen, während sich das andere noch bewegt.
func incoming(b)->bool:
	for other in b.street_cars:
		if other.pos.distance_squared_to(b.car_pos)>27.:continue
		if other.spin!=0. or other.speed!=0. or not other.drift.is_zero_approx():return true
	return false

func substep(b,wish:Vector2,dt:float):
	if b.traffic:b.traffic.contact.step(b,dt)
	scuff*=exp(-dt*7.4)
	tick_time=maxf(0.,tick_time-dt)
	contact_wait=maxf(0.,contact_wait-dt)
	var previous_lock=lock
	steering(b,wish.x,dt)
	var v=engine(b,wish,dt)
	var before:float=b.speed
	tires(b,v,dt)
	v+=.5*(b.speed-before)
	var turn=angular*dt
	var mid:float=b.car_angle-.5*turn
	forward=b.forward(mid)
	right=b.right(mid)
	motion=forward*b.speed+right*lateral
	var start:Vector2=b.car_pos
	if absf(v)>.001 or absf(lateral)>.001 or contact_wait>.001 or absf(angular)>.001 or incoming(b):
		b.car_angle=wrapf(b.car_angle-angular*dt,-PI,PI)
		b.car_pos+=(forward*v+right*lateral)*dt
		forward=b.forward(b.car_angle)
		right=b.right(b.car_angle)
		# Lokale Komponenten im gedrehten Bezugssystem.
		motion=forward*b.speed+right*lateral
		contacts(b)
		b.speed=motion.dot(forward)
		lateral=motion.dot(right)
		# Ein Anstoß verändert die Geschwindigkeit erst am Ende des Schritts.
		# Die Räder rollen entlang der tatsächlich zurückgelegten Sehne.
		var path:Vector2=b.car_pos-start
		var covered:float=b.forward(mid).dot(path)
		var sideways:float=b.right(mid).dot(path)
		var chord=2.*sin(turn*.5)
		odometry+=absf(covered)
		b.odometer+=absf(covered)
		b.turn_wheel=wrapf(b.turn_wheel-covered/radius,-PI,PI)
		# Das kurveninnere Rad rollt auf dem kürzeren Bogen.
		for i in 4:
			var p=axle_pos[i]
			var steer=-.5*(wheel_yaw(i,previous_lock)+wheel_yaw(i))
			var along=covered-chord*p.x
			var across=sideways+chord*p.y
			var delta=along*cos(steer)+across*sin(steer)
			if not b.handbrake or i%2==0:spin[i]=wrapf(spin[i]-delta/radius,-PI,PI)
	suspension(dt,absf(v))

func pedestrian_brake(b,wish:Vector2)->bool:
	if b.walkers.is_empty():return false
	var travel=b.forward(b.car_angle)*signf(b.speed if absf(b.speed)>.12 else wish.y)
	if travel.is_zero_approx():return false
	var v=absf(b.speed)
	var stop=half_length+.86+v*.193+v*v/(2.*8.2*effective_grip)
	for p in b.walkers:
		var r=p-b.car_pos
		var z=r.dot(travel)
		if z<half_length-.26 or z>stop:continue
		var side=r.cross(travel)
		var arc=clampf(angular*signf(b.speed)*.5*pow(z-half_length,2.)/maxf(2.4,v),-2.1,2.1)
		if absf(side+arc)<half_width+.47:return true
	return false

func drive(b,wish:Vector2,dt:float):
	effective_grip=.756 if b.k.wetter and b.k.wetter.regen else 1.
	protect=pedestrian_brake(b,wish)
	if protect:
		b.auto_stop=.38
		b.stop_cause="Notbremsung · Person"
	if b.traffic and not b.traffic.contact.loose.is_empty():b.traffic.contact.begin_tick()
	var n=clampi(ceili(dt*119.99),1,12)
	for i in n:substep(b,wish,dt/n)
	b.pos=b.car_pos
