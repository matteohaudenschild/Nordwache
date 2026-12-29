extends SceneTree
var g
var b
var s
var fails:int=0
var passes:int=0
func _initialize():
	call_deferred("go")
func check(v:bool,msg:String):
	if v:passes+=1
	else:
		print("FEHLER ",msg)
		fails+=1
func stage(pos:Vector2,angle:float,mps:=0.,wet:=false):
	b.reset()
	b.free_mode=true
	b.k.wetter.regen=wet
	b.car_pos=pos
	b.car_angle=angle
	b.enter()
	b.handbrake=false
	b.commands=Vector2.ZERO
	b.speed=mps
	s.traffic.refresh(b.car_pos,true)
var t
const K=preload("res://code/Kontakt.gd")
func go():
	g=load("res://code/Spiel.gd").new()
	g.test_only=true
	root.add_child(g)
	seed(78)
	b=g.b
	s=g.s
	t=s.traffic
	b.test_commands=true
	b.commands=Vector2.ZERO
	var side_dist=[]
	var parked_dist=[]
	for rate in [60.,30.,120.]:
		for side in [0.,PI*.25,PI*.5]:
			var dry=rear(rate,side)
			var hand=rear(rate,side,false,true)
			var wet=rear(rate,side,true)
			var parking=rear(rate,side,false,false,true)
			check(wet>dry and hand<=dry+.01,"Haftung und Bremse")
			if side==PI*.5:
				side_dist.append(dry)
				parked_dist.append(parking)
	for group in [side_dist,parked_dist]:
		check(group.max()-group.min()<.01,"Seitliches Gleiten bei verschiedenen Taktfrequenzen")
	print("Fremdstoß ",passes," bestanden · ",fails," Fehler")
	g.queue_free()
	await process_frame
	await process_frame
	quit(0 if fails==0 else 1)
func rear(rate:float,dir:float,wet:=false,hold:=false,parked:=false)->float:
	g.start(true)
	stage(Vector2(-4.,20.87),-PI*.5+dir,0.,wet)
	b.handbrake=hold
	if parked:
		check(b.leave()=="","Platz zum Aussteigen")
		b.pos=Vector2(1.7,14.)
	var a=t.lots[8]
	a.align(Vector2(-10.,20.87),-PI*.5)
	t.rebuild()
	t.refresh(b.car_pos,true)
	var energy=a.mass*.5*144.
	t.contact.shove(a,Vector2(12.,0.),0.)
	var deep=0.
	var contact=false
	var peak=0.
	var worst=.0
	var moved=false
	var missed=false
	var grip_peak=0.
	var start=b.car_pos
	for i in roundi(2.4*rate):
		t.refresh(b.car_pos)
		b.step(1./rate)
		if parked:
			t.run(1./rate)
			if not t.active.stopped():
				moved=true
				missed=missed or t.switch_to(t.active)
		if b.collided:contact=true
		var m=b.motor
		var kinetic=.5*m.mass*(b.speed*b.speed+m.lateral*m.lateral+m.inertia*m.angular*m.angular)
		if parked:
			kinetic=.5*t.active.mass*(t.active.drift.length_squared()+t.active.spin*t.active.spin*t.active.moment)
		grip_peak=maxf(grip_peak,m.slide)
		kinetic+=.5*a.mass*(a.drift.length_squared()+a.spin*a.spin*a.moment)
		worst=maxf(worst,kinetic-energy)
		peak=maxf(peak,t.active.drift.length() if parked else Vector2(b.speed,m.lateral).length())
		var hit=K.manifold(b.car_pos-a.pos,b.right(b.car_angle),b.forward(b.car_angle),m.half_width,m.half_length,b.right(a.yaw),a.axis,a.width,a.extent,m.radii,a.radii)
		deep=maxf(deep,hit.z)
	var dist=b.car_pos.distance_to(start)
	var label="Parken" if parked else ("Regen" if wet else ("Bremse" if hold else "Rollen"))
	print("%d/%d %s · Überlappung %.4f, max %.2f m/s Weg %.3f Energie+ %.1f" % [rate,roundi(rad_to_deg(dir)),label,deep,peak,dist,worst])
	if parked:
		check(moved and not missed,"Einstieg erst nach Stillstand")
		check(t.active.stopped() and t.switch_to(t.active),"Wieder einsteigen")
		check(b.plane(b.car.position).distance_to(b.car_pos)<.002,"Parkposition stimmt")
	else:
		check(contact,"Fremdimpuls")
		if dir==PI*.5:check(grip_peak>.097 and not b.motor.skid_after_hit,"Reifen greifen wieder")
	check(deep<.012,"Getrennt")
	check(worst<.5,"Kein Energiezuwachs")
	check(peak>.9,"Bewegung nach Stoß")
	return dist
