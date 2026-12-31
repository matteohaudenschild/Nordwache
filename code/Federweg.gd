extends RefCounted
# In der Blender-Geometrie gemessener nutzbarer Restweg der vier
# Radhäuser. Einschlag, Sturz beim Wanken und Lagerhöhe sind eingerechnet.
const COMPRESSION={"dienst":.046,"0":.046,"1":.046,"2":.037,"3":.063,"4":.065}
const ROAD=preload("res://code/Fahrgrund.gd")
var limit:=.046
var droop:=.081
var lever:=PackedVector3Array()
var effective:=PackedVector3Array()
var peak:=.0
var receipt:=.0

func setup(key:String,hubs:Array,half_width:float,half_length:float):
	limit=COMPRESSION[key]
	droop=limit*1.29+.026
	lever.clear()
	effective.clear()
	# Trägheitsmomente pro Kilogramm um Quer- und Längsachse.
	var inverse=Vector3(3./(half_length*half_length+.29),1.,3./(half_width*half_width+.29))
	for hub in hubs:
		var j=Vector3(-hub.z,1.,hub.x)
		lever.append(j)
		var k=j*inverse
		effective.append(k/j.dot(k))

# Die Karosserie nickt um die Achshöhe. So bleibt der Reifen in seiner
# Schale, auch wenn der Türschweller seitlich wankt.
static func offset(rot:Basis,heave:float,axle:float)->Vector3:
	return Vector3.UP*heave+(Vector3.UP-rot.y)*axle

func solve(m,dt:float):
	var pose=Vector3(m.pitch,m.heave,m.roll)
	var velocity=Vector3(m.pitch_speed,m.heave_speed,m.roll_speed)
	var impulse=Vector3.ZERO
	var loaded=false
	peak=.0
	receipt*=exp(-dt*38.)
	for i in 4:
		var j=lever[i]
		var stroke:float=m.hub_shift[i]-pose.dot(j)
		peak=maxf(peak,stroke)
		var up=stroke>.0
		var distance=limit if up else droop
		var depth=absf(stroke)-distance*.612
		if depth<=.0:continue
		loaded=true
		var sign_d=1. if up else -1.
		# Progressiver Elastomeranschlag. Ein nachlassender Druck darf
		# das Rad nicht über die Fahrbahn heben. Die Dämpfung wirkt
		# deshalb nur auf die schließende Relativgeschwindigkeit.
		var saturation=clampf(depth/(distance*.388),.0,1.)
		var closing=maxf(.0,sign_d*(m.vertical_rate[i]-velocity.dot(j)))
		var push=saturation*(depth*(718.+1190.*saturation)+closing*45.)
		var delta=dt*push/(1.+dt*saturation*(45.+dt*1908.))
		impulse+=effective[i]*(sign_d*delta)
		receipt=maxf(receipt,saturation*smoothstep(.061,.34,closing))
	if not loaded:return
	velocity+=impulse
	pose+=impulse*dt
	# Harte Reserve für Einzelstöße. Alle vier Beine auf denselben
	# Aufbau lösen. Gegenseiten gemeinsam auswerten, damit eine
	# symmetrische Bremsung keinen Wankimpuls erzeugt.
	for step in 4:
		var blocked=false
		var shift=Vector3.ZERO
		var speed=Vector3.ZERO
		for i in 4:
			var j=lever[i]
			var stroke:float=m.hub_shift[i]-pose.dot(j)
			var extra=stroke-clampf(stroke,-droop,limit)
			if absf(extra)<.000003:continue
			blocked=true
			var rate:float=m.vertical_rate[i]-velocity.dot(j)
			shift+=effective[i]*extra
			if rate*extra>.0:speed+=effective[i]*rate
		if not blocked:break
		pose+=.872*shift
		velocity+=.872*speed
	var residual=.0
	for i in 4:
		residual=maxf(residual,m.hub_shift[i]-pose.dot(lever[i])-limit)
	pose.y+=residual
	m.pitch=pose.x
	m.heave=pose.y
	m.roll=pose.z
	m.pitch_speed=velocity.x
	m.heave_speed=velocity.y
	m.roll_speed=velocity.z

# Passive Fahrzeuge folgen der Fahrbahn und ihrem eigenen Wankmodell.
# Den Anteil der Lastverlagerung zum Ende des Hubwegs stetig abflachen.
static func passive(key:String,hubs:Array,contact:PackedFloat32Array,pose:Vector3)->Vector3:
	var limit:float=COMPRESSION[key]
	var onset=.744*limit
	var target=Vector3.ZERO
	var measured=false
	var fraction=1.
	for i in 4:
		var p:Vector3=hubs[i]
		var j=Vector3(-p.z,1.,p.x)
		var stroke=contact[i]-j.dot(pose)
		if stroke<onset:continue
		if not measured:
			target=ROAD.seats(contact,hubs[1].z-hubs[0].z,hubs[2].x-hubs[0].x)
			measured=true
		var still=contact[i]-j.dot(target)
		var start=maxf(onset,still)
		var gap=maxf(.0001,limit-start)
		var stop=start+gap*(1.-exp(-(stroke-start)/gap))
		if stroke>still+.00002:fraction=minf(fraction,(stop-still)/(stroke-still))
	return target.lerp(pose,fraction) if measured else pose
