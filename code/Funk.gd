extends Node
# Die Videoausgabe kann trotz des stummen Audiotreibers aufzeichnen.
static func has_output()->bool:
	return AudioServer.get_driver_name()!="Dummy" or not Engine.get_write_movie_path().is_empty()

var quiet:=not has_output()
var loops:Array[AudioStreamPlayer]=[]
var clips: Dictionary={}
var players: Array[AudioStreamPlayer]=[]
var background:AudioStreamPlayer
var rain:AudioStreamPlayer
var engine:AudioStreamPlayer
var idle:AudioStreamPlayer
var loaded:AudioStreamPlayer
var roof:AudioStreamPlayer
var tyres:AudioStreamPlayer
var road:AudioStreamPlayer
var spray:Array[AudioStreamPlayer]=[]
var scrub:AudioStreamPlayer
var slip:AudioStreamPlayer
var knock:=0
var valve:=0
var pump_timer:=.0
var last_shift:=0
var index:=0
var last_step:=0
var last_land:=0
var park_timer:=0.
var relay:=0
var engine_pitch:=.75
var volume:=.64
var gate_big:=false
var wiper_side:=-1
const LEVELS={"rangieren":-26,"knall":-8,"wechsel":-15,"treffer":-12,"hieb":-15,"metall":-20,"stein":-16,"tuer":-10,"klick":-15,"ok":-21,"nein":-19,"tor":-14,"radio":-17,"stopp":-13,"hupe":-22}

func source(clip:AudioStream=null,level:=-22.) -> AudioStreamPlayer:
	var player:=AudioStreamPlayer.new()
	player.volume_db=level
	add_child(player)
	if clip!=null:
		player.stream=clip
		loops.append(player)
	return player

func build():
	for key in ["griff","schloss","ventil0","ventil1","ventil2","spritz_l","spritz_r","wischauf","wischab","blech","schramme","fahrbahn","schlupf","kante","rangieren","knall","wechsel","treffer","hieb","metall","stein","regen","stadt","leerlauf","regendach","antrieb","motor","rollen","tor","hupe","klick","stopp","ok","nein","tuer","radio","tritt0","tritt1","tritt2","tritt3"]:
		clips[key]=load("res://audio/"+key+".wav")
	for surface in ["sohle","nass"]:
		for i in 6:
			var key=surface+str(i)
			clips[key]=load("res://audio/"+key+".wav")
	for i in 12: players.append(source())
	background=source(clips["stadt"],-24.)
	rain=source(clips["regen"],-80.)
	engine=source(clips["motor"],-80.)
	idle=source(clips["leerlauf"],-80.)
	loaded=source(clips["antrieb"],-80.)
	roof=source(clips["regendach"],-80.)
	tyres=source(clips["rollen"],-80.)
	road=source(clips.fahrbahn,-80.)
	for side in ["spritz_l","spritz_r"]:spray.append(source(clips[side],-80.))
	scrub=source(clips.schramme,-80.)
	slip=source(clips.schlupf,-80.)

func set_volume(v:float):
	volume=clampf(v,0.,1.)
	AudioServer.set_bus_volume_db(0,linear_to_db(maxf(volume,.00001)))
	AudioServer.set_bus_mute(0,volume<.001)

func stop_all():
	quiet=true
	for sound in get_children():
		if sound is AudioStreamPlayer:sound.stop()

func play(key:String):
	if quiet:return
	if not clips.has(key):return
	var player=players[index]
	player.stream=clips[key]
	player.volume_db=LEVELS.get(key,-22.)
	player.pitch_scale=randf_range(.934,1.049) if key.begins_with("tritt") or key=="tuer" else 1.0
	if key=="tor":player.pitch_scale=.88 if gate_big else 1.35
	player.play()
	index=(index+1)%players.size()

func custom(key:String,gain:float,pitch:float):
	if quiet:return
	var player=players[index]
	player.stream=clips[key]
	player.volume_db=gain
	player.pitch_scale=pitch
	player.play()
	index=(index+1)%players.size()

func door(b,handle:bool):
	var pitch=clampf(pow(1330./b.motor.mass,.39),.877,1.08)
	if b.traffic and b.entry.held and b.entry.door.car!=b.traffic.active:
		pitch=clampf(pow(1330./b.entry.door.car.mass,.39),.877,1.08)
	var cabin=b.driving and b.cockpit
	if handle:custom("griff",-17.3 if cabin else -15.1,pitch*1.013)
	else:custom("schloss",-10.1 if cabin else -8.67,pitch*.942)

# Ein gemeinsamer Hydraulikblock. Bei gleichzeitigen Eingriffen der vier
# Radbremsen dominiert die höchste Pulszahl. Mit dem Physiktakt aufrufen,
# damit ein verlorenes Bild keinen zweiten oder nachgeholten Klick erzeugt.
func hydraulics(b,dt:float):
	if quiet:return
	if b.mirror_touch.tap>.0:
		var t=b.mirror_touch.tap
		custom("schloss",(-24. if b.cockpit else -19.)+9.*t,1.56-.24*t)
		if t>.391:custom("kante",-24.+7.*t,1.38)
	var m=b.motor
	var q=m.brakes
	var next=maxi(maxi(q.cycles[0],q.cycles[1]),maxi(q.cycles[2],q.cycles[3]))
	pump_timer=maxf(.0,pump_timer-dt)
	if not b.driving:
		valve=next
		last_shift=0
		pump_timer=.0
		return
	if next>valve and pump_timer<=.0 and q.release>.0 and absf(b.speed)>.97:
		var shell=2. if b.cockpit else -7.2
		var pedal=.67+.33*m.foot_brake
		var pitch=clampf(pow(1300./m.mass,.32),.866,1.077)
		custom("ventil"+str(next%3),-21.3+shell+linear_to_db(pedal),pitch*(.945+.035*(next%4)))
		pump_timer=.024
	valve=next
	if last_shift!=0 and last_shift!=m.gear and absf(b.speed)>3.6 and m.shift_time>.0:
		custom("kante",(-33. if b.cockpit else -37.)+m.pedal*5.61,.763 if m.gear>last_shift else .831)
	last_shift=m.gear

func impact(b):
	var ratio:float=clampf(b.motor.impact_speed/11.,.11,1.)
	var pitch:float=clampf(sqrt(1300./b.motor.mass),.814,1.06)
	if b.stop_cause=="Bordsteinkontakt":
		custom("kante",-12.-9.*(1.-ratio),pitch*.91)
	else:
		custom("blech",-5.-18.*(1.-ratio),pitch*(1.119-.317*ratio))
		if ratio>.52:custom("kante",-15.,pitch*.73)

# Die Wendepunkte der beiden Aufnahmen liegen etwa 0,79 s nach Beginn.
# Die Animationsphase gibt den Einsatz vor, damit beide auch bei wechselnder
# Fahrgeschwindigkeit oder beim Zurückschalten ins Cockpit zusammenpassen.
func wipers(b,inside:bool):
	if not inside or quiet or (not b.k.wetter.regen and b.sweep<=0.):
		wiper_side=-1
		return
	var direction=int(b.sweep>=.5)
	if direction==wiper_side:return
	wiper_side=direction
	var fraction:float=b.sweep*2.-float(direction)
	if fraction>.17:return
	var part=players[index]
	part.stream=clips.wischauf if direction==0 else clips.wischab
	part.pitch_scale=1.58*b.wiper_rate()
	part.volume_db=-11.6 if direction==0 else -15.1
	part.play(fraction*.79)
	index=(index+1)%players.size()

func foot_contact(s,b,landed:bool):
	var sprint:float=b.run_amount
	var lower:float=b.duck
	var pitch:float=.956+.084*sprint-.059*lower+.024*sin(float(b.step_count)*1.76)
	if s.in_booth():
		custom("tritt"+str(b.step_count%4),-25.-6.4*lower if not landed else -21.,pitch)
		return
	var surface="nass" if s.k.wetter.regen else "sohle"
	var gain=(-20.6 if s.k.wetter.regen else -17.8)+2.4*sprint-6.4*lower
	if landed:
		custom(surface+str((b.step_count+1)%6),gain+1.6,pitch*.884)
		custom("tritt0",-25.,.827)
	else:
		custom(surface+str(b.step_count%6),gain,pitch)

# Ein kurzer Ausklang verhindert Knackser. Der ruhende Motor und die
# trockene Straße belegen beim Gehen keine Audiostimmen.
func mix_loops():
	for track in loops:
		if track.playing:
			if track.volume_db< -76. or volume<=.001:track.stop()
		elif track.volume_db> -69. and volume>.001:track.play()

func update(s,b,dt:float,playing:bool,menu:bool):
	if quiet:return
	var in_car:bool=b.driving and playing
	wipers(b,in_car and b.cockpit)
	if in_car and not quiet and relay!=b.indicators.changed:
		relay=b.indicators.changed
		var tap=players[index]
		tap.stream=clips.klick
		tap.volume_db=-27. if b.cockpit else -37.
		tap.pitch_scale=.73 if b.indicators.active!=0 else .518
		tap.play()
		index=(index+1)%players.size()
	# Vorn ertönt die Einparkhilfe nur während der Annäherung. Der
	# höhere Ton ist auch ohne Blick auf die drei Distanzfelder erkennbar.
	var front=in_car and b.optics.front and b.speed>.12 and b.optics.closest<1.48 and not b.handbrake
	if front or (in_car and b.motor.gear<0 and b.optics.closest<2.8):
		park_timer-=dt
		if park_timer<=0.:
			if front:custom("rangieren",-28.5,1.18)
			else:play("rangieren")
			park_timer=.116+.63*smoothstep(.16,1.48 if front else 2.77,b.optics.closest)
	else:park_timer=0.
	var rpm:float=clampf(b.motor.rpm,740.,5550.)
	var pedal:float=b.motor.pedal
	var bass=clampf(1335./b.motor.mass,.79,1.091)
	engine_pitch=lerpf(engine_pitch,clampf(rpm/1890.,.528,2.14)*bass,1.-exp(-dt*12.7))
	engine.pitch_scale=engine_pitch
	idle.pitch_scale=clampf(.78+rpm/3340.,.9,1.47)*bass
	loaded.pitch_scale=clampf(.53+rpm/1550.,.94,3.54)*bass
	var mix_speed=1.-exp(-dt*7.6)
	var clutch=b.motor.drive_unit.reduction/.675
	var traction=b.motor.drive_unit.chatter
	var load_amount=float(in_car)*(1.-.53*float(b.slowing))*(1.-.915*clutch)
	var power=smoothstep(960.,2100.,rpm)
	var shell:float=-3. if b.cockpit else .0
	idle.volume_db=lerpf(idle.volume_db,-13.-power*13.+shell if in_car else -80.,mix_speed)
	loaded.volume_db=lerpf(loaded.volume_db,-26.+power*8.+load_amount*pedal*7.2+shell-4.1*clutch-2.67*traction if in_car else -80.,mix_speed)
	tyres.pitch_scale=.61+minf(1.37,absf(b.speed)*.067)
	var blend:=1.-exp(-dt*8.)
	var v:float=absf(b.speed)
	if knock!=b.motor.knock and in_car:
		knock=b.motor.knock
		custom("kante",-28.8+10.*b.motor.tick_strength,1.264-.173*b.motor.tick_strength)
	road.pitch_scale=.726+.498*smoothstep(.62,20.9,v)
	var gain:float=(-21. if b.cockpit else -17.)+3.1*float(s.k.wetter.regen)
	for i in 2:
		var wheel=2*i
		var amount=(b.motor.water[wheel]+b.motor.water[wheel+1]*.638)/1.638
		var loud=(.021+.155*amount)*smoothstep(.95,14.7,v)*(.478 if b.cockpit else .782) if in_car and s.k.wetter.regen else .0
		var mix_spray=1.-exp(-dt*(18.7 if loud>spray[i].volume_linear else 8.5))
		spray[i].volume_linear=maxf(.0001,lerpf(spray[i].volume_linear,loud,mix_spray))
		spray[i].pitch_scale=.773+.348*smoothstep(.95,22.,v)
	road.volume_db=lerpf(road.volume_db,gain-19.*(1.-smoothstep(.0,12.9,v)) if in_car and v>.24 else -80.,blend)
	var q=b.motor.brakes
	var lock_slide=.368*smoothstep(1.34,6.53,v) if b.handbrake else .0
	var rubber=maxf(maxf(q.rubber[0],q.rubber[1]),maxf(q.rubber[2],q.rubber[3]))
	var slide=maxf(maxf(b.motor.slide,lock_slide),rubber*1.094)
	var sliding:float=maxf(smoothstep(.032,.34,slide)*smoothstep(3.,11.,v),.52*traction*smoothstep(.58,5.6,v))
	slip.pitch_scale=.846+sliding*.139+.083*smoothstep(.64,19.,v)-.085*float(b.handbrake)+.017*sin(b.motor.odometry*1.28)
	slip.volume_db=lerpf(slip.volume_db,-45.+sliding*18.+shell-6.*float(s.k.wetter.regen) if in_car and sliding>.034 else -80.,blend)
	scrub.pitch_scale=.748+.41*b.motor.scuff
	scrub.volume_db=lerpf(scrub.volume_db,-32.+b.motor.scuff*19.+shell if in_car and b.motor.scuff>.064 else -80.,1.-exp(-dt*23.))
	var motor_level:float=-31.+8.*power-2.*float(b.slowing)+shell+pedal*3.1 if in_car else -80.
	if s.duty==5 and s.van.visible and not b.driving and playing and s.phase in ["enter","back"]:
		motor_level=-22.-b.pos.distance_to(Vector2(17.743,s.van_z))*.74
		engine.pitch_scale=1.18
	engine.volume_db=lerpf(engine.volume_db,motor_level,blend)
	tyres.volume_db=lerpf(tyres.volume_db,-37.+minf(12.,absf(b.speed)*1.22)+b.motor.slide*7.3+float(s.k.wetter.regen)*3.1 if in_car and absf(b.speed)>.32 else -80.,blend)
	var inside=in_car and b.cockpit or s.in_booth()
	var shelter=playing and s.k.wetter.regen and s.k.wetter.cover(b.where())>2.05
	roof.volume_db=lerpf(roof.volume_db,-15. if in_car and b.cockpit and s.k.wetter.regen else -80.,blend*.77)
	var rain_gain=-31. if not playing else -28. if inside else -22. if shelter else -12.
	rain.volume_db=lerpf(rain.volume_db,rain_gain if s.k.wetter.regen else -80.,blend*.62)
	background.volume_db=lerpf(background.volume_db,-27. if menu else -33. if not playing else -24. if in_car or s.in_booth() else -18.,blend)
	mix_loops()
	if playing and not in_car and (b.land_count>last_land or (b.step_count>last_step and b.grounded)):
		foot_contact(s,b,b.land_count>last_land)
	last_step=b.step_count
	last_land=b.land_count
	gate_big=(b.where().distance_to(s.TRUCK_GATE)<5.22 or b.driving)
