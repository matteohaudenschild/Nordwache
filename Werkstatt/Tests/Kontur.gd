extends SceneTree
# Unabhängige Abstandstests für Stoßfänger, Poller und Fahrzeugpaare.
const F=preload("res://code/Fahrwerk.gd")
const C=preload("res://code/Kontakt.gd")
var passed:=0
var failed:=0
func _initialize():
	call_deferred("go")
func check(v:bool,msg:String):
	if v:passed+=1
	else:
		failed+=1
		print("FEHLER ",msg)
func disk(offset:Vector2,w:float,l:float,r:Vector2,radius:float)->Vector4:
	return C.manifold(-offset,Vector2.RIGHT,Vector2.UP,w,l,Vector2.RIGHT,Vector2.UP,radius,radius,r,Vector2(radius,radius))
func bumper(key:String):
	var m=F.MODES[key]
	var r:Vector2=F.RADII[key]
	var w:float=m[1]
	var l:float=m[2]
	var pole=.081
	var hit=disk(Vector2(0.,-l-pole+.011),w,l,r,pole)
	check(is_equal_approx(hit.y,1.) and absf(hit.z-.011)<.00001 and absf(hit.w)<.001,key+" Gerade Front")
	var bad=0
	var continuity=0.
	var max_gap=0.
	for end in [-1,1]:
		var radius=r.x if end<0 else r.y
		var center=Vector2(w-radius,end*(l-radius))
		var prev=Vector2.ZERO
		for degree in range(0,91,1):
			var dir=Vector2.RIGHT.rotated(deg_to_rad(end*degree))
			var touch=center+dir*(radius+pole)
			var frame=disk(touch-dir*.004,w,l,r,pole)
			var n=Vector2(frame.x,frame.y)
			max_gap=maxf(max_gap,maxf(absf(frame.z-.004),n.distance_to(-dir)))
			if degree>0:continuity=maxf(continuity,n.distance_to(prev))
			if disk(touch+dir*.002,w,l,r,pole).z>0.:bad+=1
			if C.near_body(touch+dir*.002,Vector2.UP,w,l,r,pole):bad+=1
			if not C.near_body(touch-dir*.002,Vector2.UP,w,l,r,pole):bad+=1
			prev=n
		var diagonal=Vector2(1.,end).normalized()
		var p=center+diagonal*(radius+pole+.008)
		check(disk(p,w,l,r,pole).z==0. and absf(p.y)<l+pole and p.x<w+pole,key+" Keine eckige Geisterkollision")
	check(bad==0,key+" Freiraum am Poller")
	check(max_gap<.00014,key+" Geometrie, Fehler "+str(max_gap))
	check(continuity<.019,key+" Kein Sprung der Kraftrichtung")
func pairs():
	var rng=RandomNumberGenerator.new()
	rng.seed=771430
	var keys=F.MODES.keys()
	var gap=0.
	var turn=0.
	var tested:=0
	var residual:=0.
	var wrong=0
	var off=Vector2.ZERO
	for i in 12000:
		var first=keys[i%6]
		var second=keys[rng.randi_range(0,5)]
		var f=F.MODES[first]
		var g=F.MODES[second]
		var fa:Vector2=F.RADII[first]
		var ga:Vector2=F.RADII[second]
		var dir=Vector2.UP.rotated(rng.randf_range(-PI,PI))
		var other=Vector2.UP.rotated(rng.randf_range(-PI,PI))
		var side=Vector2(-dir.y,dir.x)
		var across=Vector2(-other.y,other.x)
		# Zwei tatsächliche Karosseriestützpunkte mit kleiner Überdeckung.
		var n=Vector2.RIGHT.rotated(rng.randf_range(-PI,PI))
		var a=C.corner(side,dir,f[1],f[2],fa,-n)-n*(fa.x if n.dot(dir)<0. else fa.y)
		var b=C.corner(across,other,g[1],g[2],ga,n)+n*(ga.x if n.dot(other)>0. else ga.y)
		var depth=rng.randf_range(.001,.08)
		off=b-a-n*depth
		var x=C.manifold(off,side,dir,f[1],f[2],across,other,g[1],g[2],fa,ga)
		var y=C.manifold(-off,across,other,g[1],g[2],side,dir,f[1],f[2],ga,fa)
		var open=C.manifold(b-a+n*.001,side,dir,f[1],f[2],across,other,g[1],g[2],fa,ga)
		if x.z<=0. or y.z<=0. or open.z>0.:wrong+=1
		var nx=Vector2(x.x,x.y)
		gap=maxf(gap,maxf(absf(x.z-y.z),absf(x.z-depth)))
		turn=maxf(turn,maxf(nx.distance_to(-Vector2(y.x,y.y)),nx.distance_to(n)))
		var end=C.manifold(off+nx*x.z,side,dir,f[1],f[2],across,other,g[1],g[2],fa,ga)
		residual=maxf(residual,end.z)
		tested+=1
	print(tested," Paare · Abstand ",gap," m · Normale ",turn," · Rest ",residual," m · Ausreißer ",wrong)
	check(wrong==0,"Fahrzeuge berühren sich nur bei Überdeckung")
	check(gap<.00004,"Abstand bleibt symmetrisch")
	check(turn<.0001,"Gegenläufige Normale")
	check(residual<.00002,"Trennung in einem Schritt")
func go():
	for key in F.MODES:bumper(key)
	pairs()
	print("Karosserien ",passed," bestanden · ",failed," Fehler")
	quit(1 if failed>0 else 0)
