extends RefCounted

# Die Füße stehen vor dem Sessel. Der Körper bewegt sich auf das Polster
# zurück, die Knie folgen aus den wirklichen Ober- und Unterschenkellängen.
const SOLE=preload("res://code/Schritt.gd")
const PALM=preload("res://code/Greifen.gd")
const BACK=.475
const HIP=.589
static func blend(rig,j:int,q:Quaternion,w:float):
	rig.set_bone_pose_rotation(j,rig.get_bone_pose_rotation(j).slerp(q,w))

static func hands(rig,i:int,w:float,down:float):
	var j=5+6*i
	var side=i*2.-1.
	var hand=PALM.profiles[rig.id][i]
	var fingers:Vector3=hand[1]
	var palm:Vector3=hand[3]
	var pelvis:Vector3=rig.get_bone_pose_position(0)
	var parent:Transform3D=rig.get_bone_global_pose(rig.get_bone_parent(j))
	var shoulder:Vector3=parent*rig.get_bone_rest(j).origin
	var upper:Vector3=rig.get_bone_rest(j+1).origin
	var lower:Vector3=rig.get_bone_rest(j+2).origin
	var armrest=(rig.id==1 and i==1) or (rig.id==2 and i==0)
	var size:Vector3=rig.get_parent().scale
	var turn=-.216 if armrest else (-.584 if rig.id!=3 else -.847)
	var tip=Vector3(side*turn,((-.089 if rig.id==1 else -.25) if armrest else -.071)-.812*down,1.).normalized()
	var along=Vector3(-side*(.164 if armrest else .081),-1.,-.01)
	var across=(along-tip*along.dot(tip)).normalized()
	var desired=Basis(tip,across,tip.cross(across))
	var orient=(desired*Basis(fingers,palm,fingers.cross(palm)).transposed()).orthonormalized().get_rotation_quaternion()
	# Die Armlehne liegt im Raum fest. Auf dem Schoß folgt die Hand
	# dagegen dem Oberschenkel. Die Finger bleiben locker gekrümmt.
	var hand_y:float=[.128,.059,.11,.084][rig.id]
	var w_side:float=[.182,.203,.199,.197][rig.id]
	var dest=pelvis+Vector3(side*(w_side+.046*down),hand_y+.004*i-.117*down,.225-.019*i+.192*down)
	if armrest:
		dest=pelvis+Vector3(side*.384/size.x,((.186 if rig.id==1 else .2)-.037*down)/size.y,(.165+.07*down)/size.z)
	PALM.set_curl(rig,i,lerpf(.26,.187 if armrest else .102,w),.279,.053)
	var a=upper.length()
	var b=lower.length()
	var d=clampf(dest.distance_to(shoulder),absf(a-b)+.004,a+b-.001)
	var axis=shoulder.direction_to(dest)
	var z=(a*a+d*d-b*b)/(2.*d)
	var pole=Vector3(side*.557,-.846,-.917) if armrest else Vector3(side*.541,-1.,-.239)
	var joint=axis*z+(pole-axis*pole.dot(axis)).normalized()*sqrt(maxf(.0,a*a-z*z))
	var arm=Quaternion(upper.normalized(),joint.normalized())
	var elbow=Quaternion(arm*lower.normalized(),(axis*d-joint).normalized())*arm
	blend(rig,j,parent.basis.get_rotation_quaternion().inverse()*arm,w)
	blend(rig,j+1,arm.inverse()*elbow,w)
	blend(rig,j+2,elbow.inverse()*orient,w)

# Lage der geneigten, um 12 mm nachgebenden Sitzfläche im lokalen
# Koordinatensystem des Gastes, einschließlich der gerundeten Vorderkante.
static func limit(size:Vector3)->Vector4:
	return Vector4((.501-.012+.526*.043-.025)/size.y,.043*size.z/size.y,-.224/size.z,.076/size.z)

static func pose(rig,w:float,down:float):
	var size:Vector3=rig.get_parent().scale
	var pelvis:Quaternion=rig.get_bone_pose_rotation(0)
	var start:Vector3=rig.get_bone_pose_position(0)
	var bow=sin(w*PI)
	var goal=Vector3(.0,HIP/size.y,-BACK/size.z)
	var origin=start.lerp(goal,w)
	origin.z-=.024*bow
	var slump=down*down
	pelvis=pelvis.slerp(Quaternion(Vector3.RIGHT,.025+.492*slump),w)
	rig.set_bone_pose_position(0,origin)
	rig.set_bone_pose_rotation(0,pelvis)
	var profile=SOLE.profiles[rig.id]
	var shoe=SOLE.roll(profile,.0)
	for i in 2:
		var j=8+i*6
		var side=i*2.-1.
		var z:float=rig.heights[j+2].z
		var end=Vector4(side*.121,shoe.y,z,shoe.x)
		SOLE.solve(rig,j,origin,pelvis,end,side)
	var lean=.446*bow+.039*w*(rig.id-1)
	blend(rig,1,Quaternion.from_euler(Vector3(.047+.37*slump,.008,(.029*(rig.id-2))-.076*down)),w)
	rig.set_bone_pose_rotation(2,Quaternion(Vector3.RIGHT,lean+.091*slump)*rig.get_bone_pose_rotation(2))
	rig.set_bone_pose_rotation(4,Quaternion(Vector3.RIGHT,-.696*lean+.575*slump)*rig.get_bone_pose_rotation(4))
	for i in 2:hands(rig,i,smoothstep(.0,.957,w),slump)

static func spans(rig)->Array:
	var result=[]
	for limb in [[4,4,.132],[3,4,.11],[1,3,.183],[0,1,.196],[5,6,.086],[6,7,.069],[11,12,.086],[12,13,.069],[8,9,.123],[9,10,.085],[14,15,.123],[15,16,.085]]:
		result.append([rig.get_bone_global_pose(limb[0]).origin,rig.get_bone_global_pose(limb[1]).origin,limb[2]])
	return result
