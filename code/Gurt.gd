extends RefCounted
# Gleicher Hüftpunkt für Sitz, Blickpunkt und den Drehanteil am Gurt.
# Bewegung in Radiant. X kippt zum Lenkrad, Y zur linken Seitenscheibe.
const SEATS={
	"dienst":Vector3(-.368,.537,.204),"0":Vector3(-.368,.537,.204),
	"1":Vector3(-.365,.539,.155),"2":Vector3(-.37,.523,.251),
	"3":Vector3(-.373,.657,.215),"4":Vector3(-.463,.818,-.838)}
const DAMP=11.4
const OMEGA=13.8
const RATE=OMEGA*OMEGA+DAMP*DAMP
var tilt:=Vector2.ZERO
var speed:=Vector2.ZERO
var alert:=.0

func reset():
	tilt=Vector2.ZERO
	speed=Vector2.ZERO
	alert=.0

func tug(seat:Vector3,change:Vector2,spin:float):
	# Der Beckenpunkt folgt dem Wagen. Der Oberkörper behält zunächst
	# seine Geschwindigkeit. Der Sitz fängt einen Heckstoß früher ab
	# als der Gurt einen Frontalstoß. Je weiter von der Drehachse,
	# desto stärker kommt das Gieren hinzu.
	var forward=seat.x*spin-change.x
	var side=change.y-seat.z*spin
	var force=Vector2(forward,side).length()
	if force<=.073:return
	var weight=smoothstep(.073,.4,force)
	speed.x=clampf(speed.x+weight*(7.21 if forward>.0 else 2.26)*tanh(forward*.162),-2.36,7.36)
	speed.y=clampf(speed.y+weight*4.63*tanh(side*.207),-4.77,4.77)
	alert=maxf(alert,smoothstep(.79,6.,force))

func follow(dt:float,brake:float,lateral:float):
	if dt<=.0:return
	var target=Vector2(clampf(brake,-.7,1.)*.098,clampf(lateral,-1.,1.)*.096)
	if tilt==Vector2.ZERO and speed==Vector2.ZERO and target==Vector2.ZERO and alert<=.0:return
	# Analytische Lösung für konstanten Lastvektor im Teilschritt.
	# Auch beim langsamer aktualisierten Verkehr bleibt der Zeitverlauf gleich.
	var x=tilt-target
	var d=exp(-dt*DAMP)
	var c=cos(OMEGA*dt)
	var s=sin(OMEGA*dt)/OMEGA
	tilt=target+d*(x*c+(speed+x*DAMP)*s)
	speed=d*(speed*c-(speed*DAMP+x*RATE)*s)
	alert=maxf(.0,alert-dt*1.53)
	# Grenzen von Rückenlehne, Seitenwangen und gestrafftem Gurt.
	for i in 2:
		var low=-.076 if i==0 else -.158
		var high=.228 if i==0 else .158
		if tilt[i]<low or tilt[i]>high:
			tilt[i]=clampf(tilt[i],low,high)
			speed[i]=.0
	if target==Vector2.ZERO and tilt.length_squared()+speed.length_squared()/RATE<.0000000001:
		tilt=Vector2.ZERO
		speed=Vector2.ZERO
