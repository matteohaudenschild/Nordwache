extends SceneTree
# Jede Bildfläche muss wirklich das laufende Spiel zeigen. Zusätzlich zur
# Blickrichtung werden die Pixel vor und nach einer Farbänderung verglichen.
var g
var b
var desk
var s
var marker
var material
var passed:=0
var failed:=0
const STAND=Vector3(10.27,1.68,8.85)
func _initialize():call_deferred("go")
func check(v:bool,msg:String):
	if v:passed+=1
	else:
		print("FEHLER ",msg)
		failed+=1
func present():
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
func frame(dt:float):
	var count=desk.counts[0]+desk.counts[1]+desk.counts[2]
	desk.refresh(dt)
	check(desk.counts[0]+desk.counts[1]+desk.counts[2]-count<=1,"Pro Bild höchstens eine Aufnahme")
	await present()
func look(eye:Vector3,target:Vector3):
	b.pos=b.plane(eye)
	b.camera.look_at_from_position(eye,target)
	b.camera.fov=52.
func enter():
	g.key_press(KEY_E)
func camera(i:int,level:int):
	var label="Kamera %d · Stufe %d "%[i+1,level]
	s.duty=2
	s.phase="desk"
	s.hazard_id=i
	s.dealt_with=false
	s.sync_models()
	look(STAND,desk.center(i))
	var shot=desk.cameras[i]
	check(s.package.visible and s.package.position.is_equal_approx(b.xyz(s.EVENTS[i])),label+"Gepäck am Fundort")
	check(desk.aimed(b.camera)==i and s.FEEDS[i] in s.prompt()[2],label+"Beschriftung und Auswahl")
	check((shot.cull_mask&desk.LAYER)==0 and (b.camera.cull_mask&desk.LAYER)!=0,label+"keine Selbstaufnahme")
	check((shot.cull_mask&g.handset.layers)==0,label+"kein Funkgerät")
	marker.global_position=s.VIEWPOINTS[i].lerp(b.xyz(s.EVENTS[i],.43),.52)
	marker.visible=true
	var reads=[]
	for tone in [Color.RED,Color.GREEN]:
		material.albedo_color=tone
		for j in 3:await frame(.22)
		var tex=desk.views[i].get_texture().get_image()
		check(tex.get_size()==desk.RES[level],label+"Auflösung")
		var pos=shot.unproject_position(b.xyz(s.EVENTS[i],.43))
		check(pos.distance_to(Vector2(tex.get_size())*.5)<.004,label+"Fundort in Bildmitte")
		var pixel=tex.get_pixelv(tex.get_size()/2)
		check(pixel.r>.6 and pixel.g<.35 if tone==Color.RED else pixel.g>.6 and pixel.r<.35,label+"Farbe im Kamerabild")
		var main=root.get_texture().get_image()
		reads.append(main.get_pixelv(main.get_size()/2))
	check(reads[0].r-reads[1].r>.21 and reads[1].g-reads[0].g>.21,label+"Farbwechsel am Pult")
	marker.visible=false
	enter()
	check(g.display_mode=="cctv" and s.camera_i==i,label+"Blick öffnet das richtige Bild")
	check(b.camera.global_transform.is_equal_approx(shot.global_transform) and b.camera.fov==shot.fov,label+"gleicher Bildausschnitt")
	g.key_press(KEY_1+(i+1)%3)
	enter()
	check(g.display_mode=="cctv" and s.duty==2,label+"Fehlmeldung abgefangen")
	g.key_press(KEY_1+i)
	enter()
	check(g.display_mode=="spiel" and s.duty==3,label+"richtige Meldung bestätigt")
func journal():
	var pages=desk.journal
	var eye=Vector3(9.23,1.68,9.74)
	look(eye,pages.CENTER)
	s.duty=5
	check(s.prompt()[0]=="book","Wachbuch anvisiert")
	var saved=s.book.duplicate(true)
	for i in 16:s.record("Rundgang "+str(i))
	await frame(.37)
	check(pages.last.size()==12 and pages.last[-1]==s.book[-1] and pages.start==s.book.size()-12,"Doppelseite mit neuesten Einträgen")
	var n=pages.shots
	for j in 4:await frame(.33)
	check(pages.shots==n,"keine neuen Einträge")
	s.book=saved
	s.record("Zufahrt geprüft")
	await frame(.31)
	check(pages.last==s.book and pages.shots==n+1,"Schichtwechsel aktualisiert Buch")
	enter()
	check(g.display_mode=="buch","Wachbuch öffnen")
	g.key_press(KEY_ESCAPE)
	check(g.display_mode=="spiel","zurück an den Tisch")
	look(eye,pages.CENTER)
	enter()
	g.key_press(KEY_TAB)
	check(g.display_mode=="spiel","auch mit Tab schließen")
	s.duty=7
	s.phase="report"
	for pos in [pages.CENTER,desk.center(2)]:
		look(eye,pos)
		check("übergeben" in s.prompt()[2],"Übergabe hat Vorrang")
		enter()
		check(g.display_mode=="report","Bericht geöffnet")
		g.key_press(KEY_ESCAPE)
func go():
	g=load("res://code/Spiel.gd").new()
	g.test_only=true
	root.add_child(g)
	seed(8191)
	b=g.b
	s=g.s
	desk=g.monitors
	b.test_commands=true
	b.commands=Vector2.ZERO
	g.start()
	g._physics_process(1./60.)
	g.set_process(false)
	g.set_physics_process(false)
	g.clean_view=true
	g.ui.visible=false
	g.view_hand=false
	g.handset.visible=false
	g.kit.visible=false
	marker=MeshInstance3D.new()
	marker.mesh=BoxMesh.new()
	marker.layers=128
	marker.scale=Vector3.ONE*.475
	material=StandardMaterial3D.new()
	material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	marker.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	marker.material_override=material
	g.k.add_child(marker)
	for level in [0,1,2]:
		g.configure_view(level)
		g.k.set_time(1. if level==1 else 0.)
		for i in 3:await camera(i,level)
		look(STAND,STAND+Vector3.FORWARD)
		var count=desk.counts.duplicate()
		await frame(.98)
		look(STAND-Vector3.BACK*14.,desk.CENTER)
		await frame(.98)
		check(count==desk.counts,"kein Neuzeichnen hinter dem Rücken und in der Ferne")
	await journal()
	print("Wachpult ",passed," bestanden · ",failed," Fehler")
	g.queue_free()
	await process_frame
	await process_frame
	quit(0 if failed==0 and passed==215 else 1)
