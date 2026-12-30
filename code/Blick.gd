extends RefCounted

# Die Augenlider hängen an derselben Kopfkette wie der Augapfel. Maße der
# rechten Augenhöhle in der Bindepose. Für die linke ist X gespiegelt.
const SOCKET=[
	Vector3(.031383,1.732059,.140809),Vector3(.032084,1.686523,.138282),
	Vector3(.031858,1.677820,.134353),Vector3(.031483,1.724082,.133654),
	Vector3(.030714,1.698251,.137122),Vector3(.032733,1.664030,.142942)]
const OPENING=[Vector2(-.006,.0016),Vector2(-.0058,.0038),Vector2(-.0044,.0022),
	Vector2(-.0054,.004),Vector2(-.006,.0014),Vector2(-.0044,.0032)]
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
	if key.begins_with("eyebrow"):
		# Die mittlere Brauenpartie etwas anheben und den äußeren Bogen abflachen.
		var high=key.ends_with("007")
		for i in pos.size():
			var x=absf(pos[i].x)
			var inner=1.-smoothstep(.011,.043,x)
			var edge=smoothstep(.04,.053,x)
			var up=.00429*inner-.00187*edge if high else .0011+.00173*inner
			if high:
				var line=center.y+(.012 if id==5 else .0156)+.224*(x-.027)
				up+=clampf(.42*(pos[i].y-line),-.0013,.0013)
			pos[i]+=Vector3(.00104*signf(pos[i].x),up,.00032+.00054*inner)
		return
	if key.begins_with("eyes"):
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
	var hints=PackedVector2Array()
	hints.resize(pos.size())
	for i in pos.size():
		var p=pos[i]-center
		if absf(p.y)>.123:continue
		var x=absf(pos[i].x)-center.x
		var ear=smoothstep(.061,.08,absf(pos[i].x))*(1.-smoothstep(.024,.068,absf(p.y+.029)))
		var cheek=(1.-smoothstep(.006,.039,Vector2(x-.004,p.y+.026).length()))*smoothstep(-.026,.006,p.z)
		var nose=(1.-smoothstep(.006,.014,absf(pos[i].x)))*smoothstep(.009,.021,p.z)
		var shade=1.-smoothstep(.006,.024,Vector2(x,(p.y-middle)*1.336).length())
		shade*=smoothstep(-.011,.002,p.z)*(.53+.33*smoothstep(-.004,.003,p.y))
		hints[i]=Vector2(shade,maxf(ear,maxf(.55*cheek,.39*nose)))
		if not near or absf(p.y)>.019 or p.z<-.009:continue
		if absf(x)>.021:continue
		var h=p.y-middle-.052*x
		var width=1.-smoothstep(.003,.0176,absf(x-.00038))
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

	a[Mesh.ARRAY_TEX_UV2]=hints

static func pose(rig,strength:float,direction:Vector2):
	var open:Vector2=OPENING[rig.id]
	var gap=open.y-open.x
	var socket:Vector3=SOCKET[rig.id]
	var rest=Vector3(0.,socket.y,socket.z)-rig.heights[4]
	rig.set_bone_pose_position(UPPER,rest+Vector3(0.,-.875*gap,.00183)*strength)
	rig.set_bone_pose_position(LOWER,rest+Vector3(0.,.291*gap,.00144)*strength)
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
