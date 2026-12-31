extends SceneTree
# Tatsächliche Bewegungen aller vier Naben, auch bei einer Rückwärtsfahrt
# und wenn die Feststellbremse beide Hinterräder blockiert.
const ROAD=preload("res://code/Fahrgrund.gd")
class Sensor extends "res://code/Radrillen.gd":
	var stats=[[],[],[],[]]
	func reset():
		super.reset()
		for lane in stats:lane.clear()
	func segment(i:int,z:Vector2,wing:Vector2,pattern:Vector2,ink:float,drag:float,wet:bool):
		var data=[last[i],z,edge[i],wing,pattern,strength[i],ink,smudge[i],drag,wet]
		if tip[i]>=0:stats[i].pop_back()
		stats[i].append(data)
		super.segment(i,z,wing,pattern,ink,drag,wet)

var g
var b
var sensor=Sensor.new()
var checks=0
var fails=0
var lengths=0.
var seam=0.
var maxphase=.0
var smallest=INF
var biggest=.0
var samples=0
func _initialize():call_deferred("go")
func check(ok:bool,msg:String):
	checks+=1
	if not ok:
		fails+=1
		if fails<16:print("FEHLER ",msg)

func go():
	g=load("res://code/Spiel.gd").new()
	g.test_only=true
	root.add_child(g)
	seed(78)
	b=g.b
	b.test_commands=true
	b.commands=Vector2.ZERO
	g.start(true)
	b.walkers.clear()
	b.guest_pos=Vector2(490.,490.)
	b.street_cars.clear()
	b.traces=sensor
	b.add_child(sensor)
	sensor.create()
	for key in ["dienst","0","1","2","3","4"]:
		for mode in ["rollen","fest","nass","ABS","kurve","zurueck"]:
			var lo=INF
			var hi=0.
			for rate in [30,60,144]:
				var length=trial(key,mode,rate)
				lo=minf(lo,length)
				hi=maxf(hi,length)
			if key=="dienst":print(mode," Weg ",lo," … ",hi)
			lengths=maxf(lengths,hi-lo)
			check(hi-lo<.005,key+" "+mode+" Weg bei 30–144 Hz "+str([lo,hi]))
	print("%d Spurstücke · Breite %.1f bis %.1f mm · Fuge %.5f mm · Phase %.6f · Taktdifferenz %.3f m"%[samples,smallest*1e3,biggest*1e3,seam*1e3,maxphase,lengths])
	print("Reifenspuren ",checks-fails," bestanden · ",fails," Fehler")
	g.queue_free()
	await process_frame
	await process_frame
	quit(1 if fails else 0)

func trial(key:String,mode:String,rate:int)->float:
	var id=key+" "+mode+" "+str(rate)
	b.select_car(key)
	b.k.wetter.regen=mode in ["nass","zurueck"]
	b.cockpit=false
	b.car_pos=Vector2(-16.,20.92)
	b.car_angle=-PI*.5
	b.enter()
	b.handbrake=mode in ["fest","kurve"]
	b.speed=-5.31 if mode=="zurueck" else 14.75
	b.motor.gear=-1 if mode=="zurueck" else 2
	b.commands=Vector2(.463 if mode=="kurve" else .0,-1. if mode=="ABS" else .0)
	sensor.reset()
	for tick in ceili(.8*rate):b.step(minf(1./rate,.8-tick/float(rate)))
	if mode=="rollen":check(sensor.length==0,id+" kein Abrieb")
	var result=.0
	for i in 4:
		var list=sensor.stats[i]
		var rear_lock=b.handbrake and i%2==1
		var active=mode!="rollen" and (not b.handbrake or rear_lock)
		if mode=="kurve" and i%2==0:
			check(list.size()<sensor.stats[1].size()*.51,id+" Vorderachse rollt")
			continue
		if active:check(list.size()>=6,id+" Spur auf Rad "+str(i)+" "+str(list.size()))
		else:check(list.is_empty(),id+" keine Spur an Rad "+str(i))
		var path=.0
		var winding=.0
		var ok=true
		var last_data=[]
		for data in list:
			samples+=1
			var a:Vector2=data[0]
			var z:Vector2=data[1]
			var d=z-a
			var edge:Vector2=data[2]
			var finish:Vector2=data[3]
			var uv:Vector2=data[4]
			var ink:float=data[6]
			var smear:float=data[8]
			if d.cross(edge)<.0001 or d.cross(finish)<.0001:ok=false
			var size=finish.length()
			smallest=minf(smallest,size)
			biggest=maxf(biggest,size)
			if size<ROAD.width(key)*.855 or size>ROAD.width(key)*1.063:ok=false
			if data[9]!=b.k.wetter.regen:ok=false
			if ink<=.0 or ink>1. or (rear_lock and smear<.99):ok=false
			if mode!="kurve" and mode!="ABS":
				var mirror=(-1. if i<2 else 1.)*(-1. if mode=="zurueck" else 1.)
				if uv.x*mirror<.999:ok=false
			if not last_data.is_empty():
				var e:Vector2=last_data[3]
				seam=maxf(seam,a.distance_to(last_data[1])+edge.distance_to(e))
				if absf(last_data[6]-data[5])>.000001:ok=false
				var previous:Vector2=last_data[4]
				var diff=absf(previous.x)+previous.y-absf(uv.x)
				maxphase=maxf(maxphase,absf(diff-roundf(diff)))
			last_data=data
			path+=d.length()
			winding+=absf(uv.y)
		check(ok,id+" Geometrie, Stärke, Seite "+str(i))
		if rear_lock:
			check(winding<.0001,id+" blockierter Hinterreifen")
			if mode=="kurve":check(finish_turn(list),id+" gekrümmte Spur")
		elif mode in ["nass","zurueck"]:
			var rolled=winding*TAU*b.motor.radius/8.
			check(absf(rolled-path)<.006,id+" abgewickelte Profillänge "+str([rolled,path]))
		if i==1:result=path
	check(seam<.00001 and maxphase<.00001,id+" Durchgängigkeit "+str([seam,maxphase]))
	sensor.pause()
	check(not sensor.writing.has(true),id+" Anhalten")
	return result

func finish_turn(data:Array)->bool:
	if data.is_empty():return false
	var edge:Vector2=data.front()[2]
	return absf(edge.angle_to(data.back()[3]))>.032
