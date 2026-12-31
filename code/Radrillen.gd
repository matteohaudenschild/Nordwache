extends Node3D
# Ein gemeinsamer Ringpuffer für alle vier Aufstandspunkte. Nur beim Rutschen
# oder auf nassem Asphalt entstehen Spuren. An Bordsteinen enden sie.
const ROAD=preload("res://code/Fahrgrund.gd")
const COUNT=1024
const PROFILE=preload("res://art/spur.png")
var tracks:=MultiMeshInstance3D.new()
var paint:=ShaderMaterial.new()
var spray=preload("res://code/Radspray.gd").new()
var last:=PackedVector2Array([Vector2.ZERO,Vector2.ZERO,Vector2.ZERO,Vector2.ZERO])
var edge:=PackedVector2Array([Vector2.ZERO,Vector2.ZERO,Vector2.ZERO,Vector2.ZERO])
var height:=PackedFloat32Array([0.,0.,0.,0.])
var strength:=PackedFloat32Array([0.,0.,0.,0.])
var smudge:=PackedFloat32Array([0.,0.,0.,0.])
var previous_spin:=PackedFloat32Array([0.,0.,0.,0.])
var roll:=PackedFloat32Array([0.,0.,0.,0.])
# Das neueste Teilstück bleibt pro Rad veränderbar, bis die angestrebte
# Stücklänge erreicht ist. Auch bei langsamer Fahrt endet die Spur so
# am aktuellen Kontaktpunkt statt am letzten festen Abtastpunkt.
var tip:=PackedInt32Array([-1,-1,-1,-1])
var damp:=[false,false,false,false]
var writing:=[false,false,false,false]
var cursor:=0
var length:=0
var elapsed:=0.
var previous:=0.
var dust:=false

func create():
	paint.shader=preload("res://code/Spur.gdshader")
	paint.set_shader_parameter("lauf",preload("res://art/laufflaeche.png"))
	paint.set_shader_parameter("gummi",PROFILE)
	paint.render_priority=-117
	var sheet=BoxMesh.new()
	sheet.size=Vector3.ONE
	sheet.material=paint
	tracks.multimesh=MultiMesh.new()
	tracks.multimesh.transform_format=MultiMesh.TRANSFORM_3D
	tracks.multimesh.use_custom_data=true
	tracks.multimesh.use_colors=true
	tracks.multimesh.mesh=sheet
	tracks.multimesh.instance_count=COUNT
	tracks.multimesh.visible_instance_count=0
	tracks.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tracks.custom_aabb=AABB(Vector3(-235.,-.24,-216.),Vector3(470.,.5,486.))
	add_child(tracks)
	spray.build(self)

func pause():
	writing.fill(false)
	tip.fill(-1)
	dust=false

func reset():
	spray.reset()
	clear_marks()

func clear_marks():
	pause()
	elapsed=0.
	previous=0.
	length=0
	cursor=0
	tracks.multimesh.visible_instance_count=0

# Gelockerte Haftung und tatsächliche Richtung des einzelnen Radaufstands.
# x = Fahrzeuglängsrichtung, y = nach rechts. Der Drehpunkt liegt nicht
# mittig zwischen den Achsen. Eine reine Rollbewegung hinterlässt im
# Trockenen selbst bei großem Lenkeinschlag keine Abriebspur.
static func contact(b,i:int)->Vector4:
	var m=b.motor
	var arm:Vector2=m.axle_pos[i]
	var yaw:float=m.wheel_yaw(i)
	var speed:float=b.speed-m.angular*arm.x
	var cross:float=m.lateral+m.angular*arm.y
	var fwd=speed*cos(yaw)-cross*sin(yaw)
	var side=speed*sin(yaw)+cross*cos(yaw)
	var v=sqrt(side*side+fwd*fwd)
	var skid=absf(side)/maxf(2.4,v)
	var slip=smoothstep(.087,.356,skid)*smoothstep(.418,2.1,absf(side))
	var locked=b.handbrake and i%2==1 and v>1.41
	# Bei einer starken ABS-Bremsung zeichnet sich leichter Abrieb ab.
	# Eine angezogene Handbremse zieht über die hinteren Kontaktflächen.
	var braking:float=m.brakes.rubber[i]
	var load=clampf(1.+(m.rest[i]-m.hub_shift[i])/.0061,.36,1.78)
	var amount=maxf(slip,.875 if locked else braking)
	amount=clampf(amount*(.349+.651*load)*smoothstep(1.09,4.32,v),0.,1.)
	var pressure=clampf(ROAD.STATIC+m.rest[i]-m.hub_shift[i],.001,.017)
	var span=2.*sqrt(pressure*(2.*m.radius-pressure))
	var width=ROAD.width(b.car_key)*(1.+.054*(load-1.))
	# Projektion der elliptischen Aufstandsfläche quer zur tatsächlichen
	# Bahn. Auch ein seitlich rutschender Reifen hat eine endliche Breite.
	var size=sqrt(width*width*(1.-skid*skid)+span*span*skid*skid)
	var smear=1. if locked else maxf(slip,1.25*braking)
	var bearing:float=-b.car_angle+atan2(cross,speed)
	return Vector4(size*cos(bearing),size*sin(bearing),amount,smear)

# Zwei gemeinsam genutzte Querkanten pro Streifen. Im Material wird die
# Position auf der Oberfläche des Fahrbahnbelags zurückgerechnet. Beide
# Abschnitte einer Kurve teilen exakt dieselben Endpunkte und Profilphasen.
func segment(i:int,z:Vector2,wing:Vector2,pattern:Vector2,ink:float,drag:float,wet:bool):
	var a=last[i]
	var arm=edge[i]
	var d=z-a
	var ground=ROAD.level(z)
	var tf=Transform3D(Basis(Vector3(arm.x,0.,arm.y),Vector3(wing.x,.104,wing.y),Vector3(-d.x,ground-height[i],-d.y)),Vector3((a.x+z.x)*.5,(height[i]+ground)*.5,(a.y+z.y)*.5))
	# Wie beim Spritzwasser darf das Alter auch nach einer Stunde
	# nicht auf ganze Sekunden gerundet werden.
	tf.basis.x.y=elapsed/spray.TIMESCALE
	if tip[i]<0:
		tip[i]=cursor
		cursor=(cursor+1)%COUNT
		if length<COUNT:
			length+=1
			tracks.multimesh.visible_instance_count=length
	tracks.multimesh.set_instance_transform(tip[i],tf)
	tracks.multimesh.set_instance_color(tip[i],Color(strength[i],ink,smudge[i],drag))
	tracks.multimesh.set_instance_custom_data(tip[i],Color(.0,pattern.x,pattern.y,float(wet)))
	previous=elapsed

func imprint(b,i:int,point:Vector2,rain:bool,v:float):
	var m=b.motor
	var state=contact(b,i)
	var wing=Vector2(state.x,state.y)
	var ink=state.z
	var wet=rain and ink<.164
	if wet:
		ink=(.234+.374*m.water[i])*smoothstep(1.63,9.43,v)
	elif rain:ink*=.523
	if (ink<.028 and (rain or m.brakes.rubber[i]<.028 or ink<.006)) or m.lift[i]>.014 or not b.road(point,.02):
		writing[i]=false
		tip[i]=-1
		return
	var angle:float=m.spin[i]
	var tone=state.w
	if not writing[i] or damp[i]!=wet or edge[i].dot(wing)<=.0:
		# Beim Einsetzen der Bremse zählt bereits die Bewegung seit dem
		# vorigen Bild. Bei einem Positionssprung keinen Strich quer durch
		# die Stadt erzeugen.
		var arm:Vector2=m.axle_pos[i]
		var start:Vector2=b.last_place+b.forward(b.previous_angle)*arm.y+b.right(b.previous_angle)*arm.x
		if start.distance_to(point)>.99 or not b.road(start,.02):start=point
		var f=m.brakes.touch[i] if not rain and not b.handbrake else .0
		start=start.lerp(point,f)
		tip[i]=-1
		last[i]=start
		height[i]=ROAD.level(start)
		edge[i]=wing
		previous_spin[i]=lerp_angle(b.previous_spin[i],angle,f) if start!=point else angle
		roll[i]=.0
		strength[i]=.0
		smudge[i]=tone
		damp[i]=wet
		writing[i]=true
	var repeating=true
	var step_angle=angle_difference(previous_spin[i],angle)
	roll[i]+=step_angle
	previous_spin[i]=angle
	var distance=point.distance_to(last[i])
	if distance<.008:return
	var d=point-last[i]
	var aligned=minf(d.cross(edge[i]),d.cross(wing))
	if distance<1.48 and aligned>.043*distance:
		# Winkel des Kontaktpunktes im rotierenden Rad. Linke Räder
		# stehen um 180 Grad gedreht, auch bei einer Rückwärtsfahrt.
		var turns=(1. if i<2 else -1.)*8./TAU
		var mirror=signf(wing.dot(b.right(b.car_angle+m.wheel_yaw(i))))*(-1. if i<2 else 1.)
		var phase=fposmod((angle-roll[i])*turns,1.)
		# Das Vorzeichen wählt die Reifenseite. Der Offset vermeidet
		# ein unbestimmtes Vorzeichen beim Durchgang durch null.
		segment(i,point,wing,Vector2(mirror*(1.+phase),roll[i]*turns),ink,tone,wet)
		if distance<(.267 if wet else .178):return
	else:repeating=false
	tip[i]=-1
	last[i]=point
	edge[i]=wing
	height[i]=ROAD.level(point)
	previous_spin[i]=angle
	roll[i]=.0
	strength[i]=ink if repeating else .0
	smudge[i]=tone
	damp[i]=wet
	writing[i]=true

func step(b,dt:float):
	spray.begin(b,dt)
	elapsed+=dt
	if length>0:
		paint.set_shader_parameter("sekunden",elapsed)
		if elapsed-previous>68.:clear_marks()
	if not b.driving:
		if dust:pause()
		return
	var rain:bool=b.k.wetter.regen
	var v=absf(b.speed)
	var motor=b.motor
	dust=spray.rain and v>3.35
	var forward:Vector2=b.forward(b.car_angle)
	var right:Vector2=b.right(b.car_angle)
	for i in 4:
		var arm:Vector2=motor.axle_pos[i]
		var point:Vector2=b.car_pos+forward*arm.y+right*arm.x
		var trail=i%2==(1 if b.speed>=0. else 0)
		if dust and trail and motor.lift[i]<.014 and b.road(point,.02):
			var start=b.last_place+b.forward(b.previous_angle)*arm.y+b.right(b.previous_angle)*arm.x
			var depth=motor.water[i]*.799+motor.water[i^1]*.201
			spray.send(i/2,start,point,signf(b.speed)*ROAD.width(b.car_key),depth,v)
		imprint(b,i,point,rain,v)
