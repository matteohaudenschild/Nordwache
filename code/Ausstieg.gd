extends RefCounted
# In der Karosserie gemessene Höhen und Schnittpunkte im Türausschnitt.
# X zeigt zur rechten Tür, +Z zum Kofferraum. Die Figur schaut nach +Z.
const SILL=[.333,.331,.337,.463,.558]
const PASS=[.114,.131,.014,.096,-.899]
const FOLD=[.712,.759,.845,.711,.523]
const SOLE=preload("res://code/Schritt.gd")
const HAND=preload("res://code/Greifen.gd")
var initial_mood:=.0
var actor
var rig
var seat:=Transform3D.IDENTITY
var hips:=Vector3.ZERO
var outer:=Transform3D.IDENTITY
var side:=-1.
var index:=0
var width:=.0
var bar:=Vector2.ZERO
var early:Array=[]
var late:Array=[]
var feet:Array=[]
var landing:Array=[]
var seated:=Vector3.ZERO
var standing:=Vector3.ZERO
var height:=.0
var edge:=.0
var limit:=.0
var phase:=.0
var gate

func start(a,from,door,angle:float):
	actor=a
	actor.emerging=true
	gate=door
	side=door.side
	limit=angle
	rig=actor.outfit
	rig.offset=from.suit.offset
	initial_mood=from.suit.mood
	rig.grounding=false
	seat=from.suit.transform
	seated=from.suit.get_bone_pose_position(0)
	standing=rig.get_bone_pose_position(0)
	hips=seat*seated
	width=door.car.width
	index=door.model
	bar=door.car.finish.joint
	height=SILL[index]
	edge=PASS[index]
	for j in rig.get_bone_count():
		early.append(from.suit.get_bone_pose_rotation(j))
		late.append(rig.get_bone_pose_rotation(j))
	for j in [10,16]:
		feet.append(seat*from.suit.get_bone_global_pose(j).origin)
		landing.append(actor.global_transform*rig.get_bone_global_pose(j).origin)
	actor.shadow.visible=false
	draw(door.car.model.global_transform,.0,.0)

func settle():
	if not actor.emerging:return
	actor.emerging=false
	rig.transform=Transform3D.IDENTITY
	rig.grounding=true
	actor.shadow.visible=true
	actor.shadow.scale=Vector3.ONE
	actor.last_pose=-1.
	actor.rig()

func freely(j:int,q:Quaternion,v:float,end:float):
	var turn:Quaternion=early[j].slerp(q,v)
	rig.set_bone_pose_rotation(j,turn.slerp(late[j],end))

func leg(i:int,tf:Transform3D,pelvis:Quaternion,u:float):
	var side_in=i*2.-1.
	var first=side*side_in<.0
	var j=8+i*6
	var origin:Vector3=rig.get_bone_pose_position(0)
	var ready=smoothstep(.103,.441,u) if first else smoothstep(.227,.526,u)
	var pass_sill=smoothstep(.245,.537,u) if first else smoothstep(.413,.708,u)
	var step=smoothstep(.487,.729,u) if first else smoothstep(.636,.896,u)
	var shoe=SOLE.roll(SOLE.profiles[rig.id],.0)
	var start:Vector3=feet[i]
	# Ferse einziehen, über den Schweller schwenken und erst auf der
	# anderen Seite abstellen. Das erste Bein trägt beim Aufrichten.
	var draw_back=Vector3(side*(width-(.224 if first else .385)),height+.145,edge-(.122 if first else .253))
	var pass_at=Vector3(side*(width+.192),height+.149,edge+(.183 if first else -.039))
	var p=start.lerp(draw_back,ready).lerp(pass_at,pass_sill)
	if index==4:
		# Hier ragt der vordere Radkasten in den Fußraum. Zuerst beide
		# Fersen parallel zur Wand zurückziehen, dann seitlich ausschwenken.
		var back=smoothstep(.084,.323,u) if first else smoothstep(.183,.359,u)
		var swivel=smoothstep(.28,.473,u) if first else smoothstep(.32,.467,u)
		p.x=lerpf(lerpf(start.x,draw_back.x,swivel),pass_at.x,pass_sill*lerpf(1.,swivel,.61) if first else pass_sill)
		p.z=lerpf(lerpf(start.z,edge-(.139 if first else .156),back),pass_at.z,pass_sill)
		p.y-=.036*sin(PI*back*.86)*(1.-pass_sill)
		p.z+=.017*sin(PI*pass_sill)
		if first:
			p.x-=side*.031*smoothstep(.02,.082,u)*(1.-smoothstep(.255,.334,u))
			p.y-=.036*smoothstep(.258,.333,u)*(1.-smoothstep(.379,.513,u))
			p.z+=.022*smoothstep(.213,.277,u)*(1.-smoothstep(.31,.344,u))
			p.z-=.054*smoothstep(.319,.386,u)*(1.-smoothstep(.384,.514,u))
		else:
			p.z-=.072*sin(PI*pass_sill)
			p.z+=.044*smoothstep(.244,.337,u)*(1.-smoothstep(.391,.448,u))
			p.y+=.082*smoothstep(.231,.397,u)*(1.-smoothstep(.581,.706,u))
	p.y+=.043*sin(PI*pass_sill)
	p=p.lerp(outer*landing[i],step)
	var ankle=tf*p
	var sole=lerpf(.194,shoe.x,smoothstep(.386,.745,u))
	# Beim Herausdrehen steht das Schienbein kurz fast waagerecht.
	# In diesem Bereich beugt sich das Knie nach oben, sonst nach vorn.
	var lift=smoothstep(.024,.216,u)*(1.-smoothstep(.636 if first else .721,.886,u))
	var spread=lerpf(.024 if first and index==3 else .118,.266 if first else .113,lift)
	if index==4:
		if first:spread=lerpf(-.016,.19,smoothstep(.312,.602,u))
		lift+=.27*smoothstep(.012,.112,u)*(1.-smoothstep(.35,.566,u))
	var pole=Vector3.ZERO
	if not first and index==4:
		# Das zweite Knie zunächst nach oben führen und dann kontrolliert
		# in Tür-Richtung drehen. So kippt die Ebene nicht am Hüftgelenk.
		spread-=.441*smoothstep(.513,.665,u)*(1.-smoothstep(.799,.918,u))
		var turn=smoothstep(.336,.593,u)
		var up=Vector3(side*turn,.61,-.33+.20*turn+.155*smoothstep(.477,.62,u))
		var amount=smoothstep(.244,.335,u)*(1.-smoothstep(.663,.799,u))
		var current=Vector3(spread*side_in,lift*1.732,1.).normalized()
		pole=current.lerp((tf.basis*up).normalized(),amount)
	var bend=.042*smoothstep(.467,.589,u)*(1.-smoothstep(.786,.914,u))
	SOLE.solve(rig,j,origin,pelvis,Vector4(ankle.x,ankle.y,ankle.z,sole),side_in,spread,lift*1.732,pole,bend)
	for n in range(j,j+3):
		freely(n,rig.get_bone_pose_rotation(n),smoothstep(.064,.239,u) if n==j+2 else 1.,smoothstep(.91,1.,u))

func arm(i:int,tf:Transform3D,angle:float,u:float):
	var j=5+6*i
	var s=i*2.-1.
	var first=side*s<.0
	var parent:Transform3D=rig.get_bone_global_pose(rig.get_bone_parent(j))
	var shoulder:Vector3=parent*rig.get_bone_rest(j).origin
	var upper:Vector3=rig.get_bone_rest(j+1).origin
	var lower:Vector3=rig.get_bone_rest(j+2).origin
	var start=hips+Vector3(-side*.108,.161,-.196)
	# Die äußere Hand drückt die Tür auf. Die innere löst sich vom
	# Lenkrad, greift zur Gurtzunge und stützt sich am Sitz ab.
	var hinge=Vector3(side*bar.x,height+.354,bar.y)
	var pull=hinge+Vector3(-side*([.296,.284,.19,.301,.172][index]),.036,minf(gate.length*1.1,.591)).rotated(Vector3.UP,side*angle)
	var release=smoothstep(.358,.714,u)
	var place=Vector3(side*(width+.029),height+.348,edge+(.055 if index in [2,4] else .198))
	if not first:
		pull=start
		place=Vector3(side*(width-.196),hips.y+.212,edge-.214)
	var dest=tf*pull.lerp(place,release)
	var dir=shoulder.direction_to(dest)
	var a=upper.length()
	var b=lower.length()
	var dist=clampf(shoulder.distance_to(dest),absf(a-b)+.006,a+b-.005)
	var along=(a*a+dist*dist-b*b)/(2.*dist)
	var outward=lerpf(-.428,.542,smoothstep(.22,.491,u)) if first else .624
	var pole=Vector3(s*outward,-1.,-.285) if first else Vector3(s*.775,-.337,-.854)
	var joint=dir*along+(pole-dir*pole.dot(dir)).normalized()*sqrt(maxf(.0,a*a-along*along))
	var lift=Quaternion(upper.normalized(),joint.normalized())
	var elbow=Quaternion(lift*lower.normalized(),(dir*dist-joint).normalized())*lift
	var hold=smoothstep(.011,.19,u)
	var free=smoothstep(.579 if first else .607,.944,u)
	freely(j,parent.basis.get_rotation_quaternion().inverse()*lift,hold,free)
	freely(j+1,lift.inverse()*elbow,hold,free)
	freely(j+2,Quaternion.from_euler(Vector3(.041,s*.157,s*.193)),hold,free)
	HAND.set_curl(rig,i,lerpf(.44,.221,release),.36,.086)
	for n in range(HAND.BASE+i*HAND.PER,HAND.BASE+(i+1)*HAND.PER):
		freely(n,rig.get_bone_pose_rotation(n),hold,free)

func draw(car_tf:Transform3D,u:float,angle:float):
	if not actor.emerging:return
	phase=u
	outer=car_tf.affine_inverse()
	var goal=outer*actor.global_transform
	var z=goal*standing
	var through=smoothstep(.213,.678,u)
	var stand=smoothstep(.531,.952,u)
	var lean=smoothstep(.079,.367,u)*(1.-smoothstep(.573,.897,u))
	var turn=smoothstep(.213,.603,u)
	var yaw=PI-side*PI*.5*turn
	var weight=smoothstep(.614,1.,u)
	var hips_out=hips.lerp(Vector3((width-.16)*side,hips.y+.017,edge),through)
	hips_out.z=lerpf(hips.z,edge,smoothstep(.103,.415,u))
	hips_out.x=lerpf(hips_out.x,z.x,stand)
	hips_out.z=lerpf(hips_out.z,z.z,smoothstep(.615,.918,u))
	if index==4:hips_out.z-=.046*smoothstep(.34,.489,u)*(1.-smoothstep(.611,.735,u))
	hips_out.y=lerpf(hips_out.y,z.y,smoothstep(.683,.989,u))+.019*sin(PI*through)
	# Beim Drehen auf dem Sitz geben Polster und Becken etwas nach.
	hips_out.y-=[.014,.028,.064,.017,.007][index]*smoothstep(.012,.221,u)*(1.-smoothstep(.312,.586,u))
	var pelvis:Quaternion=early[0].slerp(late[0],weight)
	var origin=seated.lerp(standing,weight)
	var rot=Basis(Vector3.UP,yaw)
	var size=seat.basis.get_scale().lerp(goal.basis.get_scale(),weight)
	var basis=rot.scaled_local(size)
	var local=Transform3D(basis,hips_out-basis*origin)
	# Gegen Ende das tatsächliche Gefälle der Straße und die Zielpose
	# übernehmen. Der erste Fuß bleibt währenddessen am selben Punkt.
	local=local.interpolate_with(goal,smoothstep(.788,1.,u))
	rig.global_transform=car_tf*local
	var tf=local.affine_inverse()
	rig.set_bone_pose_rotation(0,pelvis)
	rig.set_bone_pose_position(0,origin)
	var axis=rot.inverse()*Vector3.BACK*(-side)
	var bend=FOLD[index]*lean
	var release=smoothstep(.041,.292,u)
	var rest=smoothstep(.711,.996,u)
	freely(1,Quaternion(axis,bend*.58),release,rest)
	freely(2,Quaternion(axis,bend*.42),release,rest)
	freely(3,Quaternion.from_euler(Vector3(.228*lean,-side*.219*(1.-turn),.0)),release,rest)
	freely(4,Quaternion.from_euler(Vector3(.127*lean,-side*.353*(1.-turn),.02*side)),release,rest)
	for i in 2:
		leg(i,tf,pelvis,u)
		arm(i,tf,angle,u)
	var mood=rig.MOUTH.expression(actor.breath/2.39+rig.offset,actor.nr,.0,.0,actor.panic,actor.recoil,.0)
	rig.mood=lerpf(initial_mood,mood,smoothstep(.113,.937,u))
	rig.glance(actor.breath/2.39+u,Vector2(.016,-.052),actor.recoil,.0)
	var shadow=smoothstep(.612,.983,u)
	actor.shadow.visible=shadow>.02
	actor.shadow.scale=Vector3.ONE*maxf(.015,shadow)
