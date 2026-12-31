extends Node3D
const ROAD=preload("res://code/Fahrgrund.gd")
const SEAT=preload("res://code/Sitz.gd")
var fabric:ShaderMaterial
var emerging:=false
var sitting:=.0:
	set(value):
		if outfit and nr in [1,3] and (value>.0)!=(sitting>.0):
			if value>.0 and not fabric:
				fabric=outfit.look_material(1).duplicate()
				fabric.set_shader_parameter("polster",SEAT.limit(scale))
			outfit.actor.set_surface_override_material(1,fabric if value>.0 else null)
		sitting=value
const GAIT=preload("res://code/Schritt.gd")
var torso:MeshInstance3D
var legs=[]
var arms=[]
var shadow:MeshInstance3D
var gait:=0.
var breath:=0.
var stride:=0.
var nr:int
var vitality:=100.
var dead:=false
var recoil:=0.
var stagger:=0.
var fall_time:=0.
var panic:=0.
var arm_side:=1.
var facing:=0.
var capsule_pos:=Vector3.ZERO
var path_t:=0.
var backtrack:=false
var at_rest:=false
var outfit:Node3D
var last_motion:=0.
var close_view:=false
var wave_state:=0.
var reply:=.0
const ANSWER=1.86
func set_reply(value:float):
	reply=value
	if outfit and outfit.mic:outfit.mic.set_shader_parameter("sende",float(value>.0))

func respond():
	if dead or nr!=0:return
	set_reply(ANSWER)
	last_pose=-1.
var world
var style:=0
var pose_time:=0.
var last_pose:=-1.
func prepare_outfit():
	if outfit:return
	outfit=preload("res://code/Darsteller.gd").new()
	outfit.visible=false
	add_child(outfit)
	outfit.create(world,nr,style)
	outfit.grounding=true
	if reply>.0:set_reply(reply)

func lod(eye:Vector2):
	if not visible:return
	var d=flat().distance_squared_to(eye)
	var near=sitting>.0 or d<(625. if close_view else 484.)
	var quality:int=world.detail_level
	var mult=[.71,1.,1.395][quality]
	var current=outfit.tier if outfit else 0
	var hi=mult*(21. if current==0 else 15.)
	var med=mult*(100. if current<2 else 79.)
	var lod_step=0 if d<hi else (1 if d<med else 2)
	if near==close_view:
		if near:outfit.set_tier(lod_step)
		return
	if near and not outfit:prepare_outfit()
	near=near and outfit and outfit.actor.mesh!=null
	close_view=near
	if outfit:
		outfit.visible=near
		if near:outfit.set_tier(lod_step)
	torso.visible=not near
	for m in legs+arms:m.visible=not near
	rig()
func rig():
	if not close_view or emerging:return
	if not dead and stagger<=0. and last_pose>=0. and (sitting==.0 or sitting==1.):
		var step=(.011 if stride>.04 or wave_state>0. else .028) if outfit.tier==0 else (.028 if outfit.tier==1 else .049)
		if pose_time-last_pose<step:return
	last_pose=pose_time
	outfit.animate(gait,stride,breath,wave_state,panic,recoil,smoothstep(0.,.782,fall_time))
	if reply>.0 and not dead and stagger<=.0:
		var t=ANSWER-reply
		var nod=sin(PI*smoothstep(.046,.469,t))-.286*sin(PI*smoothstep(.469,.795,t))
		var q=outfit.get_bone_pose_rotation(4)
		outfit.set_bone_pose_rotation(4,q*Quaternion(Vector3.RIGHT,nod*.146))
	if sitting>.0:SEAT.pose(outfit,sitting,smoothstep(.0,.782,fall_time))
func restore():
	if reply>.0:set_reply(.0)
	sitting=.0
	wave_state=.0
	last_pose=-1.
	vitality=100.
	rotation.x=0.
	rotation.z=0.
	position.y=ROAD.level(flat())
	dead=false
	recoil=0.
	panic=0.
	stagger=0.
	fall_time=0.
	at_rest=false
	if shadow:
		shadow.position=Vector3.ZERO
		shadow.scale=Vector3.ONE
		shadow.rotation=Vector3.ZERO
	shadow.visible=true
	gait=0.
	stride=0.
	update(.016)
func harm(lost:int,from:Vector3,player):
	if reply>.0:set_reply(.0)
	if dead:return
	vitality=maxf(0.,vitality-lost)
	recoil=1.
	stagger=.192
	panic=4.64
	if vitality>0:return
	dead=true
	arm_side=1. if randf()>.5 else -1.
	fall_time=0.
	var away=Vector2(position.x-from.x,position.z-from.z).normalized()
	var candidates=[away,away.rotated(1.48),away.rotated(-1.48),-away]
	for way in candidates:
		if player.space(flat()+way*.81,.187) and player.space(flat()+way*1.438,.165):
			away=way
			break
	facing=atan2(away.x,away.y)
func reaction(dt:float):
	if at_rest or emerging:return
	stagger=maxf(0.,stagger-dt)
	panic=maxf(0.,panic-dt)
	recoil=move_toward(recoil,0.,dt*3.1)
	if not dead:
		rotation.x=recoil*.133
		rotation.z=-.064*recoil
		return
	fall_time+=dt
	var t=clampf(fall_time/.792,0.,1.)
	var u=t*t*(3.-2.*t)
	if sitting>.0:
		rotation.x=.0
		rotation.z=.0
		rig()
		if fall_time>1.3:at_rest=true
		return
	var bounce=.031*exp(-20.*maxf(0.,fall_time-.735))*maxf(0.,sin((fall_time-.735)*39.))
	rotation.y=lerp_angle(rotation.y,facing,1.-exp(-dt*12.))
	rotation.x=u*PI*.5+bounce
	rotation.z=arm_side*.086*u
	position.y=ROAD.level(flat())+.155*u
	shadow.visible=t<.44
	torso.rotation=Vector3(-.072*sin(t*PI),.099*arm_side*u,arm_side*.032*u)
	for i in 2:
		var s=float(i*2-1)
		arms[i].rotation=Vector3(.06*u+.48*sin(t*PI),0.,s*(.22+.24*(1.+s*arm_side))*u)
		legs[i].rotation=Vector3(.083*u+.36*sin(t*PI),.018*s,.158*s*u)
	rig()
	if fall_time>1.3:at_rest=true

# Treffervolumen der animierten Figur im lokalen Koordinatensystem.
func impact(a:Vector3,z:Vector3,extra:float)->Variant:
	if not visible:return null
	var frame=outfit.global_transform if emerging else global_transform
	var basis_inv=frame.affine_inverse()
	var p=basis_inv*a
	var q=basis_inv*z
	var best:Variant=null
	var dd=INF
	var v=Vector3.UP
	var spans=[[v*1.61,v*1.732,.124],[v*.916,v*1.384,.221],[v*1.435,v*1.598,.118]]
	for i in 2:
		var x=float(i*2-1)
		var base=Vector3(x*.22,1.395,0)
		var hip=Vector3(x*.107,.893,0)
		spans.append([base,base-arms[i].basis.y*.557,.086])
		spans.append([hip,hip-legs[i].basis.y*.796,.112])
	if (sitting>.0 or emerging) and outfit:spans=SEAT.spans(outfit)
	for pair in spans:
		var pts=Geometry3D.get_closest_points_between_segments(p,q,pair[0],pair[1])
		var rr=pair[2]+extra
		var d2=pts[0].distance_squared_to(pts[1])
		if d2>rr*rr:continue
		var d=maxf(.0,pts[0].distance_to(p)-sqrt(maxf(.0,rr*rr-d2)))
		if d<dd:
			dd=d
			best=frame*(p+p.direction_to(q)*d)
	return best

func build(k,id:int,p:Vector2,a:=0.):
	world=k
	nr=id
	position=Vector3(p.x,ROAD.level(p),p.y)
	rotation.y=a
	torso=k.put("figur"+str(id),Vector3.ZERO,0.,self)
	shadow=k.put("schatten",Vector3.ZERO,0.,self)
	for s in [-1,1]:
		arms.append(k.put("arm"+str(id),Vector3(s*.23,1.389,0),0.,self))
		legs.append(k.put("bein"+str(id),Vector3(s*.094,.887,0),0.,self))
	# Fußgänger sind auch in den Spiegeln und der Rückfahrkamera sichtbar.
	for part in [torso,shadow]+arms+legs:part.layers|=128
	if id%2==1:scale=Vector3(.874,.944,.941)
	elif id==2:scale=Vector3(1.03,1.007,1.021)
	breath=id*1.72

func flat() -> Vector2:
	return Vector2(position.x,position.z)

func set_flat(p:Vector2):
	if dead:return
	position=Vector3(p.x,ROAD.level(p),p.y)

func update(dt:float,moved:=0.,wave:=0.):
	if dead:return
	if reply>.0:
		reply=maxf(.0,reply-dt)
		if reply<=.0:set_reply(.0)
	pose_time+=dt
	stride=lerpf(stride,clampf(absf(moved)*10./maxf(.001,dt),0.,1.),1.-exp(-dt*15.))
	var cycle=lerpf(GAIT.WALK,GAIT.RUN,minf(1.,panic))*GAIT.SCALE[nr]*scale.z
	gait+=TAU*moved/cycle
	breath+=dt*2.39
	var lift=sin(breath)*.004+absf(sin(gait))*.026*stride
	torso.position.y=lift
	torso.rotation.y=.045*sin(breath*.53)+.11*sin(gait)*stride
	for i in 2:
		var s=2*i-1
		legs[i].rotation.x=-s*sin(gait)*stride*.405
		arms[i].rotation.z=s*.054
		arms[i].position.y=1.39+lift
		arms[i].rotation.x=-.042+s*sin(gait)*stride*.327+.012*sin(breath)
		if i==0: arms[i].rotation.x-=wave*.67
	wave_state=wave
	rig()

func face(p:Vector2,dt:float):
	if dead:return
	var diff:=p-flat()
	if diff.length()>.02:
		rotation.y=lerp_angle(rotation.y,atan2(diff.x,diff.y),1.-exp(-dt*9.))

func go(target:Vector2,speed:float,dt:float) -> bool:
	if dead or stagger>0.:return false
	var start:=flat()
	var next:=start.move_toward(target,speed*dt)
	face(target,dt)
	set_flat(next)
	update(dt,next.distance_to(start))
	return next.distance_to(target)<.042
