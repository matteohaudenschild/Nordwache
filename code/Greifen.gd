extends RefCounted

# Die Handfläche liegt schräg im lokalen Raum der Bindepose. Jede Hand hat
# drei Gelenke für die Finger und eine eigene Achse für den Daumenballen.
const BASE=21
const PER=4
static var profiles={}
static func joints(bones:Array,id:int):
	assert(bones.size()==BASE)
	var rows=[]
	for k in 2:
		var hand=7+k*6
		var first=BASE+k*PER
		var signum=k*2.-1.
		var wrist:Vector3=bones[hand][2]
		var along=Vector3(signum*.037,-.079,.084 if id%2==1 else .094).normalized()
		var up=along.cross(Vector3.RIGHT).normalized()
		var inner=along.cross(up)*signum
		var palm=(inner*.847-up*.531).normalized()
		var width=(up*.847+inner*.531).normalized()
		var axis=along.cross(palm).normalized()
		var length:float=[1.,.945,.983,.961,.965,.923][id]
		var side="R" if k==0 else "L"
		for j in 3:
			var p=wrist+length*(along*[.108,.148,.176][j]-palm*[.011,.008,.003][j])
			bones.append(["Finger"+str(j+1)+side,hand if j==0 else first+j-1,p])
		bones.append(["Daumen"+side,hand,wrist+length*(along*.049+width*.042+palm*.009)])
		rows.append([wrist,along,width,palm,axis,length])
	profiles[id]=rows

static func fit(id:int,mesh:Array):
	var pts:PackedVector3Array=mesh[Mesh.ARRAY_VERTEX]
	var hands:PackedInt32Array=mesh[Mesh.ARRAY_BONES]
	var weights:PackedFloat32Array=mesh[Mesh.ARRAY_WEIGHTS]
	for i in pts.size():
		var j=i*4
		if hands[j]!=7 and hands[j]!=13:continue
		var k=int(hands[j]==13)
		var src=profiles[id][k]
		var p=(pts[i]-src[0])/src[5]
		var along=src[1].dot(p)
		var lateral=src[2].dot(p)
		var inner=src[3].dot(p)
		var n=BASE+k*PER
		var w=.0
		if lateral>.043 and inner>.004 and along<.141:
			w=smoothstep(.04,.07,lateral)*smoothstep(.032,.077,along)
			n+=3
		elif along>.089:
			var ref=along-.213*minf(.0,lateral)
			if ref>.165:
				n+=2
				w=smoothstep(.165,.185,ref)
			elif ref>.133:
				n+=1
				w=smoothstep(.133,.161,ref)
			else:w=smoothstep(.092,.122,ref)
		else:continue
		if n==BASE+k*PER+1 or n==BASE+k*PER+2:hands[j]=n-1
		hands[j+1]=n
		weights[j]=1.-w
		weights[j+1]=w
		weights[j+2]=.0
		weights[j+3]=.0

static func set_curl(rig,k:int,grasp:float,thumb:float,opposition:=.0):
	var base=BASE+k*PER
	var data=profiles[rig.id][k]
	var axis=data[4]
	rig.set_bone_pose_rotation(base,Quaternion(axis,grasp*.919))
	rig.set_bone_pose_rotation(base+1,Quaternion(axis,grasp*1.17))
	rig.set_bone_pose_rotation(base+2,Quaternion(axis,grasp*.68))
	var cross_axis=data[2].cross(data[3]).normalized()
	# Beim Greifen kommt der Daumen den übrigen Fingern entgegen.
	rig.set_bone_pose_rotation(base+3,Quaternion(axis,opposition)*Quaternion(cross_axis,thumb))
