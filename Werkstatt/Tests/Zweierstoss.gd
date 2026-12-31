extends SceneTree
const F=preload("res://code/Fahrwerk.gd")
const C=preload("res://code/Kontakt.gd")
const T=preload("res://code/Verkehr.gd")
var passes:=0
var fails:=0
var car_pos:=Vector2.ZERO
var collision_timer:=1.
var rng=RandomNumberGenerator.new()
var traffic=T.new()
func _initialize():
	call_deferred("go")
func check(v:bool,msg:String):
	if v:passes+=1
	else:
		fails+=1
		print("FEHLER ",msg)
func go():
	rng.seed=123707
	for key in F.MODES:trial(key)
	traffic.free()
	print("Zweierstoß ",passes," bestanden · ",fails," Fehler")
	quit(0 if fails==0 else 1)

func trial(key:String):
	var spec=F.MODES[key]
	var m=F.new()
	m.half_width=spec[1]
	m.half_length=spec[2]
	m.mass=spec[0]
	m.radii=F.RADII[key]
	m.inertia=.31*(m.half_width*m.half_width+m.half_length*m.half_length)
	var worst=.0
	var work=.0
	var momentum=.0
	var lost=0
	var cases=0
	var peak=.0
	var spin=.0
	var torque=.0
	var stuck=0
	var keys=F.MODES.keys()
	var other=T.Wagen.new()
	other.stationary=true
	for i in 4200:
		other.key=keys[i%6]
		other.bounds()
		other.drift=Vector2.ZERO
		other.spin=.0
		other.speed=.0
		var n=Vector2.RIGHT.rotated(rng.randf_range(-PI,PI))
		var t=n.orthogonal()
		var va=rng.randf_range(3.,21.65)
		var vb=rng.randf_range(0.,10.4)
		m.forward=(-n).rotated(rng.randf_range(-1.26,1.26))
		m.right=Vector2(-m.forward.y,m.forward.x)
		other.axis=n.rotated(rng.randf_range(-1.43,1.43))
		var side=Vector2(-other.axis.y,other.axis.x)
		var a=C.corner(m.right,m.forward,m.half_width,m.half_length,m.radii,-n)-m.radii.x*n
		var b=C.corner(side,other.axis,other.width,other.extent,other.radii,n)+other.radii.x*n
		car_pos=-n*.0161
		other.pos=a-b
		other.drift=other.axis*vb
		var v0=m.forward*va
		var v1=other.drift
		var ratio=other.mass/m.mass
		m.motion=v0
		m.angular=.0
		var before=v0.length_squared()+ratio*v1.length_squared()
		var closing=n.dot(v1-v0)
		if closing<1.6:continue
		m.bounce(self,n,.016,a+n*C.reach(m.right,m.forward,m.half_width,m.half_length,m.radii,-n),other)
		var after=m.motion.length_squared()+m.inertia*m.angular*m.angular+ratio*(other.drift.length_squared()+other.moment*other.spin*other.spin)
		var residual=n.dot(m.motion-other.drift)+a.cross(n)*m.angular-b.cross(n)*other.spin
		var err=(m.motion-v0+(other.drift-v1)*ratio).length()
		var ang=m.inertia*m.angular-a.cross(m.motion-v0)+ratio*(other.moment*other.spin-b.cross(other.drift-v1))
		cases+=1
		if residual<-.001:stuck+=1
		if err>.001:lost+=1
		momentum=maxf(momentum,err)
		torque=maxf(torque,absf(ang))
		worst=maxf(worst,-residual)
		work=maxf(work,after-before)
		spin=maxf(spin,maxf(absf(m.angular),absf(other.spin)))
		peak=maxf(peak,maxf(m.motion.length(),other.drift.length()))
	print("%s %d Fälle · haftend %d (%.6f m/s) · Impuls %d (%.6f) · Drall %.6f · Energie+ %.5f · Spitzen %.2f m/s, %.2f rad/s"%[key,cases,stuck,worst,lost,momentum,torque,work,peak,spin])
	check(cases>4100,key+" Stichprobe")
	check(stuck==0 and worst<.0005,key+" kein Nachdrücken")
	check(work<.0002,key+" keine Zusatzenergie")
	check(momentum<.00005,key+" Massenausgleich")
	check(torque<.0001,key+" Drehimpuls")
