extends Node2D
# Anzeige auf dem echten Handgerät. Die kleine Zeichenfläche wird nur
# bei einer Änderung aktualisiert. Auch mit F2 bleibt der Wegweiser lesbar.
const FACE=preload("res://fonts/BarlowCondensed-Bold.ttf")
const MONO=preload("res://fonts/IBMPlexMono-Medium.ttf")
const NIGHT=Color("071823")
const WHITE=Color("f1faf7")
const TEAL=Color("62efd7")
const MUTED=Color("97b6c2")
const AMBER=Color("ffcc72")
const PIVOT=Vector3(.072,-.064,.022)
const SIZE=.485
var b
var s
var hand:MeshInstance3D
var led:MeshInstance3D
var thumb:MeshInstance3D
var screen:SubViewport
var stamp=[]
var mode:=""
var message:=""
var focus:=""
var clock:=""
var distance:=-1
var bearing:=0.
var delay:=.0
var confirmed:=.0
var station:=-1
var completed:=false
var progress:=0
var press:=.0
var motion:=.0

func setup(game):
	b=game.b
	s=game.s
	hand=game.handset
	led=game.led
	thumb=game.k.put("funkdaumen",Vector3.ZERO,0.,hand)
	for part in [hand,led,thumb]:
		part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.layers=2
	hand.scale=Vector3.ONE*SIZE
	hand.visible=false
	led.visible=false
	screen=SubViewport.new()
	screen.size=Vector2i(462,286)
	screen.disable_3d=true
	screen.render_target_update_mode=SubViewport.UPDATE_DISABLED
	game.add_child(screen)
	screen.add_child(self)
	game.k.materials.funkbild.set_shader_parameter("anzeige",screen.get_texture())
	s.reader_result.connect(feedback)
	reset()

func reset():
	stamp.clear()
	press=.0
	confirmed=.0
	station=-1
	completed=false
	led.visible=false
	delay=.0
	motion=.0

func feedback(i:int,valid:bool):
	if i<0:return
	station=i
	confirmed=1.16 if valid else .86
	completed=valid
	delay=.0

func place(game,dt:float):
	confirmed=maxf(.0,confirmed-dt)
	var readout:bool=b.pad.readout or Input.is_key_pressed(KEY_Q)
	var talk:bool=game.audio_flash>.0
	var scan:bool=s.scanning
	var raised:bool=scan or talk or readout or confirmed>.0
	var active:bool=not b.driving and game.kit.tool==0 and game.view_hand
	var target:=1. if raised and active else .0
	game.gesture=lerpf(game.gesture,target,1.-exp(-dt*(13.6 if raised else 8.2)))
	# Auch beim kurzen Heranzoomen soll das Gerät unten aus dem Bild gleiten.
	if active:motion=move_toward(motion,1. if b.zoom else .0,dt*(10.7 if b.zoom else 6.4))
	else:motion=1.
	hand.visible=active and motion<.999
	if not hand.visible:
		delay=.0
		return
	var use:float=game.gesture
	var step=lerpf(b.previous_bob,b.walk_phase,Engine.get_physics_interpolation_fraction())
	var amount:float=b.walk_amount*[.0,.38,1.][b.shake]
	var run:float=b.run_amount
	var bob=Vector3(sin(step)*(.007+.018*run),sin(step*2.)*(.005+.006*run),cos(step)*.007)*amount
	var idle=sin(game.time*2.7)*.0017
	var carry=Vector3(.251,-.211-.059*run-.0033*b.upspeed+idle,-.404)
	var inspect=Vector3(.138,-.078+idle*.4,-.273)
	var pos:Vector3=carry.lerp(inspect,use)+bob*(1.-use*.78)
	var rect=b.camera.get_viewport().get_visible_rect().size
	var aspect=rect.x/maxf(rect.y,1.)
	var vertical=tan(deg_to_rad(b.camera.fov)*.5)/.733
	pos.x*=clampf(aspect/1.58,.59,1.13)*vertical
	pos.y=pos.y*vertical-.38*smoothstep(.0,1.,motion)
	var lower=Vector3(-.25,-.469,.115+.025*sin(step)*amount)
	var turn=Vector3(-.262,-.398,.041)
	hand.rotation=lower.lerp(turn,use)+Vector3(-.31,-.125,-.13)*motion
	hand.position=pos*SIZE
	led.visible=scan or talk or (confirmed>0. and completed)
	press=move_toward(press,1. if scan else .0,dt*9.41)
	var bend=Basis(Vector3.UP,-.094*press)
	thumb.transform=Transform3D(bend,PIVOT-bend*PIVOT)
	refresh(dt,talk,readout)

func refresh(dt:float,talk:bool,readout:bool):
	delay-=dt
	var reading:bool=s.scanning and s.scan_i>=0
	var next="scan" if reading else (("ok" if completed else "abbruch") if confirmed>.0 else ("funk" if talk else ("lesen" if readout else "ruhe")))
	if next==mode and delay>.0:return
	mode=next
	delay=.049 if reading or talk else (.083 if readout else .293)
	clock=s.clock_text()
	message="NORD 21"
	focus="BEREIT"
	distance=-1
	progress=0
	bearing=.0
	if reading:
		message=s.STATION[s.scan_i]
		focus="LESEN"
		progress=clampi(roundi(s.hold*100.),0,99)
	elif confirmed>.0:
		message=s.STATION[station]
		focus="ERFASST" if completed else "ABBRUCH"
		progress=100 if completed else 0
	elif talk:
		message="Leitstelle"
		focus="FUNK"
	elif readout:
		message=s.demand()
		focus="FREI" if s.free_mode else "DIENST"
		if s.show_gate_first():message="Personentor"
		elif s.free_mode and s.pin!=s.HIDE:message=s.pin_name
		elif not s.free_mode and s.duty==4 and s.phase=="patrol":
			var id=s.closest_reader()
			if id>=0:message=s.STATION[id]
		var goal=s.destination()
		if goal!=s.HIDE:
			var diff:Vector2=goal-b.pos
			distance=roundi(diff.length())
			bearing=snappedf(b.forward(b.yaw).angle_to(diff),.024) if distance>0 else .0
	var now=[clock,message,focus,distance,bearing,progress]
	if now==stamp:return
	stamp=now
	queue_redraw()
	screen.render_target_update_mode=SubViewport.UPDATE_ONCE

func label(word:String,x:float,y:float,pt:int,c:Color,width:float,font:Font=FACE):
	var fit=mini(pt,floori(pt*width/maxf(1.,font.get_string_size(word,HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x)))
	draw_string(font,Vector2(x,y+.34*fit),word,HORIZONTAL_ALIGNMENT_CENTER,width,fit,c)

func _draw():
	if stamp.is_empty():return
	draw_rect(Rect2(0,0,462,286),NIGHT)
	draw_rect(Rect2(0,0,462,67),Color("0d3744"))
	for i in 4:draw_rect(Rect2(21+i*14,47-i*8,9,10+i*8),TEAL)
	label("SN 21",88,34,41,WHITE,137,MONO)
	label(clock,250,33,53,WHITE,195,MONO)
	var c=AMBER if mode=="abbruch" else TEAL
	if distance>=0:
		label(message,14,133,78,WHITE,434)
		draw_rect(Rect2(0,202,462,84),Color("0e2b3a"))
		label(focus,20,240,40,c,152,MONO)
		var center=Vector2(234,244)
		if distance==0:
			draw_circle(center,14,TEAL)
		else:
			var a=Vector2.UP.rotated(bearing)
			var r=a.orthogonal()
			draw_colored_polygon(PackedVector2Array([center+a*34.,center-a*24.+r*23.,center-a*13.,center-a*24.-r*23.]),AMBER)
		label(str(distance)+" m",272,240,59,WHITE,172,MONO)
	elif mode in ["scan","ok","abbruch"]:
		label(message,10,123,83,WHITE,442)
		draw_rect(Rect2(23,184,416,17),Color("334f58"))
		if progress>0:draw_rect(Rect2(23,184,4.16*progress,17),c)
		label(focus,19,238,47,c,238,MONO)
		label(str(progress)+" %",274,238,52,WHITE,173,MONO)
	else:
		label(message,12,140,109,WHITE,438)
		draw_rect(Rect2(25,207,412,3),Color("22616b"))
		label(focus,27,246,49,c,260,MONO)
		for j in 3:
			draw_rect(Rect2(323+j*38,231,28,30),c if mode=="funk" else MUTED)
