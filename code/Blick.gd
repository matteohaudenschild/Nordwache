extends RefCounted

# Die Augenlider hängen an derselben Kopfkette wie der Augapfel. Maße der
# rechten Augenhöhle in der Bindepose. Für die linke ist X gespiegelt.
const SOCKET=[
	Vector3(.031383,1.732059,.140809),Vector3(.032084,1.686523,.138282),
	Vector3(.031858,1.677820,.134353),Vector3(.031483,1.724082,.133654),
	Vector3(.030714,1.698251,.137122),Vector3(.032733,1.664030,.142942)]
const OPENING=[Vector2(-.006,.0016),Vector2(-.0058,.0038),Vector2(-.0044,.0022),
	Vector2(-.0054,.004),Vector2(-.006,.0014),Vector2(-.0044,.0032)]
# Geschätzte innere und äußere Lidgrenze in Millimetern, ab der
# optischen Achse des zugehörigen Kopfmodells.
const CORNERS=[
	Vector2(10.3,13.5),Vector2(12.26,13.22),Vector2(10.11,11.94),
	Vector2(12.07,13.02),Vector2(10.11,13.22),Vector2(11.58,11.75)]
static func orbit(id:int)->Vector4:
	var edges:Vector2=CORNERS[id]
	var height:Vector2=OPENING[id]*1000.
	return Vector4(height.x,height.y,edges.x,edges.y)

const LEFT=17
const RIGHT=18
const UPPER=19
const LOWER=20

static func joints(bones:Array,id:int):
	var p:Vector3=SOCKET[id]
	assert(bones.size()==LEFT)
	for side in [-1,1]:
		bones.append(["BlickL" if side<0 else "BlickR",4,Vector3(p.x*side,p.y,p.z-.0033)])
	bones.append(["Oberlid",4,Vector3(0.,p.y,p.z)])
	bones.append(["Unterlid",4,Vector3(0.,p.y,p.z)])

static func bind(key:String,id:int,a:Array,near:bool):
	var pos:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
	var bones:PackedInt32Array=a[Mesh.ARRAY_BONES]
	var weights:PackedFloat32Array=a[Mesh.ARRAY_WEIGHTS]
	var center:Vector3=SOCKET[id]
	if key.begins_with("clothes_") and not "shoes" in key:
		preload("res://code/Garderobe.gd").sections(a,key)
		return
	if key.begins_with("eyes"):
		var local=PackedVector2Array()
		local.resize(pos.size())
		for i in pos.size():
			local[i]=Vector2(pos[i].x-signf(pos[i].x)*center.x,pos[i].y-center.y)*1000.
		a[Mesh.ARRAY_TEX_UV2]=local
		if not near:return
		for i in pos.size():
			bones[i*4]=LEFT if pos[i].x<0. else RIGHT
			weights[i*4]=1.
			for z in [1,2,3]:
				weights[i*4+z]=.0
		return
	if not key.begins_with("haut"):return
	var opening:Vector2=OPENING[id]
	var middle:float=(opening.y+opening.x)*.5
	var half:float=(opening.y-opening.x)*.5
	# Die Auflage der Brauen und die Details der Augenhöhle liegen als
	# Millimeterkoordinaten der Bindepose direkt auf dem Hautnetz. So
	# bleiben sie beim Blinzeln und in allen drei Detailstufen haften.
	var face=PackedVector2Array()
	face.resize(pos.size())
	var hints=PackedColorArray()
	hints.resize(pos.size())
	for i in pos.size():
		var p=pos[i]-center
		if absf(p.y)>.142:continue
		face[i]=Vector2(pos[i].x,p.y)*1000.
		var x=absf(pos[i].x)-center.x
		var ear=smoothstep(.061,.08,absf(pos[i].x))*(1.-smoothstep(.024,.068,absf(p.y+.029)))
		var cheek=(1.-smoothstep(.006,.039,Vector2(x-.004,p.y+.026).length()))*smoothstep(-.026,.006,p.z)
		var nose=(1.-smoothstep(.006,.014,absf(pos[i].x)))*smoothstep(.009,.021,p.z)
		var shade=1.-smoothstep(.006,.024,Vector2(x,(p.y-middle)*1.336).length())
		shade*=smoothstep(-.011,.002,p.z)*(.53+.33*smoothstep(-.004,.003,p.y))
		var frontness=smoothstep(-.032,-.005,p.z)
		hints[i]=Color(shade,maxf(ear,maxf(.55*cheek,.39*nose)),frontness)
		if not near or absf(p.y)>.019 or p.z<-.009:continue
		if absf(x)>.021:continue
		var h=p.y-middle-.052*x
		var width=1.-smoothstep(.003,.0176,absf(x-.00038))
		if id==0 and x>.0:width=1.-smoothstep(.003,.0185,x-.00038)
		if id==5 and x<0.:width=1.-smoothstep(.003,.0199,absf(x))
		var spread=1.-smoothstep(half*.974,half+.0109,absf(h))
		var front=smoothstep(-.009,.003,p.z)
		var weight=width*spread*front
		if weight<.0005:continue
		var j=i*4
		bones[j]=4
		bones[j+1]=UPPER if h>=.0 else LOWER
		weights[j]=1.-weight
		weights[j+1]=weight
		weights[j+2]=.0
		weights[j+3]=.0

	a[Mesh.ARRAY_TEX_UV2]=face
	a[Mesh.ARRAY_COLOR]=hints

static func pose(rig,strength:float,direction:Vector2):
	rig.actor.set_instance_shader_parameter("mimik",Vector4(direction.x,direction.y,strength,rig.mood))
	var open:Vector2=OPENING[rig.id]
	var gap=open.y-open.x
	var socket:Vector3=SOCKET[rig.id]
	var rest=Vector3(0.,socket.y,socket.z)-rig.heights[4]
	rig.set_bone_pose_position(UPPER,rest+Vector3(0.,-.875*gap,.00183)*strength)
	var smile=maxf(.0,rig.mood)*(.000845 if rig.id in [1,3] else .000633)*(1.-strength)
	rig.set_bone_pose_position(LOWER,rest+Vector3(0.,.291*gap,.00144)*strength+Vector3.UP*smile)
	var blink=smoothstep(.67,.96,strength)
	for i in [LEFT,RIGHT]:
		var center=rig.heights[i]-rig.heights[4]
		rig.set_bone_pose_position(i,center+Vector3.FORWARD*.00141*blink)
	var turn=Quaternion.from_euler(Vector3(-direction.y,direction.x,0.))
	rig.set_bone_pose_rotation(LEFT,turn)
	rig.set_bone_pose_rotation(RIGHT,turn)

# Die Abstände sind länger als die eigentliche Bewegung. Nach einer kurzen
# Schließphase öffnet sich das Oberlid etwas langsamer, als es herabfällt.
static func blink(time:float)->float:
	var x=fposmod(time,17.713)
	if x>14.843:x-=14.843
	elif x>10.019:x-=10.019
	elif x>7.427:x-=7.427
	elif x>3.189:x-=3.189
	return smoothstep(.0,.078,x)*(1.-smoothstep(.106,.239,x))

static func saccade(time:float)->Vector2:
	var a=time*1.126
	var n=floorf(a)
	var sweep=smoothstep(.0,.091,a-n)
	return Vector2(lerpf(sin(n*5.161),sin((n+1.)*5.161),sweep)*.041,
		lerpf(cos(n*2.013),cos((n+1.)*2.013),sweep)*.020)
