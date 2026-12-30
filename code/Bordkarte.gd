extends Node2D
# Live-Navigation für den Bildschirm im Armaturenbrett.
const FACE=preload("res://fonts/Barlow-SemiBold.ttf")
const MONO=preload("res://fonts/IBMPlexMono-Medium.ttf")
const INK=Color("071823")
const ROUTE=Color("ffcc67")
const TEAL=Color("64efe0")
const LIGHT=Color("e1f3f5")
const CENTER=Vector2(224.,172.)
const RES=Vector2i(448,266)
var b
var s
var atlas
var viewport:SubViewport
var screen:ShaderMaterial
var show_map:=true
var compass:=0.
var delay:=0.
var previous=[]
var at:=Vector2.ZERO
var goal:=Vector2.ZERO
var path=PackedVector2Array()
var zoom:=2.46
var till_turn:=0.
var remaining:=0.
var turn:=0
var following:=false
func setup(game,source):
	b=game.b
	s=game.s
	atlas=source
	viewport=SubViewport.new()
	viewport.disable_3d=true
	viewport.size=RES
	viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
	game.add_child(viewport)
	viewport.add_child(self)
	screen=game.k.materials.bordfunk
	screen.set_shader_parameter("karte",viewport.get_texture())
func flip():
	show_map=not show_map
	previous.clear()
	delay=0.
	refresh(0.)
func refresh(dt:float):
	if not b.driving or not b.cockpit:return
	var d=s.destination()
	var enabled=show_map or b.car_key!="dienst"
	var stamp=[enabled,b.car_key,d,s.clock_text()]
	if stamp!=previous:
		previous=stamp
		screen.set_shader_parameter("navigation",enabled)
		delay=0.
	if not enabled or b.motor.gear<0:return
	delay-=dt
	if delay>0.:return
	delay=[.197,.11,.07][b.cabin_quality]
	at=b.car_pos
	goal=d
	zoom=2.706-.65*smoothstep(.0,19.,absf(b.speed))
	compass=b.car_angle
	path=atlas.navigation(at,goal)
	following=goal!=s.HIDE
	remaining=0.
	turn=0
	if following:
		till_turn=0.
		var forward=b.forward(compass)
		var search=true
		var p=at
		for i in path.size():
			var segment=path[i]-p
			var distance=segment.length()
			remaining+=distance
			if i>0 and distance>2.65 and search:
				var angle=forward.angle_to(segment/distance)
				if absf(angle)>1.95:
					turn=2
					till_turn=remaining-distance
					search=false
				elif absf(angle)>.629:
					till_turn=remaining-distance
					turn=1 if angle>0. else -1
					search=false
				else:forward=segment/distance
			p=path[i]
		remaining+=p.distance_to(goal)
	queue_redraw()
	viewport.render_target_update_mode=SubViewport.UPDATE_ONCE
func local_pt(world:Vector2)->Vector2:
	return CENTER+(world-at).rotated(compass)*zoom
func trip(meters:float)->String:
	if meters<999.5:return str(roundi(meters))+" m"
	return ("%.2f km" % (meters*.001)).replace(".",",")

func _draw():
	if not atlas or not atlas.atlas:return
	draw_rect(Rect2(Vector2.ZERO,RES),INK)
	draw_set_transform(CENTER,compass,Vector2.ONE*zoom)
	draw_texture_rect(atlas.atlas,Rect2(-atlas.ORIGIN-at,Vector2(512.,512.)),false)
	draw_set_transform(Vector2.ZERO)
	if following:
		var points=PackedVector2Array([CENTER])
		for p in path:points.append(local_pt(p))
		if points.size()>1:
			draw_polyline(points,INK,12.,true)
			draw_polyline(points,ROUTE,7.,true)
		var dest=local_pt(goal)
		if points[-1].distance_to(dest)>2.:draw_dashed_line(points[-1],dest,ROUTE,4.,7.)
		draw_circle(dest,13.,INK)
		draw_circle(dest,9.,ROUTE)
		draw_circle(dest,3.,INK)
	var tri=PackedVector2Array([CENTER+Vector2(0,-18),CENTER+Vector2(-13,13),CENTER+Vector2(0,6),CENTER+Vector2(13,13)])
	draw_circle(CENTER,21.,INK)
	draw_colored_polygon(tri,TEAL)
	draw_rect(Rect2(0,0,448,53),INK)
	var header=s.traffic.LABEL[b.car_key].to_upper()
	if b.car_key=="dienst":header="NORD 21"
	if following:
		header="ZIEL" if turn==0 else ("WENDEN" if turn==2 else ("LINKS" if turn<0 else "RECHTS"))
		var distance_left=remaining if turn==0 else till_turn
		header+=("   "+str(roundi(distance_left))+" m") if distance_left>=3. else ("   JETZT" if turn!=0 else "")
	draw_string(FACE,Vector2(20,36),header,HORIZONTAL_ALIGNMENT_LEFT,289,30,ROUTE if following else LIGHT)
	draw_string(MONO,Vector2(320,35),s.clock_text(),HORIZONTAL_ALIGNMENT_LEFT,110,27,TEAL)
	draw_rect(Rect2(0,234,448,32),INK)
	var status="M   ZIEL" if s.free_mode else "STREIFE"
	if following:
		status=s.pin_name.to_upper() if s.free_mode else "MELDESTELLE"
	var footer=str(roundi(remaining))+" m" if following else trip(b.odometer)
	draw_string(FACE,Vector2(103,258),status,HORIZONTAL_ALIGNMENT_LEFT,182,21,LIGHT)
	draw_string(MONO,Vector2(280,258),footer,HORIZONTAL_ALIGNMENT_RIGHT,151,21,TEAL)
	var north=Vector2.UP.rotated(compass)
	draw_circle(Vector2(410,91),22.,INK)
	draw_line(Vector2(410,91)-north*11.,Vector2(410,91)+north*13.,TEAL,4.,true)
	draw_circle(Vector2(410,91)+north*13.,4.7,ROUTE)
