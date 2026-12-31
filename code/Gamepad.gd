extends RefCounted
# Die Tastatur bleibt parallel nutzbar. Es gilt jeweils der zuletzt benutzte
# Controller. Eingaben aus Menüs werden nicht auf die Spielfigur übertragen.
var device:=-1
var preferred:=false
var rumble:=1
var feedback=preload("res://code/Resonanz.gd").new()
var left:=Vector2.ZERO
var right:=Vector2.ZERO
var brake:=0.
var gas:=0.
var handbrake:=false
var running:=false
var crouched:=false
var scan:=false
var readout:=false
var flank_time:=-1.
var trigger_down:=false
var held_aim:=false
var nav_axis:=false

func release(b):
	flank_time=-1.
	feedback.reset()
	left=Vector2.ZERO
	right=Vector2.ZERO
	brake=0.
	gas=0.
	handbrake=false
	running=false
	crouched=false
	scan=false
	readout=false
	trigger_down=false
	nav_axis=false
	if held_aim:b.zoom=false
	held_aim=false

func detached(g,id:int):
	if id!=device:return
	release(g.b)
	device=-1
	if preferred and g.display_mode=="spiel":g.screen("pause")
	preferred=false
	g.ui.queue_redraw()

func stick(v:Vector2,dead:float,expo:float)->Vector2:
	var strength=v.length()
	if strength<=dead:return Vector2.ZERO
	return v.normalized()*pow(clampf((strength-dead)/(1.-dead),0.,1.),expo)

func throttle(x:float)->float:
	return clampf((x-.058)/.942,0.,1.)

func move_axis(driving:bool)->Vector2:
	if driving:
		var steer=stick(Vector2(left.x,0.),.147,1.14).x
		return Vector2(steer,gas-brake)
	var v=stick(left,.18,1.04)
	return Vector2(v.x,-v.y)

func mirror_button(g,dt:float):
	if flank_time<.0:return
	if not g.b.driving or g.display_mode!="spiel":flank_time=-1.;return
	flank_time+=dt
	if flank_time>.493:
		flank_time=-1.
		g.key_press(KEY_K)

func update(b,dt:float):
	if device<0:return
	var v=stick(right,.16,1.736)
	if v!=Vector2.ZERO:b.look(v*Vector2(921.,617.)*dt)
	if b.driving:
		running=false
		readout=false
		if held_aim:b.zoom=false
		held_aim=false
	elif left.length_squared()<.043:running=false

func axis(g,idx:int,value:float):
	if g.display_mode!="spiel":
		if idx in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y]:
			if absf(value)<.273:nav_axis=false
			if absf(value)>.694 and not nav_axis:
				nav_axis=true
				g.ui.nav(1 if value>.0 else -1)
		return
	match idx:
		JOY_AXIS_LEFT_X:left.x=value
		JOY_AXIS_LEFT_Y:left.y=value
		JOY_AXIS_RIGHT_X:right.x=value
		JOY_AXIS_RIGHT_Y:right.y=value
		JOY_AXIS_TRIGGER_LEFT:
			brake=throttle(value)
			if not g.b.driving:
				held_aim=brake>.29
				g.b.zoom=held_aim
		JOY_AXIS_TRIGGER_RIGHT:
			gas=throttle(value)
			if gas>.43 and not trigger_down and not g.b.driving:g.kit.fire()
			if gas>.43:trigger_down=true
			elif gas<.23:trigger_down=false

func event(g,e):
	var motion=e is InputEventJoypadMotion
	var moved=(absf(e.axis_value)>.22) if motion else e.pressed
	if e.device!=device:
		if not moved:return
		release(g.b)
		device=e.device
	if moved and not preferred:
		preferred=true
		g.ui.queue_redraw()
	if motion:
		axis(g,e.axis,e.axis_value)
		return
	var button=e.button_index
	if button==JOY_BUTTON_A:handbrake=e.pressed and g.b.driving and g.display_mode=="spiel"
	if button==JOY_BUTTON_DPAD_LEFT:
		readout=e.pressed and not g.b.driving and g.display_mode=="spiel"
		if not e.pressed:
			if flank_time>=.0 and g.b.driving and g.display_mode=="spiel":g.key_press(KEY_N)
			flank_time=-1.
	if button==JOY_BUTTON_Y:scan=e.pressed and g.display_mode=="spiel"
	if not e.pressed:return
	if button==JOY_BUTTON_START:
		g.key_press(KEY_ESCAPE)
		return
	if button==JOY_BUTTON_BACK:
		g.key_press(KEY_M)
		return
	if g.display_mode!="spiel":
		match button:
			JOY_BUTTON_A:g.key_press(KEY_ENTER)
			JOY_BUTTON_B:g.key_press(KEY_ESCAPE)
			JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_LEFT_SHOULDER:g.ui.nav(-1)
			JOY_BUTTON_DPAD_DOWN,JOY_BUTTON_DPAD_RIGHT,JOY_BUTTON_RIGHT_SHOULDER:g.ui.nav(1)
			JOY_BUTTON_X:
				if g.display_mode=="hilfe":g.command("padhelp")
			JOY_BUTTON_Y:
				if g.display_mode=="cctv":g.key_press(KEY_E)
		return
	if button==JOY_BUTTON_Y:g.key_press(KEY_E)
	elif button==JOY_BUTTON_DPAD_UP:g.key_press(KEY_F)
	elif g.b.driving:
		match button:
			JOY_BUTTON_B:g.key_press(KEY_H)
			JOY_BUTTON_X:g.key_press(KEY_C)
			JOY_BUTTON_LEFT_SHOULDER:g.key_press(KEY_1)
			JOY_BUTTON_RIGHT_SHOULDER:g.key_press(KEY_2)
			JOY_BUTTON_DPAD_DOWN:g.key_press(KEY_3)
			JOY_BUTTON_DPAD_LEFT:flank_time=.0
			JOY_BUTTON_DPAD_RIGHT:g.key_press(KEY_G)
			JOY_BUTTON_LEFT_STICK:g.key_press(KEY_T)
			JOY_BUTTON_RIGHT_STICK:
				g.b.car_look=.0
				g.b.car_pitch=.0
	else:
		match button:
			JOY_BUTTON_A:g.key_press(KEY_SPACE)
			JOY_BUTTON_X:
				var door=g.kit.tool!=1 and g.b.entry.toggleable(g.b,g.s.traffic.nearby_car())
				g.key_press(KEY_C if door else KEY_R)
			JOY_BUTTON_B:g.key_press(KEY_T)
			JOY_BUTTON_LEFT_STICK:
				running=not running
				if running:crouched=false
			JOY_BUTTON_RIGHT_STICK:
				crouched=not crouched
				if crouched:running=false
			JOY_BUTTON_DPAD_DOWN:g.key_press(KEY_TAB)
			JOY_BUTTON_DPAD_LEFT:g.key_press(KEY_3)
			JOY_BUTTON_DPAD_RIGHT:g.key_press(KEY_F1)
			JOY_BUTTON_LEFT_SHOULDER:g.kit.choose(posmod(g.kit.tool-1,3))
			JOY_BUTTON_RIGHT_SHOULDER:g.kit.choose(posmod(g.kit.tool+1,3))
