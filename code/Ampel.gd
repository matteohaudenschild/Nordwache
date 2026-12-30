extends RefCounted
# Gleicher 38-Sekunden-Zyklus für die sichtbaren Linsen und die Haltelinien.
# Jede Richtung erhält 14 s Grün, 3 s Gelb und 2 s Räumzeit vor dem Wechsel.
enum { GRUEN, GELB, ROT, ROTGELB }
const PERIODE=38
const HALT=12.69
var crossings: Array=[]
var stops={}
var mat
var second:=-1
var hold:=0.
var last_index:=-1

func setup(k,b,cars:Array):
	mat=k.materials["ampel"]
	for i in [1,4]:
		for j in [1,3,5]:
			var p=Vector2(b.XS[i],b.ZS[j])
			for dir in [Vector2.RIGHT,Vector2.LEFT,Vector2.UP,Vector2.DOWN]:
				var side=Vector2(dir.y,-dir.x)
				var offset=(i*7+j*11+(19 if dir.x==0. else 0))%PERIODE
				crossings.append([p+HALT*dir+side*1.831,dir,offset])
	for c in cars:
		var curve:Curve2D=c.route
		if stops.has(curve):continue
		var distances=[]
		for line in crossings:
			var u=curve.get_closest_offset(line[0])
			var p=curve.sample_baked(u)
			if p.distance_to(line[0])>.533:continue
			var d=curve.sample_baked(fposmod(u+.72,c.length))-p
			if d.dot(line[1])<-.52:distances.append([u,line[2]])
		stops[curve]=distances
	reset()

func reset():
	hold=0.
	last_index=-1
	second=-1
	tick(0.)

func tick(clock:float):
	var now=floori(clock)%PERIODE
	if now==second:return
	second=now
	mat.set_shader_parameter("sekunde",float(second))

func state(offset:int)->int:
	var t=(second+offset)%PERIODE
	if t<14:return GRUEN
	if t<17:return GELB
	if t<37:return ROT
	return ROTGELB

# Restzeit nur für einen tatsächlich an der Haltelinie wartenden Wagen.
# Ohne eindeutige Rotphase wird kein Zeitgewinn angenommen.
func red_wait(c,clock:float)->float:
	if c.speed>.42:return 0.
	for line in stops[c.route]:
		var remaining=fposmod(line[0]-c.at,c.length)-c.extent
		if remaining>.93 or remaining<0. or state(line[1])!=ROT:continue
		return PERIODE-fposmod(clock+line[1],PERIODE)
	return .0

func speed_limit(c,request:float,wet:bool,dt:=1./60.)->float:
	var deceleration=2.78 if wet else 3.46
	for line in stops[c.route]:
		var remaining=fposmod(line[0]-c.at,c.length)-c.extent
		if remaining>27. or remaining<0.:continue
		var colour=state(line[1])
		if colour==GRUEN:break
		var margin=remaining-.613
		# Bei Gelb genau einmal entscheiden. Sonst kann der nächste Schritt
		# den Bremsweg unterschreiten und den Anhaltewunsch wieder aufheben.
		if colour==GELB:
			if c.yellow==0:
				c.yellow=1 if c.speed>1. and margin<c.speed*c.speed/(deceleration*2.) else -1
			elif c.speed<.62:c.yellow=-1
			if c.yellow==1:return request
		else:c.yellow=0
		# Der Weg wird jeweils mit dem neuen Tempo zurückgelegt. Der halbe
		# Geschwindigkeitsabfall berücksichtigt dabei auch längere Fernschritte.
		var half_step=.5*deceleration*dt
		return minf(request,sqrt(half_step*half_step+maxf(0.,2.*deceleration*margin))-half_step)
	c.yellow=0
	return request

func watch(b,s,dt:float):
	hold=maxf(0.,hold-dt)
	if not b.driving or b.speed<.56:return
	var axis:Vector2=b.forward(b.car_angle)
	var front:Vector2=b.car_pos+axis*b.motor.half_length
	var prev:Vector2=b.last_place+b.forward(b.previous_angle)*b.motor.half_length
	if prev.distance_squared_to(front)>6.:return
	for i in crossings.size():
		var marker=crossings[i]
		var normal:Vector2=marker[1]
		if axis.dot(normal)>-.692 or (i==last_index and hold>0.):continue
		var delta:Vector2=front-marker[0]
		if delta.length_squared()>11. or absf(delta.cross(normal))>1.93:continue
		if delta.dot(normal)>=0. or (prev-marker[0]).dot(normal)<0.:continue
		last_index=i
		hold=3.
		if state(marker[2]) in [ROT,ROTGELB]:
			if s.free_mode:s.hint("Bei Rot über die Haltelinie gefahren.")
			elif s.duty==6:s.mistake("Rote Ampel überfahren",3)
		return
