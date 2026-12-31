extends RefCounted
# In der Draufsicht beschreibt eine drehende, an den Enden gerundete
# Platte die volle Tür. Die Achse verläuft vom Scharnier zur Schlossseite.
const ARM=preload("res://code/Spiegelgelenk.gd")
const SCALE=ARM.SCALE
const CONTACT=preload("res://code/Kontakt.gd")
const LENGTH=[1.242,1.237,1.143,1.182,.853]
const THICK=[.09,.088,.071,.092,.063]
const LOWER=[.289,.281,.321,.424,.503]
const LIMIT=[1.125,1.123,1.112,1.112,1.157]
const ROUND=Vector2(.031,.031)
const INSET=[.071,.067,.041,.067,.033]
var car
var model:=0
var side:=-1.
var arm:=Vector2.ZERO
var normal:=Vector2.ZERO
var centre:=Vector2.ZERO
var pivot:=Vector2.ZERO
var mirror:=Vector2.ZERO
var wing_angle:=Transform2D.IDENTITY
var cover:ConvexPolygonShape2D
var outer:=.0
var height:=.0
var disc=CircleShape2D.new()
var wall=RectangleShape2D.new()
var lens_bit:=0
var edge:=Vector2.ZERO
var forwards:=Vector2.UP
var lateral:=Vector2.LEFT
var length:=.0
var width:=.0
var angle:=.0

func base(b,c,direction:float):
	car=c
	model=0 if c.key=="dienst" else int(c.key)
	side=direction
	lens_bit=int(side>.0)
	var profile=c.finish.wing.profile
	cover=profile.guard[lens_bit]
	outer=profile.radius+.006
	height=profile.low-.024
	length=LENGTH[model]*.5
	width=THICK[model]
	var own:bool=c==b.traffic.active
	var at:Vector2=b.car_pos if own else c.pos
	forwards=b.forward(b.car_angle) if own else c.axis
	lateral=Vector2(-forwards.y,forwards.x)*direction
	var axis:Vector2=c.finish.joint
	pivot=at+lateral*axis.x-forwards*axis.y

func pose(turn:float):
	angle=turn
	var si=sin(turn)
	var co=cos(turn)
	arm=lateral*si-forwards*co
	normal=lateral*co+forwards*si
	centre=pivot+arm*length-normal*INSET[model]
	edge=centre+arm*length
	# Derselbe Verbund wie im Lackshader. Der Spiegel sitzt auf
	# dem schwenkenden Blatt und kann zusätzlich eingeklappt sein.
	var m=car.finish.wing
	var joint=m.cylinder(lens_bit,m.angle[lens_bit])
	var link:Vector2=car.finish.joint
	var rotate=Transform2D(normal*side,arm,Vector2.ZERO)
	mirror=pivot+rotate*(joint.origin/SCALE-Vector2(link.x*side,link.y))
	wing_angle=rotate*Transform2D(joint.get_rotation(),Vector2.ZERO)

func meets(shape:Shape2D,p:Vector2,body:=Transform2D.IDENTITY)->bool:
	var tf=wing_angle
	tf.origin=(mirror-p)*SCALE
	return cover.collide(tf,shape,body)

func at_glass(p:Vector2,r:float)->bool:
	if p.distance_squared_to(mirror)>(r+outer)*(r+outer):return false
	disc.radius=r*SCALE
	return meets(disc,p)

func near(p:Vector2,radius:float)->bool:
	return CONTACT.near_body(p-centre,arm,width,length,ROUND,radius) or at_glass(p,radius)

func vehicle(other,p:Vector2,axis:Vector2,w:float,l:float,radii:Vector2)->bool:
	if against(p,axis,w,l,radii):return true
	if mirror.distance_squared_to(p)>15. and p.distance_squared_to(centre)>21.:return false
	var body=other.finish.wing
	var rot=Transform2D(Vector2(-axis.y,axis.x),-axis,Vector2.ZERO)
	if meets(body.profile.shell,p,rot):return true
	# Auch der Spiegel des parkenden Nachbarn kann im Weg stehen.
	for j in 2:
		var frame=rot*body.cylinder(j,body.angle[j])
		var at=p+frame.origin/SCALE
		frame.origin=Vector2.ZERO
		var r=body.profile.radius
		if at.distance_squared_to(mirror)<(outer+r)*(outer+r) and meets(body.profile.shape[j],at,frame):return true
		if at.distance_squared_to(centre)>(length+r+width)*(length+r+width):continue
		wall.size=Vector2(2.*width,2.*length)*SCALE
		var plate=Transform2D(normal*side,arm,(centre-at)*SCALE)
		if wall.collide(plate,body.profile.shape[j],frame):return true
	return false

func against(p:Vector2,axis:Vector2,w:float,l:float,radii:Vector2)->bool:
	var span=maxf(w,l)+minf(w,l)+length+width
	if centre.distance_squared_to(p)>span*span:return false
	return CONTACT.manifold(centre-p,normal,arm,width,length,Vector2(-axis.y,axis.x),axis,w,l,ROUND,radii).z>.0

func rect(b,box:Rect2,top:=INF)->bool:
	var c=box.get_center()
	var r:float=b.k.circles.get(box,.0)
	if r>.0:
		if CONTACT.near_body(c-centre,arm,width,length,ROUND,r):return true
		return top>=height and at_glass(c,r)
	if against(c,Vector2.UP,box.size.x*.5,box.size.y*.5,Vector2.ZERO):return true
	if top<height or not box.grow(outer).has_point(mirror):return false
	wall.size=box.size*SCALE
	return meets(wall,c)

func collision(b,player:=true,forecast:=.0)->int:
	# Nicht den eigenen Wagen als Hindernis zählen. Unterhalb des
	# unteren Falzes darf der Randstein unter dem Türblatt liegen.
	if player and not b.driving and near(b.pos,.284):return 2
	var cell=Vector2i((centre/b.CELL).floor())
	for id in b.grid.get(cell,[]):
		var box:Rect2=b.obstacles[id]
		var top:float=b.k.heights[id] if id<b.k.heights.size() else INF
		if top>=LOWER[model]-.026 and rect(b,box,top):return 1
	for box in b.dynamic_boxes:
		if rect(b,box):return 1
	if near(b.guest_pos,.283):return 1
	for walker in b.walkers:
		if near(walker,.277):return 1
	if car!=b.traffic.active and vehicle(b.traffic.active,b.car_pos,b.forward(b.car_angle),b.motor.half_width,b.motor.half_length,b.motor.radii):return 1
	for other in b.street_cars:
		if other==car:continue
		var point:Vector2=other.pos
		if forecast>.0 and not other.stationary and other.speed>.0:
			point=Geometry2D.get_closest_point_to_segment(centre,point,point+other.axis*other.speed*forecast)
		if vehicle(other,point,other.axis,other.width,other.extent,other.radii):return 1
	return 0

func cast(sweep):
	if angle<=.001:return
	sweep.cast(centre,normal,arm,width,length,ROUND)
	if mirror.distance_squared_to(sweep.origin)>1.65:return
	var box=cover.get_rect()
	var pos=mirror+wing_angle*(box.get_center()/SCALE)
	var r=minf(box.size.x,box.size.y)*.37/SCALE
	sweep.cast(pos,wing_angle.x,wing_angle.y,box.size.x*.5/SCALE,box.size.y*.5/SCALE,Vector2(r,r))

# Vorschub begrenzen und zwischen dem letzten freien und dem ersten
# blockierten Winkel auf unter einen Millimeter an der Türkante verfeinern.
func allowed(b,goal:float,player:=true,forecast:=.0)->float:
	var start=angle
	var delta=goal-start
	var count=maxi(1,ceili(absf(delta)*length*2./.049))
	for j in count:
		var low=angle
		var high=start+delta*float(j+1)/count
		pose(high)
		if collision(b,player,forecast)==0:continue
		for h in 7:
			var current=lerpf(low,high,.5)
			pose(current)
			if collision(b,player,forecast)!=0:high=current
			else:low=current
		pose(low)
		break
	return angle
