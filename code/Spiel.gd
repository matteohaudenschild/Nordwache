extends Node3D

var SAVE="user://nordwache2.save"
var SETTINGS="user://einstellungen.cfg"
const KULISSE=preload("res://code/Kulisse.gd")
const FAHREN=preload("res://code/Bewegung.gd")
const SCHICHT=preload("res://code/Schicht.gd")
const DISPLAY=preload("res://code/Anzeige.gd")
const SOUND=preload("res://code/Funk.gd")

var k=KULISSE.new()
var ambient=preload("res://code/Nahlicht.gd").new()
var objective=ShaderMaterial.new()
var finish=ColorRect.new()
var raster=preload("res://code/Bildflaeche.gd").new()
var hue=Vector2(-1.,-1.)
var b=FAHREN.new()
var s=SCHICHT.new()
var kit=preload("res://code/Ausruestung.gd").new()
var ui=DISPLAY.new()
var sound=SOUND.new()
var monitors=preload("res://code/Wachpult.gd").new()
var handset_screen=preload("res://code/Handfunk.gd").new()
var navigator=preload("res://code/Bordkarte.gd").new()
var clean_view:=false
var savegame:Dictionary={}
var can_resume:=false
var save_failed:=false
var save_recovered:=false
var best:=0
var day:=0
var quality:=1
var performance=preload("res://code/Leistung.gd").new()
var fullscreen:=false
const LIMITS=[30,40,45,50,60,75,90,120,144,0]
var advanced_settings:=false
var show_fps:=false
var fps_slot:=4
var vsync:=false
var view_hand:=true
var return_to:="menu"
var settings_origin:="menu"
var test_only:=false
var test_start:=false
var live:=false
var screen_time:=0.
var handset:MeshInstance3D
var led:MeshInstance3D
var gesture:=0.
var bob:=0.
var audio_flash:=0.
var time:=0.
var last_input:=0.
var test_frames:=0
var display_mode:="menu"
var release_hint:=""
var version:=str(ProjectSettings.get_setting("application/config/version",""))

func updater_path()->String:
	return OS.get_executable_path().get_base_dir().path_join("Nordwache-Update.exe")

func can_update()->bool:
	return not OS.has_feature("editor") and FileAccess.file_exists(updater_path())

func launch_updates(share_only:bool=false):
	if display_mode!="updates" or test_only:return
	if not can_update():
		release_hint="Entpacke alle Dateien aus der ZIP in denselben Ordner."
	elif OS.create_process(updater_path(),PackedStringArray(["--teilen"]) if share_only else PackedStringArray())>0:
		if not share_only:quit_game()
	else:
		release_hint="Öffne Nordwache-Update.exe direkt im Spielordner."
	ui.queue_redraw()

func _ready():
	if OS.get_cmdline_user_args().has("--selbsttest"):test_only=true
	DisplayServer.window_set_title("Sicherheit Nord Simulator")
	randomize()
	var boot
	var curtain
	if (not test_only or test_start) and DisplayServer.get_name()!="headless":
		curtain=CanvasLayer.new()
		curtain.layer=80
		add_child(curtain)
		boot=preload("res://code/Vorspann.gd").new()
		curtain.add_child(boot)
		boot.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		await boot.advance(0)
	add_child(k)
	if not k.build():
		var error="Spielressourcen fehlen oder sind beschädigt. Bitte das vollständige Spiel erneut entpacken."
		push_error(error)
		if not test_only and DisplayServer.get_name()!="headless":OS.alert(error,"Sicherheit Nord Simulator")
		get_tree().quit(2)
		return
	if boot:await boot.advance(1)
	add_child(b)
	b.build(k)
	ambient.setup(b.camera)
	add_child(s)
	s.setup(k,b)
	add_child(sound)
	sound.build()
	add_child(kit)
	kit.setup(self)
	handset=k.put("funkgeraet",Vector3.ZERO,0.,b.camera)
	led=k.put("funklampe",Vector3.ZERO,0.,handset)
	handset_screen.setup(self)
	var lens=CanvasLayer.new()
	lens.layer=1
	add_child(lens)
	lens.add_child(finish)
	finish.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	finish.mouse_filter=Control.MOUSE_FILTER_IGNORE
	objective.shader=preload("res://code/Objektiv.gdshader")
	finish.material=objective
	add_child(raster)
	raster.build(b.camera,objective)
	b.boarding.optik=objective
	var canvas=CanvasLayer.new()
	canvas.layer=2
	add_child(canvas)
	canvas.add_child(ui)
	ui.build(self)
	navigator.setup(self,ui.minimap)
	monitors.setup(self)
	ui.chosen.connect(command)
	s.panel.connect(screen)
	s.tone.connect(effect)
	s.notice.connect(ui.notify)
	s.checkpoint.connect(save_current)
	load_settings()
	read_game()
	if boot:await prepare_views(boot)
	menu()
	if boot:
		await boot.advance(11)
		curtain.queue_free()
	get_tree().auto_accept_quit=false
	live=true
	Input.joy_connection_changed.connect(input_device)
	print("Sicherheit Nord Simulator "+version+" | Spielwelt bereit")
	if OS.get_cmdline_user_args().has("--selbsttest"):
		call_deferred("run_test")

# Auf dem Ladebildschirm werden die tatsächlich benötigten Lichtvarianten
# erzeugt. Die Schicht läuft erst nach der Auswahl im Menü. Kein Verkehrston,
# keine Testeingaben und kein Zugriff auf den Speicherstand.
func prepare_views(boot):
	var old_rain=k.wetter.regen
	var traffic=s.traffic
	var sample_car=null
	for item in traffic.cars:
		if item.guest_id>0:
			sample_car=item
			break
	k.wetter.regen=false
	k.set_time(0.)
	b.lights=false
	b.car_pos=Vector2(-10.2,22.72)
	b.car_angle=-PI*.5
	b.enter()
	traffic.visible=true
	traffic.refresh(b.car_pos,true)
	if sample_car:
		sample_car.model.visible=true
		sample_car.model.position=b.xyz(b.car_pos+Vector2(6.65,-3.44))
		sample_car.model.rotation.y=PI*.5
		traffic.detail_for(sample_car,10.,0.)
	navigator.refresh(0.)
	await boot.advance(2)
	k.wetter.regen=true
	k.set_time(1.)
	b.lights=true
	b.update_visuals()
	b.update_view(0.)
	if sample_car:traffic.detail_for(sample_car,10.,.04)
	k.wetter.run(b.camera,.2,true)
	await boot.advance(3)
	b.cockpit=false
	b.driver.visible=true
	b.driver.tick(.015,9.,0.,0.,0.)
	b.update_visuals()
	b.update_view(0.)
	k.wetter.run(b.camera,.2,false)
	await boot.advance(4)
	if sample_car:
		traffic.detail_for(sample_car,16000.,0.)
		sample_car.model.visible=false
	traffic.visible=false
	b.driver.visible=false
	b.reset()
	k.wetter.run(b.camera,.2,false)
	await boot.advance(5)
	# Die dynamischen Becken existieren nur in Parknähe. Alle drei Arten
	# von Wasser einmal zeichnen, bevor die Spieler die Straße betreten.
	k.wetter.regen=false
	k.set_time(0.)
	b.camera.fov=86.
	b.camera.look_at_from_position(Vector3(-11.,2.51,-132.),Vector3(0.,.58,-157.))
	k.reflect_water(b.camera,.2)
	await boot.advance(6)
	b.camera.look_at_from_position(Vector3(-76.,1.68,-154.),Vector3(-63.,.2285,-145.))
	k.reflect_water(b.camera,.2)
	await boot.advance(7)
	b.camera.look_at_from_position(Vector3(29.,2.23,116.),Vector3(-9.,-.11,137.))
	k.reflect_water(b.camera,.2)
	await boot.advance(8)
	# Beim ersten Betreten der Wache sollen keine neuen Shader für die
	# Bildschirme, das Holz oder das Buch mitten im Spiel entstehen.
	b.camera.look_at_from_position(Vector3(10.27,1.68,8.85),monitors.CENTER)
	monitors.refresh(.2)
	await boot.advance(9)
	k.wetter.regen=old_rain
	k.set_time(float(day))
	k.wetter.timer=0.
	b.reset()
	b.torch_on=true
	b.update_visuals()
	handset_screen.place(self,0.)
	handset.visible=true
	k.reflect_water(b.camera,.2)
	ui.change("spiel")
	ui.update(.0)
	await boot.advance(10)

func load_settings():
	var cfg:=ConfigFile.new()
	if not test_only and cfg.load(SETTINGS)==OK:
		best=int(cfg.get_value("dienst","best",0))
		b.sens=clampf(float(cfg.get_value("spiel","maus",1.)),.25,2.4)
		sound.set_volume(float(cfg.get_value("spiel","laut",.64)))
		quality=clampi(int(cfg.get_value("spiel","grafik",1)),0,2)
		performance.enabled=bool(cfg.get_value("spiel","automatik",true))
		performance.selected=clampi(int(cfg.get_value("spiel","bildmass",0)),0,performance.RATIOS.size())
		fullscreen=bool(cfg.get_value("spiel","vollbild",false))
		b.fov_offset=clampi(int(cfg.get_value("spiel","blickwinkel",0)),-8,14)
		b.shake=clampi(int(cfg.get_value("spiel","kamera",2)),0,2)
		b.pad.rumble=clampi(int(cfg.get_value("spiel","vibration",1)),0,2)
		b.invert=bool(cfg.get_value("spiel","invertiert",false))
		b.steer_speed=clampi(int(cfg.get_value("spiel","lenkung",100)),65,145)
		vsync=bool(cfg.get_value("spiel","sync",false))
		fps_slot=clampi(int(cfg.get_value("spiel","limit",4)),0,LIMITS.size()-1)
		show_fps=bool(cfg.get_value("spiel","bildrate",false))
		ui.map_visible=bool(cfg.get_value("spiel","karte",true))
		view_hand=bool(cfg.get_value("spiel","hand",true))
		day=clampi(int(cfg.get_value("spiel","zeit",0)),0,1)
		k.wetter.regen=bool(cfg.get_value("spiel","regen",false))
	else:
		sound.set_volume(0. if test_only else .64)
	apply_quality()
	apply_frame_rate()
	if fullscreen:set_fullscreen(true)

func apply_frame_rate():
	if test_only:return
	if Engine.max_fps!=LIMITS[fps_slot]:Engine.max_fps=LIMITS[fps_slot]
	# Ein erneutes Setzen desselben Modus kann die Vulkan-Bildausgabe
	# neu anlegen. Ein reiner Wechsel des FPS-Limits braucht das nicht.
	var requested=DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED
	if DisplayServer.window_get_vsync_mode()!=requested:DisplayServer.window_set_vsync_mode(requested)

func write_settings():
	if test_only:return
	var cfg:=ConfigFile.new()
	cfg.set_value("dienst","best",best)
	cfg.set_value("spiel","maus",b.sens)
	cfg.set_value("spiel","laut",sound.volume)
	cfg.set_value("spiel","zeit",day)
	cfg.set_value("spiel","regen",k.wetter.regen)
	cfg.set_value("spiel","grafik",quality)
	cfg.set_value("spiel","automatik",performance.enabled)
	cfg.set_value("spiel","bildmass",performance.selected)
	cfg.set_value("spiel","vollbild",fullscreen)
	cfg.set_value("spiel","blickwinkel",b.fov_offset)
	cfg.set_value("spiel","kamera",b.shake)
	cfg.set_value("spiel","invertiert",b.invert)
	cfg.set_value("spiel","vibration",b.pad.rumble)
	cfg.set_value("spiel","lenkung",b.steer_speed)
	cfg.set_value("spiel","sync",vsync)
	cfg.set_value("spiel","limit",fps_slot)
	cfg.set_value("spiel","bildrate",show_fps)
	cfg.set_value("spiel","karte",ui.map_visible)
	cfg.set_value("spiel","hand",view_hand)
	cfg.save(SETTINGS)

func apply_quality():
	performance.current=quality
	performance.set_size(performance.selected,raster.output_size())
	configure_view(quality)

func configure_view(level:int):
	raster.set_detail(level,performance.scale())
	ambient.visible=level==2 and performance.contacts
	objective.set_shader_parameter("glaetten",true)
	b.cabin_quality=level
	k.set_detail(level)
	b.camera.far=[149.,199.,227.][level]
	k.sun.directional_shadow_max_distance=66. if level==2 else 36.
	k.sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if level==2 else DirectionalLight3D.SHADOW_ORTHOGONAL
	for key in k.world_nodes:
		if key=="umfeld":
			k.world_nodes[key].cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if level==0 else GeometryInstance3D.SHADOW_CASTING_SETTING_ON

func set_fullscreen(enable:bool):
	fullscreen=enable
	if test_only:return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
	if not fullscreen:
		var usable:=DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
		var w:int=mini(1280,mini(usable.size.x-32,int((usable.size.y-53)*1.7778)))
		DisplayServer.window_set_size(Vector2i(w,int(w*.5625)))
		DisplayServer.window_set_position(usable.position+(usable.size-DisplayServer.window_get_size())/2)

func read_game():
	if test_only:return
	select_save(SAVE)

func select_save(base:String):
	can_resume=false
	save_recovered=false
	savegame={}
	for file in [base,base+".bak",base+".tmp"]:
		if not FileAccess.file_exists(file):continue
		var f:=FileAccess.open(file,FileAccess.READ)
		if f==null:continue
		var size=f.get_length()
		if size<8 or size>2097152 or f.get_32()!=size-4:
			f.close()
			continue
		f.seek(0)
		var data=f.get_var(false)
		f.close()
		if not s.valid_snapshot(data):continue
		savegame=data
		save_recovered=file!=base
		can_resume=data.get("duty",8)<8 and not data.get("free_mode",true)
		return

func save_current():
	if not live or not s.active or s.free_mode:return
	savegame=s.snapshot().duplicate(true)
	can_resume=s.duty<8
	if s.duty==8 and s.phase=="complete":
		best=maxi(best,s.score)
		write_settings()
	if test_only:return
	write_save(SAVE)

func write_save(base:String):
	var f:=FileAccess.open(base+".tmp",FileAccess.WRITE)
	if not f:
		save_failed=true
		return
	f.store_var(savegame,false)
	f.flush()
	save_failed=f.get_error()!=OK
	f.close()
	if save_failed:return
	var path:=ProjectSettings.globalize_path(base)
	if FileAccess.file_exists(base):
		var next=path+".bak"
		if save_recovered:
			next=path+".ungueltig"
			while FileAccess.file_exists(next):next+="_"
		elif FileAccess.file_exists(base+".bak") and DirAccess.remove_absolute(next)!=OK:
			save_failed=true
			return
		if DirAccess.rename_absolute(path,next)!=OK:
			save_failed=true
			return
	save_failed=DirAccess.rename_absolute(path+".tmp",path)!=OK
	if not save_failed:save_recovered=false

func _notification(what):
	if not live:return
	if what==NOTIFICATION_WM_CLOSE_REQUEST:
		quit_game()
	elif what==NOTIFICATION_APPLICATION_FOCUS_OUT and not test_only and display_mode=="spiel":
		screen("pause")

# Godot 4.7.2 kann beim Schließen warten, wenn noch mehrere langsame
# Hintergrundaufträge anstehen (godotengine/godot#126038). Der Marker
# kommt in dieselbe Warteschlange wie die ausstehenden Grafikaufträge.
# Er wartet nur auf Arbeit, die tatsächlich vor ihm eingereiht wurde.
static func schlussmarke() -> void:
	pass

func _exit_tree():
	b.pad.feedback.stop()
	if DisplayServer.get_name()!="headless":RenderingServer.force_sync()
	var ende:=WorkerThreadPool.add_task(schlussmarke,false,"Spielwelt schließen")
	WorkerThreadPool.wait_for_task_completion(ende)

func quit_game():
	if not live:return
	save_current()
	write_settings()
	live=false
	sound.stop_all()
	s.traffic.sound.stop()
	await get_tree().create_timer(.078).timeout
	get_tree().quit()

func effect(kind:String):
	if kind=="griff" or kind=="schloss":
		sound.door(b,kind=="griff")
		return
	if kind=="stopp":
		sound.impact(b)
		return
	if kind=="radio":audio_flash=1.35
	sound.play(kind)

func screen(id:String):
	if id in ["buch","wagen"] and display_mode=="spiel":return_to=display_mode
	if id!=display_mode:b.pad.release(b)
	if id=="hilfe":ui.pad_help=b.pad.preferred
	if id=="cargo":monitors.arrival()
	display_mode=id
	ui.visible=not clean_view or id!="spiel"
	ui.change(id)
	screen_time=0.
	if not test_only:
		Input.mouse_mode=Input.MOUSE_MODE_CAPTURED if id=="spiel" else Input.MOUSE_MODE_VISIBLE
		Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	b.zoom=false
	s.clear_scan()
	kit.adapt()
	s.traffic.sound.stream_paused=id!="spiel"
	handset.visible=id=="spiel" and not b.driving and view_hand and kit.tool==0
	b.torch.visible=b.torch_on and not b.driving and id!="cctv"
	if id=="cctv":
		set_feed(s.camera_i)
	elif s.active and id!="menu":
		b.update_view(0.)
	if id=="pause":save_current()
	if id=="spiel":
		b.update_visuals()
		kit.pose(0.)

func set_feed(idx:int):
	s.camera_i=posmod(idx,3)
	monitors.align(b.camera,s,s.camera_i)
	b.torch.visible=false

func menu():
	handset_screen.reset()
	kit.reset()
	s.active=false
	s.guest_at=s.HIDE
	s.small=0.
	s.big=0.
	s.small_open=false
	s.big_open=false
	k.set_time(day)
	b.reset()
	s.stand_by()
	b.lights=day==1 or k.wetter.regen
	b.update_visuals()
	s.sync_models()
	ui.note_until=0
	return_to="menu"
	settings_origin="menu"
	screen("menu")
	menu_view()
	sound.last_step=0

func menu_view():
	var drift:float=sin(time*.118)*.278
	b.camera.fov=59.5
	b.camera.look_at_from_position(Vector3(12.31+drift,1.086,22.07),Vector3(-3.667,3.883,10.64))

func start(free:=false):
	ui.note_until=0
	gesture=0.
	audio_flash=0.
	handset_screen.reset()
	kit.reset()
	s.begin(day,free)
	screen("spiel")
	save_current()
	if free:ui.notify("1 Pistole, 2 Schlagstock, 3 Funkgerät. Mit Umschalt sprintest du, mit der Leertaste springst du.","info")
	else:ui.notify("Willkommen im Team. Melde dich über Funk bei der Leitstelle.","funk")

func resume_saved():
	gesture=0.
	audio_flash=0.
	handset_screen.reset()
	kit.reset()
	if s.resume(savegame.duplicate(true)):
		screen("spiel")
		ui.notify(("Sicherung geladen. " if save_recovered else "Dienst fortgesetzt. ")+s.objective(),"info")
	else:
		can_resume=false
		screen("menu")

func close_panel():
	match display_mode:
		"pause","cctv","visitor","cargo","incident","report","empfang":screen("spiel")
		"wagen":
			if ui.fleet.confirm:command("cancel_repair")
			else:screen(return_to)
		"hilfe","karte","buch":screen(return_to)
		"neu","updates":screen("menu")
		"optionen":
			write_settings()
			screen(settings_origin)
		"end":menu()
		"spiel":screen("pause")
		"menu":pass

func command(id:String):
	ui.queue_redraw()
	effect("klick")
	match id:
		"close":close_panel()
		"confirm":
			if display_mode=="empfang" and s.lobby.confirm(s):screen("spiel")
		"padhelp":ui.pad_help=not ui.pad_help
		"tag0","tag1":
			day=int(id.right(1))
			k.set_time(float(day))
			b.lights=day==1 or k.wetter.regen
			b.update_visuals()
			write_settings()
		"start":
			if can_resume:screen("neu")
			else:start()
		"force","again":start()
		"free":start(true)
		"resume":resume_saved()
		"updates":
			if display_mode=="menu":
				release_hint=""
				screen("updates")
		"updater":launch_updates()
		"share":launch_updates(true)
		"folder":
			if display_mode=="updates" and not test_only:
				var dir=OS.get_executable_path().get_base_dir()
				if OS.has_feature("editor"):dir=ProjectSettings.globalize_path("res://")
				if OS.shell_open(dir)!=OK:release_hint="Der Ordner lässt sich gerade nicht öffnen."
		"quit":quit_game()
		"play":screen("spiel")
		"home":
			save_current()
			menu()
		"after":
			s.free_mode=true
			b.free_mode=true
			s.phase="frei"
			screen("spiel")
		"help","book","map","vehicle","show_report":
			if id=="vehicle" and not s.active:return
			if not display_mode in ["karte","buch","hilfe","wagen"]:return_to=display_mode
			screen({"help":"hilfe","book":"buch","show_report":"buch","map":"karte","vehicle":"wagen"}[id])
		"back_vehicle":
			if display_mode=="wagen":close_panel()
		"check_vehicle","repair","cancel_repair","do_repair":
			if display_mode!="wagen":return
			var file=s.inspection
			var view=ui.fleet
			if id=="check_vehicle" and not view.confirm:
				if file.write(s):effect("ok")
			elif id=="repair" and file.block(b)=="" and file.needs(s.traffic.active):
				view.confirm=true
			elif id=="cancel_repair":view.confirm=false
			elif id=="do_repair" and view.confirm:
				view.confirm=false
				if file.repair(s):
					view.picture(ui)
					effect("ok")
			ui.buttons.clear()
			ui.focus=-1
			ui.hovered=""
		"plan":ui.all_city=not ui.all_city
		"clearNav":s.navigate(s.HIDE)
		"snav","parkNav","uferNav","galNav","suedNav","carNav","westNav":
			var places={
				"snav":[Vector2(3.1,18.3),"Botschaft"],"parkNav":[Vector2(0,-119.),"Stadtpark"],
				"uferNav":[Vector2(54.,102.9),"Uferpromenade"],"galNav":[Vector2(0,27.),"Stadtgalerie"],
				"suedNav":[Vector2(-55.,177.7),"Südufer"],"westNav":[Vector2(-174.,-35.),"Westend"],"carNav":[b.car_pos,s.traffic.LABEL[b.car_key]]}
			var pin=places[id]
			s.navigate(pin[0] if id=="carNav" else s.reachable_pin(pin[0]),pin[1])
			ui.all_city=true
		"newer":ui.book_scroll=maxi(0,ui.book_scroll-7)
		"older":ui.book_scroll+=7
		"settings":
			advanced_settings=false
			settings_origin=display_mode
			screen("optionen")
		"advanced":advanced_settings=not advanced_settings
		"view+","view-":b.fov_offset=clampi(b.fov_offset+(2 if id.ends_with("+") else -2),-8,14)
		"motion+","motion-":b.shake=posmod(b.shake+(1 if id.ends_with("+") else -1),3)
		"rumble+","rumble-":b.pad.rumble=posmod(b.pad.rumble+(1 if id.ends_with("+") else -1),3)
		"invert+","invert-":b.invert=not b.invert
		"steering+","steering-":b.steer_speed=clampi(b.steer_speed+(5 if id.ends_with("+") else -5),65,145)
		"fps+","fps-":show_fps=not show_fps
		"limit+","limit-":
			fps_slot=posmod(fps_slot+(1 if id.ends_with("+") else -1),LIMITS.size())
			apply_frame_rate()
		"vsync+","vsync-":
			vsync=not vsync
			apply_frame_rate()
		"sens+","sens-":b.sens=clampf(snappedf(b.sens+(.1 if id.ends_with("+") else -.1),.05),.25,2.4)
		"vol+","vol-":sound.set_volume(sound.volume+(.08 if id.ends_with("+") else -.08))
		"auto+","auto-":
			performance.enabled=not performance.enabled
			apply_quality()
		"scale+","scale-":
			performance.selected=posmod(performance.selected+(1 if id.ends_with("+") else -1),performance.RATIOS.size()+1)
			apply_quality()
		"quality+","quality-":
			quality=posmod(quality+(1 if id.ends_with("+") else -1),3)
			apply_quality()
		"full+","full-":set_fullscreen(not fullscreen)
		"mini+","mini-":ui.map_visible=not ui.map_visible
		"hand+","hand-":view_hand=not view_hand
		"wet+","wet-":
			k.wetter.regen=not k.wetter.regen
			k.set_time(day)
			if not s.active:
				b.lights=day==1 or k.wetter.regen
				b.update_visuals()
			write_settings()
		"verify":
			s.offer_hint=true
			s.instant_feedback=""
			effect("radio")
		"cargohelp":s.cargo_choice(1)
		"accept","reject":
			if display_mode=="visitor" and s.visitor_choice(id=="accept"):screen("spiel")
			elif display_mode=="cargo" and s.cargo_choice(0):screen("spiel")
		"feed0","feed1","feed2":set_feed(int(id.right(1)))
		"identify":
			if s.camera_choice():screen("spiel")
		"incident0","incident1","incident2":
			if s.incident_choice(int(id.right(1))):screen("spiel")
		"report0","report1","report2":
			if s.handover(int(id.right(1))):screen("end")

func input_device(id:int,connected:bool):
	if live and not connected:b.pad.detached(self,id)

func _input(event):
	if not live:return
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		b.pad.event(self,event)
		return
	if b.pad.preferred and (event is InputEventKey or event is InputEventMouseButton or (event is InputEventMouseMotion and event.screen_relative.length_squared()>4.)):
		b.pad.preferred=false
		b.pad.feedback.reset()
		ui.queue_redraw()
	if event is InputEventMouseMotion:
		if display_mode=="spiel":
			if screen_time>.012:b.look(event.screen_relative)
		else:
			ui.mouse_move(event.position)
			if not test_only:Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if ui.hovered!="" else Input.CURSOR_ARROW)
	elif event is InputEventMouseButton:
		if display_mode=="spiel":
			if event.button_index==MOUSE_BUTTON_RIGHT:
				if not b.driving:b.zoom=event.pressed
				elif event.pressed:
					b.car_look=0.
					b.car_pitch=0.
			elif event.pressed and event.button_index==MOUSE_BUTTON_LEFT and not test_only and Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED:
				Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
			elif event.pressed and not b.driving:
				if event.button_index==MOUSE_BUTTON_LEFT:kit.fire()
				elif event.button_index==MOUSE_BUTTON_WHEEL_UP:kit.choose(posmod(kit.tool-1,3))
				elif event.button_index==MOUSE_BUTTON_WHEEL_DOWN:kit.choose(posmod(kit.tool+1,3))
		elif event.pressed:
			if event.button_index==MOUSE_BUTTON_LEFT:ui.click(event.position)
			elif event.button_index==MOUSE_BUTTON_WHEEL_UP:
				ui.book_scroll=maxi(0,ui.book_scroll-2)
				ui.queue_redraw()
			elif event.button_index==MOUSE_BUTTON_WHEEL_DOWN:
				ui.book_scroll+=2
				ui.queue_redraw()
	elif event is InputEventKey and event.pressed and not event.echo:
		key_press(event.keycode)

func key_press(code:int):
	if code==KEY_F4 and display_mode in ["menu","spiel","optionen","pause"]:
		command("wet+")
		if display_mode=="spiel":ui.notify("Regen" if k.wetter.regen else "Trockenes Wetter","info")
		return
	if code==KEY_F2 and display_mode=="spiel":
		clean_view=not clean_view
		ui.visible=not clean_view
		return
	if code==KEY_F11:
		set_fullscreen(not fullscreen)
		write_settings()
		return
	if code==KEY_ESCAPE:
		close_panel()
		return
	if display_mode in ["spiel","buch","karte","hilfe","wagen","pause"]:
		if code==KEY_F3:
			command("close" if display_mode=="wagen" else "vehicle")
			return
		if code==KEY_M:
			command("close" if display_mode=="karte" else "map")
			return
		elif code==KEY_TAB and display_mode!="pause":
			command("close" if display_mode=="buch" else "book")
			return
		elif code==KEY_F1:
			command("close" if display_mode=="hilfe" else "help")
			return
	if display_mode!="spiel":
		if display_mode=="empfang" and code==KEY_E:
			command("confirm" if s.lobby.ready(s)>0 and not s.free_mode else "close")
			return
		if display_mode=="cctv":
			if code>=KEY_1 and code<=KEY_3:
				command("feed"+str(code-KEY_1))
				return
			if code==KEY_E and s.duty==2:
				command("identify")
				return
		if code==KEY_ENTER or code==KEY_KP_ENTER:
			if ui.focus>=0:ui.accept()
			elif display_mode=="menu":command("resume" if can_resume else "start")
			elif display_mode=="pause":command("play")
			elif display_mode=="empfang":command("confirm" if s.lobby.ready(s)>0 and not s.free_mode else "close")
		elif code in [KEY_DOWN,KEY_RIGHT,KEY_TAB]:ui.nav(1)
		elif code in [KEY_UP,KEY_LEFT]:ui.nav(-1)
		return
	if b.driving and code in [KEY_1,KEY_2,KEY_3]:
		b.indicators.toggle({KEY_1:-1,KEY_2:1,KEY_3:2}[code])
		return
	match code:
		KEY_SPACE:b.jump()
		KEY_E:
			if b.grounded:
				s.interact()
				if s.scanning and kit.tool!=0:kit.choose(0,false)
		KEY_1:kit.choose(1)
		KEY_2:kit.choose(2)
		KEY_0,KEY_3,KEY_Q:kit.choose(0)
		KEY_R:
			if kit.tool==1 and not b.driving:kit.refill()
			else:s.send_radio()
		KEY_T:
			if not s.clear_traffic():s.send_radio()
		KEY_F:
			if b.driving:b.lights=not b.lights
			else:b.torch_on=not b.torch_on
			effect("klick")
		KEY_G:
			if b.driving or b.pos.distance_to(s.TRUCK_GATE)<4.:s.toggle_big()
			else:s.hint("Die Fernbedienung für die Zufahrt liegt im Dienstwagen.")
		KEY_C,KEY_V:
			if not b.driving and code==KEY_C:
				if b.boarding.active:
					b.boarding.clear()
					b.update_visuals()
					b.update_view(.0)
				var c=s.traffic.nearby_car()
				if not b.entry.toggle(b,c):s.hint("Geh an die vordere Tür eines geparkten Wagens.")
			elif b.driving:
				var wait=b.boarding.active and s.traffic.handover.waiting()
				if not wait:b.boarding.clear()
				b.cockpit=not b.cockpit
				if wait:b.boarding.exterior=not b.cockpit
				b.car_look=0.
				b.car_pitch=0.
				b.update_visuals()
				b.update_view(0.)
				effect("klick")
		KEY_N:
			if b.driving and b.cockpit and b.car_key=="dienst":
				navigator.flip()
				effect("klick")
		KEY_K:
			if b.driving and b.traffic.active:
				if absf(b.speed)>6.9:s.hint("Zum Einklappen auf unter 25 km/h abbremsen.")
				else:
					var mount=b.traffic.active.finish.wing
					mount.folded=not mount.folded
					s.hint("Außenspiegel werden eingeklappt." if mount.folded else "Außenspiegel fahren aus.")
					effect("klick")
		KEY_H:
			if b.driving:effect("hupe")

func _physics_process(dt):
	if not live or display_mode!="spiel":return
	b.pad.mirror_button(self,dt)
	kit.tick(dt)
	# Beide Fahrzeuge liegen für den Spiegelkontakt im gleichen Zeitschritt.
	b.step(dt,false)
	s.tick(dt)
	b.mirror_touch.step(b,dt)
	b.update_view(dt)
	sound.hydraulics(b,dt)
	if not test_only and display_mode=="spiel":b.pad.feedback.send(b,dt)

func adjust_graphics(dt:float):
	if raster.previous!=performance.output:
		performance.size_changed(raster.previous)
		if absf(raster.factor-performance.scale())>.0001:raster.set_detail(performance.current,performance.scale())
	var old=performance.current
	if performance.sample(dt,quality,LIMITS[fps_slot]):
		if old!=performance.current:configure_view(performance.current)
		else:
			ambient.visible=performance.current==2 and performance.contacts
			if absf(raster.factor-performance.scale())>.0001:raster.set_detail(performance.current,performance.scale())

func _process(dt):
	if not live:return
	dt=minf(dt,.1)
	if hue!=Vector2(k.night,float(k.wetter.regen)):
		hue=Vector2(k.night,float(k.wetter.regen))
		objective.set_shader_parameter("spaet",hue.x)
		objective.set_shader_parameter("regen",hue.y)
	time+=dt
	screen_time+=dt
	if not s.active:menu_view()
	if not test_only and display_mode in ["spiel","menu"]:
		adjust_graphics(dt)
	if display_mode=="spiel":
		var fraction=Engine.get_physics_interpolation_fraction()
		b.update_view(dt,fraction)
		s.traffic.render_frame(fraction)
		navigator.refresh(dt)
		audio_flash=maxf(0.,audio_flash-dt)
		kit.pose(dt)
		handset_screen.place(self,dt)
		monitors.refresh(dt)
	k.reflect_water(b.camera,dt)
	k.wetter.run(b.camera,dt,b.driving and b.cockpit)
	sound.update(s,b,dt,display_mode=="spiel",not s.active)
	ui.update(dt)

# Die ausführbare Datei kann auch ohne Bildschirm getestet werden. Die echten
# Einstellungen und Spielstände bleiben bei diesem Durchlauf unangetastet.
func run_test():
	var passed:bool=preload("res://code/Testlauf.gd").new().run(self)
	print("Sicherheit Nord Simulator | Selbsttest ", "OK" if passed else "FEHLER")
	get_tree().quit(0 if passed else 1)
