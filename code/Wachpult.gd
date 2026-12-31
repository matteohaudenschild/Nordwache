extends RefCounted
# Die drei Aufnahmen teilen die Welt, den Kamerawinkel und die Lichtstimmung
# mit der Großansicht. Die Monitore selbst fehlen in allen drei Aufnahmen.
const LAYER=512
const CENTER=Vector3(10.28,1.306,10.842)
const SIZE=Vector2(.853,.479)
const PITCH=.95
const RES=[Vector2i(224,126),Vector2i(352,198),Vector2i(512,288)]
const STEP=[.112,.055,.031]
const LENS=55.
var g
var journal=preload("res://code/Wachbuch.gd").new()
var views:Array[SubViewport]=[]
var cameras:Array[Camera3D]=[]
var screens:Array[MeshInstance3D]=[]
var bars=[]
var counts=[0,0,0]
var cycle:=0
var remaining:=.0
var recent:=[]
var pending:=7
var visible:=false

class Caption extends Node2D:
	const FACE=preload("res://fonts/BarlowCondensed-Bold.ttf")
	const DIGITS=preload("res://fonts/IBMPlexMono-Medium.ttf")
	var word:String
	var number:String
	var clock:String
	var focus:bool
	func _draw():
		var ink=Color("f7fbff")
		var hue=Color("ffcc72") if focus else Color("69eed8")
		draw_rect(Rect2(0,245,512,43),Color(.014,.049,.075,.86))
		draw_rect(Rect2(0,245,68,43),hue)
		draw_string(DIGITS,Vector2(15,278),number,HORIZONTAL_ALIGNMENT_LEFT,58,31,Color("071823"))
		draw_string(FACE,Vector2(85,278),word,HORIZONTAL_ALIGNMENT_LEFT,249,33,ink)
		draw_string(DIGITS,Vector2(341,277),clock,HORIZONTAL_ALIGNMENT_RIGHT,154,31,ink)
		draw_circle(Vector2(24,22),8.,Color(.019,.052,.064,.83))
		draw_circle(Vector2(24,22),5.5,hue)
		if focus:draw_rect(Rect2(2,2,508,284),hue,false,4.)

static func center(i:int)->Vector3:
	return CENTER+Vector3.RIGHT*(1-i)*PITCH

static func aimed(cam:Camera3D)->int:
	var pos=cam.global_position
	var ray=-cam.global_basis.z
	if ray.z<.07 or pos.z>CENTER.z:return -1
	var at=pos+ray*((CENTER.z-pos.z)/ray.z)
	if absf(at.y-CENTER.y)>SIZE.y*.5+.031:return -1
	for i in 3:
		if absf(at.x-center(i).x)<SIZE.x*.5+.023:return i
	return -1

static func align(cam:Camera3D,s,i:int):
	cam.look_at_from_position(s.VIEWPOINTS[i],s.b.xyz(s.EVENTS[i],.43))
	cam.fov=LENS

func setup(game):
	g=game
	journal.setup(g,LAYER)
	g.b.camera.cull_mask|=LAYER
	var surface=QuadMesh.new()
	surface.size=SIZE
	for i in 3:
		var view=SubViewport.new()
		view.size=RES[1]
		view.handle_input_locally=false
		view.gui_disable_input=true
		view.render_target_update_mode=SubViewport.UPDATE_DISABLED
		g.add_child(view)
		var cam=Camera3D.new()
		cam.cull_mask=1|4|8|128
		cam.far=57.
		view.add_child(cam)
		cam.current=true
		align(cam,g.s,i)
		var title=Caption.new()
		title.word=g.s.FEEDS[i].to_upper()
		title.number="%02d"%(i+1)
		view.add_child(title)
		var screen=MeshInstance3D.new()
		screen.mesh=surface
		screen.layers=LAYER
		screen.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m=ShaderMaterial.new()
		m.shader=preload("res://code/Monitor.gdshader")
		m.set_shader_parameter("signalbild",view.get_texture())
		screen.material_override=m
		screen.position=center(i)
		screen.rotation.y=PI
		screen.visibility_range_end=23.
		g.k.add_child(screen)
		views.append(view)
		cameras.append(cam)
		screens.append(screen)
		bars.append(title)

func shot(i:int,level:int,clock:String,focus:int):
	var viewport=views[i]
	viewport.size=RES[level]
	var bar=bars[i]
	var factor=RES[level].x/512.
	bar.scale=Vector2.ONE*factor
	if bar.clock!=clock or bar.focus!=(i==focus):
		bar.clock=clock
		bar.focus=i==focus
		bar.queue_redraw()
	viewport.render_target_update_mode=SubViewport.UPDATE_ONCE
	counts[i]+=1
	pending&=~(1<<i)

func near(cam:Camera3D)->bool:
	var pos=cam.global_position
	if pos.z>=CENTER.z or pos.distance_squared_to(CENTER)>33.:return false
	for plane in cam.get_frustum():
		var n=plane.normal.abs()
		if plane.distance_to(CENTER)>1.42*n.x+.28*n.y+.014:return false
	return true

func refresh(dt:float):
	var eye=g.b.camera
	if not g.b.driving and eye.global_position.distance_squared_to(CENTER)<33.:journal.refresh(g.s,dt)
	if g.b.driving or not near(eye):
		visible=false
		return
	var focus=aimed(eye)
	var level=g.k.detail_level
	var s=g.s
	var state=[level,s.duty,s.hazard_id,s.package.visible,s.dealt_with,g.k.wetter.regen,g.k.night]
	if not visible or state!=recent:
		recent=state
		for panel in screens:panel.material_override.set_shader_parameter("empfindlichkeit",g.k.night)
		pending=7
		visible=true
		remaining=.0
	remaining-=dt
	if pending==0 and remaining>.0:return
	# Beim Betreten und bei Zustandswechseln zuerst das betrachtete Bild
	# zeichnen. Pro Bild wird höchstens eine der drei Kameras erneuert.
	if focus!=-1 and pending&(1<<focus):cycle=focus
	elif pending:
		while (pending&(1<<cycle))==0:cycle=(cycle+1)%3
	shot(cycle,level,s.clock_text(),focus)
	remaining=STEP[level]+maxf(remaining,-dt*.64)
	cycle=(cycle+1)%3

# Standbilder beim Öffnen der Warenannahme. Die Perspektiven teilen
# die Spielwelt einschließlich Fahrer, Beleuchtung und Karosserieschäden.
# Außerhalb dieser Abfrage wird kein zusätzliches Bild berechnet.
var loading_views:Array[SubViewport]=[]

func arrival():
	if DisplayServer.get_name()=="headless":return
	var truck=g.s.traffic.delivery.model
	if not truck.visible:return
	for i in 2:
		if loading_views.size()<=i:
			var view=SubViewport.new()
			view.size=Vector2i(992,406) if i==0 else Vector2i(684,162)
			# Die zwei Standbilder sind bereits doppelt so groß wie ihre
			# Karten. Beim Verkleinern glätten, damit der erste Frame auch
			# auf Intel-Grafik frei von hellen Dreieckskanten bleibt.
			view.msaa_3d=Viewport.MSAA_DISABLED
			view.handle_input_locally=false
			view.gui_disable_input=true
			view.render_target_update_mode=SubViewport.UPDATE_DISABLED
			g.add_child(view)
			var lens=Camera3D.new()
			lens.cull_mask=1|4|8|128|2
			lens.near=.038
			lens.far=57.
			view.add_child(lens)
			lens.current=true
			loading_views.append(view)
		var capture=loading_views[i]
		var eye=capture.get_camera_3d()
		var basis:Transform3D=truck.global_transform
		if i==0:
			eye.fov=41.
			eye.look_at_from_position(basis*Vector3(-4.354,1.482,-2.16),basis*Vector3(-.11,1.042,-.138))
		else:
			eye.fov=12.8
			eye.look_at_from_position(basis*Vector3(.0,.572,-3.022),basis*Vector3(.0,.526,-2.299))
		capture.render_target_update_mode=SubViewport.UPDATE_ONCE
