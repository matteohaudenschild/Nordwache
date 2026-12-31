extends RefCounted
# Reifenfolge aus dem Modell: VL, HL, VR, HR. Drücke und Kennlinien
# sind Spielparameter für die sechs Fahrzeuge, keine Herstellerwerte.
const NORMAL={"dienst":Vector2(2.4,2.3),"0":Vector2(2.3,2.2),"1":Vector2(2.5,2.6),
	"2":Vector2(2.45,2.45),"3":Vector2(2.6,2.6),"4":Vector2(3.2,3.55)}
const POSITION=["Vorn links","Hinten links","Vorn rechts","Hinten rechts"]
const DEFLATE=.884
const DROP=.0358
var nominal:=Vector2(2.4,2.3)
var anchors:Array=[]
var damage:=Vector4.ZERO
var loss:=Vector4.ZERO
var sink:=Vector4.ZERO
var grip:=Vector4.ONE
var axles:=Vector2.ONE
var drag:=Vector2.ZERO
var rumble:=.0
var active:=false
var leaking:=false
var alarm:=false

func setup(key:String,hubs:Array):
	nominal=NORMAL[key]
	anchors=hubs
	clear()

func clear():
	damage=Vector4.ZERO
	loss=Vector4.ZERO
	sink=Vector4.ZERO
	grip=Vector4.ONE
	axles=Vector2.ONE
	drag=Vector2.ZERO
	rumble=.0
	active=false
	leaking=false
	alarm=false

func bar(i:int)->float:
	return nominal[i%2]*(1.-loss[i]*DEFLATE)

func broken()->int:
	var count=0
	for i in 4:count+=int(damage[i]>.0)
	return count

func worst()->int:
	var index=0
	for i in range(1,4):
		if damage[i]>damage[index]:index=i
	return index

func pinch(i:int,speed:float):
	if speed<=5.4:return
	# Nur Kontakte oberhalb der Belastungsgrenze. Mehrfachberechnungen
	# desselben Kontakts summieren sich nicht zu zusätzlichem Schaden.
	var size=.253+.747*smoothstep(5.4,13.3,speed)
	if size<=damage[i]:return
	damage[i]=size
	active=true
	leaking=true

func impact(point:Vector2,inward:Vector2,speed:float):
	if speed<=5.4 or absf(inward.x)<.47 or anchors.size()!=4:return
	for i in 4:
		var hub:Vector3=anchors[i]
		if hub.x*inward.x>=.0:continue
		var distance=absf(hub.z-point.y)
		var reach=1.-smoothstep(.162,.563,distance)
		var side=1.-smoothstep(.273,.474,absf(point.x-hub.x))
		pinch(i,speed*absf(inward.x)*reach*side)

func settle():
	alarm=false
	for i in 4:
		var d=loss[i]
		# Bei wenig Restdruck knickt die Flanke stärker ein. Die
		# tatsächlich komprimierte Lauffläche bleibt auf dem Untergrund.
		sink[i]=DROP*d*(.42+.58*d)
		grip[i]=1.-.387*d*(.35+.65*d)
		alarm=alarm or d*DEFLATE>=.197
	axles=Vector2(.5*(grip.x+grip.z),.5*(grip.y+grip.w))

func tick(dt:float)->bool:
	if not leaking:return false
	leaking=false
	for i in 4:
		if damage[i]<=loss[i]:continue
		loss[i]=move_toward(loss[i],damage[i],dt*(.075+.445*damage[i]*damage[i]))
		if loss[i]<damage[i]:leaking=true
	settle()
	return true

func rolling(m,v:float):
	var speed=absf(v)
	var level=Vector2.ZERO
	var pulse=.0
	# Rollwiderstand und Last hängen von der jeweiligen Aufstandsfläche
	# ab. Die Unwucht folgt dem Radwinkel auch bei Rückwärtsfahrt.
	var load=clampf(m.front_load-m.longitudinal_g*(m.body_h+.147)/m.wheelbase,.3,.78)
	var side=clampf(m.lateral_g*(m.body_h+.147)/m.track,-.263,.263)
	for i in 4:
		if loss[i]<=.0:continue
		var share=(load if i%2==0 else 1.-load)*(.5+side if i<2 else .5-side)
		var weight=share*loss[i]*loss[i]
		var flex=pow(.5+.5*cos(m.spin[i]+i*.47),4.)
		level[i>>1]+=weight*(.745+.063*speed+.348*flex)
		pulse+=weight*flex
	drag=level
	rumble=minf(1.,pulse*3.1)*smoothstep(.85,5.84,speed)
	if not m.rain:m.wet_axles=Vector2.ONE
	m.wet_axles*=axles
	m.effective_grip=lerpf(m.wet_axles.y,m.wet_axles.x,load)

func snapshot()->Array:
	return [damage,loss]

func restore(data):
	clear()
	if not data is Array or data.size()!=2:return
	for v in data:
		if not v is Vector4 or not v.is_finite():return
	for i in 4:
		if data[0][i]<.0 or data[0][i]>1. or data[1][i]<.0 or data[1][i]>data[0][i]:return
	damage=data[0]
	loss=data[1]
	active=damage!=Vector4.ZERO
	leaking=damage!=loss
	settle()
