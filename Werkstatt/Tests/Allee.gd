extends SceneTree
# Langsame Kamerafahrt über die Grenze der beiden Detailstufen.
# Der auffällige Hintergrund macht sowohl Löcher als auch Bildsprünge messbar.
var eye
var refs=[]
var errors=0
var checks=0
func check(ok:bool,msg:String):
	checks+=1
	if not ok:
		errors+=1
		print("FEHLER ",msg)
func _initialize():
	call_deferred("go")
func go():
	var game=load("res://code/Spiel.gd").new()
	game.test_only=true
	root.add_child(game)
	game.quality=2
	game.apply_quality()
	game.start(true)
	game.set_process(false)
	game.set_physics_process(false)
	game.ui.visible=false
	game.handset.visible=false
	game.kit.visible=false
	game.view_hand=false
	var k=game.k
	game.raster.set_detail(2,1.)
	eye=game.b.camera
	eye.cull_mask=512
	eye.fov=35.1
	eye.near=.1
	var env=k.environment
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("d315eb")
	env.fog_enabled=false
	env.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
	eye.environment=env
	k.sun.shadow_enabled=false
	k.sun.light_cull_mask=1023
	for tree in k.kiez.crowns:
		tree.visible=false
	eye.look_at_from_position(Vector3(.0,1.66,22.17),Vector3(0.,5.81,.0))
	for kind in ["platane","buche","ginkgo"]:
		var pair=[]
		for name in [kind,kind+"_silhouette"]:
			var tree=k.put(name)
			tree.layers=512
			tree.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			tree.visible=false
			tree.custom_aabb=k.kiez.crowns[0].custom_aabb
			pair.append(tree)
		refs.append(pair)
	for task in ["102","114","121","201","213","222"]:
		var tier=int(task.left(1))
		var kind=int(task.substr(1,1))
		var turn=int(task.right(1))*.577
		k.kiez.detail(tier)
		k.set_time(.0)
		var edge=k.kiez.crowns[0].visibility_range_end
		for s in 3:
			for i in 2:
				var tree=refs[s][i]
				tree.visible=s==kind
				tree.position=Vector3.ZERO
				tree.rotation.y=turn
				if i==0:tree.visibility_range_end=edge
		var deltas=[]
		var largest=.0
		var at=0
		var prev:PackedByteArray
		var area=1.
		for frame in range(-32,33):
			var dist=edge+.142*frame
			var p=Vector3(.0,1.66,sqrt(maxf(.02,dist*dist-pow(5.64-1.66,2))))
			eye.look_at_from_position(p,Vector3(.0,5.64,.0))
			eye.fov=2.*rad_to_deg(atan2(6.6,dist))
			if frame==-32:
				for it in 4:await process_frame
			await process_frame
			await RenderingServer.frame_post_draw
			var pic=root.get_texture().get_image()
			pic.resize(138,78,Image.INTERPOLATE_BILINEAR)
			pic.convert(Image.FORMAT_RGBA8)
			var now=pic.get_data()
			var occupied=0
			for i in range(0,now.size(),4):
				if now[i+2]<now[i+1]+26:occupied+=1
			area=minf(area,occupied*4./now.size())
			if not prev.is_empty():
				var delta=0
				for i in range(0,now.size(),4):
					delta+=absi(now[i]-prev[i])+absi(now[i+1]-prev[i+1])+absi(now[i+2]-prev[i+2])
				var m=delta*4./(3.*now.size())
				if m>largest:
					largest=m
					at=frame
				deltas.append(m)
			prev=now
		check(area>.036,task+" Flächenanteil "+str(area))
		check(largest<(1.84 if tier==1 else 1.14),task+" Bildsprung "+str(largest))
		deltas.sort()
		print(task," Übergang %.1f Schritt %d Spitze %.3f p95 %.3f Median %.3f"%[edge,at,largest,deltas[-4],deltas[32]])
	game.queue_free()
	await process_frame
	await process_frame
	print("Allee ",checks-errors," bestanden · ",errors," Fehler")
	quit(0 if errors==0 else 1)
