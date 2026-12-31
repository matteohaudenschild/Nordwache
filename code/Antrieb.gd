extends RefCounted

# Vorderachsantrieb nach der Drehmomentbilanz von Godot Easy Vehicle Physics.
# Die beiden Reifen bekommen erst das gleiche Moment. Das Sperrmoment
# überträgt einen Teil zur langsamer drehenden Seite. Das verbleibende
# Durchdrehen begrenzt die Antriebsschlupfregelung (ASR).
const ROAD=preload("res://code/Fahrgrund.gd")
const BRAKE=preload("res://code/Bremse.gd")
# Eigene Abstimmungen für die Spielmodelle, keine Herstellerdaten.
# Rotierende Masse am Motor in kg m², Radeigenmoment in kg m²,
# Anfahrdrehzahl, Schaltdrehzahl, Ansprechzeit der Kraftübertragung.
const SETUP={
	"dienst":[.184,1.05,1920.,4090.,.068],
	"0":[.151,.942,2090.,4440.,.061],
	"1":[.248,1.187,1720.,3710.,.083],
	"2":[.201,1.143,1920.,4180.,.068],
	"3":[.289,1.426,1710.,3890.,.097],
	"4":[.377,1.563,1530.,3380.,.124]}
# Normiertes Motormoment an den Stützstellen der Kennlinie.
const RPM=[750.,1200.,1700.,2150.,2800.,3400.,4100.,4800.,5700.,6250.]
const MAP={
	"dienst":[.463,.671,.857,.977,1.,.959,.86,.744,.586,.39],
	"0":[.399,.557,.755,.891,.969,1.,.953,.889,.756,.537],
	"1":[.484,.693,.968,1.,.943,.828,.701,.588,.406,.236],
	"2":[.415,.627,.817,.94,1.,.994,.922,.83,.677,.456],
	"3":[.435,.638,.914,.992,1.,.946,.83,.653,.41,.26],
	"4":[.408,.711,.983,1.,.908,.774,.585,.406,.305,.185]}
var setup_data:Array=SETUP.dienst
var curve:Array=MAP.dienst
var prior:=1
var source:=.0
var duration:=.0
var reduction:=.0
var ratio:=.0
var push:=.0
var rotation:=.0
var rpm_input:=.0
var yaw:=.0
var lateral:=.0
var pull:=.0
var request:=.0
var bias:=.0
var limit:=Vector2.ZERO
var force:=Vector2.ZERO
var slip:=Vector2.ZERO
var speed_delta:=Vector2.ZERO
var travel:=Vector2.ZERO
var tcs:=Vector2.ZERO
var chatter:=.0
var cycle:=.0
var lamp:=false

func configure(key:String):
	setup_data=SETUP[key]
	curve=MAP[key]

func reset():
	prior=1
	source=.0
	duration=.0
	reduction=.0
	ratio=.0
	rpm_input=.0
	rotation=.0
	stop()

func stop():
	push=.0
	yaw=.0
	lateral=.0
	pull=.0
	request=.0
	bias=.0
	limit=Vector2.ZERO
	force=Vector2.ZERO
	speed_delta=Vector2.ZERO
	travel=Vector2.ZERO
	slip=Vector2.ZERO
	tcs=Vector2.ZERO
	chatter=.0
	cycle=.0
	lamp=false

func torque_curve(rpm:float)->float:
	for i in range(1,RPM.size()):
		if rpm<=RPM[i]:
			var u=clampf(inverse_lerp(RPM[i-1],RPM[i],rpm),.0,1.)
			return lerpf(curve[i-1],curve[i],u)
	return curve[-1]

func gearbox(m,v:float,dt:float):
	var old=m.gear
	var ideal=v*absf(m.ratio(m.gear))*9.5493/m.radius
	if m.gear>0 and m.shift_time<=.0:
		var up=lerpf(2410.,setup_data[3],m.pedal)
		if ideal>up and m.gear<m.RATIOS.size():
			m.gear+=1
			m.shift_time=.218+.39*setup_data[4]
		elif m.gear>1 and ideal<1210.+337.*m.pedal:
			m.gear-=1
			m.shift_time=.157+.25*setup_data[4]
	var target=absf(m.ratio(m.gear))
	if m.gear!=prior:
		source=absf(m.ratio(old)) if old!=m.gear else target
		duration=m.shift_time
		prior=m.gear
	var phase=clampf(1.-m.shift_time/duration,.0,1.) if duration>.0 else 1.
	var clutch=sin(PI*phase)
	reduction=.675*clutch*clutch
	ratio=lerpf(source,target,smoothstep(.138,.847,phase))
	# Kupplung bzw. Wandler schlupft beim Anfahren. Danach liefert
	# die tatsächliche, gemittelte Antriebsdrehzahl den Tachoimpuls.
	var drive_wheel=v+.5*(speed_delta.x+speed_delta.y)
	rpm_input=drive_wheel*ratio*9.5493/m.radius
	var floor_rpm=lerpf(807.+6.*sin(m.odometry),setup_data[2],m.pedal)
	var target_rpm=maxf(floor_rpm,rpm_input)
	m.rpm=lerpf(m.rpm,clampf(target_rpm,790.,5920.),1.-exp(-dt*13.4))
	var locked=smoothstep(710.,floor_rpm+239.,rpm_input)
	var inertia=setup_data[0]*ratio*ratio*lerpf(.53,1.,locked)
	rotation=(inertia+4.*setup_data[1])/(m.mass*m.radius*m.radius)

# Alle Kräfte sind durch die Fahrzeugmasse geteilt. Die Umfangsgeschwindigkeit
# relativ zur Fahrbahn folgt aus der Drehimpulsbilanz des Rades. Den steilen
# Haftast F(x) = C(2x - x²) implizit lösen, auch beim Anfahren aus dem Stand.
static func solve(previous:float,applied:float,cap:float,moment:float)->float:
	var sum=applied+moment*previous
	if sum<=.0:return .0
	if sum>=moment+cap:
		return 1.+(sum-moment-cap)/moment
	var k=moment+2.*cap
	return 2.*sum/(k+sqrt(maxf(.0,k*k-4.*cap*sum)))

func accelerate(m,v:float,limiter:float,dt:float)->float:
	var requested=torque_curve(m.rpm)*m.torque*ratio*.873/(m.radius*m.mass)
	var mapping=m.pedal*(.789+.211*m.pedal)
	var gate=1.-smoothstep(limiter-2.85,limiter,v)
	var desired=requested*mapping*(1.-reduction)*gate/(1.+rotation)
	if m.pedal<=.00001 and push<.0005 and speed_delta.length_squared()<.000001:
		if push>.0 or request>.0 or pull>.0:stop()
		return .0
	var lag=setup_data[4]*(1. if desired>push else .645)
	push=lerpf(push,desired,1.-exp(-dt/lag))
	request=push
	var h=m.body_h+.147
	var load=clampf(m.front_load-m.longitudinal_g*h/m.wheelbase,.3,.78)
	var transfer=clampf(m.lateral_g*h/m.track,-.254,.254)
	var depth=m.water
	var direction=signf(m.gear)
	var left=ROAD.traction(depth[0],v) if m.rain else 1.
	var right=ROAD.traction(depth[2],v) if m.rain else 1.
	if m.tyres.active:
		left*=m.tyres.grip.x
		right*=m.tyres.grip.z
	# In der Kurve steht nicht die gesamte Haftung zum Beschleunigen bereit.
	# Der Rest wird im Kamm-Kreis an die Seitenführung zurückgegeben.
	var lat=clampf(absf(m.lateral_g)/m.effective_grip,.0,1.)
	var available=9.81*load*sqrt(maxf(.2,1.-.81*lat*lat))
	limit=Vector2(left*(.5+transfer),right*(.5-transfer))*available
	var target=clampf((speed_delta.x-speed_delta.y)*.86+.15*(limit.y-limit.x),-push*.218,push*.218)
	bias=lerpf(bias,target,1.-exp(-dt*21.))
	var average_speed=maxf(1.98,v)
	for i in 2:
		var grip=left if i==0 else right
		var fast=average_speed*lerpf(.117,.089,clampf((1.-grip)*3.68,.0,1.))
		var capacity=limit[i]
		var wheel_load=maxf(.0,.5*push+(-bias if i==0 else bias))
		var prev=speed_delta[i]/fast
		var goal=clampf((wheel_load/capacity-.914)*4.65,.0,1.)
		goal=maxf(goal,smoothstep(.79,1.08,prev))
		tcs[i]=lerpf(tcs[i],goal,1.-exp(-dt*(37. if goal>tcs[i] else 11.)))
		var applied=minf(wheel_load,capacity*(1.112-.169*tcs[i]-.45*maxf(.0,prev-.924)))
		var moment=(.023+.182*rotation)*fast/dt
		var x=solve(prev,maxf(.0,applied),capacity,moment)
		x=clampf(x,.0,1.54)
		var extra=x*fast
		travel[i]=(speed_delta[i]+extra)*.5*dt*direction
		speed_delta[i]=extra
		slip[i]=extra/average_speed
		force[i]=capacity*BRAKE.response(x,1.-grip)
	pull=force.x+force.y
	yaw=direction*(force.x-force.y)*.5*m.track/m.inertia
	lateral=direction*pull*sin(m.lock)
	var vibration=smoothstep(.55,1.,maxf(tcs.x,tcs.y))*smoothstep(.043,.112,maxf(slip.x,slip.y))
	chatter=lerpf(chatter,vibration,1.-exp(-dt*21.))
	if chatter>.17:
		cycle=fposmod(cycle+dt,.352)
		lamp=cycle<=.211
	else:
		cycle=.0
		lamp=false
	return pull*cos(m.lock)
