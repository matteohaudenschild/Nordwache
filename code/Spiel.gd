extends Node3D

var SAVE="user://nordwache2.save"
var SETTINGS="user://einstellungen.cfg"
const KULISSE=preload("res://code/Kulisse.gd")
const FAHREN=preload("res://code/Bewegung.gd")
const SCHICHT=preload("res://code/Schicht.gd")
const DISPLAY=preload("res://code/Anzeige.gd")
const SOUND=preload("res://code/Funk.gd")

var k=KULISSE.new()
var b=FAHREN.new()
var s=SCHICHT.new()
var kit=preload("res://code/Ausruestung.gd").new()
var ui=DISPLAY.new()
var sound=SOUND.new()
var savegame:Dictionary={}
var can_resume:=false
var save_failed:=false
var best:=0
var day:=0
var quality:=1
var fullscreen:=false
var view_hand:=true
var return_to:="menu"
var settings_origin:="menu"
var test_only:=false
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
	get_tree().auto_accept_quit=false
	if OS.get_cmdline_user_args().has("--selbsttest"):test_only=true
	DisplayServer.window_set_title("Nordwache  |  Objektschutz-Simulator")
	randomize()
	add_child(k)
	k.build()
	add_child(b)
	b.build(k)
	add_child(s)
	s.setup(k,b)
	add_child(sound)
	sound.build()
	add_child(kit)
	kit.setup(self)
	handset=k.put("funkgeraet",Vector3.ZERO,0.,b.camera)
	led=k.put("funklampe",Vector3.ZERO,0.,handset)
	handset.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	led.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	handset.visible=false
	var canvas=CanvasLayer.new()
	add_child(canvas)
	canvas.add_child(ui)
	ui.build(self)
	ui.chosen.connect(command)
	s.panel.connect(screen)
	s.tone.connect(effect)
	s.notice.connect(ui.notify)
	s.checkpoint.connect(save_current)
	load_settings()
	read_game()
	live=true
	menu()
	print("Nordwache "+version+" | Spielwelt bereit")
	if OS.get_cmdline_user_args().has("--selbsttest"):
		call_deferred("run_test")

func load_settings():
	var cfg:=ConfigFile.new()
	if not test_only and cfg.load(SETTINGS)==OK:
		best=int(cfg.get_value("dienst","best",0))
		b.sens=clampf(float(cfg.get_value("spiel","maus",1.)),.25,2.4)
		sound.set_volume(float(cfg.get_value("spiel","laut",.64)))
		quality=clampi(int(cfg.get_value("spiel","grafik",1)),0,2)
		fullscreen=bool(cfg.get_value("spiel","vollbild",false))
		ui.map_visible=bool(cfg.get_value("spiel","karte",true))
		view_hand=bool(cfg.get_value("spiel","hand",true))
		day=clampi(int(cfg.get_value("spiel","zeit",0)),0,1)
		k.wetter.regen=bool(cfg.get_value("spiel","regen",false))
	else:
		sound.set_volume(0. if test_only else .64)
	apply_quality()
	if fullscreen:set_fullscreen(true)

func write_settings():
	if test_only:return
	var cfg:=ConfigFile.new()
	cfg.set_value("dienst","best",best)
	cfg.set_value("spiel","maus",b.sens)
	cfg.set_value("spiel","laut",sound.volume)
	cfg.set_value("spiel","zeit",day)
	cfg.set_value("spiel","regen",k.wetter.regen)
	cfg.set_value("spiel","grafik",quality)
	cfg.set_value("spiel","vollbild",fullscreen)
	cfg.set_value("spiel","karte",ui.map_visible)
	cfg.set_value("spiel","hand",view_hand)
	cfg.save(SETTINGS)

func apply_quality():
	b.cabin_quality=quality
	k.set_detail(quality)
	b.camera.far=[149.,199.,227.][quality]
	k.sun.shadow_enabled=quality>0
	get_viewport().msaa_3d=Viewport.MSAA_2X if quality==2 else Viewport.MSAA_DISABLED
	get_viewport().scaling_3d_scale=1.
	k.sun.directional_shadow_max_distance=66. if quality==2 else 36.
	k.sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if quality==2 else DirectionalLight3D.SHADOW_ORTHOGONAL
	for key in k.world_nodes:
		if key=="umfeld":
			k.world_nodes[key].cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if quality==0 else GeometryInstance3D.SHADOW_CASTING_SETTING_ON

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
	for file in [SAVE,SAVE+".bak"]:
		if not FileAccess.file_exists(file):continue
		var f:=FileAccess.open(file,FileAccess.READ)
		if f==null:continue
		var data=f.get_var(false)
		f.close()
		if not data is Dictionary or data.get("version",0)!=2:continue
		savegame=data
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
	var f:=FileAccess.open(SAVE+".tmp",FileAccess.WRITE)
	if not f:
		save_failed=true
		return
	f.store_var(savegame,false)
	f.flush()
	save_failed=f.get_error()!=OK
	f.close()
	if save_failed:return
	var path:=ProjectSettings.globalize_path(SAVE)
	if FileAccess.file_exists(SAVE):
		if FileAccess.file_exists(SAVE+".bak"):DirAccess.remove_absolute(path+".bak")
		if DirAccess.rename_absolute(path,path+".bak")!=OK:
			save_failed=true
			return
	save_failed=DirAccess.rename_absolute(path+".tmp",path)!=OK

func _notification(what):
	if not live:return
	if what==NOTIFICATION_WM_CLOSE_REQUEST:
		quit_game()
	elif what==NOTIFICATION_APPLICATION_FOCUS_OUT and not test_only and display_mode=="spiel":
		screen("pause")

func quit_game():
	save_current()
	write_settings()
	get_tree().quit()

func effect(kind:String):
	if kind=="radio":audio_flash=1.35
	sound.play(kind)

func screen(id:String):
	display_mode=id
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
	var dest:Vector3=b.xyz(s.EVENTS[s.camera_i],.43)
	b.camera.look_at_from_position(s.VIEWPOINTS[s.camera_i],dest,Vector3.UP)
	b.camera.fov=55
	b.torch.visible=false

func menu():
	kit.reset()
	s.active=false
	s.restore_people()
	s.guest_at=s.HIDE
	s.small=0.
	s.big=0.
	s.small_open=false
	s.big_open=false
	k.set_time(day)
	b.reset()
	b.lights=false
	b.update_visuals()
	s.sync_models()
	ui.note_until=0
	return_to="menu"
	settings_origin="menu"
	screen("menu")
	menu_view()
	sound.last_step=0

func menu_view():
	var drift:float=sin(time*.133)*.185
	b.camera.fov=65.5
	b.camera.look_at_from_position(Vector3(10.49+drift,1.136,22.404),Vector3(-6.381,4.981,0))

func start(free:=false):
	ui.note_until=0
	gesture=0.
	kit.reset()
	s.begin(day,free)
	screen("spiel")
	save_current()
	if free:ui.notify("1 Pistole, 2 Schlagstock, 3 Funkgerät. Mit Umschalt sprintest du, mit der Leertaste springst du.","info")
	else:ui.notify("Willkommen im Team. Melde dich über Funk bei der Leitstelle.","funk")

func resume_saved():
	kit.reset()
	if s.resume(savegame.duplicate(true)):
		screen("spiel")
		ui.notify("Dienst fortgesetzt. "+s.objective(),"info")
	else:
		can_resume=false
		screen("menu")

func close_panel():
	match display_mode:
		"pause","cctv","visitor","cargo","incident","report":screen("spiel")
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
		"tag0","tag1":
			day=int(id.right(1))
			k.set_time(float(day))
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
		"help","book","map":
			if not display_mode in ["karte","buch","hilfe"]:return_to=display_mode
			screen({"help":"hilfe","book":"buch","map":"karte"}[id])
		"plan":ui.all_city=not ui.all_city
		"clearNav":s.navigate(s.HIDE)
		"snav","parkNav","uferNav","galNav","suedNav","carNav","westNav":
			var places={
				"snav":[Vector2(3.1,18.3),"Botschaft"],"parkNav":[Vector2(0,-119.),"Stadtpark"],
				"uferNav":[Vector2(54.,102.9),"Uferpromenade"],"galNav":[Vector2(0,27.),"Stadtgalerie"],
				"suedNav":[Vector2(-55.,177.7),"Südufer"],"westNav":[Vector2(-174.,-35.),"Westend"],"carNav":[b.car_pos,"Dienstwagen"]}
			var pin=places[id]
			s.navigate(pin[0] if id=="carNav" else s.reachable_pin(pin[0]),pin[1])
			ui.all_city=true
		"newer":ui.book_scroll=maxi(0,ui.book_scroll-7)
		"older":ui.book_scroll+=7
		"settings":
			settings_origin=display_mode
			screen("optionen")
		"sens+","sens-":b.sens=clampf(snappedf(b.sens+(.1 if id.ends_with("+") else -.1),.05),.25,2.4)
		"vol+","vol-":sound.set_volume(sound.volume+(.08 if id.ends_with("+") else -.08))
		"quality+","quality-":
			quality=posmod(quality+(1 if id.ends_with("+") else -1),3)
			apply_quality()
		"full+","full-":set_fullscreen(not fullscreen)
		"mini+","mini-":ui.map_visible=not ui.map_visible
		"hand+","hand-":view_hand=not view_hand
		"wet+","wet-":
			k.wetter.regen=not k.wetter.regen
			k.set_time(day)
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

func _input(event):
	if not live:return
	if event is InputEventMouseMotion:
		if display_mode=="spiel":
			if screen_time>.095:b.look(event.relative)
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
	if code==KEY_F11:
		set_fullscreen(not fullscreen)
		write_settings()
		return
	if code==KEY_ESCAPE:
		close_panel()
		return
	if display_mode in ["spiel","buch","karte","hilfe","pause"]:
		if code==KEY_M:
			command("close" if display_mode=="karte" else "map")
			return
		elif code==KEY_TAB:
			command("close" if display_mode=="buch" else "book")
			return
		elif code==KEY_F1:
			command("close" if display_mode=="hilfe" else "help")
			return
	if display_mode!="spiel":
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
		elif code in [KEY_DOWN,KEY_RIGHT,KEY_TAB]:ui.nav(1)
		elif code in [KEY_UP,KEY_LEFT]:ui.nav(-1)
		return
	match code:
		KEY_SPACE:b.jump()
		KEY_E:
			if b.grounded:s.interact()
		KEY_1:kit.choose(1)
		KEY_2:kit.choose(2)
		KEY_0,KEY_3,KEY_Q:kit.choose(0)
		KEY_R:
			if kit.tool==1 and not b.driving:kit.refill()
			else:s.send_radio()
		KEY_T:s.send_radio()
		KEY_F:
			if b.driving:b.lights=not b.lights
			else:b.torch_on=not b.torch_on
			effect("klick")
		KEY_G:
			if b.driving or b.pos.distance_to(s.TRUCK_GATE)<4.:s.toggle_big()
			else:s.hint("Die Fernbedienung für die Zufahrt liegt im Dienstwagen.")
		KEY_C,KEY_V:
			if b.driving:
				b.cockpit=not b.cockpit
				b.car_look=0.
				b.car_pitch=0.
				b.update_visuals()
				b.update_view(0.)
				effect("klick")
		KEY_H:
			if b.driving:effect("hupe")

func _physics_process(dt):
	if not live or display_mode!="spiel":return
	kit.tick(dt)
	b.step(dt)
	s.tick(dt)

func _process(dt):
	if not live:return
	dt=minf(dt,.1)
	time+=dt
	screen_time+=dt
	if not s.active:menu_view()
	if display_mode=="spiel":
		audio_flash=maxf(0.,audio_flash-dt)
		var using_radio:bool=audio_flash>0. or s.scanning
		gesture=lerpf(gesture,1. if using_radio else 0.,1.-exp(-dt*9.))
		kit.pose(dt)
		handset.visible=not b.driving and view_hand and not b.zoom and kit.tool==0
		if handset.visible:
			var pace:float=b.walk_phase
			var amount:float=b.walk_amount
			handset.position=Vector3(.289+sin(pace)*(.008+.019*b.run_amount)*amount,-.281-.043*b.run_amount-b.upspeed*.004+sin(pace*2.)*.006*amount+sin(time*2.7)*.002,-.378).lerp(Vector3(.19,-.137,-.443),gesture)
			handset.rotation=Vector3(-.174,-.36+gesture*.21,.122+.026*sin(pace)*amount-.065*gesture)
			led.visible=using_radio
	k.reflect_water(b.camera,dt)
	k.wetter.run(b.camera,dt,b.driving and b.cockpit)
	sound.update(s,b,dt,display_mode=="spiel",not s.active)
	ui.update(dt)

# Die ausführbare Datei kann auch ohne Bildschirm getestet werden. Die echten
# Einstellungen und Spielstände bleiben bei diesem Durchlauf unangetastet.
func run_test():
	var passed:bool=preload("res://code/Testlauf.gd").new().run(self)
	print("Nordwache | Selbsttest ", "OK" if passed else "FEHLER")
	get_tree().quit(0 if passed else 1)
