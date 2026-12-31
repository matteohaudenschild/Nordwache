extends SceneTree

# Statische Ansichten der tatsächlich gebauten Spielstadt. Nur die Kulisse
# kommt in die Spiegelung. Figuren und fahrende Autos dürfen nicht einfrieren.
const ROAD=preload("res://code/Bewegung.gd")
const DETAIL=[58,59,60,64]
const COUNT=113
const LAYERS=COUNT+3*4
const FACES=[Vector3.RIGHT,Vector3.LEFT,Vector3.UP,Vector3.DOWN,Vector3.BACK,Vector3.FORWARD]
const UP=[Vector3.UP,Vector3.UP,Vector3.BACK,Vector3.FORWARD,Vector3.UP,Vector3.UP]
const EDGE=192
const TILE=Vector2i(EDGE*3,EDGE*2)

# 42 Kreuzungen, 35 Ost-West-Abschnitte, 36 Nord-Süd-Abschnitte.
# Die beiden unterbrochenen Achsen im Park und am Wasser behalten
# ihre eigenen Ansichten. Vor der Botschaft wird jede Seite in vier
# überlappende Quadranten unterteilt, für die doppelte Pixeldichte.
func streets():
	var p=[]
	for z in ROAD.ZS:
		for x in ROAD.XS:p.append(Vector3(x,1.58,z))
	for z in ROAD.ZS:
		for i in 5:p.append(Vector3((ROAD.XS[i]+ROAD.XS[i+1])*.5,1.58,z))
	for j in 6:
		for x in ROAD.XS:p.append(Vector3(x,1.58,(ROAD.ZS[j]+ROAD.ZS[j+1])*.5))
	return p

func pack(layer:Image)->PackedByteArray:
	layer.generate_mipmaps()
	if layer.compress_from_channels(Image.COMPRESS_BPTC,Image.USED_CHANNELS_RGB)!=OK:return PackedByteArray()
	if layer.get_format()!=Image.FORMAT_BPTC_RGBA:return PackedByteArray()
	return layer.get_data().compress(FileAccess.COMPRESSION_ZSTD)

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
	var points=streets()
	if points.size()!=COUNT or COUNT+DETAIL.size()*3!=LAYERS:
		quit(3)
		return
	var package=FileAccess.open(path.path_join("umwelt.nord"),FileAccess.WRITE)
	if not package:
		quit(3)
		return
	package.store_32(0x534e5532)
	package.store_32(LAYERS*2)
	package.store_32(TILE.x)
	package.store_32(TILE.y)
	var debug=args.has("bilder")
	var sections:Array[PackedByteArray]=[]
	sections.resize(LAYERS)
	for time in 2:
		k.set_time(float(time))
		for id in points.size():
			var pos:Vector3=points[id]
			var close=DETAIL.find(id)
			var zoom=close>=0
			var edge=376 if zoom else EDGE
			var frames:Array[Image]=[]
			for index in (4 if zoom else 1):
				frames.append(Image.create_empty(TILE.x,TILE.y,false,Image.FORMAT_RGBA8))
			cam.fov=rad_to_deg(2.*atan(376./368. if zoom else 192./184.))
			view.size=Vector2i(edge,edge)*2
			for i in 6:
				cam.look_at_from_position(pos,pos+FACES[i],UP[i])
				for j in 3:
					view.render_target_update_mode=SubViewport.UPDATE_ONCE
					await RenderingServer.frame_post_draw
				var img=view.get_texture().get_image()
				img.convert(Image.FORMAT_RGBA8)
				img.resize(edge,edge,Image.INTERPOLATE_LANCZOS)
				var aim=Vector2i(i%3,i/3)*EDGE
				for f in frames.size():
					var source=Vector2i(f%2,f/2)*184
					frames[f].blit_rect(img,Rect2i(source,Vector2i(EDGE,EDGE)),aim)
			for f in frames.size():
				var layer=id if f==0 else COUNT+close*3+(f-1)
				if debug:frames[f].save_png(path.path_join("Kubus%s_%s.png"%[time,layer]))
				sections[layer]=pack(frames[f])
				if sections[layer].is_empty():
					push_error("BC7-Kompression nicht verfügbar")
					quit(4)
					return
			print("Sechs Flächen • ",time," ",id," ",pos," Kante ",edge)
		for data in sections:
			package.store_32(data.size())
			package.store_buffer(data)
		package.flush()
	print("Umfeld geschrieben • ",package.get_length())
	package.close()
	quit()
