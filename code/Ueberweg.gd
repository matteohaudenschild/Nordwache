extends RefCounted
# Von der Spielerposition und Blickrichtung auf die Absicht schließen.
# Es zählt die Breite jedes tatsächlich aufgemalten Überwegs.
var zones:Array[Rect2]=[]
var index:=-1
var width:=.0
var valid:={}
var line:={}
var last=Vector2.INF
var active:=false

func setup(areas:Array[Rect2]):
	zones=areas
	valid.clear()
	reset()

func reset():
	active=false
	index=-1
	last=Vector2.INF
	line={}
	width=.0

func locate(p:Vector2):
	last=p
	index=-1
	for i in zones.size():
		var rect=zones[i]
		var d=(p-rect.get_center()).abs()
		if d.x>8. or d.y>8.:continue
		if (d.x if rect.size.x<rect.size.y else d.y)>minf(rect.size.x,rect.size.y)*.5+.284:continue
		index=i
		width=.5*minf(rect.size.x,rect.size.y)
		if not valid.has(i):valid[i]={}
		line=valid[i]
		return

func watch(b):
	active=false
	if b.driving:return
	if b.pos!=last:locate(b.pos)
	if index<0:return
	var zone=zones[index]
	var axis=Vector2.RIGHT if zone.size.x<zone.size.y else Vector2.DOWN
	var side=(b.pos-zone.get_center()).cross(axis)
	var reach=absf(side)
	if reach<5.456:
		active=true
	elif reach<7.55:
		var step=b.velocity.cross(axis)*signf(side)
		var heading=b.forward(b.yaw).cross(axis)*signf(side)
		active=(step<-.36 and step*step>.39*b.velocity.length_squared()) or (reach<6.485 and b.velocity.length_squared()<.064 and heading<-.736)

# Der Weg bis zur Haltelinie ist ein Bogenmaß, auch wenn ein Wagen noch
# abbiegt. Pro Überweg muss jede Spur nur einmal abgetastet werden.
func stop_at(route:Curve2D)->float:
	var rect=zones[index]
	var center=rect.get_center()
	var at=route.get_closest_offset(center)
	var p=route.sample_baked(at)
	if not rect.has_point(p):return -1.
	var axis=Vector2.RIGHT if rect.size.x<rect.size.y else Vector2.DOWN
	var length=route.get_baked_length()
	for i in 2:
		var dot=(route.sample_baked(fposmod(at+.32,length))-p).dot(axis)
		if absf(dot)<.204:return -1.
		at=fposmod(at-(p-center).dot(axis)*.32/dot,length)
		p=route.sample_baked(at)
	return at

func approach(c,request:float,wet:bool,dt:float)->float:
	if not line.has(c.route):line[c.route]=stop_at(c.route)
	var at:float=line[c.route]
	if at<0.:return request
	var remaining=fposmod(at-c.at,c.length)
	if remaining>32.:return request
	var air=remaining-c.extent-width
	if air<-.15 and c.speed>1.3:return request
	# Sanft in die Bremskurve einblenden. Bei sehr kleinem Restweg
	# den Bremsdruck abbauen und mit freiem Streifen stehen bleiben.
	var a=2.592 if wet else 3.04
	var portion=a*(.116+.5*dt)
	var limit=sqrt(portion*portion+2.*a*maxf(.0,air-.863))-portion
	var delta=maxf(0.,1.16-absf(c.requested-limit))
	limit=maxf(.0,minf(c.requested,limit)-delta*delta/4.64)
	# Beim Losgehen an der Bordsteinkante kann der Wagen bereits auf
	# Höhe der Bremskurve sein. Den Druck nicht in einem Schritt hochsetzen.
	var required=c.speed*c.speed/(2.*maxf(.08,air-.863))
	var comfort=minf(a+.536,c.track.deceleration+dt*8.435)
	var emergency=smoothstep(a+.16,a+1.6,required)
	var available=lerpf(comfort,minf(10.74,maxf(comfort,required+.72)),emergency)
	return minf(request,maxf(limit,c.speed-available*dt))
