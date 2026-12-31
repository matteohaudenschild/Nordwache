extends RefCounted

# Vier getrennte Bremskreise. Radumfangsgeschwindigkeit und kurzzeitige
# Entlastung nach der Radlogik aus Godot Easy Vehicle Physics (MIT).
# Das Spiel rechnet in Fahrtrichtung. Die Kräfte sind auf die Radlast
# normiert, damit Vorwärts- und Rückwärtsfahrt denselben Regler nutzen.
const ROAD=preload("res://code/Fahrgrund.gd")
const INTERVAL=.021
const INERTIA=.064
const COOL=.067
var slip=PackedFloat64Array([0.,0.,0.,0.])
var pressure=PackedFloat64Array([0.,0.,0.,0.])
var vent=PackedFloat64Array([0.,0.,0.,0.])
var force=PackedFloat64Array([0.,0.,0.,0.])
var spin=PackedFloat64Array([1.,1.,1.,1.])
var rubber=PackedFloat64Array([0.,0.,0.,0.])
var touch=PackedFloat64Array([0.,0.,0.,0.])
var cycles=PackedInt32Array([0,0,0,0])
var regulating=PackedByteArray([0,0,0,0])
var elapsed:=.0
var frame:=1./60.
var active:=false
var release:=.0
var yaw:=.0

func reset():
	slip.fill(0.)
	pressure.fill(0.)
	vent.fill(0.)
	force.fill(0.)
	spin.fill(1.)
	rubber.fill(0.)
	touch.fill(0.)
	regulating.fill(0)
	cycles.fill(0)
	active=false
	release=.0
	yaw=.0
	elapsed=.0

func begin(dt:float):
	frame=dt
	elapsed=.0
	touch.fill(.0)

func clear(dt:float):
	yaw=.0
	elapsed+=dt
	release=maxf(.0,release-dt)
	if not active:return
	active=false
	for i in 4:
		spin[i]=1.-.5*slip[i]
		force[i]=.0
		pressure[i]=.0
		vent[i]=.0
		regulating[i]=0
		slip[i]*=exp(-dt*84.)
		rubber[i]*=exp(-dt*31.)
		active=active or slip[i]>.0001 or rubber[i]>.001
	if not active:
		spin.fill(1.)
		slip.fill(.0)
		rubber.fill(.0)

# Quadratischer Haftast bis zum Kraftmaximum. Beim Rutschen bleibt
# Gleitreibung. Die fallende Flanke hängt von der Wasserhöhe ab.
static func response(ratio:float,wet:float)->float:
	var x=ratio-1.
	if x<=.0:return 1.-x*x
	return 1.-(.124+.058*wet)*x/(1.1+x)

func sample(m,speed:float,initial:float,pedal:float,allowance:float,hold:bool,dt:float)->Vector2:
	active=true
	release=maxf(.0,release-dt)
	var v=absf(speed)
	var fast=smoothstep(.83,2.38,v)
	var count=clampi(roundi(dt*720.),1,9)
	var h=dt/count
	var relax=1.-exp(-h/COOL)
	var factor=9.81*h/(INERTIA*maxf(2.2,v))
	var front=clampf(m.front_load-m.longitudinal_g*(m.body_h+.147)/m.wheelbase,.3,.78)
	var transfer=clampf(m.lateral_g*(m.body_h+.147)/m.track,-.29,.29)
	for i in 4:
		if hold and i%2==1:
			spin[i]=.0
			slip[i]=.0
			regulating[i]=0
			pressure[i]=.0
			vent[i]=.0
			force[i]=.0
			rubber[i]=.0
			continue
		var mu=ROAD.traction(m.water[i],v) if m.rain else 1.
		if m.tyres.active:mu*=m.tyres.grip[i]
		var peak=lerpf(.126,.096,clampf((1.-mu)*3.58,.0,1.))
		var capacity=mu*allowance
		var amount=.0
		var distance=.0
		var rolling=slip[i]
		var line=pressure[i]
		var relief=vent[i]
		var ctrl=regulating[i]==1
		var abrasion=rubber[i]
		for j in count:
			var lever=lerpf(initial,pedal,(j+.5)/count)
			# Beim fein dosierten Bremsen folgt der Kolben dem Pedal. Wird
			# die Schwelle überschritten, Druck ablassen und langsamer aufbauen.
			var goal=lever*(.916+.249*lever*lever)
			if fast>.53 and rolling>=1.095*peak and relief<=.0 and goal>.87*capacity and not ctrl:
				ctrl=true
				relief=INTERVAL
				cycles[i]+=1
				release=.041
			if relief>.0 or (ctrl and rolling>.883*peak):
				line=move_toward(line,minf(goal,.786*capacity),h*30.)
				relief=maxf(.0,relief-h)
			else:
				if rolling<.899*peak or goal<.79*capacity:ctrl=false
				line=move_toward(line,goal,h*(24. if goal<line else (7.2*capacity if line>.749*capacity else 24.)))
			# Momentengleichgewicht zwischen dem Bremskolben und der
			# über die Lauffläche zurückwirkenden Kraft. Die lokale Steigung
			# dämpft das steife System kurz vor dem Anhalten.
			var ratio=rolling/peak
			var before=capacity*response(ratio,m.water[i])
			var slope=maxf(.0,2.*capacity*(1.-ratio)/peak)
			var net=line*(1.+INERTIA)-before*(1.+INERTIA*(1.-rolling))
			var now=clampf(rolling+factor*net/(1.+factor*slope*.68),.0,.48)
			var after=capacity*response(now/peak,m.water[i])
			var middle=.5*(rolling+now)
			var traction=.5*(before+after)
			var slow=minf(capacity*.942,goal)
			amount+=lerpf(slow,traction,fast)
			distance+=middle*fast
			var stain=.224*smoothstep(.44,1.05,middle/peak)*smoothstep(2.4,6.,v)
			var delta=(stain-abrasion)*relax
			if abrasion<.028 and abrasion+delta>=.028:
				touch[i]=clampf((elapsed+h*(j+(.028-abrasion)/maxf(1.e-7,delta)))/frame,.0,1.)
			abrasion+=delta
			rolling=now
		slip[i]=rolling
		pressure[i]=line
		vent[i]=relief
		force[i]=amount/count
		spin[i]=1.-distance/count
		regulating[i]=int(ctrl)
		rubber[i]=abrasion
	# Beim Bremsen auf einseitig nasser Straße entsteht ein Giermoment.
	# Eine gleichmäßig belastete Achse auf homogenem Boden bleibt gerade.
	var split=front*(force[0]-force[2])+(1.-front)*(force[1]-force[3])
	yaw=-split*signf(speed)*9.81*.25*m.track/m.inertia
	elapsed+=dt
	var left=.5+transfer
	return Vector2(lerpf(force[2],force[0],left),lerpf(force[3],force[1],left))
