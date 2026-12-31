extends SceneTree
const ROAD=preload("res://code/Fahrgrund.gd")
# Reifen direkt am animierten Modell messen. Ein falscher Drehsinn in der
# Hierarchie darf sich nicht hinter korrekten Werten im Fahrwerk verstecken.
var g
var b
var k
var t
var failed:=0
var passed:=0
var samples:=0

func _initialize():call_deferred("go")

func check(v:bool,msg:String):
	if v:passed+=1
	else:
		print("FEHLER ",msg)
		failed+=1

func go():
	g=load("res://code/Spiel.gd").new()
	g.test_only=true
	root.add_child(g)
	seed(875)
	b=g.b
	k=g.k
	t=g.s.traffic
	b.test_commands=true
	b.commands=Vector2.ZERO
	g.start(true)
	g._physics_process(1./60.)
	g.set_process(false)
	g.set_physics_process(false)
	k.detail_level=2
	var all=t.cars.duplicate()
	g.s.reserved.clear()
	t.enabled=true
	b.car_pos=Vector2(-1.,20.)
	for curve in [all[11].route,all[0].route]:
		t.lights.stops[curve]=[]
		b.pos=curve.get_point_position(0)-Vector2(10.,0.)
		for id in 5:
			var c=all.filter(func(o):return o.key==str(id))[0]
			var old_leader=c.leader
			t.cars=[c]
			c.leader=0
			c.route=curve
			c.length=curve.get_baked_length()
			for wet in [false,true]:
				k.wetter.regen=wet
				approach(c,curve)
			impact(c,curve)
			c.leader=old_leader
	t.cars=all
	check(passed==210 and samples>34000,"Ausreichend Messpunkte an allen Rädern")
	print("Spurtreue ",passed," bestanden · ",failed," Fehler · ",samples," Radmessungen")
	g.queue_free()
	await process_frame
	await process_frame
	quit(0 if failed==0 else 1)

func prepare(c,distance:float,speed:float):
	t.junctions.reset([])
	t.contact.reset()
	c.requested=speed
	c.speed=speed
	c.at=fposmod(distance,c.length)
	c.steering=0.
	c.stationary=false
	c.reset_motion()
	c.track.reset()
	c.collision_hold=0.
	c.lean=0.
	c.suspension=0.
	t.sample(c)
	c.last_yaw=c.yaw
	c.last_pos=c.pos
	c.model.visible=true

func rim(w:Node3D,i:int)->Vector2:
	var right=w.global_basis.x
	return Vector2(right.x,right.z)*(-1. if i<2 else 1.)

func spin(w:Node3D,i:int)->float:
	var right=rim(w,i)
	var up=w.global_basis.y
	return atan2(right.x*up.z-right.y*up.x,up.y)

func label(c,curve)->String:
	return str(c.key," ","rechts" if curve.get_point_position(0).x> -200. else "links"," nass" if k.wetter.regen else " trocken")

func approach(c,curve):
	var dt=1./60.
	prepare(c,-29.,9.12)
	var title=label(c,curve)
	var hubs=k.flotte.hubs[c.key]
	var middle=0
	var slide=0.
	var roll=0.
	var lift=0.
	var interp=0.
	var inner=0.
	var outer=0.
	var top=0.
	var slow=0.
	var start=-1.
	var dark=0
	var cross=0.
	var jump=0.
	var mark=0.
	var positions=[]
	var angles=[]
	var steer=[]
	for i in 560:
		var heading=c.yaw
		var v=c.speed
		t.run(dt)
		var dr=angle_difference(heading,c.yaw)
		if c.at<c.length-60.:
			cross=maxf(cross,absf(dr)*c.speed/dt)
			if mark==0.:mark=c.speed
			if c.at>17.:break
		var decel=(v-c.speed)/dt
		if decel>.45:
			if not c.braking:dark+=1
			if start<0.:start=c.length-c.at
			if c.at<c.length-60.:slow=maxf(slow,decel)
		top=maxf(top,decel)
		t.render_frame(.5)
		var half=[]
		for j in 4:
			var w=c.wheels[j]
			lift=maxf(lift,absf(w.global_position.y-hubs[j].y-ROAD.contact(b.plane(w.global_position))))
			half.append(spin(w,j))
		t.render_frame(1.)
		if i==0:
			for j in 4:
				var wheel=c.wheels[j]
				positions.append(b.plane(wheel.global_position))
				angles.append(spin(wheel,j))
				steer.append(rim(wheel,j))
			continue
		if absf(dr)/dt>.211:middle+=1
		for j in 4:
			var w=c.wheels[j]
			var p=b.plane(w.global_position)
			var angle=spin(w,j)
			var side=rim(w,j)
			var used=angle_difference(angles[j],angle)
			var vector=p-positions[j]
			var residual=absf(vector.dot(side.rotated(dr*.5)))/dt
			roll=maxf(roll,absf(used*(hubs[j].y-.006)+vector.length())/dt)
			slide=maxf(slide,residual)
			var contact=absf(w.global_position.y-hubs[j].y-ROAD.contact(b.plane(w.global_position)))
			lift=maxf(lift,contact)
			interp=maxf(interp,absf(angle_difference(lerp_angle(angles[j],angle,.5),half[j])))
			jump=maxf(jump,absf(steer[j].angle_to(side)+dr)/dt)
			if absf(dr)/dt>.211 and j%2==0:
				if (dr<0.)==(j>=2):inner+=absf(used)
				else:outer+=absf(used)
			samples+=1
			angles[j]=angle
			positions[j]=p
			steer[j]=side
	print("%s  Quer %.3f  Rollen %.3f  Höhe %.2f mm  Außen/innen %.3f  Bremse %.2f m %.2f m/s²  Lenken %.1f°/s  Eintritt %.2f" % [title,slide,roll,lift*1000.,outer/maxf(.0001,inner),start,top,rad_to_deg(jump),mark])
	check(middle>80 and inner>0. and outer>inner*1.12,"Bogenlängen "+title)
	check(slide<.01 and roll<.01,"Lenkung und Drehweg "+title)
	check(lift<.001,"Aufstand "+title)
	check(interp<.00003,"Zwischenbild "+title)
	check(top<2.6 and start>14. and slow<.12,"Vorausschauendes Bremsen "+title)
	check(dark==0,"Bremslichter "+title)
	check(rad_to_deg(jump)<44.,"Lenkgeschwindigkeit "+title)
	check(cross>1.9 and cross<(2.67 if k.wetter.regen else 3.64),"Kurvengeschwindigkeit "+title)

func impact(c,curve):
	var dt=1./60.
	prepare(c,-4.,3.7)
	for i in 134:t.run(dt)
	var title=label(c,curve)
	var velocity=(c.pos-c.last_pos)/dt
	var angular=angle_difference(c.yaw,c.last_yaw)/dt
	var turn=.127
	var push=Vector2(.44,-.13)
	var start=spin(c.wheels[0],0)
	check(absf(angular)>.23 and absf(velocity.cross(c.axis))>.23,"Stoß während Kurvenfahrt "+title)
	t.contact.shove(c,push,turn)
	check(c.drift.distance_to(velocity+push)<.003,"Bahngeschwindigkeit beim Aufprall "+title)
	check(absf(c.spin-angular-turn)<.0002,"Drehmoment beim Aufprall "+title)
	t.run(dt)
	t.render_frame(1.)
	check(absf(angle_difference(start,spin(c.wheels[0],0)))>.04,"Rollt beim Ausbrechen "+title)
	for i in 150:t.run(dt)
	check(c.stopped() and not c in t.contact.loose,"Stillstand nach dem Stoß "+title)
