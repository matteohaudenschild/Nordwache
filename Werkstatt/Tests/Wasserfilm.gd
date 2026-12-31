extends SceneTree
# Reifenwasser, Nässe und Rollspuren aus dem tatsächlichen Bildmaterial.
const ROAD=preload("res://code/Fahrgrund.gd")
const SFX=preload("res://code/Funk.gd")
var b
var errors=0
var checks=0
var original:PackedByteArray
func _initialize():call_deferred("go")
func check(ok:bool,msg:String):
	checks+=1
	if not ok:
		errors+=1
		if errors<10:print("FEHLER ",msg)
func compare():
	var wear=FileAccess.get_file_as_bytes("res://art/licht.nord")
	var abrasion=FileAccess.get_file_as_bytes("res://art/abrieb.nord")
	var worst=.0
	var bottom=1.
	var top=.0
	var count=0
	for k in 130:
		var col=687+(k*37)%564
		var row=1003+(k*11)%10
		var p=Vector2((col+.5)*.25-256.,(row+.5)*.25-231.)
		var h=ROAD.level(p)
		if h>-.012:continue
		var wet=ROAD.pool(p)
		var pattern=.0
		var r=wear[4*(2048*row+col)+2]/255.
		for u in 16:
			for v in 16:
				var x=(col*16+u)%1024
				var z=posmod((row-924)*16+v,1024)
				var a=(1024*z+x)*4
				pattern+=smoothstep(.499,.685,(abrasion[a+2]-.34*abrasion[a+1])/255.-.065*r)
		worst=maxf(worst,absf(wet-pattern/256.))
		bottom=minf(bottom,wet)
		top=maxf(top,wet)
		count+=1
	print("%d Straßenproben · Pfützen %.3f – %.3f · Abweichung %.4f"%[count,bottom,top,worst])
	check(top>.84 and bottom<.04 and count>92,"Beide Oberflächen")
	check(worst<.021,"Wasserkarte entspricht dem Material")
func go():
	var g=load("res://code/Spiel.gd").new()
	g.test_only=true
	root.add_child(g)
	seed(278)
	g.start(true)
	b=g.b
	b.test_commands=true
	b.commands=Vector2.ZERO
	b.walkers.clear()
	b.guest_pos=Vector2(600.,600.)
	b.street_cars.clear()
	b.cabin_quality=2
	b.k.wetter.regen=true
	compare()
	original=ROAD.film
	var sound=SFX.new()
	root.add_child(sound)
	sound.build()
	sound.quiet=false
	for track in sound.spray:
		check(track.stream.stereo and track.stream.loop_mode==AudioStreamWAV.LOOP_FORWARD,"Stereo und Schleife")
	var max_delta=.0
	for key in ["dienst","0","1","2","3","4"]:
		b.select_car(key)
		var film=track(key,0,120,sound,g.s)
		var puddle=track(key,1,120,sound,g.s)
		var left=track(key,2,120,sound,g.s)
		var right=track(key,3,120,sound,g.s)
		var alt=track(key,2,30,sound,g.s)
		check(puddle.x<film.x-.018 and puddle.y<film.y-.065,key+" Wasserwiderstand")
		check(absf(left.z+right.z)<.0001 and left.z>.0006,key+" einseitige Pfützen")
		max_delta=maxf(max_delta,alt.distance_to(left))
		check(alt.distance_to(left)<.0002,key+" Bildrate")
		print("%s · Haftung %.3f / %.3f · Δv %.3f · Gierwinkel %.5f / %.5f"%[key,film.y,puddle.y,film.x-puddle.x,left.z,right.z])
	ROAD.film=original
	b.k.wetter.regen=false
	b.step(1./60.)
	check(b.motor.wet_axles==Vector2.ONE and b.motor.water_force==.0 and b.motor.water_yaw==.0 and not b.traces.dust,"trocken")
	print("Wasserfilm ",checks-errors," bestanden · ",errors," Fehler · Taktabweichung ",max_delta)
	g.queue_free()
	sound.queue_free()
	await process_frame
	await process_frame
	quit(0 if errors==0 else 1)

func track(key:String,mode:int,rate:int,sound,s)->Vector3:
	var water=PackedByteArray()
	water.resize(2048*2048)
	if mode==1:water.fill(255)
	if mode>=2:
		for row in range(979,1039):
			if (row<1008)!=(mode==2):continue
			for col in range(915,1160):water[row*2048+col]=255
	ROAD.film=water
	b.car_pos=Vector2(-12.,21.)
	b.car_angle=-PI*.5
	b.enter()
	b.handbrake=false
	b.speed=17.
	b.cockpit=false
	b.commands=Vector2.ZERO
	for i in rate/2:
		b.step(1./rate)
		sound.update(s,b,1./rate,true,false)
	if mode>=2:
		var side=mode-2
		var dust=b.traces.spray.size
		check(b.traces.dust and dust[side]>dust[1-side]+.33,key+" Gischt")
		check(sound.spray[side].volume_db>sound.spray[1-side].volume_db+7.,key+" Wassergeräusch")
	return Vector3(b.speed,b.motor.effective_grip,b.car_angle+PI*.5)
