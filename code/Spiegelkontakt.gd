extends RefCounted
# Federgelagerte Spiegel als eigene Kontaktkörper. Ein Streifen löst
# keinen Stoß an der Radaufhängung und keinen Kontakt am Stoßfänger aus.
const ARM=preload("res://code/Spiegelgelenk.gd")
const SCALE=ARM.SCALE
var circle=CircleShape2D.new()
var square=RectangleShape2D.new()
var obstacles=[]
var pool=[]
var pending=[]
var tap:=.0
var count:=0
var side:=-1
var current
var contact_frames:=0

class Block:
	var shape:Shape2D
	var from:Vector2
	var end:Vector2
	var offset:Vector2
	var pose:Transform2D
	var normal:=Vector2.ZERO
	var ink
	var mirror:=-1
	var angle:=.0
	var start_angle:=.0
	var radius:=.0
	var extent:=Vector2.ZERO
	var speed:=.0

func reset():
	current=null
	pending.clear()
	obstacles.clear()
	tap=.0
	count=0
	side=-1
	contact_frames=0
	for block in pool:block.ink=null

func select_block(point:Vector2,move:Vector2,shape:Shape2D,yaw:=.0):
	if obstacles.size()==pool.size():pool.append(Block.new())
	var target=pool[obstacles.size()]
	obstacles.append(target)
	target.from=point-move
	target.end=point
	target.shape=shape
	target.angle=yaw
	target.start_angle=yaw
	target.radius=.0
	target.ink=null
	target.mirror=-1
	return target

func fixed(b,box:Rect2,centre:Vector2,radius:float):
	var half=box.size*.5
	var p=box.get_center()
	var gap=(p-centre).abs()-half
	if gap.x>=radius or gap.y>=radius:return
	var r:float=b.k.circles.get(box,.0)
	if r>.0 and p.distance_squared_to(centre)>(radius+r)*(radius+r):return
	var block=select_block(p,Vector2.ZERO,circle if r>0. else square)
	block.radius=r
	block.extent=box.size

func collect(b,p:Vector2,radius:float,low:float,dt:float):
	obstacles.clear()
	var cell=Vector2i((p/b.CELL).floor())
	for id in b.grid.get(cell,[]):
		if id<b.k.heights.size() and b.k.heights[id]<low-.024:continue
		fixed(b,b.obstacles[id],p,radius)
	for rect in b.dynamic_boxes:fixed(b,rect,p,radius)
	for car in b.street_cars:
		if car==b.traffic.active or p.distance_squared_to(car.pos)>16.:continue
		var other=car.finish
		if not other or not other.wing.profile:continue
		var m=other.wing
		var side_axis=Vector2(-car.axis.y,car.axis.x)
		var walk:Vector2=car.velocity()*dt
		var yaw0:float=-car.yaw
		if car.slide_moved and car.slide_origin.distance_squared_to(car.pos)<4.:
			walk=car.pos-car.slide_origin
			yaw0=-car.slide_yaw
		elif not car.stationary and not car.interrupted and car.last_pos!=car.pos and car.last_pos.distance_squared_to(car.pos)<4.:
			walk=car.pos-car.last_pos
			yaw0=-car.last_yaw
		var gap:Vector2=p-car.pos+.5*walk
		var margin=radius+walk.length()*.5+absf(angle_difference(yaw0,-car.yaw))*2.2
		if absf(side_axis.dot(gap))<car.width+margin and absf(car.axis.dot(gap))<car.extent+margin:
			var block=select_block(car.pos,walk,m.profile.shell,-car.yaw)
			block.start_angle=yaw0
		if absf(car.axis.dot(gap)+m.profile.shaft.y)>m.profile.radius+margin:continue
		for i in 2:
			var at:Vector2=car.pos+m.hinge(i).rotated(-car.yaw)
			var near=margin+m.profile.radius
			if (at-.5*walk).distance_squared_to(p)>near*near:continue
			var block=select_block(car.pos,walk,m.profile.shape[i],-car.yaw)
			block.start_angle=yaw0
			block.ink=other
			block.mirror=i
			block.normal=car.axis

func blocked(m,i:int,pivot:Vector2,yaw:float,a:float,c)->bool:
	var s=-1. if i==0 else 1.
	var centre=pivot-Vector2(s*m.force_at(a),.0).rotated(yaw)
	var place=Transform2D(yaw+s*a,SCALE*(centre-c.offset))
	return m.profile.guard[i].collide(place,c.shape,c.pose)

# Den ersten freien Zustand an der Hinderniskante bestimmen. Nur nach
# einem wirklichen Treffer beginnt die Suche nach einem Ausweichwinkel.
func limit(m,i:int,pivot:Vector2,yaw:float,c,direction:float)->float:
	var low:float=m.angle[i]
	if direction*low<-.059 and absf(low)>.12:direction=signf(low)
	for j in 17:
		var high=clampf(low+direction*.117,-ARM.STOP,ARM.STOP)
		if not blocked(m,i,pivot,yaw,high,c):
			for n in 8:
				var x=.5*(low+high)
				if blocked(m,i,pivot,yaw,x,c):low=x
				else:high=x
			return high
		if absf(high)>=ARM.STOP:return high
		low=high
	return low

# Beim Kontakt zweier Spiegel reagiert das andere Gelenk noch in
# diesem Teilschritt. Beide Gehäuse drehen sich ab dem selben Zeitpunkt.
func couple(c,u:float,energy:float,delta:Vector2,dt:float):
	var other=c.ink.wing
	var j:int=c.mirror
	if other.cooldown[j]>.0:return
	if not c.ink in pending:
		pending.append(c.ink)
		other.prepare(.0)
	var back=1. if -c.normal.dot(delta)>=.0 else -1.
	other.strike(j,back,energy)
	if u>=1.:return
	other.track(j,u)
	var slices=maxi(1,ceili(432.*dt*(1.-u)))
	for n in slices:
		other.advance(j,dt*(1.-u)/slices)
		other.passage[j].append(other.angle[j])

func sample(b,m,i:int,dt:float,origin:Vector2,dest:Vector2,y0:float,y1:float):
	var hinge:Vector2=m.hinge(i)
	var start=origin+hinge.rotated(y0)
	var finish=dest+hinge.rotated(y1)
	var path=finish-start
	var radius:float=m.profile.radius+.5*path.length()+.015
	collect(b,(start+finish)*.5,radius,m.profile.low,dt)
	var step=path.length()
	for c in obstacles:
		var delta:Vector2=path-(c.end-c.from)
		step=maxf(step,delta.length())
		c.speed=delta.length()/maxf(dt,.00001)
		c.pose=Transform2D(c.angle,Vector2.ZERO)
	if obstacles.is_empty():
		m.advance(i,dt)
		return
	# Die nichtlineare Bewegung um die Ecke eines Pfostens braucht
	# auch zwischen zwei gezeichneten Bildern eine freie Kontur.
	var slices=clampi(maxi(ceili(dt*119.99),ceili(step/.011)),1,340)
	var line:PackedFloat32Array=m.passage[i]
	line.append(m.angle[i])
	for j in slices:
		var u=(j+1.)/slices
		var pivot=start.lerp(finish,u)
		var turn=lerp_angle(y0,y1,u)
		var before:float=m.angle[i]
		m.advance(i,dt/slices)
		for c in obstacles:
			if c.shape==circle:circle.radius=c.radius*SCALE
			elif c.shape==square:square.size=c.extent*SCALE
			c.offset=c.from.lerp(c.end,u)
			if c.mirror>=0:
				var peer=c.ink.wing
				var d=lerp_angle(c.start_angle,c.angle,u)
				var pose=Transform2D(d,Vector2.ZERO)*peer.cylinder(c.mirror,peer.read(c.mirror,u))
				c.offset+=pose.origin/SCALE
				c.pose=Transform2D(pose.get_rotation(),Vector2.ZERO)
			elif c.start_angle!=c.angle:c.pose=Transform2D(lerp_angle(c.start_angle,c.angle,u),Vector2.ZERO)
			if not blocked(m,i,pivot,turn,m.angle[i],c):continue
			contact_frames+=1
			var delta:Vector2=path-(c.end-c.from)
			var dir=delta.dot(Vector2.UP.rotated(turn))
			var sign_d=signf(before) if absf(before)>.085 else (-1. if dir<-.00001 else 1.)
			var free=limit(m,i,pivot,turn,c,sign_d)
			if c.speed>.094 and absf(before)<1.449 and absf(free-before)>.00091:
				var energy=.054+.946*smoothstep(.19,8.94,c.speed)
				m.strike(i,sign_d,energy)
				if c.ink and c.ink!=current:couple(c,u,energy,delta,dt)
			elif m.speed[i]*sign_d<.0:m.speed[i]=.0
			m.angle[i]=free
		line.append(m.angle[i])
	if line[0]==.0 and m.angle[i]==.0 and m.pulse==.0:line.clear()

func step(b,dt:float):
	if not b.traffic or not b.traffic.active or dt<=.0:return
	var car=b.traffic.active
	current=car.finish
	if not current or not current.wing.profile:return
	var m=current.wing
	m.prepare(dt)
	tap=.0
	for j in range(pending.size()-1,-1,-1):
		var other=pending[j]
		if other==current:
			pending.remove_at(j)
			continue
		var mate=other.wing
		mate.prepare(dt)
		for i in 2:mate.advance(i,dt)
		if not mate.moving():
			other.wing_pose(1.)
			pending.remove_at(j)
	if b.driving and absf(b.speed)>7.64:m.folded=false
	if not b.driving and not m.moving():
		if b.pos.distance_squared_to(b.car_pos)>400.:return
		var incoming=false
		for moving in b.street_cars:
			if moving.pos.distance_squared_to(b.car_pos)<26. and (moving.speed>.02 or not moving.drift.is_zero_approx()):
				incoming=true
				break
		if not incoming:return
	for i in 2:sample(b,m,i,dt,b.last_place,b.car_pos,-b.previous_angle,-b.car_angle)
	if m.pulse>.0:
		tap=m.pulse
		count+=1
		side=m.side

func render(b,alpha:float):
	if b.traffic and b.traffic.active:
		var finish=b.traffic.active.finish
		if finish and finish.wing.profile:finish.wing_pose(alpha)
	for other in pending:other.wing_pose(alpha)
