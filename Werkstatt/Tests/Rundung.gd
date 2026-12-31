extends SceneTree
# Hauptfigur, Zweitwagen, Einparkhilfe und Kamera teilen dieselben Radien.
const C=preload("res://code/Kontakt.gd")
const F=preload("res://code/Fahrwerk.gd")
const P=preload("res://code/Fussweg.gd")
const L=preload("res://code/Fahrlicht.gd")
const VIEW=preload("res://code/Fahrblick.gd")
var g
var b
var k
var s
var checks=0
var bad=0
var rng=RandomNumberGenerator.new()
func _initialize():call_deferred("go")
func check(v:bool,msg:String):
	checks+=1
	if not v:
		bad+=1
		if bad<16:print("FEHLER ",msg)

func bumpers():
	var comparisons=0
	for key in F.MODES:
		var spec=F.MODES[key]
		var w=spec[1]
		var l=spec[2]
		var r=F.RADII[key]
		var dist=.0
		var normal=.0
		var tangent=.0
		var miss=0
		for i in 5600:
			var side=Vector2.RIGHT.rotated(rng.randf_range(-PI,PI))
			var axis=side.orthogonal()
			var n=Vector2.RIGHT.rotated(rng.randf_range(-PI,PI))
			var rad:float=[.055,.111,.163,.29,.744,5.,11.649][i%7]
			var arm=C.corner(side,axis,w,l,r,-n)-n*(r.x if -n.dot(axis)>.0 else r.y)
			var depth=rng.randf_range(.001,.036)
			var p=n*(rad-depth)-arm
			var mat=C.manifold(p,side,axis,w,l,Vector2.RIGHT,Vector2.UP,rad,rad,r,Vector2(rad,rad))
			var outside=C.manifold(p+n*(depth+.0004),side,axis,w,l,Vector2.RIGHT,Vector2.UP,rad,rad,r,Vector2(rad,rad))
			comparisons+=1
			if mat.z<=.0 or outside.z>.0:
				miss+=1
				continue
			dist=maxf(dist,absf(mat.z-depth))
			var direction=Vector2(mat.x,mat.y)
			normal=maxf(normal,direction.distance_to(n))
			tangent=maxf(tangent,absf(mat.w-arm.dot(direction.orthogonal())))
		print("%s · ausgelassen %d · Tiefe %.5f mm · Richtung %.6f · Hebel %.6f mm"%[key,miss,dist*1000.,normal,tangent*1000.])
		check(miss==0,key+" außen / innen")
		check(dist<.000012,key+" Tiefe")
		check(normal<.00015,key+" Normale")
		check(tangent<.00081,key+" Hebelarm")
	print(comparisons," Kontaktpaare")

func step_and_scan():
	var foot=P.new()
	var view=VIEW.new()
	var samples=0
	var max_walk=.0
	var max_lamp=.0
	var max_cam=.0
	var max_measured=.0
	for box in k.circles:
		var mid=box.get_center()
		var radius=k.circles[box]
		for j in 17:
			samples+=1
			var axis=Vector2.RIGHT.rotated(.17+j*TAU/17)
			var side=axis.orthogonal()
			foot.travel=-axis*.32+.087*side
			var hit=mid+axis*(radius+P.RADIUS)
			foot.origin=hit-foot.travel*.577
			foot.closest=1.00001
			foot.overlap=.0
			foot.normal=Vector2.ZERO
			foot.box(box,radius)
			max_walk=maxf(max_walk,(foot.origin+foot.travel*foot.closest).distance_to(hit))
			var center=mid+axis*(radius+2.7)
			var beam=L.round_cut(Vector3.ONE*19.,center-mid,-axis,radius)
			max_lamp=maxf(max_lamp,absf(beam.y-2.7))
			var camera=view.clip_round(b.xyz(center,1.34),b.xyz(center-axis*5.73,2.1),box,4.7,5.73)
			max_cam=maxf(max_cam,absf(camera-(2.7-.225-.134)))
			var seen=view.measure_round(center+side*(.316+.5*radius),-axis,.316,mid,radius,5.)
			var expected=2.7+radius*(1.-sqrt(.75))
			if expected>3.58:expected=5.
			max_measured=maxf(max_measured,absf(seen-expected))
	print("%d Tastsätze · Abweichung in mm Fuß %.4f, Licht %.4f, Kamera %.4f, Sensor %.4f"%[samples,max_walk*1000.,max_lamp*1000.,max_cam*1000.,max_measured*1000.])
	check(samples>3000,"Stadt")
	check(max_walk<.0001,"Laufen")
	check(max_lamp<.0001,"Licht")
	check(max_cam<.0001,"Kamera")
	check(max_measured<.0001,"Sensor")
	check(is_inf(C.circle_range(Vector2(-2.,1.005),Vector2.RIGHT*4.,1.)),"knapp vorbei")
	check(absf(C.circle_range(Vector2(-2.,1.),Vector2.RIGHT*4.,1.)-.5)<.00001,"Streifpunkt")
	check(is_inf(C.circle_range(Vector2(2.,0.),Vector2.RIGHT,1.)),"hinter dem Betrachter")
	check(VIEW.new().clip_round(Vector3(0.,2.,.0),Vector3(0.,3.,5.),Rect2(-.5,2.,1.,1.),1.3,5.)==5.,"über den Poller sehen")

func saved():
	var yard=k.rotunda
	check(yard.size.x>21. and yard.size.x<24.,"Rundbau")
	var old=s.snapshot()
	old.erase("grundriss")
	old.erase("spuren")
	for at in [Vector2(-9.,3.08),Vector2(-20.62,-7.04),Vector2(-12.29,3.8),Vector2(-20.,-8.51)]:
		old.pos=at
		check(s.resume(old.duplicate(true)),"früherer Spielstand")
		check(b.pos.distance_to(at)<3.55 and b.space(b.pos,.282),"Spieler wieder im Freien "+str(at))
		var saved_pos=b.pos
		check(s.resume(s.snapshot().duplicate(true)) and b.pos==saved_pos,"Umbau nur einmal")
	old.pos=Vector2(-5.4,6.293)
	check(s.resume(old) and b.pos==old.pos,"freie Position bleibt unverändert")
	for at in s.PATROL+s.EVENTS+s.GLASS:
		check(at.distance_to(yard.get_center())>yard.size.x*.5+.37,"Einsatzstelle "+str(at))
func go():
	rng.seed=1432
	g=load("res://code/Spiel.gd").new()
	g.test_only=true
	root.add_child(g)
	seed(176)
	b=g.b
	k=g.k
	s=g.s
	b.test_commands=true
	g.start()
	bumpers()
	step_and_scan()
	saved()
	print("Rundung ",checks-bad," bestanden · ",bad," Fehler")
	g.queue_free()
	await process_frame
	await process_frame
	quit(0 if bad==0 else 1)
