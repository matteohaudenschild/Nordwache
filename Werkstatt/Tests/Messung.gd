extends SceneTree
var g
var b
var k
var args
func _initialize():
	args=OS.get_cmdline_user_args()
	call_deferred("go")
func bench(key,mode=0,hint=0.):
	var results=[]
	var n=100 if not args.has("kurz") else 48
	var start=Time.get_ticks_usec()
	var prev=start
	var baseyaw=b.yaw
	for i in range(-20,n):
		if mode==1:
			b.look(Vector2(4.*cos(float(i)/19.),-.52*sin(float(i)/13.)))
			b.commands=Vector2(.58 if i<n/2 else -.58,0)
		if mode==2:
			b.commands=Vector2(0,float(b.speed<6.))
		if mode==3:
			b.yaw=baseyaw+sin(float(i+20)/float(n+20)*TAU)*hint
		await process_frame
		var now=Time.get_ticks_usec()
		if i<0:start=now
		else:results.append((now-prev)*.001)
		prev=now
	results.sort()
	print("%s / %.1f fps / median %.1f ms p95 %.1f p99 %.1f / calls %d tris %d / cpu %.2f + %.2f" % [key,1000000.*n/max(1,prev-start),results[n/2],results[int(n*.95)],results[int(n*.99)],Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),Performance.get_monitor(Performance.TIME_PROCESS)*1000.,Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1000.])
	b.commands=Vector2.ZERO
func go():
	var t=Time.get_ticks_msec()
	g=load("res://code/Spiel.gd").new()
	g.test_only=true
	root.add_child(g)
	seed(90)
	b=g.b
	k=g.k
	b.test_commands=true
	print("Aufbau ",Time.get_ticks_msec()-t," ms, ",DisplayServer.window_get_size()," ",root.get_visible_rect()," ",RenderingServer.get_video_adapter_name())
	if DisplayServer.window_get_vsync_mode()!=DisplayServer.VSYNC_DISABLED:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	g.quality=int(args[0]) if args.size() else 1
	g.apply_quality()
	await bench("Menü")
	g.start()
	g.s.send_radio()
	await bench("Tor")
	await bench("Gehen",1)
	g.start(true)
	b.enter()
	b.cockpit=true
	b.update_visuals()
	b.update_view(.016)
	await bench("Cockpit",2)
	b.car_pos=Vector2(35.4,77.14)
	b.car_angle=PI
	g.key_press(KEY_C)
	await bench("Fahrt",2)
	g.start(true)
	b.pos=Vector2(-119.,129.)
	b.yaw=-1.63
	b.pitch=-.026
	await bench("Kanal",3,.56)
	if not args.has("kurz"):
		g.day=1
		g.key_press(KEY_F4)
		g.start()
		await bench("Regen",3,.34)
		g.start(true)
		b.pos=Vector2(33,22)
		await bench("Kreuzung",3,1.3)
	quit()
