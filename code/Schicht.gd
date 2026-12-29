extends Node
# Fiktive Schicht. Die Phasen bleiben getrennt von Darstellung und Eingabegeräten.
signal notice(text:String,kind:String)
signal panel(key:String)
signal tone(key:String)
signal checkpoint
const Figur=preload("res://code/Figur.gd")
const ADDRESS=Vector2(5.5,11.816)
const TRUCK_GATE=Vector2(17.743,11.795)
const DOOR=Vector2(7.23,9.43)
const SCREEN=Vector2(9.18,10.48)
const GUEST=Vector2(5.18,13.62)
const PATROL=[Vector2(-21.46,3.53),Vector2(1.385,-20.47),Vector2(22.7,-8.6),Vector2(-20.32,13.13)]
const STATION=["Westgarten","Nordhof","Ostflügel","Außenzaun"]
const EVENTS=[Vector2(-6.64,5.05),Vector2(10.73,2.025),Vector2(19.423,-11.64)]
const GLASS=[Vector2(-20.23,1.98),Vector2(3.13,-19.94),Vector2(21.156,-9.843)]
const VIEWPOINTS=[Vector3(-3.13,3.82,1.94),Vector3(8.84,3.32,3.5),Vector3(18.41,4.62,-15.082)]
const FEEDS=["Sitzbank","Empfang","Innenhof"]
const DRIVE=[Vector2(33.25,-8.5),Vector2(2.42,-33.5),Vector2(-33.35,-7.46),Vector2(8.43,16.31)]
const ROAD_NAMES=["Oststraße","Nordallee","Weststraße","Stellplatz"]
const TASKS=["Dienstbeginn","Besucherkontrolle","Videoaufsicht","Fundmeldung","Kontrollgang","Warenannahme","Streifenfahrt","Schichtübergabe","Dienstende"]
const ARRIVAL=[Vector2(5.38,11.6),Vector2(5.455,5.43),Vector2(7.03,1.82),Vector2(7.02,-2.36)]
const DEPART=[Vector2(3.82,14.18),Vector2(-4.33,14.111),Vector2(-17.274,14.149)]
const HIDE=Vector2(-501,501)

var k
var b
var day:=0
var free_mode:=false
var duty:=0
var phase:="start"
var score:=100
var book: Array=[]
var issues:=0
var time:=0.
var ticket:=0
var visits: Array=[]
var guest_index:=0
var walk_i:=0
var guest_at:=HIDE
var visitors=[]
var colleague
var scans=[false,false,false,false]
var hazard_id:=0
var package:MeshInstance3D
var dealt_with:=false
var warning:MeshInstance3D
var defect:=0
var cleared:=false
var shards:MeshInstance3D
var barrier:MeshInstance3D
var others: Array=[]
var population:Array=[]
var traffic=preload("res://code/Verkehr.gd").new()
var paths:Array=[]
var detour:=false
var refugees:=false
var pin:=HIDE
var pin_name:=""
func ort() -> String:
	var p:Vector2=b.where()
	if p.y< -119. and absf(p.x)<122.:return "Stadtpark"
	if p.y>103. and p.y<169.:
		if p.y>118. and p.y<154.:return "Kanalbrücke"
		return "Uferpromenade"
	if p.y>168.:return "Südufer"
	if p.x< -121.:return "Westend"
	if p.x>121.:return "Ostviertel"
	if p.y>28. and p.x>37.:return "Skulpturenplatz"
	if p.y>29. and absf(p.x)<34.:return "Stadtgalerie"
	if p.y< -36.:return "Parkallee"
	return "Botschaftsviertel"
func navigate(p:Vector2,label:String="Wegpunkt"):
	pin=p
	pin_name=label
func reachable_pin(p:Vector2)->Vector2:
	if b.CITY.has_point(p) and b.space(p,.348):return p
	for k in range(1,28):
		for j in 24:
			var option=p+Vector2.RIGHT.rotated(j*TAU/24.)*k
			if b.space(option,.345):return option
	return HIDE
func routes():
	paths=[
		[Vector2(42.35,14.4),Vector2(42.35,-26.4)],
		[Vector2(-42.12,-26.32),Vector2(-42.12,14.26)],
		[Vector2(-25.5,30.23),Vector2(24.81,30.23)],
		[Vector2(-19.07,13.97),Vector2(-6.0,13.97)],
		[Vector2(25.35,-42.14),Vector2(-25.,-42.14)],
		[Vector2(-4.42,14.13),Vector2(2.42,14.13)],
		[Vector2(-105,-157.),Vector2(-9,-157.)],
		[Vector2(104,-157.),Vector2(68,-157.)],
		[Vector2(103,-180.),Vector2(-103,-180.)],
		[Vector2(-103,-134.),Vector2(103,-134.)],
		[Vector2(19.,-157.),Vector2(55,-157.)]
	]
	for z in [112.15,159.42]:
		for i in 9:
			var x=-218.+i*48.82
			paths.append([Vector2(x,z),Vector2(x+46.,z)])
	for x in b.BRIDGES:paths.append([Vector2(x+6.896,109.),Vector2(x+6.896,164.)])
	for i in 5:
		for j in 6:
			if j==4 or j==0 and i in [1,2,3] or j==2 and i==2:continue
			var x0:float=b.XS[i]+(10.43 if i==3 and j==3 else 9.45)
			var x1:float=b.XS[i+1]-9.52
			var z0:float=b.ZS[j]+9.681
			var z1:float=b.ZS[j+1]-9.436
			var d=j%2==0
			paths.append([Vector2(x0,z0 if d else z1),Vector2(x1,z0 if d else z1)])
			paths.append([Vector2(x1 if d else x0,z0),Vector2(x1 if d else x0,z1)])
func restore_people():
	refugees=false
	traffic.reset()
	pin=HIDE
	for p in population:p.restore()
	for v in visitors:v.set_flat(HIDE)
	for i in others.size():
		var p=others[i]
		var line=paths[i]
		p.path_t=fposmod(i*.247+.352,.981)
		p.backtrack=i%3==0
		p.set_flat(line[0].lerp(line[1],p.path_t))
		p.visible=p.flat().distance_to(b.where())<58.
		p.lod(b.where())
	colleague.lod(b.where())

func alarm(p,damage:int,at:Vector3):
	p.harm(damage,at,b)
	if not free_mode:
		free_mode=true
		b.free_mode=true
		duty=8
		phase="frei"
		guest_at=HIDE
		clear_scan()
		refugees=true
		record("Schicht abgebrochen · Person verletzt","fehler")
		notice.emit("Schicht abgebrochen. Du spielst frei weiter. Im Hauptmenü kannst du den letzten Dienststand laden.","fehler")
		tone.emit("nein")
	sync_models()

const WAITING=[Vector2(5.18,13.62),Vector2(3.43,14.23),Vector2(1.69,14.21)]
var van:MeshInstance3D
var van_z:=50.
var drop_timer:=0.
var drive_i:=0
var speed_warn:=0.
var speed_timer:=0.
var instant_feedback:=""
var offer_hint:=false
var hold:=0.
var scanning:=false
var scan_i:=-1
var auto_hold:=false
var small:=0.
var big:=0.
var small_open:=false
var big_open:=false
var signals: Array=[]
var camera_i:=0
var snapshot_timer:=0.
var van_blocked:=false
var lamp_timer:=0.
var active:=false
var movement_time:=0.
var watch_desk:=false
var cargo_no:=""
var cargo_time:=""
var cargo_error:=false
var cargo_verified:=false
var signaled:=false
var stopped_msg:=0.
var clearance_warning:=0.

func setup(world,player):
	k=world
	b=player
	colleague=Figur.new()
	add_child(colleague)
	colleague.build(k,0,b.PHILIPP,-.9)
	for id in range(1,4):
		var fig:=Figur.new()
		add_child(fig)
		fig.build(k,id,HIDE)
		fig.visible=false
		visitors.append(fig)
	add_child(traffic)
	traffic.setup(k,b)
	routes()
	population=[colleague]+visitors
	for i in paths.size():
		var p=Figur.new()
		add_child(p)
		p.build(k,4+i%2 if i<6 else 1+(i*7)%5,paths[i][0])
		others.append(p)
		population.append(p)
	restore_people()
	package=k.put("koffer",b.xyz(HIDE))
	package.visible=false
	warning=k.put("warnung",b.xyz(HIDE))
	warning.visible=false
	shards=k.put("schaden",b.xyz(HIDE))
	barrier=k.put("warnung",b.xyz(HIDE))
	van=k.put("dienst",b.xyz(HIDE))
	van.visible=false
	for x in [3.954,7.046,14.27,21.22]:
		var states: Array=[]
		for key in ["geschlossen","geoeffnet","sensor"]:
			states.append(k.put(key,Vector3(x,1.396,12.37)))
		signals.append(states)
	sync_models()

func gen_visits():
	var female=[["Mara Winter","Besprechung"],["Elif Berger","Kulturreferat"],["Hanna Sommer","Dolmetschen"],["Nora Wolf","Empfang"]]
	var male=[["Anton Brandt","Pressegespräch"],["Herr Nouri","Sprachdienst"],["David Klein","Besprechung"]]
	female.shuffle()
	male.shuffle()
	var types=[1,2,3]
	types.shuffle()
	var result=[]
	var bad:int=randi_range(0,2)
	for i in 3:
		var variant:int=types[i]
		var data=male[0] if variant==2 else female.pop_back()
		var pass_no:="B-%04d"%randi_range(1100,9700)
		var other:=pass_no
		var expired:bool=(i==bad and (randi()%2==0))
		if i==bad and not expired:other="B-%04d"%(int(pass_no.right(4))+11)
		var t:int=(7 if day==0 else 18)*60+10+15*i
		result.append({"typ":variant,"name":data[0],"job":data[1],"code":pass_no,"reg":other,"valid":not expired,"start":"%02d:%02d"%[int(t/60),t%60],"pass":"G-%02d"%(i+14)})
	visits=result
	cargo_no="KT %04d"%randi_range(2049,9439)
	cargo_time="10:30" if day==0 else "21:30"
	cargo_error=bool(randi()%2)
	cargo_verified=false

func begin(idx:int,free:=false):
	day=idx
	free_mode=free
	b.free_mode=free
	active=true
	duty=0
	phase="start"
	time=0.
	movement_time=0.
	snapshot_timer=0.
	score=100
	issues=0
	book=[]
	visits=[]
	guest_index=0
	guest_at=HIDE
	hazard_id=randi_range(0,2)
	dealt_with=false
	cleared=false
	defect=randi_range(0,2)
	scans=[false,false,false,false]
	for v in visitors:
		v.visible=false
		v.set_flat(HIDE)
	small=0.
	small_open=false
	big=0.
	big_open=false
	walk_i=0
	drive_i=0
	drop_timer=0.
	van_z=50.
	van_blocked=false
	speed_timer=0.
	speed_warn=0.
	signaled=false
	camera_i=0
	clear_scan()
	k.set_time(float(day))
	b.reset()
	restore_people()
	gen_visits()
	if free:
		duty=8
		phase="frei"
		record("Freier Dienst begonnen")
	else:
		record("Schlüssel und Funkgerät übernommen")
	sync_models()

func clock_text() -> String:
	# Die Anzeige folgt den abgeschlossenen Dienstabschnitten.
	var base:int=(7 if day==0 else 18)*60
	var stages=[0,10+15*guest_index,70,94,129,210,239+16*drive_i,310,320]
	if free_mode: return "%02d:%02d"%[int((base+int(time/6))/60)%24,(base+int(time/6))%60]
	var minutes:int=base+stages[duty]+mini(9,int(movement_time/13))
	return "%02d:%02d"%[int(minutes/60)%24,minutes%60]

func record(text:String,status:="ok"):
	book.append([clock_text(),text,status])
	if book.size()>80:book.pop_front()

func radio(text:String):
	notice.emit(text,"funk")
	tone.emit("radio")

func hint(text:String):
	notice.emit(text,"info")

func success(text:String):
	record(text)
	notice.emit(text,"ok")
	tone.emit("ok")

func mistake(text:String,cost:int):
	score=maxi(0,score-cost)
	issues+=1
	record(text,"fehler")
	tone.emit("nein")
	notice.emit(text+"  ·  −"+str(cost),"fehler")

func change(next:int,sub:String):
	duty=next
	phase=sub
	movement_time=0
	instant_feedback=""
	offer_hint=false
	snapshot_timer=11.4
	sync_models()

func visit() -> Dictionary:
	return visits[mini(guest_index,visits.size()-1)] if visits.size()>0 else {}

func valid_visit() -> bool:
	var v=visit()
	return v["code"]==v["reg"] and v["valid"]

func demand() -> String:
	if free_mode:return ort()
	if duty==1:return "Besuch %d / %d"%[mini(guest_index+1,3),visits.size()]
	if duty==4:
		if phase in ["glass","safety"]:return "Gefahrenstelle"
		return "Kontrollgang  ·  %d / 4"%scans.count(true)
	if duty==6:return ROAD_NAMES[drive_i]
	return TASKS[duty]

func outside() -> bool:
	var p:Vector2=b.where()
	return p.y>11.86 or p.y < -25. or absf(p.x)>25.

func vehicle_in_yard() -> bool:
	return b.car_pos.y<11.85 and b.car_pos.y>-4. and b.car_pos.x>14.1 and b.car_pos.x<21.1

func show_gate_first() -> bool:
	if free_mode or b.driving:return false
	if duty==1 and phase=="check":return not outside()
	if duty==2 or duty==3 or duty==7:
		return outside()
	if duty==4:
		if phase in ["glass","safety"]:return outside()
		if outside(): return scans[3] and count_inside()<3
		return count_inside()==3 and not scans[3]
	if duty==6:
		return outside()==vehicle_in_yard() and b.pos.distance_to(b.car_pos)>3.4
	return false

func count_inside() -> int:
	return int(scans[0])+int(scans[1])+int(scans[2])

func closest_reader() -> int:
	var dist:=9999.
	var best:=-1
	for i in 4:
		if not free_mode and scans[i]:continue
		if not free_mode and outside()!=(i==3):continue
		var d:float=b.pos.distance_to(PATROL[i])
		if d<dist:
			best=i
			dist=d
	return best

func destination() -> Vector2:
	if free_mode:return pin
	if show_gate_first():return ADDRESS
	if b.driving and duty!=6:
		if duty==5:return TRUCK_GATE
		return HIDE
	match duty:
		1:
			if phase=="check" or phase=="reject":return GUEST
			return ADDRESS
		2,7:
			if not in_booth():return DOOR
			return SCREEN
		3:return EVENTS[hazard_id]
		4:
			if phase in ["glass","safety"]:return GLASS[defect]
			var idx=closest_reader()
			return PATROL[idx] if idx>=0 else ADDRESS
		5:
			if phase=="clear" and not van_blocked:return b.car_pos
			return Vector2(14.27,12.24)
		6:
			if phase=="finish":return HIDE
			if not b.driving:return b.car_pos
			if vehicle_in_yard():return TRUCK_GATE+Vector2(0,2.2)
			return DRIVE[drive_i]
	return HIDE

func objective() -> String:
	if free_mode:
		if pin!=HIDE:return "Ziel · "+pin_name+"   /   "+str(roundi(b.where().distance_to(pin)))+" m"
		if b.driving:return "Stadtfahrt · Mit M ein Ziel wählen."
		if b.armed:return "1 Pistole   ·   2 Schlagstock   ·   3 Funk"
		return "Freies Spiel · Setze mit M ein Ziel."
	if show_gate_first():
		return ("Öffne das Personentor mit E und geh hindurch." if not small_open else "Geh durch das Personentor zum Ziel.")
	if b.driving and duty!=6:
		if duty==5 and phase=="clear":return "Parke außerhalb der markierten Zufahrt und steige aus."
		return "Halte an und steige mit E aus, um den Auftrag fortzusetzen."
	match duty:
		0:return "Melde dich mit R über Funk zum Dienst."
		1:
			match phase:
				"check":return "Sprich die Person am Eingang mit E an und prüfe ihren Ausweis."
				"approved":return "Öffne das Personentor mit E für den freigegebenen Besuch."
				"enter":return "Lass den Durchgang frei und warte, bis die Person im Hof ist."
				"close":return "Schließe das Personentor mit E."
				"reject":return "Die Person verlässt den Eingang. Warte kurz."
		2:return "Prüfe am Wachpult die drei Kameras auf ein herrenloses Gepäckstück." if in_booth() else "Geh durch die Seitentür des Wachraums zum Kamerapult."
		3:return "Halte Abstand zum Gepäck und melde die Beobachtung mit R."
		4:
			if phase=="glass":return "Scherben bei „%s“. Stelle mit E ein Warnschild auf."%STATION[defect]
			if phase=="safety":return "Melde die abgesicherte Stelle mit R dem Hausdienst."
			return "Halte E am Lesegerät bei „%s“ gedrückt."%STATION[maxi(0,closest_reader())]
		5:
			match phase:
				"clear":return "Geh aus der Fahrspur, damit die Lieferung ankommen kann." if van_blocked else "Die Einfahrt ist blockiert. Parke den Dienstwagen um."
				"check":return "Prüfe den Lieferschein an der Sprechanlage der Zufahrt."
				"approved":return "Öffne die Fahrzeugzufahrt mit E."
				"enter","back":return "Halte die Fahrspur für den Lieferwagen frei."
				"unload":return "Die Waren werden übernommen. Warte an der Einfahrt."
				"close":return "Der Lieferwagen ist draußen. Schließe die Zufahrt."
		6:
			if phase=="finish":return "Halte an und steige mit E aus."
			if not b.driving:return "Steige mit E in den Dienstwagen."
			if vehicle_in_yard():return "Öffne mit G die Zufahrt und fahr zurück auf die Straße."
			if drive_i==1:return "Halte im markierten Bereich und melde dich mit R."
			if drive_i==3:return "Parke vor der Torwache und steige mit E aus."
			return "Fahre zum markierten Streckenpunkt. Richttempo 20 km/h."
		7:return "Geh in die Torwache und übergib am Pult das Wachbuch."
		8:return "Schicht beendet"
	return "Sieh im Wachbuch nach."

func in_booth() -> bool:
	return b.pos.x>7.38 and b.pos.x<13.36 and b.pos.y>7.48 and b.pos.y<11.49

func valid_access(p:Vector2) -> bool:
	if in_booth():return false
	var world_side:float=b.pos.y-11.82
	if absf(p.x)<25. and (p.y-11.82)*world_side<-.061 and absf(p.y-11.82)>.52 and small<.79 and big<.79:return false
	return true

func prompt() -> Array:
	if b.driving:
		if duty==6 and drive_i==1 and b.car_pos.distance_to(DRIVE[1])<6.2 and absf(b.speed)<.44:return ["radio","R","Standort melden"]
		if b.car_pos.distance_to(TRUCK_GATE)<10.3 and not (duty==6 and drive_i==3):return ["big","G","Zufahrt "+("schließen" if big_open else "öffnen")]
		if absf(b.speed)<.5:return ["car","E","Aussteigen"]
		return []
	if duty==1 and phase=="check" and b.pos.distance_to(GUEST)<2.57 and outside():
		return ["visitor","E","Ausweis prüfen"]
	if in_booth():
		if not colleague.dead and b.pos.distance_to(b.PHILIPP)<1.07 and b.pos.x>11.26:
			return ["talk","E","Mit Philipp sprechen"]
		if b.pos.distance_to(SCREEN)<2.82:
			return ["desk","E","Wachbuch übergeben" if duty==7 else "Kameras ansehen"]
		return [] if colleague.dead else ["talk","E","Mit Philipp sprechen"]
	if duty==3:
		var dist:float=b.pos.distance_to(EVENTS[hazard_id])
		if dist<=8.4 and not outside():
			return ["radio","R","Fund melden" if dist>=2.75 else "Mehr Abstand halten"]
	if duty==4 and phase in ["glass","safety"]:
		if phase=="safety":return ["radio","R","Hausdienst anfordern"]
		if b.pos.distance_to(GLASS[defect])<3.51:return ["safe","E","Warnschild aufstellen"]
	elif duty==4 or free_mode:
		var i:=closest_reader()
		if i>=0 and b.pos.distance_to(PATROL[i])<2.024:
			return ["scan","E","Lesegerät scannen  ·  halten"]
	if b.pos.distance_to(ADDRESS)<2.94 and b.pos.x<7.59:
		return ["small","E","Personentor "+("schließen" if small_open else "öffnen")]
	var gate_dist:=minf(b.pos.distance_to(Vector2(14.27,12)),b.pos.distance_to(Vector2(21.22,12)))
	if gate_dist<2.61 or b.pos.distance_to(TRUCK_GATE)<2.51:
		if duty==5 and phase=="check":return ["cargo","E","Lieferung prüfen"]
		return ["big","E","Zufahrt "+("schließen" if big_open else "öffnen")]
	if b.touches_car(b.pos,1.42) and valid_access(b.car_pos):
		return ["car","E","In den Dienstwagen steigen"]
	if duty==0:return ["radio","R","Dienstbeginn melden"]
	return []

func interact():
	var current=prompt()
	if b.driving:
		var why:String=b.leave()
		if why!="":
			hint(why)
		else:
			tone.emit("tuer")
			if duty==6 and (phase=="finish" or (drive_i==3 and b.car_pos.distance_to(DRIVE[3])<=4.26)):
				change(7,"report")
				success("Streifenfahrt beendet und Fahrzeug abgestellt")
			checkpoint.emit()
		return
	if current.is_empty():
		hint("Geh näher an das Ziel heran. Die Karte öffnest du mit M.")
		return
	var action=current[0]
	match action:
		"radio":send_radio()
		"visitor","cargo":
			instant_feedback=""
			offer_hint=false
			panel.emit(action)
		"small":toggle_small()
		"big":toggle_big()
		"desk":
			if duty==7:
				if small_open or big_open:
					if gate_occupied(false) or gate_occupied(true):
						hint("Halte beide Durchgänge für die Übergabe frei.")
						return
					small_open=false
					big_open=false
					tone.emit("tor")
					hint("Beide Tore schließen. Warte kurz auf die Rückmeldung.")
				elif small>.03 or big>.03:hint("Die Tore schließen noch.")
				else:panel.emit("report")
			else:
				camera_i=0
				panel.emit("cctv")
		"car":
			b.enter()
			tone.emit("tuer")
			hint("WASD fahren    ·    Leertaste bremsen    ·    C Kamera")
			checkpoint.emit()
		"safe":
			phase="safety"
			success("Warnschild bei "+STATION[defect]+" aufgestellt")
			sync_models()
			checkpoint.emit()
		"scan":
			scanning=true
			scan_i=closest_reader()
			hold=0.
			tone.emit("klick")
		"talk":
			if free_mode: radio("Philipp hier. Die Torsteuerung, Kameras und der Dienstwagen sind einsatzbereit.")
			else: radio("Philipp hier. "+objective())

func send_radio():
	if b.driving and duty!=6:
		hint(objective())
		return
	match duty:
		0:
			record("Dienstbeginn an die Leitstelle gemeldet")
			arrive()
			radio("Nord 21, hier Leitstelle. Drei Besuche am Eingang. Bitte die Anmeldungen abgleichen.")
		3:
			var d:float=b.pos.distance_to(EVENTS[hazard_id])
			if outside() or d>8.4:hint("Geh bis zur Markierung in Sichtweite des Fundorts.")
			elif d<2.75:hint("Geh ein paar Schritte zurück. Lass das Gepäck stehen.")
			else:panel.emit("incident")
		4:
			if phase=="safety":
				cleared=true
				phase="patrol"
				record("Scherben bei "+STATION[defect]+" gemeldet")
				radio("Verstanden. Hausdienst ist informiert. Weiter mit dem Rundgang.")
				finish_patrol()
			else:radio(objective())
		6:
			if drive_i==1 and b.driving and b.car_pos.distance_to(DRIVE[1])<6.2:
				if absf(b.speed)>.44:hint("Erst anhalten, dann den Standort durchgeben.")
				else:
					record("Standort Nordallee über Funk bestätigt")
					drive_i=2
					radio("Nord 21, verstanden. Weiter zur Weststraße.")
					checkpoint.emit()
			else:radio(objective())
		_:radio("Nord 21, hier Leitstelle. "+objective())
	checkpoint.emit()

func arrive():
	walk_i=0
	guest_at=GUEST
	if not b.driving and b.pos.distance_to(GUEST)<.65:guest_at=GUEST+Vector2(.867,0)
	small_open=false
	change(1,"check")

func visitor_choice(allow:bool) -> bool:
	var v=visit()
	if allow!=valid_visit():
		var reason="Die Angaben stimmen überein." if not allow else ("Der Ausweis ist abgelaufen." if not v.valid else "Die Ausweisnummer weicht ab.")
		if instant_feedback=="":mistake("Ausweiskontrolle korrigiert",6)
		instant_feedback=reason+" Bitte erneut prüfen."
		return false
	if allow:
		record(v.name+" · Besucherausweis "+v.pass+" ausgegeben")
		phase="enter" if small_open else "approved"
		if small_open:hint("Freigabe erteilt. Halte den Durchgang frei.")
		else:hint("Freigabe erteilt. Öffne das Personentor.")
	else:
		var why="abgelaufen" if not v.valid else "abweichende Nummer"
		success(v.name+" · kein Zutritt, "+why)
		phase="reject"
		walk_i=0
	checkpoint.emit()
	return true

func next_guest():
	guest_index+=1
	guest_at=HIDE
	if guest_index>=visits.size():
		change(2,"desk")
		radio("Eingang abgearbeitet. Kontrolliere die drei Kamerabilder auf zurückgelassenes Gepäck.")
	else:
		arrive()
		hint("Nächster Besuch am Eingang.")
	checkpoint.emit()

func camera_choice() -> bool:
	if free_mode or duty!=2:return true
	if camera_i==hazard_id:
		change(3,"check")
		success("Gepäckstück entdeckt · "+FEEDS[hazard_id])
		checkpoint.emit()
		return true
	hint("Hier ist kein Gepäck zu sehen. Prüfe ein anderes Bild.")
	tone.emit("nein")
	return false

func incident_choice(i:int) -> bool:
	if i!=1:
		if instant_feedback=="":mistake("Unvollständige Fundmeldung",6)
		instant_feedback="Nenne Ort und Beobachtung. Lass das Gepäck unberührt."
		return false
	dealt_with=true
	record("Fund bei "+FEEDS[hazard_id]+" gemeldet. Leitstelle übernimmt.")
	change(4,"patrol")
	radio("Danke, Nord 21. Philipp übernimmt den Fundort. Starte jetzt deinen Kontrollgang.")
	checkpoint.emit()
	return true

func cargo_choice(i:int) -> bool:
	if i==1:
		if cargo_error:
			cargo_verified=true
			instant_feedback="Die Disposition bestätigt Auftrag "+cargo_no+". Das Dokument ist berichtigt."
			record("Liefernummer durch Disposition berichtigt")
		else:
			instant_feedback="Die Disposition bestätigt alle Angaben."
		tone.emit("radio")
		offer_hint=true
		return false
	if cargo_error and not cargo_verified:
		if instant_feedback=="":mistake("Liefernummer nicht abgeglichen",6)
		instant_feedback="Die Aufträge weichen ab. Kläre das mit der Disposition."
		return false
	phase="approved"
	record("Lieferung "+cargo_no+" bestätigt")
	hint("Auftrag stimmt. Öffne die Fahrzeugzufahrt.")
	checkpoint.emit()
	return true

func handover(i:int) -> bool:
	if i!=issues_answer():
		hint("Vergleiche deine Auswahl mit den Einträgen im Wachbuch.")
		tone.emit("nein")
		return false
	record("Tore gesichert · Wachbuch an die Folgeschicht übergeben")
	change(8,"complete")
	tone.emit("ok")
	checkpoint.emit()
	return true

func issues_answer() -> int:
	return hazard_id

func gate_occupied(large:bool) -> bool:
	var center:Vector2=TRUCK_GATE if large else ADDRESS
	var extent:=3.46 if large else 1.48
	var zone=Rect2(center-Vector2(extent,.415),Vector2(extent*2,.83))
	if not b.driving and b.in_box(b.pos,.34,zone):return true
	if guest_at!=HIDE and b.in_box(guest_at,.32,zone):return true
	if large and van.visible and absf(van_z-11.795)<2.661:return true
	for j in [-1,0,1]:
		if b.in_box(b.car_pos+b.forward(b.car_angle)*j*1.153,.98,zone):return true
	return false

func toggle_small():
	if duty==1:
		if (phase=="check" and outside() and not small_open) or phase=="reject":
			hint("Erst die Ausweiskontrolle abschließen.")
			return
		if phase=="enter":
			hint("Lass die Person zuerst eintreten.")
			return
	if small_open and gate_occupied(false):
		hint("Der Torbereich ist belegt. Geh einen Schritt zur Seite.")
		return
	small_open=not small_open
	if duty==1 and phase=="approved" and small_open:
		phase="enter"
		walk_i=0
	tone.emit("tor")
	checkpoint.emit()

func toggle_big():
	if b.where().distance_to(TRUCK_GATE)>10.36:
		hint("Die Fernbedienung funktioniert in der Nähe der Zufahrt.")
		return
	if duty==5 and phase=="check":
		hint("Zuerst den Lieferschein an der Sprechanlage prüfen.")
		return
	if duty==5 and phase in ["enter","unload","back"]:
		hint("Die Zufahrt wird noch vom Lieferwagen benutzt.")
		return
	if big_open and gate_occupied(true):
		hint("Die Fahrspur am Tor ist belegt.")
		return
	big_open=not big_open
	if duty==5 and phase=="approved" and big_open:phase="enter"
	tone.emit("tor")
	checkpoint.emit()

func clear_scan():
	scanning=false
	hold=0.
	scan_i=-1

func scan_tick(dt:float):
	if not scanning:return
	if (not auto_hold and not Input.is_key_pressed(KEY_E)) or scan_i<0 or b.pos.distance_to(PATROL[scan_i])>2.17 or b.driving:
		clear_scan()
		return
	hold+=dt/1.26
	if hold>=1.:
		scans[scan_i]=true
		success(STATION[scan_i]+" · Kontrollpunkt erfasst")
		if scan_i==defect and not free_mode and not cleared:
			phase="glass"
			hint("Vorsicht, auf dem Weg liegen Scherben. Sichere die Stelle ab.")
		clear_scan()
		finish_patrol()
		checkpoint.emit()

func finish_patrol():
	if not free_mode and scans.count(true)==4 and cleared:
		change(5,"clear")
		big_open=false
		radio("Kontrollgang vollständig. Bitte die Warenanlieferung an der Zufahrt übernehmen.")

func sync_models():
	k.small_gate.position.x=5.5-small*2.88
	k.big_gate.position.x=17.743-big*6.782
	for i in 4:
		var ratio:float=small if i<2 else big
		var idx:int=0 if ratio<.01 else (1 if ratio>=.99 else 2)
		for j in 3:signals[i][j].visible=j==idx
	for i in visitors.size():
		var shown:bool=active and duty==1 and i+1==visit().typ
		if shown:
			visitors[i].set_flat(guest_at)
			visitors[i].visible=true
		elif not active or (free_mode and not refugees) or duty==0:visitors[i].visible=false
	b.guest_pos=guest_at if duty==1 else HIDE
	package.visible=active and ((duty==2 or duty==3) or (duty==4 and movement_time<12.))
	package.position=b.xyz(EVENTS[hazard_id])
	warning.visible=package.visible and dealt_with
	warning.position=b.xyz(EVENTS[hazard_id]+Vector2(.864,.257))
	shards.visible=active and duty==4
	shards.position=b.xyz(GLASS[defect])
	barrier.visible=shards.visible and (cleared or phase=="safety")
	barrier.position=b.xyz(GLASS[defect]+Vector2(.44,.364))
	van.visible=active and duty==5 and van_z<33.7
	van.position=Vector3(17.743,0.,van_z)
	b.dynamic_boxes.clear()
	if not colleague.dead:b.dynamic_boxes.append(Rect2(b.PHILIPP-Vector2(.23,.18),Vector2(.46,.36)))
	b.dynamic_boxes.append(Rect2(k.small_gate.position.x-1.465,11.72,2.93,.19))
	b.dynamic_boxes.append(Rect2(k.big_gate.position.x-3.366,11.691,6.732,.212))
	if free_mode and not b.driving:
		for p in population:
			if p.visible and not p.dead and p!=colleague and p.flat().distance_squared_to(b.pos)<4.:
				b.dynamic_boxes.append(Rect2(p.flat()-Vector2(.16,.155),Vector2(.32,.31)))
	if van.visible:b.dynamic_boxes.append(Rect2(16.65,van_z-2.27,2.185,4.52))
	if package.visible:b.dynamic_boxes.append(Rect2(EVENTS[hazard_id]-.265*Vector2.ONE,.53*Vector2.ONE))

func tick_visit(dt:float):
	var person=visitors[visit().typ-1]
	if phase=="check" or phase=="approved":
		if b.where().distance_to(GUEST)<4.:
			person.face(b.where(),dt)
		else:
			person.face(GUEST+Vector2(0,1.3),dt)
		person.update(dt,0.,.34 if phase=="check" else 0.)
		return
	if phase=="close" and not small_open and small<=.001:
		record("Personentor geschlossen")
		next_guest()
		return
	if phase=="enter" and small<.97:
		person.update(dt)
		return
	var way:Array=DEPART if phase=="reject" else ARRIVAL
	if walk_i>=way.size():
		person.update(dt)
		if phase=="reject":next_guest()
		return
	var next:Vector2=way[walk_i]
	var next_pos:Vector2=guest_at.move_toward(next,dt*1.573)
	# Die Person weicht auf dem Weg zum Empfang aus, falls der Spieler im Weg steht.
	if (not b.driving and b.pos.distance_to(next_pos)<.56) and phase=="enter":
		if stopped_msg<=0:
			hint("Bitte tritt zur Seite, damit der Besuch durchgehen kann.")
			stopped_msg=2.55
		person.update(dt)
		return
	if person.go(next,2.47 if phase=="reject" else 1.592,dt):
		walk_i+=1
		if phase=="enter" and walk_i>=2:
			phase="close"
			hint("Der Besuch ist im Hof. Schließe das Personentor.")
	guest_at=person.flat()

func truck_space(z:float) -> bool:
	var rectangle:=Rect2(16.6,z-2.31,2.286,4.64)
	if not b.driving and b.in_box(b.pos,.421,rectangle):return false
	for i in [-1,0,1]:
		if b.in_box(b.car_pos+b.forward(b.car_angle)*1.153*i,1.,rectangle):return false
	return true

func tick_cargo(dt:float):
	van_blocked=false
	match phase:
		"clear":
			if not truck_space(16.51) or not truck_space(12.37) or not truck_space(8.13) or not truck_space(4.5):
				if not b.driving and b.pos.x>16.12 and b.pos.x<19.32 and b.pos.y>1.0 and b.pos.y<19.29:van_blocked=true
				return
			if big_open:
				big_open=false
				tone.emit("tor")
			if big>.015:return
			van_z=16.48
			phase="check"
			tone.emit("klick")
		"enter","back":
			if big<.996:return
			var target:float=3.62 if phase=="enter" else 27.83
			var tmp:float=move_toward(van_z,target,dt*(2.834 if phase=="enter" else 3.64))
			if not truck_space(tmp):
				van_blocked=true
				if stopped_msg<=0:
					hint("Fahrspur belegt. Lass den Lieferwagen passieren.")
					stopped_msg=3.
				return
			van_z=tmp
			if phase=="enter" and van_z<=3.63:
				phase="unload"
				drop_timer=3.1
				hint("Die Waren werden entgegengenommen.")
			elif phase=="back" and van_z>=16.58:
				phase="close"
				hint("Lieferung abgeschlossen. Schließe die Zufahrt.")
		"unload":
			drop_timer-=dt
			if drop_timer<=0.:
				phase="back"
				record("Sendung an den Empfang übergeben")
				tone.emit("klick")
		"close":
			if not big_open and big<.002:
				van_z=50.
				change(6,"road")
				record("Fahrzeugzufahrt geschlossen")
				radio("Nord 21, starte die Streifenfahrt. Die erste Meldestelle ist in der Oststraße.")
				checkpoint.emit()

func tick_drive(dt:float):
	if not b.driving or phase=="finish":return
	if b.car_pos.distance_to(DRIVE[drive_i])<6.18 and (drive_i==0 or drive_i==2):
		success(ROAD_NAMES[drive_i]+" · Streckenpunkt passiert")
		drive_i+=1
		checkpoint.emit()
	elif drive_i==3 and b.car_pos.distance_to(DRIVE[3])<=4.2 and absf(b.speed)<.35:
		phase="finish"
		hint("Fahrzeug steht. Steige mit E aus.")

func tick(dt:float):
	time+=dt
	movement_time+=dt
	speed_warn=maxf(0.,speed_warn-dt)
	stopped_msg=maxf(0.,stopped_msg-dt)
	clearance_warning=maxf(0.,clearance_warning-dt)
	snapshot_timer+=dt
	if snapshot_timer>12.:
		checkpoint.emit()
		snapshot_timer=0.
	if not small_open and small>.0 and gate_occupied(false):
		small_open=true
		hint("Personentor bleibt offen. Der Durchgang ist belegt.")
	if not big_open and big>.0 and gate_occupied(true):
		big_open=true
		hint("Zufahrt bleibt offen. Die Fahrspur ist belegt.")
	small=move_toward(small,float(small_open),dt*.642)
	big=move_toward(big,float(big_open),dt*.379)
	scan_tick(dt)
	if free_mode and pin!=HIDE and b.where().distance_to(pin)<(5.3 if b.driving else 2.85):
		pin=HIDE
		success(pin_name+" erreicht")
	traffic.run(dt)
	sidewalk(dt)
	waiting_room(dt)
	for actor in population:
		if actor.visible:
			actor.lod(b.where())
			actor.reaction(dt)
	if refugees:
		for v in visitors:
			if v.visible:v.update(dt)
	colleague.update(dt)
	if in_booth():colleague.face(b.pos,dt)
	if b.collided:
		tone.emit("stopp")
		if not free_mode and duty==6:mistake("Notstopp am Hindernis",2)
	if duty==6 and absf(b.speed)*3.6>21.5 and speed_warn<=0.:
		speed_timer+=dt
		if speed_timer>2.6:
			mistake("Richttempo deutlich überschritten",2)
			speed_timer=0.
			speed_warn=10.
	else:speed_timer=0.
	match duty:
		1:tick_visit(dt)
		5:tick_cargo(dt)
		6:tick_drive(dt)
	sync_models()

const FIELDS=["day","free_mode","duty","phase","score","book","issues","time","movement_time","visits","guest_index","walk_i","guest_at","scans","hazard_id","dealt_with","van_z","drop_timer","drive_i","small","big","small_open","big_open","cargo_no","cargo_time","cargo_error","cargo_verified"]
const DRIVER=["pos","car_pos","yaw","pitch","car_angle","driving","cockpit","lights","torch_on","odometer","step_count","walk_phase"]
const HAZARD=["defect","cleared"]
func snapshot() -> Dictionary:
	var data={"version":2}
	for key in FIELDS+HAZARD:data[key]=get(key)
	for key in DRIVER:data[key]=b.get(key)
	return data

func resume(data:Dictionary) -> bool:
	for key in FIELDS+DRIVER+HAZARD:
		if not data.has(key):return false
	if data.version!=2 or data.duty<0 or data.duty>8:return false
	active=true
	b.reset()
	restore_people()
	for key in FIELDS+HAZARD:set(key,data[key])
	for visitor in visitors:visitor.set_flat(HIDE)
	for key in DRIVER:b.set(key,data[key])
	b.free_mode=free_mode
	if not b.driving:b.altitude=b.support(b.pos,.282)
	k.set_time(float(day))
	clear_scan()
	instant_feedback=""
	offer_hint=false
	b.speed=0.
	b.steer=0.
	b.car_look=0.
	b.car_pitch=0.
	b.update_visuals()
	b.update_view(0.)
	sync_models()
	return true

func sidewalk(dt:float):
	var eye=b.where()
	for i in others.size():
		var path=paths[i]
		var person=others[i]
		var origin=person.flat()
		var d2=eye.distance_squared_to(origin)
		person.visible=d2<4356.
		if person.dead or person.stagger>0.:continue
		var fast=person.panic>0.
		var step=(3.96 if fast else 1.046+.079*(i%5))*dt
		var l=path[0].distance_to(path[1])
		if fast:
			person.backtrack=(origin-eye).dot(path[1]-path[0])<0.
		var t=person.path_t+(-step if person.backtrack else step)/l
		if t<0. or t>1.:
			person.backtrack=not person.backtrack
			t=clampf(t,0.,1.)
		var point:Vector2=path[0].lerp(path[1],t)
		if d2<.656 and eye.distance_squared_to(point)<d2 and not b.driving:
			person.face(eye,dt)
			person.update(dt)
			continue
		if b.touches_car(point,.269):person.backtrack=not person.backtrack;continue
		person.path_t=t
		if person.visible:
			person.face(path[0] if person.backtrack else path[1],dt)
			person.update(dt,step)
		person.set_flat(point)

func waiting_room(dt:float):
	if free_mode or duty==0:return
	for i in visits.size():
		var v=visits[i]
		var model=visitors[v.typ-1]
		if i==guest_index and duty==1:continue
		if i>guest_index and duty==1:
			var spot:Vector2=WAITING[i-guest_index]
			model.visible=true
			if model.flat().x< -100.:model.set_flat(spot)
			if model.flat().distance_to(spot)>.07:
				model.go(spot,1.48,dt)
			else:
				model.face(GUEST,dt)
				model.update(dt)
		elif v.valid and v.code==v.reg and i<guest_index:
			var goal:=Vector2(4.09+i*2.88,-1.89)
			model.visible=true
			if model.flat().x< -100.:model.set_flat(goal)
			if model.flat().y>1.92:
				model.go(Vector2(7.03,1.87),1.52,dt)
			elif model.flat().y> -1.61:
				model.go(Vector2(7.03,-1.76),1.48,dt)
			elif model.flat().distance_to(goal)>.05:
				model.go(goal,1.32,dt)
			else:
				model.face(Vector2(7,-3.48),dt)
				model.update(dt)
		else:
			model.visible=false
			model.set_flat(HIDE)
