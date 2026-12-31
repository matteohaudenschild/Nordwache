extends SceneTree
# Kontakttest eines Fußgängers gegen das gerundete Blech in Weltkoordinaten.
const FOOT=preload("res://code/Fussweg.gd")
const C=preload("res://code/Kontakt.gd")
const F=preload("res://code/Fahrwerk.gd")
const R=FOOT.RADIUS
var s=FOOT.new()
var checks=0
var bad=0
var rays=0
var samples=0
var max_gap=.0
var rng=RandomNumberGenerator.new()
func _initialize():call_deferred("go")
func check(v:bool,what:String):
	checks+=1
	if not v:
		bad+=1
		if bad<8:print("FEHLER ",what)
func corner(key:String):
	var spec=F.MODES[key]
	var w=spec[1]
	var l=spec[2]
	var r=F.RADII[key]
	var center=Vector2(7.43,20.11)
	var misses=0
	var deviation=.0
	var angle=.0
	for i in 4000:
		var side=Vector2.RIGHT.rotated(rng.randf_range(-PI,PI))
		var axis=side.orthogonal()
		var n=Vector2.RIGHT.rotated(rng.randf_range(-PI,PI))
		var tip=C.corner(side,axis,w,l,r,n)
		var point=center+tip+n*((r.x if n.dot(axis)>0. else r.y)+R)
		var part=rng.randf_range(.01,.99)
		s.travel=n.orthogonal()*rng.randf_range(-.37,.37)-n*rng.randf_range(.023,.44)
		s.origin=point-s.travel*part
		s.closest=1.00001
		s.normal=Vector2.ZERO
		s.overlap=.0
		s.cast(center,side,axis,w,l,r)
		rays+=1
		if s.closest>1.:
			misses+=1
			continue
		var at=s.origin+s.travel*s.closest
		deviation=maxf(deviation,at.distance_to(point))
		angle=maxf(angle,n.distance_to(s.normal))
	print("%s · Fehlt %d · Streuung %.5f mm · Richtungsabweichung %.6f"%[key,misses,deviation*1000,angle])
	check(misses==0 and deviation<.00012 and angle<.0004,key+" Eckbögen")
func passage(b,key:String,rate:float,yaw:float,signum:float)->Vector2:
	b.car_angle=yaw
	b.car_pos=Vector2(8.,20.)
	b.dynamic_boxes.clear()
	b.street_cars.clear()
	b.select_car(key)
	var m=b.motor
	var n=b.right(yaw)*signum
	var axis=b.forward(yaw)
	var along=3.547
	var toward=4.62
	b.pos=b.car_pos+n*(m.half_width+R+.087)-axis*1.14
	var origin=b.pos
	var drift=.0
	var height=.0
	var gap=.0
	var steps=0
	for j in roundi(rate*.6):
		b.velocity=axis*along-n*toward
		b.stride_path.advance(b,1./rate)
		var d=b.pos-b.car_pos
		gap=d.dot(n)-m.half_width-R
		if j>rate*.024:
			steps+=1
			max_gap=maxf(max_gap,absf(gap))
			height=maxf(height,absf(gap-FOOT.SKIN))
			drift=maxf(drift,absf((b.pos-origin).dot(axis)-along*(j+1.)/rate))
			if not b.space(b.pos,R):height=INF
		samples+=1
	check(height<.000024 and steps>rate*.44 and drift<.00023,key+" glatte Flanke "+str([rate,yaw,signum,height,drift]))
	return Vector2((b.pos-origin).dot(axis),gap)
func fence(b):
	b.car_pos=Vector2(13.,20.)
	b.pos=Vector2(4.,8.)
	b.dynamic_boxes.clear()
	b.dynamic_boxes.append(Rect2(3.43,8.48,4.,.012))
	b.velocity=Vector2(1.37,6.21)
	b.stride_path.advance(b,.42)
	check(absf(b.pos.y-(8.48-R-FOOT.SKIN))<.0001 and absf(b.pos.x-4.-.42*1.37)<.0001,"Dünnes Tor")
	b.dynamic_boxes.append(Rect2(5.,7.,.043,3.))
	b.velocity=Vector2(3.,3.)
	b.stride_path.advance(b,.3)
	check(b.velocity.is_zero_approx() and b.space(b.pos,R) and absf(b.pos.x-5.+R)<.001,"Innenecke")
	b.dynamic_boxes.clear()
	b.pos=Vector2(1.5,118.)
	b.velocity=Vector2(0.,6.)
	b.stride_path.advance(b,.45)
	check(b.pos.y>118.48 and b.pos.y<118.499 and b.space(b.pos,R),"Ufer")
	b.pos=Vector2(33.,118.)
	b.velocity=Vector2(0.,6.)
	b.stride_path.advance(b,.45)
	check(b.pos.y>120.69 and b.space(b.pos,R),"Brücke")
	b.pos=Vector2(230.66,88.)
	b.velocity=Vector2(6.,1.)
	b.stride_path.advance(b,.18)
	check(absf(b.pos.x-231.+R)<.001 and b.space(b.pos,R),"Stadtgrenze")
func go():
	rng.seed=1234
	var game=load("res://code/Spiel.gd").new()
	game.test_only=true
	root.add_child(game)
	game.start(true)
	var b=game.b
	b.guest_pos=Vector2(500.,500.)
	b.grid.clear()
	for key in F.MODES:
		corner(key)
		for a in [0.,PI*.5,.485,-.93,2.01,-2.61]:
			for side in [-1.,1.]:
				var aim=passage(b,key,120.,a,side)
				for rate in [30.,60.,90.]:
					var result=passage(b,key,rate,a,side)
					check(aim.distance_to(result)<.0003,key+" Takt")
	fence(b)
	print("%d Eckpunkte · %d Schritte · Wandabstand max. %.4f mm"%[rays,samples,max_gap*1000.])
	print("Fussweg ",checks-bad," bestanden · ",bad," Fehler")
	game.queue_free()
	await process_frame
	await process_frame
	quit(0 if bad==0 else 1)
