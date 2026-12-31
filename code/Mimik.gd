extends RefCounted

# Mundmitte und halbe Breite pro Kopf, Millimeter ab der Augenachse.
# Die beiden Mundwinkel bewegen die Wangen mit. Die Mitte der Lippen
# bleibt geschlossen, die Gewichte überlappen sich am Nasenflügel.
const MOUTH=[
	Vector2(-74.4,23.5),Vector2(-67.9,22.2),Vector2(-80.6,22.5),
	Vector2(-67.3,25.2),Vector2(-73.3,23.8),Vector2(-74.5,22.1)]
const FIRST=29
const LOOK=preload("res://code/Blick.gd")

static func joints(bones:Array,id:int):
	assert(bones.size()==FIRST)
	var m:Vector2=MOUTH[id]
	var eye:Vector3=LOOK.SOCKET[id]
	for j in 2:
		var p=Vector3((2*j-1)*m.y*.001,eye.y+.001*m.x,eye.z+.012)
		bones.append(["Mundwinkel"+str(j),4,p])

static func fit(id:int,mesh:Array):
	var m:Vector2=MOUTH[id]
	var center:Vector3=LOOK.SOCKET[id]
	center.x=.0
	var p:PackedVector3Array=mesh[Mesh.ARRAY_VERTEX]
	var ids:PackedInt32Array=mesh[Mesh.ARRAY_BONES]
	var weights:PackedFloat32Array=mesh[Mesh.ARRAY_WEIGHTS]
	for i in p.size():
		if p[i].y>center.y-.013 or p[i].y<center.y-.128 or p[i].z<center.z-.023:continue
		var point=(p[i]-center)*1000.
		var x=absf(point.x)
		if x>69.:continue
		var y=point.y-m.x
		var reach=Vector2((x-m.y)*1.165,y)
		var corner=(1.-smoothstep(3.,31.,reach.length()))*(.143+.857*smoothstep(m.y*.242,m.y*.977,x))
		var cheek=1.-smoothstep(4.,25.,Vector2(x-34.,(y-28.)*.94).length())
		var front=smoothstep(-23.,3.,point.z)
		var factor=(corner+(1.-corner)*.435*cheek)*front
		var j=i*4
		if factor<.0004 or ids[j]!=4 or ids[j+1] in [LOOK.UPPER,LOOK.LOWER]:continue
		ids[j+1]=FIRST+int(point.x>.0)
		weights[j]=1.-factor
		weights[j+1]=factor
		weights[j+2]=.0
		weights[j+3]=.0

static func pose(rig,mood:float):
	for j in 2:
		var signum=float(j*2-1)
		var base=rig.heights[FIRST+j]-rig.heights[4]
		var asym=1.+signum*(.083 if rig.id in [1,2,5] else -.065)
		var move=Vector3(signum*.00419,.00481,-.00295)*mood*asym
		if mood<.0:move=Vector3(signum*.00152,.00298,-.00073)*mood*asym
		rig.set_bone_pose_position(FIRST+j,base+move)

static func expression(time:float,id:int,contact:float,action:float,panic:float,hit:float,fall:float)->float:
	var relax=.074*cos(time*1.05+id)+.052*sin(time*2.83)
	var ordinary=.113+.048*sin(float(id)*4.5)+relax
	var greeting=contact*(.365+.104*cos(time*2.21))+.513*action
	var fear=maxf(clampf(panic,.0,1.)*.82,hit)
	return clampf(lerpf(ordinary+greeting,-.924,fear)*(1.-fall),-1.,1.)
