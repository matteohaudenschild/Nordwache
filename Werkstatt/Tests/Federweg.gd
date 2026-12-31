extends SceneTree
# Definierte Lastwechsel und ein kurzer Stoß am linken Vorderrad.
# Bewegung am Aufbau, Radnaben und Anschlagkräfte getrennt auswerten.
const SPRING=preload("res://code/Federweg.gd")
var passed:=0
var failed:=0
var samples:=0
var peak:=.0
var thud:=.0
var b
var traffic
var k
var worst:=.0
var swivel:=.0
func _initialize():call_deferred("go")
func check(ok:bool,msg:String):
	if ok:passed+=1
	else:
		failed+=1
		if failed<15:print("FEHLER ",msg)

func run(key:String,rate:int,sign_d:float)->Vector3:
	var prefix=key+" "+str(rate)+" Seite "+str(int(sign_d))+" "
	b.select_car(key)
	var hubs=k.flotte.hubs[key]
	var m=b.motor
	m.reset()
	var rest=-.0224
	m.heave=rest
	m.hub_shift.fill(rest)
	m.rest.fill(rest)
	var sat=.0
	var deep=.0
	var width=.0
	var nose=.0
	var asym=.0
	var bad=.0
	var pivot=.0
	var hang=.0
	var stop_load=.0
	var high=.0
	var pieces=ceili(119.99/rate)
	var dt=1./(rate*pieces)
	for tick in rate*5:
		var old=Vector3(m.pitch,m.heave,m.roll)
		for j in 4:b.previous_lift[j]=m.hub_shift[j]
		for part in pieces:
			var u=(tick*pieces+part)*dt
			m.longitudinal_g=-.979*smoothstep(.04,.25,u)*(1.-smoothstep(1.47,1.66,u))+.614*smoothstep(2.18,2.52,u)*(1.-smoothstep(2.83,3.04,u))
			m.lateral_g=sign_d*(.701*smoothstep(.86,1.14,u)-1.672*smoothstep(1.56,1.99,u)+.971*smoothstep(2.63,2.87,u))
			for j in 4:
				var entry=1.293+(.265 if j%2==1 else .0)
				var h=rest
				if (j<2)==(sign_d>.0):
					h+=.036*(smoothstep(entry,entry+.076,u)-smoothstep(entry+.293,entry+.422,u))
				m.vertical_rate[j]=clampf((h-m.hub_shift[j])/dt,-.45,.45)
				m.hub_shift[j]=h
			if u>=2.93 and u<2.93+dt:
				m.roll_speed+=sign_d*.425
				m.pitch_speed-=.582
				m.heave_speed+=.27
			m.suspension(dt,13.7)
			if u<.8:asym=maxf(asym,absf(m.roll))
			if u>.4 and u<.8:nose=maxf(nose,-m.pitch)
			if u>1.8:width=maxf(width,-m.roll*sign_d)
			sat=maxf(sat,m.stopper.receipt)
			if u>.56 and u<.78:stop_load=maxf(stop_load,m.stopper.receipt)
			var pose=Vector3(m.pitch,m.heave,m.roll)
			for j in 4:
				var hub:Vector3=hubs[j]
				var stroke=m.hub_shift[j]-pose.dot(Vector3(-hub.z,1.,hub.x))
				deep=maxf(deep,stroke)
				hang=maxf(hang,-stroke)
				samples+=1
			high=maxf(high,absf(m.heave_speed))
		for f in [.25,.5,.75,1.]:
			var tilt=old.lerp(Vector3(m.pitch,m.heave,m.roll),f)
			b.interpolate_car(f,tilt)
			var shell:Transform3D=b.body_shell.transform
			var axis=Vector3.UP*m.axle_height[0]
			pivot=maxf(pivot,(shell*axis).distance_to(axis+Vector3.UP*tilt.y))
			for i in 4:
				var hub:Vector3=hubs[i]
				var point=b.wheels[i].position
				var wheel:Vector3=shell.affine_inverse()*point
				var local=lerpf(b.previous_lift[i],m.hub_shift[i],f)
				bad=maxf(bad,point.distance_to(hub+Vector3.UP*local))
				swivel=maxf(swivel,Vector2(wheel.x-hub.x,wheel.z-hub.z).length())
				samples+=1
	check(asym<.00002,prefix+"kein Wanken bei gerader Bremsung "+str(asym))
	check(nose>.016 and nose<.065,prefix+"Bremsnicken "+str(nose))
	check(width>.021 and width<.093,prefix+"Wankwinkel "+str(width))
	check(deep>.813*m.stopper.limit and deep<=m.stopper.limit+.000012,prefix+"Einfedern "+str(deep))
	check(hang>.021 and hang<=m.stopper.droop+.00019,prefix+"Ausfedern "+str(hang))
	check(sat>.069 and stop_load<.026,prefix+"nur kurzzeitiger Anschlag "+str([sat,stop_load]))
	check(high<.85 and absf(m.heave-rest)<.0001 and absf(m.roll)+absf(m.pitch)<.0001,prefix+"Abklingen "+str([high,m.heave-rest,m.roll,m.pitch]))
	check(pivot<.000002 and bad<.000002,prefix+"Radstand und Drehachse "+str([pivot,bad]))
	thud=maxf(thud,sat)
	peak=maxf(peak,deep/m.stopper.limit)
	worst=maxf(worst,pivot)
	if rate==60 and sign_d>0.:print(key,"   %.2f / %.2f mm · Nicken %.2f° · Wanken %.2f° · Stoß %.3f"%[deep*1000.,hang*1000.,rad_to_deg(nose),rad_to_deg(width),sat])
	return Vector3(deep,nose,width)

func passive(key:String):
	var car=traffic.cars.filter(func(c):return c.key==key)[0]
	traffic.detail_for(car,4.,1./60.)
	var hubs=k.flotte.hubs[key]
	var err=.0
	var excess=.0
	for heading in [-3.02,-.58,.81,2.4]:
		var pos=Vector2(12.,20.31)
		car.model.rotation.y=heading
		for hit in range(-12,13):
			car.suspension=-minf(.046,absf(hit)*.0052)
			car.lean=clampf(hit*.012,-.107,.107)
			car.track.present(car,.25,pos)
			var first=car.model.transform
			car.track.present(car,.25,pos)
			check(first.is_equal_approx(car.model.transform),key+" stabiler Achspunkt")
			for i in 4:
				var p:Vector3=hubs[i]
				var point=Vector3(pos.x,0.,pos.y)+(p+Vector3.UP*car.track.contact[i]).rotated(Vector3.UP,heading)
				var wheel=car.wheels[i]
				err=maxf(err,point.distance_to(wheel.global_position))
				excess=maxf(excess,wheel.position.y-p.y-SPRING.COMPRESSION[key])
				samples+=1
	check(err<.00003,key+" Radmittelpunkt bei Kontakt "+str(err))
	check(excess<.00033,key+" Lastgrenze Verkehr "+str(excess))

func go():
	var g=load("res://code/Spiel.gd").new()
	g.test_only=true
	root.add_child(g)
	seed(443)
	g.start(true)
	b=g.b
	k=g.k
	traffic=g.s.traffic
	b.test_commands=true
	b.enter()
	b.cockpit=false
	for key in ["dienst","0","1","2","3","4"]:
		var reference=run(key,120,1.)
		for rate in [30,60,144]:
			for side in [-1.,1.]:
				var state=run(key,rate,side)
				check(state.distance_to(reference)<.003,key+" Achssymmetrie und Zeitschritt "+str([reference,state]))
		if key!="dienst":passive(key)
	print(samples," Achsproben · Ausschlag %.4f · Impuls %.4f · Drehfehler %.6f mm · horizontal %.2f mm"%[peak,thud,worst*1e3,swivel*1e3])
	print("Federweg ",passed," bestanden · ",failed," Fehler")
	g.queue_free()
	await process_frame
	await process_frame
	quit(1 if failed>0 else 0)
