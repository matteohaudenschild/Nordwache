extends SceneTree
# Die Messung arbeitet direkt mit den Werten für beide Motoren. Es gehen
# im Test weder Töne noch Vibrationen an angeschlossene Geräte.
const FEEL=preload("res://code/Resonanz.gd")
class Meter extends "res://code/Funk.gd":
	var valves=0
	var volume_peak=-100.
	var timing=.0
	var stamps=[]
	func custom(key:String,gain:float,_pitch:float):
		if key.begins_with("ventil"):
			valves+=1
			volume_peak=maxf(volume_peak,gain)
			stamps.append(timing)
var g
var b
var sound=Meter.new()
var checks=0
var failures=0
var count=0
var low=9.
var high=.0
var received=0
var silent_peak=.0

func _initialize():call_deferred("go")
func check(ok:bool,msg:String):
	checks+=1
	if not ok:
		failures+=1
		if failures<=9:print("FEHLER ",msg)

func go():
	g=load("res://code/Spiel.gd").new()
	g.test_only=true
	root.add_child(g)
	root.add_child(sound)
	seed(159)
	g.start(true)
	b=g.b
	b.test_commands=true
	b.walkers.clear()
	b.guest_pos=Vector2(490.,490.)
	b.street_cars.clear()
	sound.quiet=false
	for key in ["dienst","0","1","2","3","4"]:
		b.select_car(key)
		for rate in [30,45,60,90,120,144]:
			for mode in ["normal","voll","nass","heben","hand"]:
				run(rate,key,mode)
			pattern(rate)
	var fb=b.pad.feedback
	fb.hit=.93
	fb.joint=.42
	b.pad.preferred=true
	b.pad.device=14
	g.screen("pause")
	check(fb.hit==.0 and fb.joint==.0 and fb.current<0,"Pause")
	g.screen("spiel")
	fb.hit=.84
	g.input_device(14,false)
	check(fb.hit==.0 and fb.current<0 and b.pad.device<0 and not b.pad.preferred,"Gerätewechsel")
	print("%d Impulspaare · ABS-Spitze %.3f…%.3f · sanft %.4f · %d Ventilimpulse"%[count,low,high,silent_peak,received])
	print("Vibration ",checks-failures," bestanden · ",failures," Fehler")
	sound.queue_free()
	g.queue_free()
	await process_frame
	await process_frame
	quit(1 if failures>0 else 0)

func run(rate:int,key:String,mode:String):
	var label="%s %d Hz %s "%[key,rate,mode]
	var dt=1./rate
	var soft=FEEL.new()
	var full=FEEL.new()
	var off=FEEL.new()
	b.car_pos=Vector2(-19.,21.)
	b.car_angle=-PI*.5
	b.k.wetter.regen=mode=="nass"
	b.enter()
	b.handbrake=mode=="hand"
	b.speed=50./3.6
	b.commands=Vector2(.0,(-.38 if mode=="normal" else .0 if b.handbrake else -1.))
	b.cockpit=mode!="heben"
	sound.stamps.clear()
	sound.valve=0
	sound.pump_timer=.0
	sound.volume_peak=-100.
	sound.valves=0
	var peak=Vector2.ZERO
	var fade=Vector2.ZERO
	var ok=true
	var quiet=true
	for i in ceili(rate*.975):
		if mode=="heben" and i*dt>=.546:b.commands=Vector2.ZERO
		b.step(dt)
		var a=full.mix(b,dt,2)
		var c=soft.mix(b,dt,1)
		sound.timing=i*dt
		sound.hydraulics(b,dt)
		if a.x<.0 or a.y<.0 or a.x>1. or a.y>1. or a.distance_to(c/.526)>.0001:ok=false
		if off.mix(b,dt,0)!=Vector2.ZERO:quiet=false
		count+=1
		peak=peak.max(a)
		if i*dt>.711:fade=fade.max(a)
	check(ok and quiet,label+"Stärke und Abschalten")
	if mode in ["voll","nass","heben"]:
		low=minf(low,peak.x)
		high=maxf(high,peak.x)
		received+=sound.valves
		check(peak.x>.2 and peak.x>peak.y,label+"leichter Motor "+str(peak))
		check(sound.valves>=3 and sound.valves<=26,label+"Ventile "+str(sound.valves))
		var gap=1.
		for i in range(1,sound.stamps.size()):gap=minf(gap,sound.stamps[i]-sound.stamps[i-1])
		check(gap>=.0239 and sound.volume_peak< -17.,label+"keine doppelten Klicks")
		if mode=="heben":check(fade.x<.098 and sound.volume_peak< -25.,label+"Abklingen und Außenansicht")
	else:
		check(sound.valves==0,label+"kein ABS-Geräusch")
		if mode=="hand":check(peak.y>=.229,label+"rutschendes Rad")
		else:
			silent_peak=maxf(silent_peak,peak.x)
			check(peak.x<.095,label+"sanftes Bremsen "+str(peak))

func pattern(rate:int):
	var fb=FEEL.new()
	var dt=1./rate
	b.enter()
	check(fb.mix(b,dt,2)==Vector2.ZERO,"Stand")
	b.motor.knock+=1
	b.motor.tick_strength=.57
	var edge=fb.mix(b,dt,2)
	check(edge.y>.249 and edge.y<.37,"Kante")
	b.collided=true
	b.motor.impact_speed=10.72
	var thump=fb.mix(b,dt,2)
	check(thump.y>.91 and thump.y>thump.x*1.63,"starker Stoß")
	b.collided=false
	var end=thump
	for i in ceili(.459*rate):end=fb.mix(b,dt,2)
	check(end.length()<.006,"Ausklang")
	b.motor.knock+=1
	b.driving=false
	check(fb.mix(b,dt,2)==Vector2.ZERO and fb.knock<0,"zu Fuß")
