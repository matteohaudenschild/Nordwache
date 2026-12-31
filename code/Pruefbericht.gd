extends RefCounted
# Optionaler Eintrag in das reguläre Wachbuch. Der aktuelle Standort und
# der Zustand des übernommenen Wagens sind auch im freien Spiel verfügbar.
var minutes:=0
var report:=""
var message:=""
var announced:=""

func reset():
	minutes=0
	report=""
	message=""
	announced=""

func restore(data):
	reset()
	var value=data.get("werkstatt",0)
	if value is int and value>=0 and value<1440:minutes=value
	var record=data.get("fahrzeugbericht","")
	if record is String and record.length()<=165:report=record

func defects(c)->int:
	var count=0
	for i in 4:count+=int(c.finish.condition[i]<.999)
	return count

func needs(c)->bool:
	return c.tyres.active or not c.finish.dents.is_empty()

func duration(c)->int:
	return (10+5*c.tyres.broken() if c.tyres.active else 0)+(30 if not c.finish.dents.is_empty() else 0)+5*defects(c)

func state(c)->String:
	var lines=[]
	if c.tyres.active:
		var positions=[]
		for i in 4:
			if c.tyres.damage[i]>.0:positions.append(["VL","HL","VR","HR"][i])
		lines.append("Reifen "+" / ".join(positions))
	if defects(c)>0:lines.append("Licht")
	if not c.finish.dents.is_empty():lines.append("Karosserie")
	if lines.is_empty():return "ohne Befund"
	return ", ".join(lines)

func entry(c)->String:
	return c.finish.registration+" geprüft · "+state(c)

func block(b)->String:
	if b.boarding.active or b.traffic.handover.waiting():return "Bitte den Fahrerwechsel abwarten."
	if b.driving:
		if absf(b.speed)>.047 or absf(b.motor.lateral)>.047 or absf(b.motor.angular)>.061:return "Zum Prüfen oder Reparieren anhalten."
	else:
		if b.pos.distance_to(b.car_pos)>3.96:return "Geh zum angezeigten Wagen, um ihn zu prüfen."
		if not b.traffic.active.stopped():return "Warte, bis der Wagen steht."
	return ""

func write(s,save:=true)->bool:
	var c=s.traffic.active
	if not s.active or block(s.b)!="" or report==entry(c):return false
	report=entry(c)
	s.record(report,"fehler" if needs(c) else "ok")
	message="Prüfbericht ins Wachbuch eingetragen."
	if save:s.checkpoint.emit()
	return true

func repair(s)->bool:
	var c=s.traffic.active
	var b=s.b
	if not s.active or block(b)!="" or not needs(c):return false
	if entry(c)!=report:write(s,false)
	var duration_min=duration(c)
	var m=b.motor
	c.tyres.clear()
	c.finish.dents.clear()
	c.finish.marks.clear()
	c.finish.apply_damage()
	# Nur die beschädigten Bauteile zurücksetzen. Lenkwinkel, Blinker,
	# Fenster, Zündung, Tür- und Spiegelstellung bleiben erhalten.
	m.tyres=c.tyres
	m.clear_water()
	m.lateral=.0
	m.angular=.0
	m.pitch_speed=.0
	m.heave_speed=.0
	m.roll_speed=.0
	m.harness.reset()
	m.nudge=Vector2.ZERO
	m.longitudinal_g=.0
	m.lateral_g=.0
	m.brakes.reset()
	m.drive_unit.stop()
	m.pedal=.0
	m.foot_brake=.0
	m.brake_latch=.0
	m.settle_at(b,true)
	if c.park:c.park.capture(b)
	b.speed=.0
	b.graphics_track=false
	b.update_visuals()
	b.update_view(.0)
	minutes=(minutes+duration_min)%1440
	report=""
	announced=""
	message="Reparatur abgeschlossen · %d Spielminuten"%duration_min
	s.record(c.finish.registration+" · Reparatur abgeschlossen (%d min)"%duration_min)
	s.checkpoint.emit()
	return true

func warning(s):
	var b=s.b
	if not b.driving:return
	var p=b.motor.tyres
	if not p.alarm:
		announced=""
		return
	var c=s.traffic.active
	var tag=c.finish.registration+str(p.broken())
	if tag==announced:return
	announced=tag
	var what=p.POSITION[p.worst()].to_lower() if p.broken()==1 else "an mehreren Rädern"
	var key="Wachbuch → Fahrzeug" if b.pad.preferred else "F3 für Fahrzeugkontrolle"
	s.hint("Druckverlust "+what+". Anhalten und prüfen. "+key+".")
