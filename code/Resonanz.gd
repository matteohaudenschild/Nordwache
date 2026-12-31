extends RefCounted
# Leichter Motor für kurze Impulse an den Rädern, schwerer für die Karosserie.
# Das Mischen bleibt unabhängig vom Gerät, damit dieselbe Physiksituation mit
# und ohne angeschlossenen Controller geprüft werden kann.
const WINDOW=.076
var hit:=.0
var joint:=.0
var gear:=.0
var knock:=-1
var last_gear:=0
var sent:=Vector2.ZERO
var remaining:=.0
var current:=-1

func stop():
	if current>=0 and Input.get_connected_joypads().has(current):
		Input.stop_joy_vibration(current)
	sent=Vector2.ZERO
	remaining=.0
	current=-1

func reset():
	hit=.0
	joint=.0
	gear=.0
	knock=-1
	last_gear=0
	stop()

func mix(b,dt:float,strength:int)->Vector2:
	if strength==0 or not b.driving:
		reset()
		return Vector2.ZERO
	var m=b.motor
	var v=absf(b.speed)
	hit*=exp(-dt*12.7)
	joint*=exp(-dt*23.)
	gear*=exp(-dt*29.)
	if b.collided:hit=maxf(hit,.15+.85*smoothstep(1.47,11.,m.impact_speed))
	if knock>=0 and m.knock!=knock:joint=maxf(joint,m.tick_strength)
	if last_gear!=0 and last_gear!=m.gear and m.shift_time>.0:
		gear=(.096+.196*m.pedal)*smoothstep(3.6,9.,v)
	knock=m.knock
	last_gear=m.gear
	var lockup=smoothstep(.04,.31,m.slide)
	if b.handbrake:lockup=1.
	var slip=lockup*smoothstep(1.9,10.48,v)
	var abs_level=clampf(m.brakes.release/.041,.0,1.)*smoothstep(.85,2.38,v)
	var tap=.84*abs_level*abs_level+.16*abs_level
	var scratch=m.scuff*smoothstep(.35,2.14,v)
	var asr=m.drive_unit.chatter*(.7+.3*cos(m.drive_unit.cycle*TAU*17.))
	var fine=.167*asr+.214*b.mirror_touch.tap+.653*tap+.353*scratch+.298*joint+.201*slip+.296*hit
	var heavy=.194*m.tyres.rumble+.114*asr+.166*m.stopper.receipt+.961*hit+.469*joint+.293*m.grooves+.23*slip+.118*tap+gear
	var gain=.526 if strength==1 else 1.
	return Vector2(minf(.91,fine),minf(.98,heavy))*gain

func send(b,dt:float):
	var pad=b.pad
	if not pad.preferred or pad.device<0 or pad.rumble==0 or not b.driving:
		if current>=0 or knock>=0:reset()
		return
	var level=mix(b,dt,pad.rumble)
	remaining-=dt
	if maxf(level.x,level.y)<.022:
		if current>=0:stop()
		return
	if current==pad.device and remaining>.037 and sent.distance_squared_to(level)<.00063:return
	if current>=0 and current!=pad.device:stop()
	if not Input.get_connected_joypads().has(pad.device):
		reset()
		return
	current=pad.device
	remaining=WINDOW
	sent=level
	Input.start_joy_vibration(current,sent.x,sent.y,WINDOW)
