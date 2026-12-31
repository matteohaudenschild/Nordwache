extends SceneTree
# Hydraulik, Schlupf und ABS aller vier Radstellen auf identischem oder
# seitenweise nassem Belag. Die Messwerte beschreiben das Spiel.
const ROAD=preload("res://code/Fahrgrund.gd")
const BRAKE=preload("res://code/Bremse.gd")
var g
var b
var checks=0
var failures=0
var high=.0
var loops=0
var path_error=.0
var min_pressure=INF
var max_pressure=.0
var max_release=.0
var worst_spin=.0

func _initialize():call_deferred("go")
func check(ok:bool,msg:String):
	checks+=1
	if not ok:
		failures+=1
		if failures<=19:print("FEHLER ",msg)

func go():
	g=load("res://code/Spiel.gd").new()
	g.test_only=true
	root.add_child(g)
	seed(78)
	b=g.b
	b.test_commands=true
	g.start(true)
	b.walkers.clear()
	b.guest_pos=Vector2(490.,490.)
	b.street_cars.clear()
	var original=ROAD.film
	var films=[]
	for mode in 4:
		var film=PackedByteArray()
		film.resize(2048*2048)
		if mode==1:film.fill(255)
		if mode>=2:
			for z in range(970,1040):
				if (z<1008)!=(mode==2):continue
				for x in range(880,1141):film[z*2048+x]=255
		films.append(film)
	for key in ["dienst","0","1","2","3","4"]:
		b.select_car(key)
		var values=[]
		for mode in 4:
			ROAD.film=films[mode]
			var sample=trial(key,mode,60,1.)
			values.append(sample)
			for rate in [30,45,90,120,144]:
				var other=trial(key,mode,rate,1.)
				path_error=maxf(path_error,absf(other.x-sample.x))
				check(absf(other.x-sample.x)<.012 and absf(other.y-sample.y)<.007,key+" Schrittweite "+str([mode,rate,sample,other]))
		var brake=trial(key,0,60,.416)
		check(brake.z==0.,key+" Teillast löst kein ABS aus")
		check(values[0].x<brake.x*.62 and values[1].x>values[0].x*1.28,key+" Bremskraft")
		check(absf(values[2].x-values[3].x)<.008,key+" Seitenwechsel")
		check(absf(values[2].y+values[3].y)<.0008 and values[2].y<-.003,key+" Giermoment "+str([values[2],values[3]]))
		print(key," trocken ",values[0]," nass ",values[1]," geteilt ",values[2]," ",values[3]," Teillast ",brake)
	ROAD.film=original
	print("%d Radproben · Druckbereich %.3f…%.3f · max. Schlupf %.4f · Differenz %.4f m · Lösen %.4f · Spin %.4f"%[loops,min_pressure,max_pressure,high,path_error,max_release,worst_spin])
	print("Antiblockieren ",checks-failures," bestanden · ",failures," Fehler")
	g.queue_free()
	await process_frame
	await process_frame
	quit(1 if failures>0 else 0)

func trial(key:String,mode:int,rate:int,request:float)->Vector4:
	var start=Vector2(-19.,21.)
	b.k.wetter.regen=mode!=0
	b.car_pos=start
	b.car_angle=-PI*.5
	b.enter()
	b.handbrake=false
	b.speed=50./3.6
	b.commands=Vector2(.0,-request)
	var m=b.motor
	var q=m.brakes
	var ok=true
	var maxratio=.0
	var left=.0
	var right=.0
	var dt=1./rate
	for tick in ceili(5.*rate):
		var previous=b.speed
		b.step(dt)
		if b.speed>previous+.0001 or b.collided:ok=false
		if b.speed>2.42:
			for i in 4:
				loops+=1
				var arc=q.spin[i]
				var bar=q.pressure[i]
				var ratio=q.slip[i]
				var pulse=q.vent[i]
				var bound=ROAD.traction(m.water[i],absf(b.speed)) if m.rain else 1.
				if arc<.761 or arc>1. or bar<.0 or bar>1.19 or ratio<.0 or pulse<.0 or pulse>BRAKE.INTERVAL:ok=false
				if q.force[i]>bound+.006 or q.force[i]<.0:ok=false
				high=maxf(high,ratio)
				maxratio=maxf(maxratio,ratio)
				if b.speed<10. and request>.85:
					min_pressure=minf(min_pressure,bar)
					max_pressure=maxf(max_pressure,bar)
			left+=q.force[0]*dt
			right+=q.force[2]*dt
		if b.speed<.001:break
	var end=b.car_pos
	var turn=b.car_angle+PI*.5
	var count=q.cycles[0]
	check(ok and absf(b.speed)<.002,"Regelkreis "+str([key,mode,rate,request,maxratio]))
	if request>.85:
		check(count>=5 and count<=48 and maxratio>.089 and maxratio<.216,key+" Pulszahl "+str([mode,rate,count,maxratio]))
		if mode==2:check(right>left+.013,key+" nasse linke Seite")
		if mode==3:check(left>right+.013,key+" nasse rechte Seite")
	b.commands=Vector2.ZERO
	for tick in ceili(.35*rate):b.step(dt)
	max_release=maxf(max_release,q.pressure[0])
	worst_spin=maxf(worst_spin,absf(q.spin[0]-1.))
	check(q.pressure[0]<.001 and absf(q.spin[0]-1.)<.001 and not b.slowing,key+" Lösen")
	return Vector4(end.distance_to(start),turn,float(count),maxratio)
