extends Node3D
var k
var showers=MultiMeshInstance3D.new()
var streak=ShaderMaterial.new()
var glass=SubViewport.new()
var reflected=Camera3D.new()
# Nur Flächen mit echter Regenspiegelung bekommen das Kamerabild.
# Die Baumrinde teilt sich den Oberflächenshader und ist selbst im Bild.
const PUDDLES=["asphalt","pflaster","mosaik","plattenweg","platte","beton","fahrbahnfarbe"]
var regen:=false
var timer:=0.
var framed:=false
var velocity:=Vector3.ZERO
var angle:=Vector3.ZERO
var last_eye:=Vector3.ZERO
var last_basis:=Basis.IDENTITY
var rain_clock:=.0
var roof:=PackedByteArray()
var roofs:ImageTexture
func cover_map()->bool:
	roof=FileAccess.get_file_as_bytes("res://art/regenschutz.nord")
	if roof.size()!=2048*2048:return false
	roofs=ImageTexture.create_from_image(Image.create_from_data(2048,2048,false,Image.FORMAT_R8,roof))
	return true

func build(world):
	k=world
	var q=QuadMesh.new()
	streak.shader=preload("res://code/Regen.gdshader")
	streak.set_shader_parameter("dach",roofs)
	streak.set_shader_parameter("licht",k.lichtplan)
	q.material=streak
	q.size=Vector2.ONE
	var drops=MultiMesh.new()
	drops.transform_format=MultiMesh.TRANSFORM_3D
	drops.use_custom_data=true
	drops.mesh=q
	drops.instance_count=4984
	drops.custom_aabb=AABB(Vector3(-320,-87,-320),Vector3(640,274,640))
	var rng=RandomNumberGenerator.new()
	rng.seed=739104
	for i in drops.instance_count:
		drops.set_instance_transform(i,Transform3D.IDENTITY)
		drops.set_instance_custom_data(i,Color(rng.randf(),rng.randf(),rng.randf(),rng.randf()))
	showers.multimesh=drops
	showers.layers=2
	showers.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(showers)
	showers.visible=false
	glass.size=Vector2i(424,236)
	glass.render_target_update_mode=SubViewport.UPDATE_DISABLED
	add_child(glass)
	glass.add_child(reflected)
	reflected.current=true
	reflected.near=.127
	reflected.far=78.
	reflected.cull_mask=36|256
	for key in PUDDLES:
		if key in k.materials:k.materials[key].set_shader_parameter("nassbild",glass.get_texture())
	apply()

func apply():
	k.flotte.weather(k.night,regen)
	for key in ["spiegel_l","spiegel_r"]:
		if key in k.materials:
			k.materials[key].set_shader_parameter("regen",float(regen))
			k.materials[key].set_shader_parameter("taufilm",preload("res://art/tau.png"))
	var film=k.materials.tropfen
	var glass_shader=preload("res://code/Brechung.gdshader") if regen and k.detail_level>=2 else preload("res://code/Regenglas.gdshader")
	if film.shader!=glass_shader:film.shader=glass_shader
	film.set_shader_parameter("lippen",preload("res://art/wischfeld.png"))
	film.set_shader_parameter("glasregen",preload("res://art/glasregen.png"))
	film.set_shader_parameter("spaet",k.night)
	film.set_shader_parameter("nass",regen)
	k.materials.tropfen.set_shader_parameter("fein",k.detail_level>0)
	for key in ["velours","zierleiste","uniformstoff","handschuh","wurzelholz","teich","becken"]:k.materials[key].set_shader_parameter("regen",float(regen))
	k.kiez.weather(k.night,regen)
	showers.visible=regen
	var level=k.detail_level
	# Bei Regen nach Sonnenuntergang gibt es keinen direkten Sonnenanteil. Die örtlichen
	# Leuchten, die Kontaktabdunklung und die Spiegelung bleiben aktiv.
	k.sun.shadow_enabled=level>0 and (not regen or k.night<.5)
	showers.multimesh.visible_instance_count=[1432,3240,4984][level]
	glass.size=[Vector2i(320,180),Vector2i(464,261),Vector2i(768,432)][level]
	var real=regen and level>0
	k.materials.fernfarbe.set_shader_parameter("regen",float(regen))
	k.materials.fahrbahnfarbe.set_shader_parameter("regen",float(regen))
	k.materials.fahrbahnfarbe.set_shader_parameter("spiegel",float(real))
	for key in k.PHOTOS:
		if key not in k.materials:continue
		var mat=k.materials[key]
		mat.set_shader_parameter("regen",1. if regen else 0.)
		if key in PUDDLES:mat.set_shader_parameter("spiegel",1. if real else 0.)
	streak.set_shader_parameter("spaet",k.night)
	framed=false
	streak.set_shader_parameter("staerke",1. if regen else 0.)
	k.sky_mat.set_shader_parameter("regen",1. if regen else 0.)
	k.environment.fog_depth_end=([111.,146.,158.] if regen else [137.,184.,212.])[level]
	k.environment.fog_depth_begin=([14.,20.,25.] if regen else [24.,37.,51.])[level]
	if regen:
		k.sun.light_energy=lerpf(.291,.068,k.night)
		k.sun.light_color=Color("d4deeb").lerp(Color("e2d4d1"),k.night)
		k.environment.fog_light_color=Color("9faebd").lerp(Color("4a5368"),k.night)
		k.environment.ambient_light_color=Color("bfd2e3").lerp(Color("a2b3de"),k.night)
		k.environment.ambient_light_energy=lerpf(.536,.308,k.night)
	if RenderingServer.get_current_rendering_method()!="gl_compatibility":
		if regen:
			k.sun.light_energy=lerpf(.396,.059,k.night)
			k.environment.ambient_light_energy=lerpf(.728,.184,k.night)
		else:
			k.sun.light_color=Color("fff1dc").lerp(Color("ffd1b3"),k.night)
			k.sun.light_energy=lerpf(1.376,.577,k.night)
			k.environment.ambient_light_energy=lerpf(.528,.168,k.night)
	if not real:glass.render_target_update_mode=SubViewport.UPDATE_DISABLED
	timer=0.

# Die Perspektive gehört genau zu dem Bild, das die Spiegelkamera aufnimmt.
# Zwischen zwei Aufnahmen lassen sich die gleichen Straßenpunkte aus einem
# neuen Blickwinkel abbilden. Etwas Rand hält die Textur bei Schwenks stabil.
static func capture(camera:Camera3D,copy:Camera3D,view:SubViewport,waterline:float)->Projection:
	var face=-camera.global_basis.z
	var eye=camera.global_position
	copy.global_position=Vector3(eye.x,2.*waterline-eye.y,eye.z)
	copy.look_at(copy.global_position+Vector3(face.x,-face.y,face.z))
	var guard=1.135*maxf(1.,camera.get_viewport().get_visible_rect().size.aspect()/Vector2(view.size).aspect())
	copy.fov=2.*rad_to_deg(atan(tan(deg_to_rad(camera.fov)*.5)*guard))
	view.render_target_update_mode=SubViewport.UPDATE_ONCE
	return copy.get_camera_projection()*Projection(copy.global_transform.affine_inverse())

# Die Aufnahmezeit des einzelnen Tropfens bleibt kurz. Für die
# Strichrichtung zählt, wie Tropfen und Auge sich gegeneinander bewegen.
# Bei einem Kameraschnitt gibt es keine Geschwindigkeit zwischen den Orten.
func motion(camera:Camera3D,dt:float):
	var eye=camera.global_position
	var orientation=camera.global_basis.orthonormalized()
	var speed=Vector3.ZERO
	var spin=Vector3.ZERO
	if dt>.00001 and dt<.131 and framed:
		var step=(eye-last_eye)/dt
		var q=(orientation*last_basis.transposed()).get_rotation_quaternion()
		var turn=Vector3(q.x,q.y,q.z)*(2.*signf(q.w)/dt)
		if step.length_squared()<2601. and turn.length_squared()<164.:
			speed=step
			spin=turn.limit_length(3.2)
		else:framed=false
	var alpha=1.-exp(-dt*26.)
	velocity=velocity.lerp(speed,alpha) if framed else Vector3.ZERO
	angle=angle.lerp(spin,alpha) if framed else Vector3.ZERO
	framed=true
	last_eye=eye
	last_basis=orientation
	rain_clock=fposmod(rain_clock+maxf(.0,dt),256.)
	streak.set_shader_parameter("fluss",rain_clock)
	streak.set_shader_parameter("fahrt",velocity)
	streak.set_shader_parameter("drehung",angle)

func cover(point:Vector2)->float:
	var x=floori((point.x+256.)*4.)
	var z=floori((point.y+231.)*4.)
	if x<0 or x>=2048 or z<0 or z>=2048 or roof.is_empty():return .0
	return roof[2048*z+x]*.1

func run(camera,dt:float,inside:bool):
	if not regen:return
	motion(camera,dt)
	streak.set_shader_parameter("innen",float(inside))
	if k.detail_level==0:return
	timer-=dt
	if timer>0.:return
	timer=.114 if k.detail_level==1 else .054
	var projection=capture(camera,reflected,glass,-.018)
	for key in PUDDLES:
		if key in k.materials:k.materials[key].set_shader_parameter("spiegelblick",projection)
