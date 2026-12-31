extends RefCounted
# In der Draufsicht liegen der Ursprung auf dem Gelenk und die Kontur
# auf der Außenhaut des jeweiligen Blender-Modells. Maße in Zentimetern
# für die Konvexabfragen, Bewegungen und Fahrzeuglage weiterhin in Metern.
const STOP=1.559
const POWER=1.325
const SCALE=100.
class Profile:
	var shaft:=Vector2.ZERO
	var low:=INF
	var radius:=.0
	var shell:=ConvexPolygonShape2D.new()
	var shape=[ConvexPolygonShape2D.new(),ConvexPolygonShape2D.new()]
	var guard=[ConvexPolygonShape2D.new(),ConvexPolygonShape2D.new()]
	var inward:=.068
	var overhang:=.0

static func extract(a:Array):
	var data=Profile.new()
	var pts:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
	var marker:PackedVector2Array=a[Mesh.ARRAY_TEX_UV2]
	var axis:PackedVector2Array=a[Mesh.ARRAY_TEX_UV]
	var sides=[PackedVector2Array(),PackedVector2Array()]
	var body=PackedVector2Array()
	for i in pts.size():
		var p=pts[i]
		var code=marker[i]
		if code.y>7.:
			var local=(Vector2(p.x,p.z)-axis[i])*SCALE
			var id=int(p.x>.0)
			var cloud:PackedVector2Array=sides[id]
			cloud.push_back(local)
			data.low=minf(data.low,p.y)
			data.radius=maxf(data.radius,local.length()/SCALE)
			data.shaft=Vector2(absf(axis[i].x),axis[i].y)
			data.overhang=maxf(data.overhang,absf(p.x))
		# Für den Kontakt in Fensterhöhe endet die Haube vor dem Glas.
		elif p.y>.923 and p.y<1.53 and p.x>-.98 and p.x<.98 and code.x in [1.,11.,9.,0.]:
			body.append(Vector2(p.x,p.z)*SCALE)
	if sides[0].size()<48 or sides[1].size()<48 or body.size()<32:return null
	for i in 2:
		data.shape[i].set_point_cloud(sides[i])
		# 1,3 mm Spiel am Gehäuse, auch in den Zwischenbildern. Die
		# unveränderte Kontur bleibt für Messungen und Gegenspiegel erhalten.
		var guard=PackedVector2Array()
		for p in data.shape[i].points:
			for j in 12:guard.append(p+Vector2.from_angle(j*TAU/12.)*.132)
		data.guard[i].set_point_cloud(guard)
	data.shell.set_point_cloud(body)
	data.inward=.006 if data.shaft.x>1. else .068
	return data

var profile:Profile
var folded:=false
var angle:=Vector2.ZERO
var speed:=Vector2.ZERO
var rest:=Vector2.ZERO
var previous:=Vector2.ZERO
var display:=Vector2.ZERO
var cooldown:=Vector2.ZERO
var pulse:=.0
var knocks:=0
var side:=-1
var highlight:=.0
# Nur bei Kontakt ist der Verlauf innerhalb des Bilds stark nichtlinear.
var passage=[PackedFloat32Array(),PackedFloat32Array()]
var begin:=Vector2.ZERO

func reset():
	folded=false
	angle=Vector2.ZERO
	previous=Vector2.ZERO
	speed=Vector2.ZERO
	rest=Vector2.ZERO
	cooldown=Vector2.ZERO
	pulse=.0
	knocks=0
	clear_passage()
	side=-1
	highlight=.0

func prepare(dt:float):
	clear_passage()
	previous=angle
	pulse=.0
	highlight*=exp(-dt*17.)
	for i in 2:cooldown[i]=maxf(.0,cooldown[i]-dt)

func clear_passage():
	for line in passage:
		if not line.is_empty():line.clear()
	begin=Vector2.ZERO

func track(i:int,t:float):
	begin[i]=t
	passage[i].append(angle[i])

func read(i:int,t:float)->float:
	var path:PackedFloat32Array=passage[i]
	if t>=1.:return angle[i]
	if t<=begin[i]:return previous[i]
	if path.size()<2:return lerpf(previous[i],angle[i],t)
	var p=(path.size()-1)*(t-begin[i])/(1.-begin[i])
	var a=mini(floori(p),path.size()-2)
	return lerpf(path[a],path[a+1],p-a)

func moving()->bool:
	return absf(speed.x)+absf(speed.y)>.0001 or angle!=(Vector2.ONE*POWER if folded else Vector2.ZERO)

func force_at(a:float)->float:
	return profile.inward*smoothstep(POWER+.012,STOP,absf(a))

func hinge(i:int)->Vector2:
	return Vector2(profile.shaft.x*(-1. if i==0 else 1.),profile.shaft.y)

func cylinder(i:int,turn:float)->Transform2D:
	var s=-1. if i==0 else 1.
	return Transform2D(s*turn,SCALE*(hinge(i)-Vector2(s*force_at(turn),.0)))

func render(material:ShaderMaterial,blend:=1.):
	var value=Vector2(read(0,blend),read(1,blend))
	if value==display:return
	display=value
	material.set_shader_parameter("gelenke",Vector4(cos(value.x)-1.,-sin(value.x),cos(value.y)-1.,sin(value.y)))
	material.set_shader_parameter("nachgeben",Vector2(force_at(value.x),force_at(value.y)))

# Nach einem kurzen Stoß dreht sich das Glas erst noch in Stoßrichtung,
# dann führt die Feder es zurück. Der Stellmotor bewegt sich langsamer.
func advance(i:int,dt:float):
	rest[i]=maxf(.0,rest[i]-dt)
	var target=POWER if folded else .0
	var q=angle[i]-target
	var v=speed[i]
	if rest[i]>.0:
		var fade=exp(-19.*dt)
		angle[i]+=v*(1.-fade)/19.
		speed[i]=v*fade
	else:
		var f=8.54 if folded or (angle[i]>.02 and v<=.0) else 12.62
		var decay=exp(-f*dt)
		var c=(v+f*q)*dt
		angle[i]=target+(q+c)*decay
		speed[i]=(v-c*f)*decay
		if absf(angle[i]-target)<.00014 and absf(speed[i])<.0019:
			angle[i]=target
			speed[i]=.0
	if absf(angle[i])>STOP:
		angle[i]=clampf(angle[i],-STOP,STOP)
		speed[i]=.0

func strike(i:int,direction:float,energy:float):
	if cooldown[i]>.0:return
	cooldown[i]=.286
	rest[i]=.071+energy*.174
	speed[i]=direction*maxf(absf(speed[i]),1.2+energy*16.5)
	pulse=maxf(pulse,energy)
	highlight=maxf(highlight,energy)
	knocks+=1
	side=i

func snapshot()->Vector3:
	return Vector3(angle.x,angle.y,float(folded))

func load_pose(value):
	reset()
	if not value is Vector3 or not value.is_finite():return
	angle=Vector2(clampf(value.x,-STOP,STOP),clampf(value.y,-STOP,STOP))
	previous=angle
	folded=value.z>.5
