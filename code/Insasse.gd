extends Node3D
# Dieselben Figuren und Gelenke wie im Fußgängerverkehr, aber in Sitzhaltung.
const KLEIDUNG=preload("res://code/Darsteller.gd")
const SEATS={
	"dienst":Vector3(-.368,.537,.204),"0":Vector3(-.368,.537,.204),
	"1":Vector3(-.365,.539,.155),"2":Vector3(-.37,.527,.147),
	"3":Vector3(-.373,.657,.215),"4":Vector3(-.485,.818,-.876)}
var suit
var dead:=false
var vitality:=100.
var recoil:=0.
var down:=0.
var phase:=0.
var interval:=0.
var seat:=Vector3.ZERO
var player:=false
var world
var last_light:=-1
var previous_speed:=INF
var inertia:=Vector2.ZERO
var sway_rate:=Vector2.ZERO
static var cabin_materials={}
var signed_id:=0
func create(k,nr:int,owned:=false):
	player=owned
	world=k
	signed_id=nr
	suit=KLEIDUNG.new()
	add_child(suit)
	suit.create(k,nr)
	if suit.badge and nr!=0:suit.badge.visible=false
	suit.actor.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	suit.set_tier(1)
	cabin_light()
	suit.rotation.y=PI
	phase=nr*1.126
# Helles Streulicht im Wagen kommt seitlich durch die Scheiben. Es darf
# weder die Kleidung der Passanten ändern noch nachts den Innenraum aufhellen.
func cabin_light():
	var light:=0 if world.night>.28 else (1 if world.wetter and world.wetter.regen else 2)
	if light==last_light:return
	last_light=light
	var m=suit.actor.mesh
	for i in [0,1,4]:
		if i>=m.get_surface_count():continue
		var base=m.surface_get_material(i)
		var key=Vector2i(signed_id*10+i,light)
		if not cabin_materials.has(key):
			var material:StandardMaterial3D=base.duplicate()
			material.emission_enabled=true
			material.emission=Color.BLACK
			material.emission_texture=base.albedo_texture
			material.emission_energy_multiplier=[.031,.189,.251][light]*(.736 if i==1 else 1.)
			cabin_materials[key]=material
		suit.actor.set_surface_override_material(i,cabin_materials[key])

func brace(dt:float,speed:float,across:float):
	if is_finite(previous_speed) and dt>.00001:
		var accel=clampf((previous_speed-speed)/(9.81*dt),-1.,1.)
		var target=Vector2(accel*.119,clampf(across,-1.,1.)*.106)
		# Federndes Nachgeben des Oberkörpers, der Beckengurt hält den Sitzpunkt.
		var step=minf(dt,1./60.)
		sway_rate+=((target-inertia)*202.-sway_rate*20.8)*step
		inertia+=sway_rate*step
	previous_speed=speed

func place(key:String):
	previous_speed=INF
	inertia=Vector2.ZERO
	sway_rate=Vector2.ZERO
	seat=SEATS[key]
	var height=.943 if key=="4" or key=="3" else .909
	if signed_id%2==1:height*=.963
	suit.scale=Vector3.ONE*height
	suit.position=seat-Vector3.UP*height*suit.heights[0].y
	pose(0.)
func reset():
	vitality=100.
	previous_speed=INF
	inertia=Vector2.ZERO
	sway_rate=Vector2.ZERO
	recoil=0.
	dead=false
	down=0.
	interval=0.
	visible=false
func harm(lost:int,_from:Vector3,_player):
	if dead or player:return
	vitality=maxf(0.,vitality-lost)
	recoil=1.
	dead=vitality<=0.
	interval=0.
func tick(dt:float,d:float,heading:float,speed:=0.,across:=0.):
	brace(dt,speed,across)
	interval-=dt
	phase+=dt
	recoil=maxf(0.,recoil-dt*3.86)
	if dead:down=minf(1.,down+dt*1.638)
	if interval>0.:return
	interval=0. if d<17. else (.032 if d<125. else .114)
	cabin_light()
	suit.set_tier(0 if d<17. else (1 if d<96. else 2))
	pose(heading)
func pose(heading:float):
	var fall=smoothstep(.0,1.,down)
	var weight=cos(phase*1.79)*.011
	var shift=inertia*(1.-fall)
	suit.rotate_joint(1,-.076+.28*fall-.069*recoil+.22*shift.x,0.,.04*fall-.22*shift.y)
	suit.rotate_joint(2,.034+weight+.187*fall+.35*shift.x,-.04*heading,.16*fall-.36*shift.y)
	suit.rotate_joint(3,.045+weight+.169*fall+.33*shift.x,.072*heading,-.213*fall-.31*shift.y)
	suit.rotate_joint(4,-.062+.017*sin(phase*1.86)+fall*.545-.214*recoil+.136*shift.x,.25*heading+.098*sin(phase*.9)+.34*fall,.084*recoil-.18*fall-.165*shift.y)
	for i in 2:
		var j=5+i*6
		var s=float(i*2-1)
		suit.rotate_joint(j,-.415+.35*fall-.18*s*heading-.75*shift.x,0.,-.636*s+.70*shift.y)
		suit.rotate_joint(j+1,-.631+.827*fall,.094*s,-.056*s)
		suit.rotate_joint(j+2,.135,.091*s,.016*s)
		suit.rotate_joint(j+3,-1.57,0.,s*-.062)
		suit.rotate_joint(j+4,1.151,0.,.0)
		suit.rotate_joint(j+5,.31,.05*s,.0)
func impact(a:Vector3,z:Vector3,_sweep:float):
	if dead or player or not is_visible_in_tree() or not suit:return null
	var root=suit.global_transform
	var best=null
	var dd=INF
	for span in [[3,4,.132],[1,3,.173],[5,6,.086],[11,12,.086]]:
		var v1:Vector3=root*suit.get_bone_global_pose(span[0]).origin
		var v2:Vector3=root*suit.get_bone_global_pose(span[1]).origin
		var pts=Geometry3D.get_closest_points_between_segments(a,z,v1,v2)
		var d2=pts[0].distance_squared_to(pts[1])
		var r2:float=span[2]*span[2]
		if d2>r2:continue
		var d=maxf(.0,pts[0].distance_to(a)-sqrt(maxf(.0,r2-d2)))
		if d<dd:
			dd=d
			best=a+a.direction_to(z)*d
	return best
