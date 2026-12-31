extends Node
# Fiktive Schicht. Die Phasen bleiben getrennt von Darstellung und Eingabegeräten.
signal notice(text:String,kind:String)
signal panel(key:String)
signal tone(key:String)
signal checkpoint
signal reader_result(index:int,valid:bool)
const Figur=preload("res://code/Figur.gd")
const ADDRESS=Vector2(5.5,11.816)
const TRUCK_GATE=Vector2(17.743,11.795)
const DOOR=Vector2(7.23,9.43)
const JOURNAL=preload("res://code/Wachbuch.gd")
const DESK=preload("res://code/Wachpult.gd")
const SCREEN=Vector2(9.18,10.48)
const GUEST=Vector2(5.18,13.62)
const PATROL=[Vector2(-21.46,3.53),Vector2(1.385,-20.47),Vector2(22.7,-8.6),Vector2(-20.32,13.13)]
const STATION=["Westgarten","Nordhof","Ostflügel","Außenzaun"]
const EVENTS=[Vector2(-6.64,5.05),Vector2(10.73,2.025),Vector2(19.423,-11.64)]
const GLASS=[Vector2(-20.23,1.98),Vector2(3.13,-19.94),Vector2(21.156,-9.843)]
const VIEWPOINTS=[Vector3(-2.812,3.897,2.597),Vector3(8.84,3.32,3.5),Vector3(18.41,4.62,-15.082)]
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
var inspection=preload("res://code/Pruefbericht.gd").new()
var lobby=preload("res://code/Wartebereich.gd").new()
var prepared:=false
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
var crossings=[]
var reserved=[]
var crossing_wait=[]
var crossing_start:=0
var walking_lag=[]
var pedestrian_tick:=0
func routes():
	paths=[
		[Vector2(42.64,14.4),Vector2(42.64,-26.4)],
		[Vector2(-42.12,-26.32),Vector2(-42.12,14.26)],
		[Vector2(-25.5,30.23),Vector2(24.81,30.23)],
		[Vector2(-19.07,13.674),Vector2(-6.0,13.674)],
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
	crossing_start=paths.size()
	for line in [
		[Vector2(-22.1,13.51),Vector2(-22.1,28.49)],
		[Vector2(22.64,-40.53),Vector2(22.64,-25.55)],
		[Vector2(-40.55,-23.48),Vector2(-25.73,-23.48)],
		[Vector2(26.,11.44),Vector2(40.76,11.44)]]:
		paths.append(line)
	traffic.add_crossings(paths.slice(crossing_start))
	crossing_wait.resize(paths.size())
	walking_lag.resize(paths.size())
func restore_people():
	prepared=false
	crossing_wait.fill(0.)
	walking_lag.fill(0.)
	crossings.clear()
	reserved.clear()
	pedestrian_tick=0
	refugees=false
	traffic.reset()
	pin=HIDE
	lobby.clear()
	for p in population:p.restore()
	for v in visitors:
		v.set_flat(HIDE)
		v.visible=false
	for i in others.size():
		var p=others[i]
		var line=paths[i]
		p.path_t=fposmod(i*.247+.352,.981)
		p.backtrack=i%3==0
		if i>=crossing_start:
			p.path_t=1. if p.backtrack else 0.
			crossing_wait[i]=2.2+2.49*(i-crossing_start)
		p.set_flat(line[0].lerp(line[1],p.path_t))
		p.visible=p.flat().distance_to(b.where())<58.
		p.lod(b.where())
	colleague.lod(b.where())

func leave_duty(reason:String):
	if free_mode:return
	free_mode=true
	b.free_mode=true
	duty=8
	phase="frei"
	guest_at=HIDE
	clear_scan()
	refugees=true
	record("Schicht abgebrochen · "+reason,"fehler")
	notice.emit(reason+". Freies Spiel. Du kannst im Hauptmenü den letzten Dienststand laden.","fehler")
	tone.emit("nein")

func alarm(p,damage:int,at:Vector3):
	p.harm(damage,at,b)
	leave_duty("Person verletzt")
	sync_models()

const WAITING=[Vector2(5.18,13.62),Vector2(3.43,14.23),Vector2(1.69,14.21)]
var van:MeshInstance3D
var van_z:=50.
var ramp=preload("res://code/Anlieferung.gd").new()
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
var cargo_case:=0
var cargo_noted:=false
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
		# Die Besuchermodelle und ihre Ausweise beim gemeinsamen Aufbau laden.
		fig.prepare_outfit()
		fig.visible=false
		visitors.append(fig)
	add_child(traffic)
	traffic.setup(k,b,self)
	routes()
	lobby.setup(self)
	population=[colleague,lobby.clerk]+visitors
	for i in paths.size():
		var p=Figur.new()
		add_child(p)
		p.style=preload("res://code/Garderobe.gd").choose(i+74)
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
	van=traffic.create_delivery()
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
		var problem:int=randi_range(0,3) if i==bad else -1
		var expired:bool=problem==0
		var photo:int=1+variant%3 if problem==3 else variant
		var booking:String=data[0]
		if problem==2:
			booking={"Mara Winter":"Mira Winter","Elif Berger":"Elif Bergmann","Hanna Sommer":"Hanna Sommerfeld",
				"Nora Wolf":"Nora Wolff","Anton Brandt":"Anton Berg","Herr Nouri":"Herr Nuri","David Klein":"Dennis Klein"}[booking]
		if problem==1:other="B-%04d"%(int(pass_no.right(4))+11)
		var t:int=(7 if day==0 else 18)*60+10+15*i
		result.append({"typ":variant,"photo":photo,"booking":booking,"name":data[0],"job":data[1],"code":pass_no,"reg":other,"valid":not expired,"start":"%02d:%02d"%[int(t/60),t%60],"pass":"G-%02d"%(i+14)})
	visits=result
	cargo_no="KT %04d"%randi_range(2049,9439)
	cargo_time="10:30" if day==0 else "21:30"
	cargo_error=bool(randi()%2)
	cargo_verified=false
	cargo_case=int(cargo_no.right(4))%4
	cargo_noted=false

# Im Hauptmenü ist der Ausgangszustand bereits hergestellt. Ein erneuter
# Durchlauf durch den gesamten Fuhrpark beim ersten Bild ist unnötig.
func stand_by():
	restore_people()
	prepared=true

func begin(idx:int,free:=false):
	inspection.reset()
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
	ramp.reset()
	van_blocked=false
	speed_timer=0.
	speed_warn=0.
	signaled=false
	camera_i=0
	clear_scan()
	k.set_time(float(day))
	b.reset()
	if not prepared:restore_people()
	else:traffic.refresh(b.where(),true)
	prepared=false
	gen_visits()
	issue_passes()
	if free:
		duty=8
		phase="frei"
		record("Freier Dienst begonnen")
	else:
		record("Schlüssel und Funkgerät übernommen")
	sync_models()

func clock_text() -> String:
	# Die Anzeige folgt den abgeschlossenen Dienstabschnitten.
	var base:int=(7 if day==0 else 18)*60+inspection.minutes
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

# Dieselbe Entscheidung steuert Rückfrage, Wachbuch, Torausgabe und
# das Wiederaufnehmen eines Dienstes. Alte Spielstände enthalten weder
# ein eigenes Lichtbild noch einen zweiten Namen.
static func discrepancy(v:Dictionary)->String:
	if not v.valid:return "Der Ausweis ist abgelaufen."
	if v.code!=v.reg:return "Die Ausweisnummer weicht ab."
	if v.get("booking",v.name)!=v.name:return "Der Name steht so nicht auf der Terminliste."
	if v.get("photo",v.typ)!=v.typ:return "Das Ausweisfoto passt nicht zur Person am Tor."
	return ""

func valid_visit() -> bool:
	return discrepancy(visit()).is_empty()

func issue_passes():
	for p in visitors:
		if p.outfit and p.outfit.badge:p.outfit.badge.visible=false
	for i in visits.size():
		var v=visits[i]
		var issued=i<guest_index or (i==guest_index and duty==1 and phase in ["approved","enter","close"])
		if issued and discrepancy(v).is_empty():
			preload("res://code/Abzeichen.gd").issue(visitors[v.typ-1].outfit,["G-14","G-15","G-16"].find(v.pass))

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
		if b.driving:return "Mit M ein Ziel wählen. Mit F2 die Anzeigen ausblenden."
		if b.armed:return "1 Pistole   ·   2 Schlagstock   ·   3 Funk"
		return "Mit E ein Auto anhalten oder einsteigen. Mit M ein Ziel wählen."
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
		if duty==6 and drive_i==1 and b.car_pos.distance_to(DRIVE[1])<6.2 and b.stopped() and absf(b.speed)<.44:return ["radio","R","Standort melden"]
		if b.car_pos.distance_to(TRUCK_GATE)<10.3 and not (duty==6 and drive_i==3):return gate_action(true,"G")
		if b.stopped():return ["car","E","Abbrechen" if b.boarding.waiting(b) else "Aussteigen"]
		return []
	if duty==1 and b.pos.distance_to(GUEST)<2.57 and outside():
		if phase=="check":return ["visitor","E","Ausweis prüfen"]
		# Am Kontrollplatz bleibt E beim Tor, auch wenn der Dienstwagen
		# am nächstgelegenen Stellplatz in Reichweite steht.
		if phase in ["approved","enter","close"]:return gate_action(false,"E")
	if in_booth():
		if not colleague.dead and b.pos.distance_to(b.PHILIPP)<1.07 and b.pos.x>11.26:
			return ["talk","E","Mit Philipp sprechen"]
		var aimed=DESK.aimed(b.camera)
		if b.pos.distance_to(SCREEN)<2.82 or (aimed>=0 and b.camera.global_position.distance_squared_to(DESK.center(aimed))<7.96):
			if duty==7:return ["desk","E","Wachbuch übergeben"]
			if JOURNAL.aimed(b.camera):return ["book","E","Wachbuch lesen"]
			return ["desk","E","Kameras ansehen" if aimed==-1 else FEEDS[aimed]+" vergrößern"]
		return [] if colleague.dead else ["talk","E","Mit Philipp sprechen"]
	if lobby.nearby(self):
		return ["empfang","E","Mit Empfang abgleichen" if lobby.ready(self)>0 and not free_mode else "Besuchsliste ansehen"]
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
		return gate_action(false,"E")
	var gate_dist:=minf(b.pos.distance_to(Vector2(14.27,12)),b.pos.distance_to(Vector2(21.22,12)))
	if gate_dist<2.61 or b.pos.distance_to(TRUCK_GATE)<2.51:
		if duty==5 and phase=="check":return ["cargo","E","Lieferung prüfen"]
		return gate_action(true,"E")
	var nearby=traffic.nearby_car()
	if nearby:
		if traffic.can_release(nearby):return ["car","E",traffic.message(nearby),"release"]
		if b.entry.toggleable(b,nearby):
			var close:bool=b.entry.door.car==nearby and b.entry.opening
			return ["car","E",traffic.message(nearby),"close" if close else "door"]
		return ["car","E",traffic.message(nearby)]
	if duty==0:return ["radio","R","Dienstbeginn melden"]
	return []

func interact():
	var current=prompt()
	if b.driving:
		var why:String=b.leave(true)
		if why!="":
			hint(why)
		else:
			if not b.boarding.active:tone.emit("tuer")
			elif b.boarding.actual<.053:tone.emit("griff")
			if duty==6 and drive_i==3 and b.car_pos.distance_to(DRIVE[3])<=4.26:
				change(7,"report")
				success("Streifenfahrt beendet und Fahrzeug abgestellt")
			checkpoint.emit()
		return
	if current.is_empty():
		hint("Geh näher an das Ziel heran. Die Karte öffnest du mit M.")
		return
	var action=current[0]
	match action:
		"wait":hint(current[2])
		"radio":send_radio()
		"visitor","cargo":
			instant_feedback=""
			offer_hint=false
			panel.emit(action)
		"small":toggle_small()
		"big":toggle_big()
		"book":panel.emit("buch")
		"empfang":panel.emit("empfang")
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
				camera_i=maxi(0,DESK.aimed(b.camera))
				panel.emit("cctv")
		"car":
			var next=traffic.nearby_car()
			if not next:return
			if not traffic.switch_to(next):
				hint("Fahrzeug hält an. Geh zur Tür und drücke erneut E.")
				return
			if not free_mode and b.car_key!="dienst":
				free_mode=true
				b.free_mode=true
				duty=8
				phase="frei"
				guest_at=HIDE
				clear_scan()
				sync_models()
				record("Auf ein Privatfahrzeug gewechselt. Dienststand bleibt erhalten.")
			b.enter(true)
			if not b.boarding.active:tone.emit("tuer")
			elif b.boarding.actual<.053:tone.emit("griff")
			if traffic.handover.waiting():hint("Die Insassen steigen aus. Danach kannst du mit W losfahren.")
			else:hint("W gibt Gas, S bremst. Halte S gedrückt, um rückwärts zu fahren. C wechselt die Kamera.")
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
			colleague.respond()
			if free_mode: radio("Philipp hier. Die Torsteuerung, Kameras und der Dienstwagen sind einsatzbereit.")
			else: radio("Philipp hier. "+objective())

func clear_traffic()->bool:
	if b.driving:return false
	var action=prompt()
	if action.size()<4 or action[3]!="release" or not traffic.release_signal():return false
	hint("Weiterfahrt freigegeben. Lass die Fahrspur frei.")
	tone.emit("klick")
	return true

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
				if not b.stopped() or absf(b.speed)>.44:hint("Erst anhalten, dann den Standort durchgeben.")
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
		var reason="Die Angaben stimmen überein." if not allow else discrepancy(v)
		if instant_feedback=="":mistake("Ausweiskontrolle korrigiert",6)
		instant_feedback=reason+" Bitte erneut prüfen."
		return false
	if allow:
		record(v.name+" · Besucherausweis "+v.pass+" ausgegeben")
		phase="enter" if small_open else "approved"
		if small_open:hint("Freigabe erteilt. Halte den Durchgang frei.")
		else:hint("Freigabe erteilt. Öffne das Personentor.")
	else:
		success(v.name+" · Kein Zutritt. "+discrepancy(v))
		phase="reject"
		walk_i=0
	issue_passes()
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

# Der Lieferschein kann auch zur Bestellung passen und trotzdem zu
# einem anderen Wagen gehören. Die Kamera zeigt immer das anwesende Auto.
func cargo_data()->Dictionary:
	var label:String=traffic.delivery.finish.registration
	var order=[cargo_no,cargo_time,label]
	var paper=order.duplicate()
	if cargo_error and not cargo_verified:
		match cargo_case:
			0:paper[0]="KT "+str(int(cargo_no.right(4))+15)
			1:paper[1]="11:30" if day==0 else "20:30"
			2:paper[2]="B TK 43"
			3:
				paper[2]="B KT 34"
				order[2]=paper[2]
	return {"paper":paper,"order":order,"vehicle":label}

func cargo_choice(i:int) -> bool:
	if duty!=5 or phase!="check":return false
	var fields=cargo_data()
	var mismatched=fields.paper!=fields.order or fields.paper[2]!=fields.vehicle
	if i==1:
		if mismatched:
			cargo_verified=true
			var adjustment=[
				"Auftrag auf "+cargo_no+" berichtigt",
				"Lieferzeit auf "+cargo_time+" Uhr berichtigt",
				"Kennzeichen auf "+fields.vehicle+" berichtigt",
				"Ersatzfahrzeug "+fields.vehicle+" bestätigt"
			][cargo_case]
			instant_feedback=[
				"Die Disposition hat den Lieferschein auf Auftrag "+cargo_no+" korrigiert.",
				"Die Disposition bestätigt "+cargo_time+" Uhr als Lieferzeit. Der Eintrag ist korrigiert.",
				"Die Disposition hat das Kennzeichen auf "+fields.vehicle+" korrigiert.",
				"Die Disposition bestätigt "+fields.vehicle+" als Ersatzfahrzeug. Beide Dokumente sind korrigiert."
			][cargo_case]
			record(adjustment+" · Disposition")
			checkpoint.emit()
		else:
			instant_feedback="Die Disposition bestätigt alle Angaben."
		tone.emit("radio")
		offer_hint=true
		return false
	if mismatched:
		var problem=["Auftragsnummer","Lieferzeit","Kennzeichen","Fahrzeug am Tor"][cargo_case]
		if not cargo_noted:
			cargo_noted=true
			mistake(problem+" nicht abgeglichen",6)
			checkpoint.emit()
		instant_feedback=[
			"Die Auftragsnummern stimmen nicht überein.",
			"Die Lieferzeiten stimmen nicht überein.",
			"Auf den Dokumenten stehen verschiedene Kennzeichen.",
			"Das Fahrzeug am Tor hat ein anderes Kennzeichen."
		][cargo_case]+" Bitte die Disposition anrufen."
		return false
	phase="approved"
	record("Lieferung "+cargo_no+" · "+fields.vehicle+" bestätigt")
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
	if traffic.handover.occupies(b,zone):return true
	if not b.driving and (b.in_box(b.pos,.34,zone) or b.entry.occupies(b,zone)):return true
	if guest_at!=HIDE and b.in_box(guest_at,.32,zone):return true
	if b.CONTACT.manifold(b.car_pos-center,b.right(b.car_angle),b.forward(b.car_angle),b.motor.half_width,b.motor.half_length,Vector2.RIGHT,Vector2.UP,extent,.415,b.motor.radii).z>.0:return true
	# Nach einem Unfall oder Fahrzeugwechsel können auch fremde Wagen im
	# Tor stehen. Der zuletzt geplante Weg ist dann keine gültige Position.
	var van_car=traffic.delivery
	if van_car and van.visible and van_car!=traffic.active and gate_car(van_car,center,extent):return true
	for car in traffic.contact.lanes.parked:
		if car!=traffic.active and car!=van_car and gate_car(car,center,extent):return true
	for passenger in traffic.dismounted:
		if not passenger.dead and b.in_box(passenger.flat(),.29,zone):return true
	return false

func gate_car(car,center:Vector2,extent:float)->bool:
	var delta:Vector2=car.pos-center
	if absf(delta.y)>3.2 or absf(delta.x)>extent+2.7:return false
	return b.CONTACT.manifold(delta,Vector2(-car.axis.y,car.axis.x),car.axis,car.width,car.extent,Vector2.RIGHT,Vector2.UP,extent,.415,car.radii).z>0.

# Die Anzeige und der Schalter verwenden dieselbe Freigabe. Während jemand
# das Tor benutzt, entsteht keine irreführende Aufforderung zum Schließen.
func gate_lock(large:bool) -> String:
	if large:
		if duty==5:
			if phase=="check":return "Zuerst den Lieferschein an der Sprechanlage prüfen."
			if phase in ["enter","unload","back"]:return "Die Zufahrt wird noch vom Lieferwagen benutzt."
			if phase=="close" and not big_open:return "Die Zufahrt schließt."
		if big_open and gate_occupied(true):return "Die Fahrspur am Tor ist belegt."
	else:
		if duty==1:
			if phase=="check" and outside() and not small_open:return "Erst die Ausweiskontrolle abschließen."
			if phase=="reject":return "Warte, bis die Person den Eingang verlassen hat."
			if phase=="enter":return "Lass die Person zuerst eintreten."
			if phase=="close" and not small_open:return "Das Personentor schließt."
		if small_open and gate_occupied(false):return "Der Torbereich ist belegt. Geh einen Schritt zur Seite."
	return ""

func gate_action(large:bool,button:String) -> Array:
	var blocked:=gate_lock(large)
	if not blocked.is_empty():return ["wait","",blocked]
	if large:return ["big",button,"Zufahrt "+("schließen" if big_open else "öffnen")]
	return ["small",button,"Personentor "+("schließen" if small_open else "öffnen")]

func toggle_small():
	var blocked:=gate_lock(false)
	if not blocked.is_empty():
		hint(blocked)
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
	var blocked:=gate_lock(true)
	if not blocked.is_empty():
		hint(blocked)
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
	if (not auto_hold and not b.pad.scan and not Input.is_key_pressed(KEY_E)) or scan_i<0 or b.pos.distance_to(PATROL[scan_i])>2.17 or b.driving:
		reader_result.emit(scan_i,false)
		clear_scan()
		return
	hold+=dt/1.26
	if hold>=1.:
		scans[scan_i]=true
		reader_result.emit(scan_i,true)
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
	traffic.delivery_update(active and duty>=5 and van_z<33.7,van_z)
	b.dynamic_boxes.clear()
	if not colleague.dead:b.dynamic_boxes.append(Rect2(b.PHILIPP-Vector2(.23,.18),Vector2(.46,.36)))
	b.dynamic_boxes.append(Rect2(k.small_gate.position.x-1.465,11.72,2.93,.19))
	b.dynamic_boxes.append(Rect2(k.big_gate.position.x-3.366,11.691,6.732,.212))
	b.walkers.clear()
	if free_mode or b.driving:
		for p in population:
			if p.visible and not p.dead and p!=colleague and not p.emerging:
				var pos:Vector2=p.flat()
				if b.driving:
					if pos.distance_squared_to(b.car_pos)<2116.:b.walkers.append(pos)
				elif pos.distance_squared_to(b.pos)<4.:
					b.dynamic_boxes.append(Rect2(pos-Vector2(.16,.155),Vector2(.32,.31)))
	lobby.positions(self)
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
	var next_pos:Vector2=guest_at.move_toward(next,dt*1.592)
	# Die Person weicht auf dem Weg zum Empfang aus, falls der Spieler im Weg steht.
	if phase in ["enter","close"] and lobby.blocked(self,person,next_pos):
		if stopped_msg<=0 and not b.driving and b.pos.distance_to(next_pos)<.57:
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
	var center=rectangle.get_center()
	if b.CONTACT.manifold(b.car_pos-center,b.right(b.car_angle),b.forward(b.car_angle),b.motor.half_width,b.motor.half_length,Vector2.RIGHT,Vector2.UP,rectangle.size.x*.5,rectangle.size.y*.5,b.motor.radii).z>.0:return false
	for car in traffic.contact.lanes.parked:
		if car==traffic.active or car==traffic.delivery:continue
		if b.CONTACT.manifold(car.pos-center,Vector2(-car.axis.y,car.axis.x),car.axis,car.width,car.extent,Vector2.RIGHT,Vector2.UP,rectangle.size.x*.5,rectangle.size.y*.5,car.radii).z>.0:return false
	return true

func tick_cargo(dt:float):
	van_blocked=false
	ramp.interval=dt
	match phase:
		"clear":
			if not truck_space(ramp.BAY) or not truck_space(12.37) or not truck_space(8.13) or not truck_space(4.5):
				if not b.driving and b.pos.x>16.12 and b.pos.x<19.32 and b.pos.y>1.0 and b.pos.y<19.29:van_blocked=true
				return
			if big_open:
				big_open=false
				tone.emit("tor")
			if big>.015:return
			van_z=ramp.BAY
			ramp.reset()
			phase="check"
			tone.emit("klick")
		"enter","back":
			if big<.996:return
			ramp.step(self,dt)
			if not ramp.completed:return
			if phase=="enter":
				phase="unload"
				drop_timer=3.1
				hint("Die Waren werden entgegengenommen.")
			elif phase=="back":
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
				change(6,"road")
				record("Fahrzeugzufahrt geschlossen")
				radio("Nord 21, starte die Streifenfahrt. Die erste Meldestelle ist in der Oststraße.")
				checkpoint.emit()

func tick_drive(dt:float):
	if not b.driving:return
	if phase=="finish":
		if b.car_pos.distance_to(DRIVE[3])<=4.26 and b.stopped() and absf(b.speed)<.5:return
		phase="road"
		checkpoint.emit()
	if b.car_pos.distance_to(DRIVE[drive_i])<6.18 and (drive_i==0 or drive_i==2):
		success(ROAD_NAMES[drive_i]+" · Streckenpunkt passiert")
		drive_i+=1
		checkpoint.emit()
	elif drive_i==3 and b.car_pos.distance_to(DRIVE[3])<=4.2 and b.stopped() and absf(b.speed)<.35:
		phase="finish"
		hint("Fahrzeug steht. Steige mit E aus.")
		checkpoint.emit()

func tick(dt:float):
	time+=dt
	movement_time+=dt
	speed_warn=maxf(0.,speed_warn-dt)
	stopped_msg=maxf(0.,stopped_msg-dt)
	clearance_warning=maxf(0.,clearance_warning-dt)
	# Vor dem nächsten automatischen Speichern die Schicht beenden, falls
	# ein Zusammenstoß den Transporter von seinem geplanten Weg geschoben hat.
	if duty==5 and van.visible and traffic.delivery.interrupted:
		leave_duty("Unfall an der Zufahrt")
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
	inspection.warning(self)
	sidewalk(dt)
	waiting_room(dt)
	lobby.reception(self,dt)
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
		if not free_mode and duty==6:mistake(b.stop_cause,2)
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
	var data={"version":2,"grundriss":5,"empfang":lobby.snapshot(self),"dents":traffic.active.finish.dents.duplicate(),"spuren":traffic.active.finish.marks.duplicate(),"wheels":b.motor.spin.duplicate()}
	data["lieferfall"]=cargo_case
	data["reklamiert"]=cargo_noted
	data["reifen"]=b.motor.tyres.snapshot()
	data["werkstatt"]=inspection.minutes
	data["fahrzeugbericht"]=inspection.report
	data["spiegel"]=traffic.active.finish.wing.snapshot()
	data["lenkung"]=Vector2(b.steer,b.motor.lock)
	data["bordstein"]=b.motor.lift.duplicate()
	for key in FIELDS+HAZARD:data[key]=get(key)
	for key in DRIVER:data[key]=b.get(key)
	return data

# Auch ältere Dienststände verwenden das Format 2. Zusätzliche Details am
# Dienstwagen sind optional. Ungültige Daten gelangen nie in die laufende Welt.
func valid_snapshot(data:Variant)->bool:
	if not data is Dictionary or data.get("version")!=2:return false
	for key in FIELDS+DRIVER+HAZARD:
		if not data.has(key):return false
		var field=data[key]
		var expected=typeof(b.get(key) if key in DRIVER else get(key))
		if typeof(field)!=expected and not (expected==TYPE_FLOAT and field is int):return false
		if field is Vector2 and not field.is_finite():return false
		if field is float and not is_finite(field):return false
	if data.duty<0 or data.duty>8 or data.day not in [0,1] or data.drive_i not in [0,1,2,3]:return false
	if data.defect not in [0,1,2] or data.hazard_id not in [0,1,2] or data.walk_i<0 or data.walk_i>4:return false
	if data.scans.size()!=4 or data.guest_index<0 or data.guest_index>3 or data.visits.size()!=3:return false
	if not b.CITY.has_point(data.pos) or not b.CITY.has_point(data.car_pos):return false
	if data.has("lieferfall") and (not data.lieferfall is int or data.lieferfall not in [0,1,2,3]):return false
	if data.has("reklamiert") and not data.reklamiert is bool:return false
	if data.book.size()>80:return false
	for line in data.book:
		if not line is Array or line.size()!=3:return false
		for token in line:
			if not token is String:return false
	for entry in data.visits:
		if not entry is Dictionary or entry.get("typ") not in [1,2,3] or not entry.get("valid") is bool:return false
		if entry.has("photo") and entry.photo not in [1,2,3]:return false
		if entry.has("booking") and not entry.booking is String:return false
		for label in ["name","job","code","reg","start","pass"]:
			if not entry.get(label) is String:return false
	return true

# Ein vor dem Umbau begehbarer Punkt kann jetzt hinter der runden
# Verkleidung liegen. Nur alte Stände und nur die betroffene Hofseite
# korrigieren. Auf gültigen Positionen bleibt selbst der Blick unverändert.
func legacy_yard():
	var point:Vector2=b.pos
	var ring:Rect2=k.rotunda
	if ring.size.x<=.0 or not ring.grow(1.412).has_point(point):return
	if b.space(point,.282):return
	var outward=(point-ring.get_center()).normalized()
	if outward.is_zero_approx():outward=Vector2.DOWN
	var min_dist=maxf(.0,ring.size.x*.5+.293-point.distance_to(ring.get_center()))
	for step in 51:
		var step_size=min_dist+float(step)*.083
		for i in 32:
			var dir=outward.rotated((i+1)/2*TAU/32.*(1. if i%2==0 else -1.))
			var test=point+dir*step_size
			if b.space(test,.293):
				b.pos=test
				return

func resume(data:Dictionary) -> bool:
	if not valid_snapshot(data):return false
	active=true
	b.reset()
	restore_people()
	ramp.reset()
	for key in FIELDS+HAZARD:set(key,data[key])
	cargo_case=data.get("lieferfall",0)
	cargo_noted=data.get("reklamiert",false)
	for visitor in visitors:visitor.set_flat(HIDE)
	issue_passes()
	for key in DRIVER:b.set(key,data[key])
	if duty==5 and van_z>ramp.BAY and van_z<17. and truck_space(ramp.BAY):
		# Frühere Dienststände verwendeten einen weiter hinten gelegenen
		# Wartepunkt. Nur in eine freie Bucht versetzen.
		van_z=ramp.BAY
	b.free_mode=free_mode
	b.motor.tyres=traffic.active.tyres
	b.motor.tyres.restore(data.get("reifen"))
	inspection.restore(data)
	traffic.active.finish.restore(data.get("dents",[]),data.get("spuren",[]))
	traffic.active.finish.wing.load_pose(data.get("spiegel"))
	traffic.active.finish.wing_pose(1.)
	var wheels=data.get("wheels")
	if wheels is PackedFloat32Array and wheels.size()==4:
		for i in 4:
			if is_finite(wheels[i]):b.motor.spin[i]=wrapf(wheels[i],-PI,PI)
	var steer=data.get("lenkung")
	var height=data.get("bordstein")
	if steer is Vector2 and steer.is_finite() and absf(steer.x)<=1. and absf(steer.y)<=b.motor.max_lock+.027:
		b.steer=steer.x
		b.motor.lock=steer.y
		b.motor.hold_lock=absf(steer.y)>.001
	# Der Spielstand enthält die Stellung am Bordstein. Die tatsächliche
	# Straßenhöhe unter jeder Radnabe kommt aus der geladenen Stadt.
	b.motor.settle_at(b)
	if height is PackedFloat32Array and height.size()==4:
		for i in 4:
			if is_finite(height[i]) and height[i]>=.0 and height[i]<=.0381:b.motor.lift[i]=height[i]
		b.motor.settle_at(b,true)
	var pose=b.PARK.new()
	pose.capture(b)
	pose.resume(b)
	if not b.driving:
		if data.get("grundriss") not in [4,5]:legacy_yard()
		b.altitude=b.support(b.pos,.282)
		traffic.active.park=pose
	k.set_time(float(day))
	clear_scan()
	instant_feedback=""
	offer_hint=false
	b.speed=0.
	b.car_look=0.
	b.car_pitch=0.
	if not free_mode:lobby.resume(self,data)
	sync_models()
	if not b.driving and data.get("grundriss")!=5:
		lobby.legacy(b)
		b.altitude=b.support(b.pos,.282)
	b.update_visuals()
	b.update_view(0.)
	sync_models()
	return true

func passage_blocked(p:Vector2,goal:Vector2)->bool:
	var span:Vector2=goal-p
	var normal=span.normalized().orthogonal()
	if b.touches_car(Geometry2D.get_closest_point_to_segment(b.car_pos,p,goal),.46):return true
	if b.driving:
		var approaching:Vector2=b.forward(b.car_angle)*b.speed
		var gap:float=(p-b.car_pos).dot(normal)
		if gap*approaching.dot(normal)>0. and absf(gap)<5.4+absf(b.speed)*1.71:return true
	for car in traffic.cars:
		if car==traffic.active or car.pos.distance_squared_to(p)>610.:continue
		var gap:float=(p-car.pos).dot(normal)
		if absf(gap)<3.05 and car.distance(Geometry2D.get_closest_point_to_segment(car.pos,p,goal))<.42:return true
		if gap*car.axis.dot(normal)>0. and absf(gap)<3.9+car.speed*1.52:return true
	return false

func sidewalk(frame:float):
	var eye=b.where()
	crossings.clear()
	reserved.clear()
	pedestrian_tick+=1
	for i in others.size():
		var person=others[i]
		var crossing=i>=crossing_start
		if not crossing and not person.visible and (pedestrian_tick+i)%6!=0:
			walking_lag[i]+=frame
			continue
		var dt:float=frame+walking_lag[i]
		walking_lag[i]=.0
		var path=paths[i]
		var origin=person.flat()
		var d2=eye.distance_squared_to(origin)
		person.visible=d2<4356.
		if person.dead:continue
		if crossing:
			if crossing_wait[i]>0.:
				crossing_wait[i]-=dt
				if crossing_wait[i]<=0. and passage_blocked(origin,path[0] if person.backtrack else path[1]):
					crossing_wait[i]=.51
				if person.visible:
					person.face(path[0] if person.backtrack else path[1],dt)
					person.update(dt)
				continue
			crossings.append(origin)
			reserved.append(i-crossing_start)
		if person.stagger>0.:continue
		var fast=person.panic>0.
		var step=(3.96 if fast else 1.046+.079*(i%5))*dt
		var l=path[0].distance_to(path[1])
		if fast:person.backtrack=(origin-eye).dot(path[1]-path[0])<0.
		var t=person.path_t+(-step if person.backtrack else step)/l
		if t<0. or t>1.:
			person.backtrack=not person.backtrack
			t=clampf(t,0.,1.)
			if crossing:crossing_wait[i]=6.9+float(i%3)*1.86
		var point:Vector2=path[0].lerp(path[1],t)
		if d2<.656 and eye.distance_squared_to(point)<d2 and not b.driving:
			person.face(eye,dt)
			person.update(dt)
			continue
		if d2<15. and b.touches_car(point,.269):
			person.backtrack=not person.backtrack
			continue
		person.path_t=t
		if person.visible:
			person.face(path[0] if person.backtrack else path[1],dt)
			person.update(dt,step)
		person.set_flat(point)

func waiting_room(dt:float):
	var approved=0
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
		elif i<guest_index and discrepancy(v).is_empty():
			lobby.guide(self,i,model,approved,dt)
			approved+=1
		else:
			model.visible=false
			model.set_flat(HIDE)
