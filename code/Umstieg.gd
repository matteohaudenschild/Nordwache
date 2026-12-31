extends RefCounted
# Gleicher Weg für das Ein- und Aussteigen. Die Übergabe der Kamera ans
# Cockpit und die Freigabe des Fahrpedals verwenden denselben Sitzpunkt.
const SEATED=.768
const LEAF=preload("res://code/Tuerraum.gd")
const SILL=[
	Vector3(.876,1.073,.144),Vector3(.854,1.052,.086),
	Vector3(.83,1.045,.079),Vector3(.856,1.176,.126),Vector3(.952,1.437,-.956)]
var door=LEAF.new()
var active:=false
var into:=false
var side:=-1.
var stage:=.0
var last:=.0
var duration:=1.
var max_angle:=.0
var initial:=.0
var outer_pose:=Transform3D.IDENTITY
var inner_pose:=Transform3D.IDENTITY
var outer_fov:=72.5
var inner_fov:=76.
var outside:=Vector2.ZERO
var saved_yaw:=.0
var saved_pitch:=.0
var saved_bend:=.0
var saved_crouch:=false
var saved_look:=Vector2.ZERO
var saved_height:=.0
var saved_terrain:=.0
var saved_zoom:=false
var returning:=false
var manual:=false
var step_back:=false
var courtesy:=false
var vantage:=Transform3D.IDENTITY
var approach_pose:=Transform3D.IDENTITY
var shown:=.0
var earlier:=.0
var actual:=.0
var rendered:=.0
var optik:ShaderMaterial
var blink:=.0
var unlatched:=false
var long_way:=false
var exterior:=false
var chosen:=.0
var outward:=Vector3.ZERO

func shade(v:float):
	if v==blink:return
	blink=v
	if optik:optik.set_shader_parameter("lid",v)

func clear():
	if door.car:door.car.finish.doors(Vector2.ZERO)
	door.car=null
	active=false
	unlatched=false
	returning=false
	courtesy=false
	manual=false
	saved_look=Vector2.ZERO
	shade(.0)

func span(b,direction:float)->float:
	var c=b.traffic.active
	door.base(b,c,direction)
	door.pose(.0)
	return door.allowed(b,LEAF.LIMIT[door.model],false,.227)

func exit_point(b)->Vector3:
	# Neben dem Schloss aussteigen. Eine schmale Lücke ist erreichbar,
	# wenn sich die Tür bis zur nötigen Durchgangsbreite öffnen lässt.
	var best=Vector3.ZERO
	var score=-INF
	chosen=.0
	var test=LEAF.new()
	var undo=active and into and b.traffic and b.traffic.active==door.car
	var prefer=side if undo else -1.
	if undo and courtesy:
		var safe=b.plane(vantage.origin)
		if b.space(safe,.286):
			chosen=max_angle
			return Vector3(safe.x,safe.y,side)
	for sign_x in [prefer,-prefer]:
		var acceptable=1.1
		var ending=.55
		if b.traffic and b.traffic.active:
			test.base(b,b.traffic.active,sign_x)
			test.pose(.0)
			acceptable=test.allowed(b,LEAF.LIMIT[test.model],false,.244)
			ending=b.traffic.active.finish.joint.y+test.length*2.
			if sin(acceptable)*test.length*2.<.381:continue
			if undo and sign_x==side and b.space(outside,.289) and outside.distance_squared_to(b.car_pos)<14.:
				chosen=acceptable
				return Vector3(outside.x,outside.y,sign_x)
		for dz in [ending+.381,ending+.158,ending+.674,.0,.76,-.706]:
			for width in [1.526,1.328,1.752,1.222]:
				var p:Vector2=b.car_pos+sign_x*b.right(b.car_angle)*width-b.forward(b.car_angle)*dz
				if not b.space(p,.289):continue
				if test.car and test.near(p,.316):continue
				var distance=.0
				if test.car:
					for angle in [.16,.36,.56,.76,.96]:
						if angle>acceptable:break
						test.pose(angle)
						if test.near(p,.321):distance=1.8
					test.pose(acceptable)
				var rank=acceptable-(.348 if sign_x!=prefer else .0)-absf(dz-ending-.381)*.48-absf(width-1.526)*.71-distance
				if rank>score:
					chosen=acceptable
					score=rank
					best=Vector3(p.x,p.y,sign_x)
				if rank>1.03:return best
	return best

func begin(b,entering:bool,direction:=.0):
	var c=b.traffic.active if b.traffic else null
	# Vor dem Ende des Übergangs kehrt E die Bewegung um. Beide
	# Kameraposen und der zuletzt dargestellte Türwinkel bleiben erhalten.
	if c and active and c==door.car and into!=entering and (entering or direction==side) and b.shake>0:
		into=entering
		if courtesy and not into:
			var view=vantage.basis.get_euler()
			saved_yaw=view.y
			saved_pitch=view.x
			saved_bend=.0
			saved_terrain=.0
			saved_height=b.support(b.plane(vantage.origin),.282)
			saved_crouch=false
			saved_zoom=false
		returning=true
		stage=shown
		last=shown
		actual=rendered
		earlier=actual
		return
	clear()
	if not c or b.shake==0:return
	into=entering
	manual=entering and b.entry.held and b.entry.door.car==c
	if manual:direction=b.entry.door.side
	elif entering:
		var local=(b.pos-b.car_pos).rotated(b.car_angle)
		direction=1. if local.x>.24 else -1.
	side=direction
	door.base(b,c,side)
	max_angle=span(b,side) if entering else chosen
	if max_angle<.335:
		clear()
		return
	initial=b.entry.door.angle if manual else .0
	courtesy=entering and b.traffic.handover.waiting()
	if courtesy:
		approach_pose=b.camera.transform
		vantage=b.traffic.handover.somewhere(b,side,b.camera.transform)
	stage=.0 if entering else 1.
	shown=stage
	last=stage
	duration=(.972 if entering else .927) if b.shake==2 else .72
	if side>.0:duration*=1.143
	if manual and initial>.8:duration=.814
	active=true
	exterior=not b.cockpit
	outside=b.pos if entering else Vector2(outward.x,outward.z)
	if entering:
		outer_pose=b.camera.transform
		remember_stance(b)
		outer_fov=b.camera.fov
		if b.plane(outer_pose.origin).distance_squared_to(outside)>.341 or outer_pose.origin.y<.58:
			outer_pose=Transform3D(Basis.from_euler(Vector3(b.pitch,b.yaw,.0)),b.xyz(outside,1.68+b.altitude))
	else:
		inner_pose=b.camera.transform
		inner_fov=b.camera.fov
		saved_look=Vector2(b.car_look,b.car_pitch)
		saved_yaw=b.car_angle+side*.65
		saved_pitch=-.13
	var pos:Vector2=(outside-b.car_pos).rotated(b.car_angle)
	step_back=side*pos.x<1.935 and pos.y<SILL[door.model].z+.421
	if step_back and not manual:duration+=.094
	var hinge:Vector2=c.finish.joint
	long_way=side*pos.x<.667 or pos.y<hinge.y-.162 or pos.y>hinge.y+2.*door.length+1.335 or max_angle<.702
	actual=initial
	earlier=initial
	rendered=initial
	door.pose(actual)

# Beim Abbrechen bleibt die Haltung am vorigen Platz erhalten, auch bei
# geducktem Einstieg und vom Lenkrad abgewandtem Blick im Stand.
func remember_stance(b):
	saved_yaw=b.yaw
	saved_pitch=b.pitch
	saved_bend=b.bend
	saved_crouch=b.pad.crouched
	saved_height=b.altitude
	saved_terrain=b.terrain_lag+b.landing
	saved_zoom=b.zoom

func restore_stance(b):
	b.bend=saved_bend
	b.duck=smoothstep(.0,1.,saved_bend)
	b.pad.crouched=saved_crouch
	b.zoom=saved_zoom
	b.terrain_lag=clampf(saved_terrain+b.altitude-saved_height,-b.STEP,b.STEP)

func waiting(b)->bool:
	return (b.traffic and b.traffic.handover.waiting()) or (active and into and stage<SEATED)

func tick(b,dt:float,request:=.0):
	if not active:return
	if b.traffic.active!=door.car or b.driving!=into or b.shake==0:
		clear()
		return
	last=stage
	if courtesy and b.traffic.handover.waiting() and (into or b.traffic.handover.delay(.0)<1.):
		earlier=actual
		actual=b.traffic.handover.angles[int(side>.0)]
		initial=actual
		return
	var hurry=smoothstep(.12,1.44,absf(b.speed)) if into else smoothstep(.095,1.59,b.velocity.length())
	if into:hurry=maxf(hurry,smoothstep(.03,.424,absf(request)))
	var pace=dt*(1.+hurry*.31)/duration
	stage=move_toward(stage,1. if into else .0,pace)
	earlier=actual
	var target=swing(stage)
	if target>actual+.0001:
		# Neu hinzugekommene Hindernisse auch nach dem Tastendruck
		# einbeziehen. Die Prüfung beginnt am echten Winkel, nicht am Ziel.
		door.base(b,door.car,side)
		door.pose(actual)
		actual=door.allowed(b,target,false,.244)
		if actual<target-.001:max_angle=actual
	else:
		actual=target
	if actual>.081 or earlier>.081:unlatched=true
	if stage==1. and into or stage==.0 and not into:
		var release=courtesy and not b.traffic.handover.waiting()
		if (manual or release) and not into and initial>.002:
			b.entry.door.base(b,door.car,side)
			b.entry.door.pose(initial)
			b.entry.previous=initial
			b.entry.held=true
			b.entry.opening=manual
		elif unlatched and b.traffic.service:b.traffic.service.tone.emit("schloss")
		clear()

func swing(u:float)->float:
	var opened=smoothstep(.143,.462,u) if step_back else smoothstep(.023,.381,u)
	return lerpf(initial,max_angle,opened)*(1.-smoothstep(.646,.988,u))

func render(b,t:float):
	if not active:return
	var u=lerpf(last,stage,t)
	shown=u
	var a=lerpf(earlier,actual,t)
	rendered=a
	door.pose(a)
	door.car.finish.doors(Vector2(a,.0) if side<.0 else Vector2(.0,a))
	# Kurz beim Absenken des Kopfes schließen sich die Lider. Beim
	# Durchgang durch die Tür bleiben Dach und Türrahmen im Blick.
	var in_seat=u>=SEATED
	if into:
		inner_pose=b.camera.transform
		saved_look=Vector2(b.car_look,b.car_pitch)
		inner_fov=62.+.64*b.fov_offset if exterior else 76.+b.fov_offset
	else:
		outer_pose=b.camera.transform
		outer_fov=72.5+b.fov_offset
		if b.zoom:outer_fov=50. if b.armed else 41.
		remember_stance(b)
		outside=b.pos
	var pose=outer_pose
	if courtesy:
		if into:pose=approach_pose.interpolate_with(vantage,b.traffic.handover.delay(t))
		elif b.traffic.handover.waiting():pose=approach_pose.interpolate_with(pose,b.traffic.handover.delay(t))
	var outside_eye=pose.origin
	var outside_view=pose.basis.get_euler()
	var inside_eye=inner_pose.origin
	var inside_view=inner_pose.basis.get_euler()
	var head=SILL[door.model]
	head.x*=side
	var step=Vector3(side*(absf(head.x)+.687),1.547 if door.model!=4 else 1.662,head.z+.498)
	var tilt=smoothstep(.268,.651,u)
	var through=smoothstep(.375,.967,u)
	var approach=smoothstep(.0,.432,u)
	var into_view=smoothstep(.467,.949,u)
	var entry=b.car.to_global(step)
	var gap=b.car.to_global(head)
	var target=outside_eye.lerp(entry,approach)
	target.y=lerpf(target.y,gap.y,tilt)
	target=target.lerp(gap,smoothstep(.365,.781,u))
	target=target.lerp(inside_eye,through)
	# Die Längsbewegung wird vor dem seitlichen Durchstieg beendet.
	# So liegt der Kopf schon vor B-Säule und Kopfstütze.
	var along=-b.car.global_basis.z
	var z=lerpf(lerpf(outside_eye.dot(along),entry.dot(along),approach),gap.dot(along),smoothstep(.302,.613,u))
	z=lerpf(z,inside_eye.dot(along),smoothstep(.661,.978,u))
	target+=along*(z-target.dot(along))
	var lean=sin(PI*smoothstep(.143,.937,u))
	var yaw=lerp_angle(outside_view.y,b.car.rotation.y+side*1.051,approach)
	var pitch=lerpf(outside_view.x,-.493,smoothstep(.0,.471,u))
	yaw=lerp_angle(yaw,inside_view.y,into_view)
	pitch=lerpf(pitch,inside_view.x,into_view)
	var roll=lerpf(outside_view.z,inside_view.z,into_view)+side*.054*lean
	if long_way:
		target=inside_eye if in_seat else outside_eye
		var v=inside_view if in_seat else outside_view
		yaw=v.y
		pitch=v.x-.105*lean
		roll=v.z
	elif exterior or not b.cockpit:
		if in_seat:
			target=inside_eye
			pitch=inside_view.x
			yaw=inside_view.y
			roll=inside_view.z
		else:
			target=outside_eye.lerp(entry,approach).lerp(gap,tilt*.355)
	else:
		var blend=smoothstep(.748,.977,u)
		target.y-=.036*sin(PI*blend)
	b.camera.position=target
	b.camera.rotation=Vector3(pitch,yaw,roll)
	b.camera.fov=lerpf(outer_fov,inner_fov,smoothstep(.072,.947,u))
	shade(smoothstep(.699,.756,u)*(1.-smoothstep(.777,.845,u)))
	var cabin=in_seat and b.cockpit and not exterior
	b.body.visible=not cabin
	b.lamp_halos.visible=b.lights and not cabin
	for wheel in b.wheels:wheel.layers=b.flanks.LAYER if cabin else (b.flanks.LAYER|1)
	b.seats.visible=cabin
	b.windshield.visible=cabin and (b.k.wetter.regen or b.cabin_quality>0)
	if b.driver:b.driver.visible=in_seat and not cabin
	if not cabin:b.flanks.hide()
