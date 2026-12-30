extends SubViewport
# Die 3D-Welt wird genau einmal gerendert. Das fertige Kamerabild geht
# direkt in die Farbkorrektur, die Oberfläche folgt in Fensterauflösung.
# Die logische Hauptkamera bleibt für Eingabe und Zielmarken zuständig.
var main:Window
var camera:Camera3D
var copy=Camera3D.new()
var paint:ShaderMaterial
var factor:=1.
var previous:=Vector2i.ZERO

func build(original:Camera3D,material:ShaderMaterial):
	main=get_window()
	camera=original
	paint=material
	use_occlusion_culling=true
	render_target_update_mode=SubViewport.UPDATE_ALWAYS
	add_child(copy)
	copy.current=true
	main.disable_3d=true
	paint.set_shader_parameter("farbe",get_texture())
	resize_image()
	# Nach Spieler, Kameras und Physik abgleichen. Auch bei CCTV im
	# Pausenmodus muss der Wechsel noch im selben Bild ankommen.
	RenderingServer.frame_pre_draw.connect(compose)

func output_size()->Vector2i:
	# Die logische Zeichenfläche kann z. B. 1440 mal 810 sein, während
	# das Fenster 1152 mal 648 misst. Auch bei hoher Windows-Skalierung.
	var dims:=main.get_visible_rect().size*main.get_stretch_transform().get_scale()
	return Vector2i(dims.round()).maxi(2)

func resize_image():
	previous=output_size()
	var dims:=Vector2i((Vector2(previous)*factor).round()).maxi(2)
	if size!=dims:size=dims

func set_detail(level:int,scale:float):
	factor=scale
	var aa:=Viewport.MSAA_2X if level==2 else Viewport.MSAA_DISABLED
	if msaa_3d!=aa:msaa_3d=aa
	paint.set_shader_parameter("faktor",factor)
	paint.set_shader_parameter("direkt",level==0)
	resize_image()

func compose():
	if not is_inside_tree() or not is_instance_valid(camera):return
	if output_size()!=previous:resize_image()
	copy.global_transform=camera.global_transform
	# frame_pre_draw läuft nach den normalen Transformationsmeldungen.
	# Die Kameramatrix muss noch vor dem Culling im Grafikserver sein.
	copy.force_update_transform()
	if copy.fov!=camera.fov:copy.fov=camera.fov
	if copy.far!=camera.far:copy.far=camera.far
	if copy.near!=camera.near:copy.near=camera.near
	if copy.cull_mask!=camera.cull_mask:copy.cull_mask=camera.cull_mask

func _exit_tree():
	if RenderingServer.frame_pre_draw.is_connected(compose):RenderingServer.frame_pre_draw.disconnect(compose)
	if is_instance_valid(main):main.disable_3d=false
	if paint:paint.set_shader_parameter("farbe",null)
