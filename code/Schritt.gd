extends RefCounted

# Die Stützfunktion jeder Schuhsohle liefert den Abstand des Knöchels
# zum Boden bei einem Winkel. Ihr Integral ist die horizontale Verschiebung
# beim Abrollen um den jeweils tiefsten Punkt.
const ROAD=preload("res://code/Fahrgrund.gd")
const LOW=-.53
const INC=.016
const N=104
const WALK=TAU/4.68
const RUN=2.026
const SCALE=[1.,.959,.975,.978,.997,.942]
static var profiles={}

static func prepare(a:Array,joints:Array,id:int):
	var vertices:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
	var bone:PackedInt32Array=a[Mesh.ARRAY_BONES]
	var weights:PackedFloat32Array=a[Mesh.ARRAY_WEIGHTS]
	var outline=PackedVector2Array()
	var sample=[{},{}]
	for i in vertices.size():
		var p=vertices[i]
		var j=10 if p.x<.0 else 16
		var point:Vector3=p-joints[j][2]
		if p.y<.14:
			outline.append(Vector2(-point.y,point.z))
			if not profiles.has(id):
				var group=sample[int(j==16)]
				var cell=Vector2i(roundi(point.x*29.),roundi(point.z*42.))
				if cell not in group or point.y<group[cell].y:group[cell]=point
		# Eine durchgehende Laufsohle. Nur der Schaft darf sich am
		# unteren Ende der Wade noch verformen.
		if p.y>.164:continue
		var bend=smoothstep(.058,.164,p.y)
		var lower=0.
		for w in 4:
			var at=i*4+w
			if bone[at]==j-1:lower+=weights[at]*bend
			weights[at]=0.
		bone[i*4]=j
		bone[i*4+1]=j-1
		weights[i*4]=1.-lower
		weights[i*4+1]=lower
	if profiles.has(id):return
	var table=PackedVector2Array()
	var zero=0
	var min_height=INF
	var travel=.0
	var last=.0
	for i in N:
		var theta=LOW+INC*i
		var dir=Vector2.from_angle(theta)
		var distance=.0
		for p in outline:distance=maxf(distance,p.dot(dir))
		if distance<min_height:
			min_height=distance
			zero=i
		if i>0:travel+=INC*.5*(distance+last)
		table.append(Vector2(distance,travel))
		last=distance
	var origin=table[zero].y
	for i in table.size():table[i].y-=origin
	profiles[id]=[table,zero,min_height,PackedVector3Array(sample[0].values()),PackedVector3Array(sample[1].values())]

static func roll(profile:Array,delta:float)->Vector3:
	var t=clampf(float(profile[1])+delta/INC,.0,N-1.00001)
	var i=floori(t)
	var arc:Vector2=profile[0][i].lerp(profile[0][i+1],t-i)
	return Vector3(LOW+t*INC,arc.x,arc.y)

static func target(id:int,ankle:Vector3,t:float,stride:float,rush:float,span:float,signum:float)->Vector4:
	var time=lerpf(.579,.351,rush)
	var travel=clampf((t-time)/(1.-time),.0,1.)
	var margin=lerpf(.092,.051,rush)
	var swing=smoothstep(margin,1.-margin,travel)
	swing-=rush*.088*smoothstep(.48,.757,travel)*(1.-smoothstep(.786,.958,travel))
	var heel=-.183*(1.-smoothstep(.0,.103,t)+smoothstep(.791,.952,t))*(1.-rush*.75)
	var toe=.694*(smoothstep(.398,.658,t)-smoothstep(.681,.884,t))
	var run_toe=1.026*(smoothstep(.212,.495,t)-smoothstep(.537,.837,t))
	var angle=heel+lerpf(toe,run_toe,rush)
	var arc=roll(profiles[id],angle*stride)
	var curve=sin(travel*PI)
	var rise=curve*curve*lerpf(.056,.178,rush)
	var step=span*(lerpf(.245,.148,rush)-t+swing)
	var width=lerpf(.121,.079-rush*.015,stride)
	var side=signum*(width+.015*curve*curve*stride)
	return Vector4(side,arc.y+rise*stride,ankle.z+step*stride+arc.z,arc.x)

static func solve(rig,j:int,origin:Vector3,pelvis:Quaternion,foot:Vector4,signum:float,spread:=.118,lift:=.0,guide:=Vector3.ZERO,cushion:=.0):
	var rest=rig.heights
	var a:Vector3=origin+pelvis*(rest[j]-rest[0])
	var upper:Vector3=rest[j+1]-rest[j]
	var lower:Vector3=rest[j+2]-rest[j+1]
	var goal=Vector3(foot.x,foot.y,foot.z)
	var u=upper.length()
	var v=lower.length()
	var dist=clampf(a.distance_to(goal),absf(u-v)+.002,u+v-.0001)
	# Vor dem Strecken des Knies die Reserve im Gelenk stetig abbauen.
	# In der Luft verzögert sich so der Auftritt, am Boden bleibt die
	# Stützlänge für den Kontakt von Schuh und Straßenbelag unverändert.
	if cushion>.0004:
		var full=u+v-.0001
		var excess=a.distance_to(goal)-(full-cushion)
		if excess>.0:
			dist=full-cushion*exp(-excess/cushion)
			goal=a+a.direction_to(goal)*dist
	var line=a.direction_to(goal)
	var along=(u*u-v*v+dist*dist)/(2.*dist)
	var pole=guide if not guide.is_zero_approx() else Vector3(signum*spread,lift,1.)
	var joint=line*along+(pole-line*pole.dot(line)).normalized()*sqrt(maxf(.0,u*u-along*along))
	var thigh=Quaternion(upper.normalized(),joint.normalized())
	var calf=Quaternion(lower.normalized(),(goal-a-joint).normalized())
	var sole=Quaternion(Vector3.RIGHT,foot.w)
	rig.set_bone_pose_rotation(j,pelvis.inverse()*thigh)
	rig.set_bone_pose_rotation(j+1,thigh.inverse()*calf)
	rig.set_bone_pose_rotation(j+2,calf.inverse()*sole)

# Ferse, Ballen und Außenseite der Sohle einzeln auf der Weltoberfläche
# absetzen. Im Schwung bleibt die im Gangzyklus vorgesehene Fußfreiheit.
static func sole(tf:Transform3D,foot:Vector4,profile:Array,leg:int)->float:
	var center=tf*Vector3(foot.x,0.,foot.z)
	var axis=tf.basis*Basis(Vector3.RIGHT,foot.w)
	var offset=-INF
	var lowest=INF
	# Nur die Geländedifferenz anwenden. Die Stützfunktion des vollständigen
	# Schuhs hat die Rundung schon berücksichtigt, die Stichprobe ist gröber.
	for v in profile[3+leg]:
		var arm:Vector3=axis*v
		lowest=minf(lowest,arm.y)
		offset=maxf(offset,ROAD.level(Vector2(center.x+arm.x,center.z+arm.z))-center.y-arm.y)
	return clampf((offset+lowest)/maxf(.1,tf.basis.y.y),-.074,.074)

static func plant(rig,gait:float,stride:float,rush:float,forward_lean:float):
	var cycle=fposmod(gait/TAU-.25,1.)
	var rest=rig.heights
	var span=lerpf(WALK,RUN,rush)*SCALE[rig.id]
	var left=target(rig.id,rest[10],fposmod(cycle+.5,1.),stride,rush,span,-1.)
	var right=target(rig.id,rest[16],cycle,stride,rush,span,1.)
	var grade=.0
	if rig.grounding:
		var tf=rig.global_transform
		if rig.tier<2:
			var dl=sole(tf,left,profiles[rig.id],0)
			var dr=sole(tf,right,profiles[rig.id],1)
			left.y+=dl
			right.y+=dr
			grade=(dl+dr)*.5
	var balance=sin((cycle-.043)*TAU)
	var sway=balance*stride
	var turn=cos((cycle-.046)*TAU)*stride
	var pelvis=Quaternion.from_euler(Vector3(forward_lean,-.091*turn,.018*sway))
	var body:Vector3=rest[0]
	var drop=lerpf(.041+.026*cos((cycle+.011)*TAU*2.),.067+.046*sin((cycle+.064)*TAU*2.),rush)
	body.y+=grade
	body.x+=.028*sway
	body.y-=rest[10].y-float(profiles[rig.id][2])+.004+stride*drop
	# Nur so weit anheben, wie es bei gestrecktem Knie möglich ist.
	for j in [8,14]:
		var f=left if j==8 else right
		var hip:Vector3=pelvis*(rest[j]-rest[0])
		var dx=body.x+hip.x-f.x
		var dz=body.z+hip.z-f.z
		var leg:float=rest[j].distance_to(rest[j+1])+rest[j+1].distance_to(rest[j+2])-.0017
		body.y=minf(body.y,f.y-hip.y+sqrt(maxf(.01,leg*leg-dx*dx-dz*dz)))
	rig.set_bone_pose_position(0,body)
	rig.set_bone_pose_rotation(0,pelvis)
	solve(rig,8,body,pelvis,left,-1.)
	solve(rig,14,body,pelvis,right,1.)
