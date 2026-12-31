extends Node3D
# Dieselben Figuren und Gelenke wie im Fußgängerverkehr, aber in Sitzhaltung.
const KLEIDUNG=preload("res://code/Darsteller.gd")
const HARNESS=preload("res://code/Gurt.gd")
const SEATS=HARNESS.SEATS
const RIM=preload("res://code/Lenksaeule.gd")
const COLUMN=RIM.COLUMN
var steering_ratio:float=RIM.RATIOS.dienst
var passenger:=false
var column:Array=[]
var suit
var belt=MeshInstance3D.new()
static var restraints={}
# Ein Gurtband vom oberen Umlenkpunkt über das Brustbein bis zum Schloss.
# In der Bindepose bleibt das obere Ende an der B-Säule, nur der
# mittlere Abschnitt folgt dem Brustkorb. Pro Kombination wird ein Netz geteilt.
const PILLARS={
	"dienst":Vector3(.699,1.158,.491),"0":Vector3(.699,1.158,.491),
	"1":Vector3(.681,1.135,.575),"2":Vector3(.631,1.13,.278),
	"3":Vector3(.682,1.277,.49),"4":Vector3(.895,1.513,-.619)}
func strap(side:float,key:String)->ArrayMesh:
	var code=Vector3i(signed_id,int(side),0 if key=="dienst" else int(key))
	if code in restraints:return restraints[code]
	var offset=Vector3(seat.x*side,seat.y,seat.z)
	# Ausladende Winterjacken brauchen an der Außenschulter mehr Spiel.
	var padding:=.032 if signed_id==2 else (.014 if signed_id%2==0 else .0)
	var start:Vector3=PILLARS[key]-offset
	var shoulder:=Vector3(.151,.475,-.085-padding)
	var path=[
		start,start.lerp(shoulder,.18)+Vector3(-.011,-.007,.001),
		start.lerp(shoulder,.68)+Vector3(.006,.011,-.006),
		shoulder,Vector3(.134,.451,-.112-padding),Vector3(.111,.417,-.128-padding),
		Vector3(.03,.325,-.156-padding),Vector3(-.049,.241,-.149-padding),
		Vector3(-.126,.144,-.125-padding),Vector3(-.169,.071,-.073-padding),
		Vector3(-.19,.014,.032)]
	var joints=PackedInt32Array()
	var weights=PackedFloat32Array()
	var strength=[0.,.093,.439,.78,.901,1.,1.,.72,.23,.0,.0]
	var inv:Transform3D=suit.transform.affine_inverse()
	var verts=PackedVector3Array()
	var colors=PackedColorArray()
	var indices=PackedInt32Array()
	for i in path.size():
		var p:Vector3=path[i]
		if i>0:
			p.y*=suit.scale.y/.918
			p.z*=suit.scale.y/.894
		var axis:Vector3=path[mini(path.size()-1,i+1)]-path[maxi(0,i-1)]
		var edge=Vector3(axis.y,-axis.x,0.).normalized()
		for coord in [-.023,-.019,.019,.023]:
			var v:Vector3=p+coord*edge
			verts.append(inv*(seat+Vector3(v.x*side,v.y,v.z)))
			joints.append_array(PackedInt32Array([0,2,0,0]))
			weights.append_array(PackedFloat32Array([1.-strength[i],strength[i],0.,0.]))
			var c=Color("2a2d32") if absf(coord)<.021 else Color("3c4047")
			colors.append(c if i!=path.size()-2 else Color("32393d"))
		if i>0:
			for m in 3:
				var j=i*4+m
				indices.append_array(PackedInt32Array([j-4,j-3,j,j,j-3,j+1]))
	# Innere B-Säulenverkleidung und Gurtführung. Die Außenseite der Karosserie
	# wird von innen ausgeblendet. Diese Teile bleiben am Wagen verankert.
	var frame:Vector3=PILLARS[key]
	var roof:float=[1.369,1.339,1.316,1.478,1.839][code.z]
	var taper:float=[.228,.217,.325,.182,.053][code.z]
	var waist:=frame.y-.314
	for segment in 2:
		var low:float=waist if segment==0 else frame.y-.026
		var high:float=roof if segment==0 else frame.y+.037
		var first:=verts.size()
		for q in 8:
			var y:=high if (q&4)!=0 else low
			var x:float=frame.x-taper*(y-frame.y)
			var z:=frame.z-.018*(y-frame.y)
			if segment==0:
				x+=.013 if (q&2)!=0 else -.039
				z+=.045 if (q&1)!=0 else -.046
			else:
				x+=.005 if (q&2)!=0 else -.047
				z+=.029 if (q&1)!=0 else -.06
			verts.append(inv*Vector3(x*side,y,z))
			joints.append_array(PackedInt32Array([0,0,0,0]))
			weights.append_array(PackedFloat32Array([1.,0.,0.,0.]))
			var shade:Color=Color("2c3238") if (q&1)==0 else Color("1f252b")
			if segment==1:shade=Color("434b52") if (q&4)!=0 else Color("333a40")
			colors.append(shade)
		for edge in [0,1,2,2,1,3, 4,6,5,5,6,7, 0,4,1,1,4,5, 2,3,6,6,3,7, 0,2,4,4,2,6, 1,5,3,3,5,7]:
			indices.append(first+edge)
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=verts
	arrays[Mesh.ARRAY_BONES]=joints
	arrays[Mesh.ARRAY_WEIGHTS]=weights
	arrays[Mesh.ARRAY_COLOR]=colors
	arrays[Mesh.ARRAY_INDEX]=indices
	var form=ArrayMesh.new()
	form.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var fabric=StandardMaterial3D.new()
	fabric.cull_mode=BaseMaterial3D.CULL_DISABLED
	fabric.vertex_color_use_as_albedo=true
	fabric.vertex_color_is_srgb=true
	fabric.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	form.surface_set_material(0,fabric)
	restraints[code]=form
	return form
var dead:=false
var vitality:=100.
var recoil:=0.
var down:=0.
var phase:=0.
var interval:=0.
var seat:=Vector3.ZERO
var player:=false
var respond:=false
var acknowledge:=.0
var attention:=Vector2.ZERO
var gaze_step:=.0
var world
var last_light:=-1
var previous_speed:=INF
var inertia:=Vector2.ZERO
var harness=HARNESS.new()
var startled:=.0
static var cabin_materials={}
var signed_id:=0
func create(k,nr:int,owned:=false,rider:=false,variation:=0):
	passenger=rider
	player=owned
	world=k
	signed_id=nr
	suit=KLEIDUNG.new()
	add_child(suit)
	suit.add_child(belt)
	belt.layers=2|128
	belt.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	belt.visibility_range_end=16.
	suit.create(k,nr,variation)
	belt.skin=suit.actor.skin
	belt.skeleton=NodePath("..")
	if suit.badge and nr!=0:suit.badge.visible=false
	suit.actor.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	suit.set_tier(1)
	cabin_light()
	suit.rotation.y=PI
	phase=nr*1.126+(1.48 if passenger else 0.)
# Helles Streulicht im Wagen kommt seitlich durch die Scheiben. Es darf
# weder die Kleidung der Passanten ändern noch nachts den Innenraum aufhellen.
func cabin_light():
	var light:=0 if world.night>.28 else (1 if world.wetter and world.wetter.regen else 2)
	if light==last_light:return
	last_light=light
	var m=suit.actor.mesh
	for i in [0,1,3,4]:
		if i>=m.get_surface_count():continue
		var base=suit.look_material(i)
		var key=Vector3i(signed_id*10+i,light,suit.style if i in [1,3] else 0)
		if not cabin_materials.has(key):
			var material=base.duplicate()
			if material is ShaderMaterial:
				material.set_shader_parameter("streulicht",[.002,.093,.132][light])
			else:
				material.emission_enabled=true
				material.emission=Color.BLACK
				material.emission_texture=base.albedo_texture
				material.emission_energy_multiplier=[.023,.137,.186][light]
			cabin_materials[key]=material
		suit.actor.set_surface_override_material(i,cabin_materials[key])

func tug(change:Vector2,spin:float):
	harness.tug(seat,change,spin)
	previous_speed=INF
	interval=.0

func brace(dt:float,speed:float,across:float):
	var brake=(previous_speed-speed)/(9.81*dt) if is_finite(previous_speed) and dt>.00001 else .0
	harness.follow(dt,brake,across)
	previous_speed=speed
	inertia=harness.tilt
	startled=harness.alert

func place(key:String):
	attention=Vector2.ZERO
	respond=false
	acknowledge=.0
	gaze_step=.0
	previous_speed=INF
	inertia=Vector2.ZERO
	harness.reset()
	startled=.0
	seat=SEATS[key]
	column=COLUMN[key]
	steering_ratio=RIM.RATIOS[key]
	if passenger:seat.x=-seat.x
	var height=.943 if key=="4" or key=="3" else .909
	if signed_id%2==1:height*=.963
	suit.scale=Vector3.ONE*height
	suit.position=seat-Vector3.UP*height*suit.heights[0].y
	preload("res://code/Fussraum.gd").place(self,key)
	belt.mesh=strap(1. if passenger else -1.,key)
	pose(0.)
func reset():
	attention=Vector2.ZERO
	respond=false
	acknowledge=.0
	gaze_step=.0
	vitality=100.
	previous_speed=INF
	inertia=Vector2.ZERO
	harness.reset()
	startled=.0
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
func tick(dt:float,d:float,heading:float,speed:=0.,across:=0.,driven=null):
	if driven==null:brace(dt,speed,across)
	else:
		inertia=driven.tilt
		startled=driven.alert
	interval-=dt
	phase+=dt
	gaze_step+=dt
	recoil=maxf(0.,recoil-dt*3.86)
	if dead:down=minf(1.,down+dt*1.638)
	if interval>0.:return
	interval=0. if d<17. else (.032 if d<125. else .114)
	cabin_light()
	suit.set_tier(0 if d<17. else (1 if d<96. else 2))
	var goal=Vector2.ZERO
	if suit.tier==0 and respond and not player and not dead and absf(speed)<.72:
		goal=suit.facing(4.44,true)
	attention=attention.lerp(goal,1.-exp(-minf(.072,gaze_step)*6.62))
	gaze_step=.0
	pose(heading)
func grip(side:float,heading:float)->Vector3:
	var z:float=column[2]
	var turn=-heading*steering_ratio
	var angle:=.147+side*RIM.hold(turn,side)
	var wheel_axis=Vector3(0.,sqrt(1.-z*z),-z)
	return column[0]+(Vector3.RIGHT*side*cos(angle)+wheel_axis*sin(angle))*column[1]

func palm_offset(side:float)->Vector3:
	# Ruhender Handballen des Beifahrers und Kranzmitte zwischen den
	# gebeugten Fingern des Fahrers, jeweils im Raum der Bindepose.
	if not passenger:
		var d=suit.GRIP.profiles[signed_id][0 if side>.0 else 1]
		return (d[1]*.099+d[3]*.026)*d[5]
	return Vector3(-side*.037,-.079,.084 if signed_id%2==1 else .094)

func reach(j:int,side:float,target:Vector3,knuckles:Vector3):
	# Analytische Zwei-Gelenk-Kette. Die Hand bleibt am Kranz, während der
	# Oberkörper folgt. Das Ellbogengelenk beugt nach außen und abwärts.
	var inv:Transform3D=suit.transform.affine_inverse()
	var base:Transform3D=suit.get_bone_global_pose(suit.get_bone_parent(j))
	var shoulder:Vector3=base*suit.get_bone_rest(j).origin
	var upper:Vector3=suit.get_bone_rest(j+1).origin
	var lower:Vector3=suit.get_bone_rest(j+2).origin
	var finger:=palm_offset(side)
	var axis:Vector3=(inv.basis*knuckles).normalized()
	var oriented=Quaternion.IDENTITY
	var release=smoothstep(.0,.68,down)
	if not passenger and release<1.:
		# Die Finger zeigen zum Armaturenbrett, die Handfläche zur Nabe.
		# Quer dazu verläuft die Tangente des gekippten Lenkrads.
		var d=suit.GRIP.profiles[signed_id][0 if j==5 else 1]
		var f:Vector3=d[1]
		var n:Vector3=d[3]
		var z:float=column[2]
		var forward=-(inv.basis*Vector3(0.,z,sqrt(1.-z*z))).normalized()
		var radial:Vector3=inv.basis*(column[0]-target)
		radial=(radial-forward*radial.dot(forward)).normalized()
		var dst=Basis(forward,radial,forward.cross(radial))
		oriented=(dst*Basis(f,n,f.cross(n)).transposed()).orthonormalized().get_rotation_quaternion()
		axis=(oriented*finger.normalized()).slerp(axis,release)
	var wrist:Vector3=inv*target-axis*finger.length()
	var v=wrist-shoulder
	var a=upper.length()
	var b=lower.length()
	var length=clampf(v.length(),absf(a-b)+.006,a+b-.002)
	var dir=v.normalized()
	var along=(a*a+length*length-b*b)/(2.*length)
	var pole=Vector3(-side*(.133 if side*seat.x>.0 else .493),-1.,-.15)
	var outward=(pole-dir*dir.dot(pole)).normalized()
	var elbow=dir*along+outward*sqrt(maxf(.0,a*a-along*along))
	var arm=Quaternion(upper.normalized(),elbow.normalized())
	var forearm=Quaternion(arm*lower.normalized(),(dir*length-elbow).normalized())*arm
	var hand=Quaternion(forearm*finger.normalized(),axis)*forearm
	if not passenger:hand=oriented.slerp(hand,release)
	suit.set_bone_pose_rotation(j,base.basis.get_rotation_quaternion().inverse()*arm)
	suit.set_bone_pose_rotation(j+1,arm.inverse()*forearm)
	suit.set_bone_pose_rotation(j+2,forearm.inverse()*hand)

func pose(heading:float):
	var fall=smoothstep(.0,1.,down)
	var weight=cos(phase*1.79)*.011
	var shift=inertia*(1.-fall)
	var gaze=.25*heading+.098*sin(phase*.9)
	if passenger:gaze=.184*sin(phase*.686)-.37*smoothstep(.71,.95,cos(phase*.803))
	suit.rotate_joint(1,-.076+.28*fall-.069*recoil+.22*shift.x,0.,.04*fall-.22*shift.y)
	suit.rotate_joint(2,.034+weight+.187*fall+.35*shift.x,-.04*heading,.16*fall-.36*shift.y)
	suit.rotate_joint(3,.045+weight+.169*fall+.33*shift.x,.072*heading,-.213*fall-.31*shift.y)
	var turn=attention*(1.-fall)
	var attentive=clampf(absf(turn.x)*1.75+absf(turn.y),.0,1.)
	var yaw=lerpf(gaze,.0,attentive)+turn.x*.838+.34*fall
	var tilt=-.039+.017*sin(phase*1.86)+fall*.545-.214*recoil+.136*shift.x-turn.y*.697
	var nod=.0
	if not dead and acknowledge>.0:
		nod=sin(PI*smoothstep(.43,1.08,acknowledge))-.39*sin(PI*smoothstep(1.08,1.58,acknowledge))
	suit.rotate_joint(4,tilt+.156*nod,yaw,.084*recoil-.18*fall-.165*shift.y)
	suit.mood=suit.MOUTH.expression(phase,signed_id,attentive,.51*maxf(.0,nod),startled,recoil,fall)
	suit.glance(phase,Vector2(turn.x*.182+.083*heading,turn.y*.298-.029),maxf(recoil,smoothstep(.772,1.,startled)*.84),fall,attention.length())
	for i in 2:
		var j=5+i*6
		var s=float(i*2-1)
		var side=-s
		var knee=seat+Vector3(side*.096,.103,-.301)
		var aim=knee if passenger else grip(side,heading)
		var bend=Vector3(-.35*side,-.41,-.906) if passenger else Vector3(-.156*side,.311,-.938)
		if passenger:aim.y+=.008*sin(phase+2.6*side)
		aim=aim.lerp(knee+Vector3(side*.075,-.046,.125),fall)
		var close=.265 if passenger else (.775 if signed_id%2==1 else .849)
		suit.GRIP.set_curl(suit,i,lerpf(close,.296,fall),.349 if passenger else .56,.0 if passenger else .388*(1.-fall))
		reach(j,side,aim,bend.lerp(Vector3(0.,-.775,-.686),fall))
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
