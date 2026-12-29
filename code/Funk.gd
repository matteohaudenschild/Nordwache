extends Node
var clips: Dictionary={}
var players: Array[AudioStreamPlayer]=[]
var background:AudioStreamPlayer
var rain:AudioStreamPlayer
var engine:AudioStreamPlayer
var tyres:AudioStreamPlayer
var index:=0
var last_step:=0
var last_land:=0
var engine_pitch:=.75
var volume:=.64
var gate_big:=false
const LEVELS={"knall":-8,"wechsel":-15,"treffer":-12,"hieb":-15,"metall":-20,"stein":-16,"tuer":-10,"klick":-15,"ok":-21,"nein":-19,"tor":-14,"radio":-17,"stopp":-13,"hupe":-22}

func source(clip:AudioStream=null,level:=-22.) -> AudioStreamPlayer:
	var player:=AudioStreamPlayer.new()
	player.volume_db=level
	add_child(player)
	if clip!=null:
		player.stream=clip
		player.play()
	return player

func build():
	for key in ["knall","wechsel","treffer","hieb","metall","stein","regen","stadt","motor","rollen","tor","hupe","klick","stopp","ok","nein","tuer","radio","tritt0","tritt1","tritt2","tritt3"]:
		clips[key]=load("res://audio/"+key+".wav")
	for i in 12: players.append(source())
	background=source(clips["stadt"],-24.)
	rain=source(clips["regen"],-80.)
	engine=source(clips["motor"],-80.)
	tyres=source(clips["rollen"],-80.)

func set_volume(v:float):
	volume=clampf(v,0.,1.)
	AudioServer.set_bus_volume_db(0,linear_to_db(maxf(volume,.00001)))
	AudioServer.set_bus_mute(0,volume<.001)

func play(key:String):
	if not clips.has(key):return
	var player=players[index]
	player.stream=clips[key]
	player.volume_db=LEVELS.get(key,-22.)
	player.pitch_scale=randf_range(.934,1.049) if key.begins_with("tritt") or key=="tuer" else 1.0
	if key=="tor":player.pitch_scale=.88 if gate_big else 1.35
	player.play()
	index=(index+1)%players.size()

func update(s,b,dt:float,playing:bool,menu:bool):
	var in_car:bool=b.driving and playing
	var rpm:float=absf(b.speed)*.204
	engine_pitch=lerpf(engine_pitch,.661+rpm+(.25 if absf(b.throttle)>.1 and not b.slowing else 0.),1.-exp(-dt*5.4))
	engine.pitch_scale=engine_pitch
	tyres.pitch_scale=.65+rpm*.49
	var motor_level:float=-18.+minf(4.,absf(b.speed)) if in_car else -80.
	if s.duty==5 and s.van.visible and not b.driving and playing and s.phase in ["enter","back"]:
		motor_level=-22.-b.pos.distance_to(Vector2(17.743,s.van_z))*.74
		engine.pitch_scale=1.18
	var blend:=1.-exp(-dt*8.)
	engine.volume_db=lerpf(engine.volume_db,motor_level,blend)
	tyres.volume_db=lerpf(tyres.volume_db,-36.+minf(12.,absf(b.speed)*1.45) if in_car and absf(b.speed)>.32 else -80.,blend)
	var shelter=in_car and b.cockpit or s.in_booth()
	var rain_gain=-28. if not playing else -22. if shelter else -11.
	rain.volume_db=lerpf(rain.volume_db,rain_gain if s.k.wetter.regen else -80.,blend*.62)
	background.volume_db=lerpf(background.volume_db,-27. if menu else -33. if not playing else -24. if in_car or s.in_booth() else -18.,blend)
	if playing and b.step_count!=last_step and not in_car:
		play("tritt"+str(b.step_count%4))
	last_step=b.step_count
	if playing and b.land_count>last_land and not in_car:
		play("tritt0")
		play("tritt2")
	last_land=b.land_count
	gate_big=(b.where().distance_to(s.TRUCK_GATE)<5.22 or b.driving)
