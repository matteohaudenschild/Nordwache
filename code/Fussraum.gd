extends RefCounted

# Höhen der Matten im Fahrzeugraum und der Ansatz der Pedale. Die
# genauen Schuhumrisse stammen wie beim Gehen aus dem bekleideten Netz.
const SOLE=preload("res://code/Schritt.gd")
const MAT=[.291,.28316,.3014,.35084,.53292]
const PEDAL=[-.569,-.616,-.53,-.584,-1.635]

static func place(person,key:String):
	var rig=person.suit
	var profile=SOLE.profiles[rig.id]
	var id=0 if key=="dienst" else int(key)
	var size=rig.scale.y
	var pelvis:Vector3=rig.heights[0]
	var hip:Vector3=rig.transform*pelvis
	for i in 2:
		var j=8+i*6
		var pedal=i==0 and not person.passenger
		var side=float(i*2-1)
		var shoe=SOLE.roll(profile,-.381 if pedal else (-.126 if person.passenger else -.24))
		var u:float=rig.get_bone_rest(j+1).origin.length()
		var v:float=rig.get_bone_rest(j+2).origin.length()
		var joint:Vector3=rig.heights[j]-pelvis
		var across:float=side*(.107 if pedal else .129)
		# Im Transporter liegen Pedale und Fußablage zusammen weiter
		# innen. So kann der äußere Fuß am Radkasten vorbeigleiten.
		if id==4:
			var outside=(i==0)==person.passenger
			var x=.447 if outside else (.299 if person.passenger else .328)
			across=(hip.x-x*signf(hip.x))/size
		var ankle_y:float=(MAT[id]-hip.y)/size+shoe.y
		var length=(u+v)*(.914 if pedal else .887)
		var reach=sqrt(maxf(.0,length*length-pow(joint.y-ankle_y,2)-pow(joint.x-across,2)))
		var forward=joint.z+reach
		if pedal:
			# Pedalebene z + 1,20 * (y - Matte) = PEDAL. Der Schuh
			# steht gleichzeitig auf der Ferse und mit dem Ballen am Hebel.
			var ball=SOLE.roll(profile,shoe.x-SOLE.roll(profile,.0).x+atan(1./1.2))
			forward=(hip.z-PEDAL[id])/size+1.2*shoe.y-sqrt(2.44)*ball.y
		var foot=Vector4(pelvis.x+across,pelvis.y+ankle_y,pelvis.z+forward,shoe.x)
		SOLE.solve(rig,j,pelvis,Quaternion.IDENTITY,foot,side,-.016 if id==4 and (i==0)==person.passenger else .024 if id==3 and (i==0)==person.passenger else .118)
