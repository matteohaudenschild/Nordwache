extends SceneTree

# Statische Ansichten der tatsächlich gebauten Spielstadt. Nur die Kulisse
# kommt in die Spiegelung. Figuren und fahrende Autos dürfen nicht einfrieren.
const SHAFTS=[
	Vector3(5.8,1.58,20.88),Vector3(76.,1.58,20.88),
	Vector3(-73.,1.58,20.88),Vector3(4.,1.58,98.)]
const FACES=[Vector3.RIGHT,Vector3.LEFT,Vector3.UP,Vector3.DOWN,Vector3.BACK,Vector3.FORWARD]
const UP=[Vector3.UP,Vector3.UP,Vector3.BACK,Vector3.FORWARD,Vector3.UP,Vector3.UP]
const EDGE=384
const TILE=Vector2i(EDGE*3,EDGE*2)

func _initialize():
	call_deferred("capture")

func capture():
	var args=OS.get_cmdline_user_args()
	if args.is_empty() or DisplayServer.get_name()=="headless":
		push_error("Grafiktreiber und beschreibbaren Zielordner angeben")
		quit(1)
		return
	var path:String=args[0]
	var view:=SubViewport.new()
	view.size=Vector2i(EDGE,EDGE)*2
	view.msaa_3d=Viewport.MSAA_2X
	view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	root.add_child(view)
	var k=preload("res://code/Kulisse.gd").new()
	k.capture_only=true
	view.add_child(k)
	if not k.build():
		quit(2)
		return
	k.set_detail(2)
	k.sun.directional_shadow_max_distance=62.
	for lot in k.close_cars:
		lot[0].visible=false
		lot[1].visible=false
	var cam=Camera3D.new()
	cam.current=true
	cam.fov=92.4
	cam.near=.137
	cam.far=217.
	cam.cull_mask=11
	view.add_child(cam)
	var package=FileAccess.open(path.path_join("umwelt.nord"),FileAccess.WRITE)
	if not package:
		quit(3)
		return
	package.store_32(0x534e5531)
	package.store_32(SHAFTS.size()*2)
	for time in 2:
		k.set_time(float(time))
		for pos in SHAFTS:
			var atlas=Image.create_empty(TILE.x,TILE.y,false,Image.FORMAT_RGB8)
			for i in 6:
				cam.look_at_from_position(pos,pos+FACES[i],UP[i])
				for j in 3:
					view.render_target_update_mode=SubViewport.UPDATE_ONCE
					await RenderingServer.frame_post_draw
				var img=view.get_texture().get_image()
				img.convert(Image.FORMAT_RGB8)
				img.resize(EDGE,EDGE,Image.INTERPOLATE_LANCZOS)
				atlas.blit_rect(img,Rect2i(Vector2i.ZERO,img.get_size()),Vector2i(i%3,i/3)*EDGE)
			var buffer=atlas.save_jpg_to_buffer(.955)
			if buffer.is_empty():
				quit(4)
				return
			package.store_32(buffer.size())
			package.store_buffer(buffer)
			print("Sechs Flächen • ",time," ",pos," ",buffer.size())
			if args.has("bilder"):atlas.save_png(path.path_join("Kubus%s_%s.png"%[time,SHAFTS.find(pos)]))
	print("Umfeld geschrieben • ",package.get_length())
	package.close()
	quit()
