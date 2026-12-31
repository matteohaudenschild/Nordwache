extends MeshInstance3D
# Ein Schattenvolumen pro Wagen mit gemeinsamem Material pro Bauform.
# Die vier Höhen sind Weltkoordinaten, die Lenkwinkel in Rad.
const ROAD=preload("res://code/Fahrgrund.gd")
const VEHICLE=preload("res://code/Fahrwerk.gd")
const SHADER=preload("res://code/Bodenschatten.gdshader")
var previous:=Vector4.ONE*(-.019)
var turn:=Vector2.ZERO
var contact:ShaderMaterial

func install(k,parent,key:String):
	name="Bodenschatten"
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visibility_range_end=31.
	extra_cull_margin=.46
	select(k,key)
	parent.add_child(self)

func select(k,key:String):
	var label="kontakt"+key
	if not k.flotte.footprints.has(label):
		var h=k.flotte.hubs[key]
		var car=VEHICLE.MODES[key]
		var hull=BoxMesh.new()
		hull.size=Vector3(2.*car[1]+1.19,.226,2.*car[2]+1.19)
		var m=ShaderMaterial.new()
		m.render_priority=-118
		m.shader=SHADER
		m.set_shader_parameter("wanne",Vector2(car[1],car[2]))
		m.set_shader_parameter("naben",Vector4(h[2].x,h[0].z,h[1].z,ROAD.width(key)*.5))
		hull.material=m
		k.flotte.footprints[label]=hull
	mesh=k.flotte.footprints[label]
	material_override=null
	contact=null
	previous=Vector4.ONE*(-.019)
	turn=Vector2.ZERO

func clear():
	write(Vector4.ONE*(-.019),Vector2.ZERO)

func axle(rest:PackedFloat32Array,left:float,right:float):
	write(Vector4(rest[0],rest[1],rest[2],rest[3])+Vector4.ONE*ROAD.DROP,Vector2(left,right))

func write(points:Vector4,yaw:Vector2):
	if previous==points and turn==yaw:return
	# Für die ruhenden Wagen genügt ein gemeinsames Material. Nur
	# Wagen mit tatsächlich abweichender Radstellung erhalten eigene Werte.
	# So wird der begrenzte Uniformpuffer von ANGLE nicht durch die ganze
	# Stadt belegt, bevor überhaupt ein Rad in den Bildausschnitt gelangt.
	if not contact:
		contact=mesh.material.duplicate()
		material_override=contact
	if previous!=points:
		contact.set_shader_parameter("boden",points)
		previous=points
	if turn!=yaw:
		contact.set_shader_parameter("einschlag",yaw)
		turn=yaw
