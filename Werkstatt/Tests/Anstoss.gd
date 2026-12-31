extends SceneTree

const F=preload("res://code/Fahrwerk.gd")
const C=preload("res://code/Kontakt.gd")
var passes:=0
var fails:=0
var car_pos:=Vector2.ZERO
var collision_timer:=1.
var traffic=null
var rng=RandomNumberGenerator.new()
func _initialize():
	call_deferred("go")
func check(v:bool,msg:String):
	if v:passes+=1
	else:
		fails+=1
		print("FEHLER ",msg)
func go():
	rng.seed=20261230
	for key in F.MODES:trial(key)
	print("Kontaktimpulse ",passes," bestanden · ",fails," Fehler")
	quit(0 if fails==0 else 1)

func trial(key:String):
	var spec=F.MODES[key]
	var m=F.new()
	m.half_width=spec[1]
	m.half_length=spec[2]
	m.radii=F.RADII[key]
	m.inertia=.31*(m.half_width*m.half_width+m.half_length*m.half_length)
	var worst=.0
	var work=.0
	var loss=.0
	var error=.0
	var cases=0
	var residual=.0
	var left=.0
	var prev=.0
	var friction=.0
	for i in 801:
		var theta=(i-400)*.0004
		var axis=Vector2.UP.rotated(theta)
		var side=Vector2.RIGHT.rotated(theta)
		var dist=C.reach(side,axis,m.half_width,m.half_length,m.radii,Vector2.UP)
		var frame=C.manifold(Vector2(0.,dist+.211-.008),side,axis,m.half_width,m.half_length,Vector2.RIGHT,Vector2.UP,5.,.211,m.radii)
		if i>0:left=maxf(left,absf(frame.w-prev))
		prev=frame.w
		if i==400:check(absf(frame.w)<.001 and frame.z>.0079,key+" frontaler Kontakt")
	for i in 4600:
		var n=Vector2.RIGHT.rotated(rng.randf_range(-PI,PI))
		var t=n.orthogonal()
		var arm=rng.randf_range(-.87,.87)*m.half_width
		var hit=arm*t
		var curb=i%3==0
		if curb:hit-=n*rng.randf_range(.43,1.31)
		var point=hit if curb else hit-n*C.reach(m.right,m.forward,m.half_width,m.half_length,m.radii,-n)
		m.angular=rng.randf_range(-.146,.146)
		var target=rng.randf_range(.08,1.18)
		m.motion=t*rng.randf_range(-5.,5.)-n*(target+arm*m.angular)
		var start=m.motion
		var spin=m.angular
		var before=start.length_squared()+spin*spin*m.inertia
		m.bounce(self,n,.008,hit,null,curb)
		var impulse=m.motion-start
		var closing=n.dot(m.motion)+arm*m.angular
		var after=m.motion.length_squared()+m.angular*m.angular*m.inertia
		cases+=1
		loss+=maxf(0.,-closing)
		worst=maxf(worst,-closing)
		work=maxf(work,after-before)
		residual=maxf(residual,absf(closing-.008*target))
		error=maxf(error,absf((m.angular-spin)*m.inertia-point.cross(impulse)))
		var drag=absf(impulse.dot(t))
		var cone=(.136 if curb else .238)*impulse.dot(n)
		var end=t.dot(m.motion)+point.cross(t)*m.angular
		friction=maxf(friction,maxf(drag-cone,absf(end) if drag<cone-.0001 else end*signf(impulse.dot(t))))
	print("%s · %d Fälle · Rest %.6f m/s · Ø Eindringen %.6f · Maximum %.6f · Unwucht %.6f · Reibfehler %.6f · Sprung %.6f m"%[key,cases,residual,loss/cases,worst,error,friction,left])
	check(cases==4600,key+" Stichprobe")
	check(left<.024,key+" stetiger Kraftangriff")
	check(residual<.00002 and worst<.00002,key+" Kontakt löst sich")
	check(work<.00004,key+" keine Zusatzenergie")
	check(error<.00001,key+" Drehimpuls auch am Bordstein")
	check(friction<.0001,key+" Haft- und Gleitreibung")
