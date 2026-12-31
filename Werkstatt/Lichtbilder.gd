extends SceneTree
# Standbilder der drei Besucher für die Spieloberfläche. Nur mit Bildausgabe
# starten. Die Parameter vor und nach -- sind in der Werkstatt beschrieben.
const PERSON=preload("res://code/Darsteller.gd")
var set_up=SubViewport.new()

func _initialize():
	call_deferred("go")

func read_name(f:FileAccess)->String:
	return f.get_buffer(f.get_32()).get_string_from_utf8()

func softbox(p:Vector3,tint:Color,strength:float):
	var lamp=DirectionalLight3D.new()
	lamp.light_color=tint
	lamp.light_energy=strength
	set_up.add_child(lamp)
	lamp.look_at_from_position(p,Vector3.ZERO)

func go():
	var argv=OS.get_cmdline_user_args()
	if DisplayServer.get_name()=="headless" or argv.size()!=1 or not DirAccess.dir_exists_absolute(argv[0]):
		print("Ein Ausgabeverzeichnis angeben und mit Bildausgabe starten.")
		set_up.free()
		quit(1)
		return
	set_up.own_world_3d=true
	set_up.size=Vector2i(336,392)
	set_up.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	set_up.msaa_3d=Viewport.MSAA_4X
	root.add_child(set_up)
	var env=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("acbfca")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("e1edf7")
	env.ambient_light_energy=.415
	var lens=Camera3D.new()
	lens.environment=env
	lens.fov=17.64
	set_up.add_child(lens)
	lens.current=true
	softbox(Vector3(-.72,.674,.991),Color("fff1df"),.714)
	softbox(Vector3(.784,.024,.72),Color("d2e3ff"),.286)
	softbox(Vector3(.38,.543,-.594),Color("f8fcff"),.904)
	for session in 6:
		var id=1+session%3
		var door:bool=session>=3
		var actor=PERSON.new()
		set_up.add_child(actor)
		actor.create(self,id)
		actor.badge.visible=false
		actor.rotation.y=.126 if id!=2 else -.147
		if door:actor.rotation.y=-.428 if id!=2 else .395
		env.background_color=Color("657e8c") if door else Color("acbfca")
		actor.animate(.0,.0,1.11,.0,.0,.0,.0)
		actor.rotate_joint(4,.011 if door else -.014,-actor.rotation.y*(.493 if door else .84),-.014 if door else .0)
		actor.expression(.036 if door else .129,Vector2(-actor.rotation.y*(.385 if door else .16),.048 if door else .008))
		var p=actor.LOOK.SOCKET[id]
		var at=Vector3(.0,p.y-.047,p.z)
		lens.look_at_from_position(at+(Vector3(.0,.24,1.26) if door else Vector3(.0,.051,1.13 if id!=3 else 1.197)),at)
		for j in 4:await process_frame
		await RenderingServer.frame_post_draw
		var shot=set_up.get_texture().get_image()
		var dest=argv[0]+("/eingang" if door else "/gast")+str(id)+".png"
		if shot.save_png(dest)!=OK:
			quit(1)
			return
		print("Porträt ",id," ",shot.get_size())
		actor.queue_free()
		await process_frame
	set_up.queue_free()
	await process_frame
	await process_frame
	quit(0)
