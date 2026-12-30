extends MeshInstance3D
# Kurze Kontaktschatten in der Hauptansicht. Die Rückspiegel, das
# Wachpult und die Spiegelungen zeichnen diese Ebene nie ein zweites Mal.
const LAYER=1<<18
func setup(camera:Camera3D):
	layers=LAYER
	camera.cull_mask|=LAYER
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ignore_occlusion_culling=true
	extra_cull_margin=99.
	mesh=QuadMesh.new()
	mesh.size=Vector2(2.,2.)
	position.z=-.106
	var ink=ShaderMaterial.new()
	# Vor den Scheiben, Regen und Leuchteffekten, nach der undurchsichtigen Welt.
	ink.render_priority=-119
	ink.shader=preload("res://code/Nahlicht.gdshader")
	material_override=ink
	visible=false
	camera.add_child(self)
