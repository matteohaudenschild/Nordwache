extends SceneTree
# Standardprofil mit echtem Vorspann und unveränderter mittlerer Grafikstufe.
# Zeit bis zur Spielfreigabe separat messen. Anschließend jede Bilddauer
# einschließlich Szenenwechsel zählen und erst am Schluss ins Log schreiben.
var report_text=""
func logline(...values):
	for item in values:report_text+=str(item)
	report_text+="\n"
var g
var b
var args
func _initialize():
	args=OS.get_cmdline_user_args()
	call_deferred("go")
var result=[]
var previous:=0
var spikes=[]
func road(phase:String,n:int,mode:int):
	var start=previous
	var prev=previous
	var r=[]
	var frames=[]
	var hist=[]
	for i in n:
		var t=float(i)/n
		if mode==1:
			b.yaw=-.103-1.42*sin(t*TAU)
			b.pitch=-.1+.154*sin(t*TAU)
		elif mode==2:
			b.commands=Vector2(0.,float(b.speed<6.4 and b.car_pos.x<18.))
		elif mode==3:
			b.commands=Vector2(0.,float(b.speed<11. and b.car_pos.y<140.))
			b.car_look=.139*sin(t*TAU*1.35)
		elif mode==4:
			b.yaw=1.243+sin(t*TAU)*1.95
		elif mode==5:
			b.yaw=-1.372+sin(t*TAU)*.842
		elif mode==7:
			b.yaw=PI+sin(t*TAU*1.1)*.92
			b.pitch=-.253+sin(t*TAU*2.)*.158
		elif mode==6:
			b.yaw=-1.372+sin(t*TAU)*1.429
		await process_frame
		var now=Time.get_ticks_usec()
		var ms=.001*(now-prev)
		prev=now
		var count=Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		var total=Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		r.append(ms)
		frames.append(count)
		hist.append(total*.001)
		if ms>52.:
			spikes.append([phase,i,roundi(ms),count,roundi(total*.001),Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
		result.append(ms)
	previous=prev
	r.sort()
	frames.sort()
	hist.sort()
	logline("%s %.1f fps · %.1f ms Median · p95 %.1f p99 %.1f Max %.1f · %d Zeichenaufrufe · %d Tsd. Dreiecke"%[phase,n*1e6/(prev-start),r[n/2],r[int(n*.95)],r[int(n*.99)],r[-1],frames[n/2],hist[n/2]])
	b.commands=Vector2.ZERO
func go():
	# Das Betriebssystem darf das Fenster schmaler als die Sollauflösung
	# machen. Für den Vergleich bleibt die Zahl gerenderter Pixel konstant.
	if not args.has("fenster"):
		root.content_scale_mode=Window.CONTENT_SCALE_MODE_VIEWPORT
		root.content_scale_size=Vector2i(1152,648)
		root.content_scale_aspect=Window.CONTENT_SCALE_ASPECT_KEEP
	var boot=Time.get_ticks_msec()
	g=load("res://code/Spiel.gd").new()
	g.test_only=true
	g.test_start=true
	root.add_child(g)
	while not g.live:
		if Time.get_ticks_msec()-boot>600000:
			quit(3)
			return
		await process_frame
	seed(90)
	b=g.b
	b.test_commands=true
	logline(RenderingServer.get_video_adapter_name()," · ",RenderingServer.get_current_rendering_method()," · ",RenderingServer.get_current_rendering_driver_name())
	logline("Grafikstufe ",g.quality," · VSync ",DisplayServer.window_get_vsync_mode())
	if Engine.max_fps!=60:Engine.max_fps=60
	g.performance.enabled=false
	logline("Start ",Time.get_ticks_msec()-boot," ms / ",DisplayServer.window_get_size()," Kamera ",g.raster.size," Ausgabe ", root.get_texture().get_size())
	var n=42 if args.has("kurz") else 354
	previous=Time.get_ticks_usec()
	await road("Hauptmenü",46,0)
	g.start()
	g.s.send_radio()
	await road("Besuch",n,1)
	b.pos=Vector2(10.27,8.85)
	await road("Wache",n,7)
	g.day=0
	g.start(true)
	b.car_pos=Vector2(-12.4,19.28)
	b.car_angle=-PI*.5
	b.enter()
	b.cockpit=true
	b.update_visuals()
	b.update_view(.016)
	await road("Cockpit",n,2)
	b.car_pos=Vector2(35.4,73.94)
	b.car_angle=PI
	b.chase_angle=PI
	g.key_press(KEY_C)
	await road("Uferfahrt",n,3)
	g.start(true)
	b.pos=Vector2(-119.,129.)
	b.pitch=-.04
	await road("Kanal",n,5)
	b.pos=Vector2(-76.,-154.)
	b.pitch=-.112
	await road("Seeblick",n,6)
	g.day=1
	g.key_press(KEY_F4)
	g.start()
	await road("Regen",n,1)
	b.pos=Vector2(10.27,8.85)
	await road("Wache im Regen",n,7)
	g.start(true)
	b.pos=Vector2(33.,22.)
	await road("Kreuzung",n,4)
	g.start(true)
	b.car_pos=Vector2(-12.4,19.28)
	b.car_angle=-PI*.5
	b.enter()
	b.cockpit=true
	b.update_visuals()
	b.update_view(.016)
	await road("Regenfahrt innen",n,2)
	b.car_pos=Vector2(35.4,73.94)
	b.car_angle=PI
	b.chase_angle=PI
	g.key_press(KEY_C)
	await road("Regenfahrt außen",n,3)
	logline("Ende Kamera ",g.raster.size," Ausgabe ",root.get_texture().get_size())
	if not args.has("fenster") and (g.raster.size!=Vector2i(1152,648) or root.get_texture().get_size()!=Vector2(1152,648)):
		push_error("Auflösung im Fahrtprofil abweichend")
		quit(3)
		return
	result.sort()
	logline("GESAMT %d Bilder · p99 %.2f ms · Spitze %.2f ms · über 52 ms %d"%[result.size(),result[int(result.size()*.99)],result[-1],spikes.size()])
	for i in mini(32,spikes.size()):logline("Verzögerung ",spikes[i])
	print(report_text)
	quit()
