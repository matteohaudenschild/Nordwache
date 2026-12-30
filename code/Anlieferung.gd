extends RefCounted
# Weg-Zeit-Kurve der Anlieferung. Vorwärts und rückwärts haben jeweils
# eine Anfahr- und eine Bremsrampe mit stetiger Beschleunigung.
const BAY=15.18
const RAMP=3.62
var target:=-1.
var origin:=.0
var build:=.0
var stop:=.0
var total:=.0
var cruise:=.0
var elapsed:=.0
var pace:=1.
var interval:=1./60.
var block_at:=INF
var completed:=false

func reset():
	target=-1.
	pace=1.
	block_at=INF
	completed=false

func begin(z:float,back:bool,wet:bool):
	target=BAY if back else RAMP
	origin=z
	elapsed=.0
	var distance=absf(origin-target)
	var top=2.67 if back else 3.06
	var ease_in=2.016 if back else 2.162
	var ease_out=1.83 if back else 1.891
	if wet:
		ease_in*=1.086
		ease_out*=1.09
	# Bei einer geladenen, bereits begonnenen Fahrt kann der Restweg
	# für das volle Tempo zu kurz sein. Dann entfallen die Geradeausmeter.
	var stretch=clampf(sqrt(2.*distance/(top*(ease_in+ease_out))),.0001,1.)
	cruise=top*stretch
	build=ease_in*stretch
	stop=ease_out*stretch
	total=distance/cruise+.5*(build+stop)
	pace=1.
	completed=distance<.0001
	block_at=INF

func start_distance(t:float,ramp:float)->float:
	var x=clampf(t/ramp,0.,1.)
	return cruise*ramp*x*x*x*(1.-.5*x)

func position(t:float)->float:
	var direction=signf(target-origin)
	if t<=.0:return origin
	if t>=total:return target
	if t<build:return origin+direction*start_distance(t,build)
	if t>total-stop:return target-direction*start_distance(total-t,stop)
	return origin+direction*cruise*(t-.5*build)

func step(service,dt:float):
	interval=dt
	var back=service.phase=="back"
	if target!=(BAY if back else RAMP):begin(service.van_z,back,service.k.wetter.regen)
	if completed:
		service.van_z=target
		return
	var current=service.van_z
	# Die Überprüfung reicht vor die Haube bzw. hinter die Ladetüren.
	# Sobald das Hindernis erkannt ist, darf der kleiner werdende Bremsweg
	# den Wagen nicht gleich wieder anfahren lassen.
	var speed=cruise*pace
	var braking=3.77 if service.k.wetter.regen else 4.13
	var margin=.62+speed*.19+speed*speed/(2.*braking)
	var probe=move_toward(current,target,margin)
	if is_finite(block_at) and service.truck_space(block_at):block_at=INF
	if not service.truck_space(probe):block_at=probe
	var blocked=is_finite(block_at) or not service.truck_space(current)
	service.van_blocked=blocked
	if blocked and service.stopped_msg<=0.:
		service.hint("Fahrspur belegt. Lass den Lieferwagen passieren.")
		service.stopped_msg=3.
	var wait=blocked or service.traffic.delivery.yielding>.0 or service.traffic.delivery.release_time>.0
	var advance=move_toward(pace,.0 if wait else 1.,dt*(braking if wait else 1.66)/maxf(1.,cruise))
	var next=minf(total,elapsed+dt*.5*(pace+advance))
	var z=position(next)
	if not service.truck_space(z):
		service.van_blocked=true
		pace=.0
		return
	pace=advance
	elapsed=next
	service.van_z=z
	completed=elapsed>=total
