extends Node3D
# Ein gemeinsamer Ringpuffer für alle vier Aufstandspunkte. Nur beim Rutschen
# oder auf nassem Asphalt entstehen Spuren. An Bordsteinen enden sie.
const COUNT=720
const PROFILE=preload("res://art/spur.png")
var tracks:=MultiMeshInstance3D.new()
var paint:=ShaderMaterial.new()
var haze:=ShaderMaterial.new()
var spray:Array[CPUParticles3D]=[]
var last:=PackedVector2Array([Vector2.ZERO,Vector2.ZERO,Vector2.ZERO,Vector2.ZERO])
var writing:=[false,false,false,false]
var cursor:=0
var length:=0
var elapsed:=0.
var previous:=0.
var dust:=false

func create():
	paint.shader=preload("res://code/Spur.gdshader")
	paint.set_shader_parameter("gummi",PROFILE)
	var sheet=QuadMesh.new()
	sheet.material=paint
	tracks.multimesh=MultiMesh.new()
	tracks.multimesh.transform_format=MultiMesh.TRANSFORM_3D
	tracks.multimesh.use_custom_data=true
	tracks.multimesh.mesh=sheet
	tracks.multimesh.instance_count=COUNT
	tracks.multimesh.visible_instance_count=0
	tracks.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tracks.custom_aabb=AABB(Vector3(-235.,-.24,-216.),Vector3(470.,.5,486.))
	add_child(tracks)
	haze.shader=preload("res://code/Gischt.gdshader")
	haze.set_shader_parameter("nebel",PROFILE)
	var veil=QuadMesh.new()
	veil.material=haze
	var alpha=Gradient.new()
	alpha.set_color(0,Color(1.,1.,1.,.51))
	alpha.set_color(1,Color(1.,1.,1.,0.))
	alpha.add_point(.23,Color(1.,1.,1.,.89))
	var growth=Curve.new()
	growth.add_point(Vector2(0.,.26))
	growth.add_point(Vector2(1.,1.))
	for i in 2:
		var p=CPUParticles3D.new()
		p.emitting=false
		p.amount=28
		p.mesh=veil
		p.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.local_coords=false
		p.color_ramp=alpha
		p.scale_amount_min=.555
		p.scale_amount_max=1.09
		p.scale_amount_curve=growth
		p.lifetime=.552
		p.randomness=.37
		p.gravity=Vector3(0.,-.98,0.)
		p.spread=25.
		p.damping_min=1.76
		p.damping_max=2.46
		p.initial_velocity_min=.746
		p.initial_velocity_max=1.62
		add_child(p)
		spray.append(p)

func pause():
	writing.fill(false)
	dust=false
	for p in spray:p.emitting=false

func reset():
	pause()
	elapsed=0.
	previous=0.
	length=0
	cursor=0
	tracks.multimesh.visible_instance_count=0

func segment(a:Vector2,z:Vector2,intensity:float,rain:bool,width:float):
	var centre=(z+a)*.5
	var d=z-a
	var span=d.length()
	var axis=Vector3(d.x,0.,d.y)/span
	var side=axis.cross(Vector3.UP)
	var tf=Transform3D(Basis(side*width,axis*(span+.016),Vector3.UP),Vector3(centre.x,.0045,centre.y))
	tracks.multimesh.set_instance_transform(cursor,tf)
	tracks.multimesh.set_instance_custom_data(cursor,Color(elapsed,intensity,span*2.52,float(rain)))
	cursor=(cursor+1)%COUNT
	if length<COUNT:
		length+=1
		tracks.multimesh.visible_instance_count=length
	previous=elapsed

func step(b,dt:float):
	elapsed+=dt
	if length>0:
		paint.set_shader_parameter("sekunden",elapsed)
		if elapsed-previous>68.:reset()
	if not b.driving:
		if dust:pause()
		return
	var rain:bool=b.k.wetter.regen
	var v=absf(b.speed)
	var motor=b.motor
	var force=maxf(smoothstep(.103,.331,motor.slide),smoothstep(.115,.458,motor.saturation))
	var wake=rain and v>3.64 and b.cabin_quality>0
	if wake!=dust:
		dust=wake
		for p in spray:p.emitting=wake
	var forward:Vector2=b.forward(b.car_angle)
	var right:Vector2=b.right(b.car_angle)
	if wake:
		haze.set_shader_parameter("kraft",.082+.254*smoothstep(3.,21.,v))
		haze.set_shader_parameter("spaet",b.k.night)
	for i in 4:
		var arm:Vector2=motor.axle_pos[i]
		var point:Vector2=b.car_pos+forward*arm.y+right*arm.x
		if wake and i%2==1:
			var p=spray[i/2]
			p.position=b.xyz(point-forward*.116,.065)
			p.direction=b.xyz(-forward*1.126+right*signf(arm.x)*.58,.967)
		var rear_lock=b.handbrake and i%2==1 and v>2.31
		var amount=maxf(force,.842 if rear_lock else 0.)*smoothstep(1.23,4.76,v)
		var wet=rain and amount<.173
		if wet:amount=.317*smoothstep(1.63,9.43,v)
		elif rain:amount*=.53
		if amount<.036 or motor.lift[i]>.014 or not b.road(point,.02):
			writing[i]=false
			continue
		if not writing[i]:
			writing[i]=true
			last[i]=point
			continue
		var span=point.distance_to(last[i])
		if span<(.489 if wet else .167):continue
		if span<1.38:segment(last[i],point,amount,wet,.211 if b.car_key!="4" else .23)
		last[i]=point
