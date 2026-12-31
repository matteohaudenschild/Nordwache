extends SceneTree
# Begehbarer Empfang, sitzende Besucher und Spielstände vor dem Ausbau.
const ROAD=preload("res://code/Fahrgrund.gd")
const HALL=preload("res://code/Wartebereich.gd")
var g
var b
var s
var l
var ok:=0
var bad:=0
var seen={}
var samples:=0
func _initialize():
	call_deferred("go")
func check(v:bool,msg:String):
	if v:ok+=1
	else:
		bad+=1
		if bad<12:print("FEHLER ",msg)

func go():
	g=load("res://code/Spiel.gd").new()
	g.test_only=true
	root.add_child(g)
	g.set_process(false)
	g.set_physics_process(false)
	b=g.b
	s=g.s
	l=s.lobby
	b.test_commands=true
	b.commands=Vector2.ZERO
	seed(452)
	g.start()
	for p in [Vector2(7.,-2.),Vector2(12.88,-4.),Vector2(7.,-4.76),Vector2(5.,-2.332),Vector2(10.49,-2.337)]:
		check(absf(ROAD.level(p)-.025)<.0008 and b.space(p,.269),"Marmor "+str(p))
	for x in [5.53,8.5]:
		for z in [-1.667,-1.02,-.31]:check(not b.space(Vector2(x,z),.241),"Glas")
	for n in 3:
		s.begin(n%2)
		for i in 3:
			var v=s.visits[i]
			v.typ=1+i
			v.valid=i!=n
			v.booking=v.name
			v.photo=v.typ
			v.reg=v.code
		run([30,60,144][n])
		check(s.score==100 and s.guest_index==3 and s.duty==2,"Dienst läuft")
	check(seen.size()==9,"Alle Stationen "+str(seen))
	old_files()
	register_arrivals()
	for i in 3:measure(s.visitors[i])
	s.begin(1)
	check(l.stage==[0,0,0] and not l.confirmed.has(true) and not l.clerk.dead,"Neuer Tag")
	for a in s.visitors:check(not a.visible and is_zero_approx(a.sitting),"Besuch beendet")
	g.queue_free()
	await process_frame
	await process_frame
	print("Empfang ",ok," bestanden · ",bad," Fehler · ",samples," Wegpunkte")
	quit(0 if bad==0 else 1)

func occupied(actor)->bool:
	var p:Vector2=actor.flat()
	if p.x>=12.88:return false
	# Nur den unveränderlichen Grundriss testen. Die Hindernisse für den
	# Spieler enthalten beim Laden auch die beiden Besucher selbst.
	var cell=Vector2i((p/b.CELL).floor())
	for i in b.grid.get(cell,[]):
		if b.k.heights[i]<=b.climb_limit():continue
		if b.in_box(p,.254,b.obstacles[i]):return true
	return false

func run(fps:int):
	s.duty=2
	s.phase="desk"
	s.guest_index=3
	b.pos=Vector2(7.,.45)
	var approved=[]
	for v in s.visits:
		if not v.valid:continue
		var m=s.visitors[v.typ-1]
		m.set_flat(Vector2(5.465,5.44-1.11*(1-approved.size())))
		m.visible=true
		m.lod(b.pos)
		approved.append(m)
	s.issue_passes()
	s.sync_models()
	var dt=1./fps
	var spaced=INF
	var margin=INF
	var hits=[]
	var registering=0
	var away=false
	var stored={}
	var speed=.0
	var last=[approved[0].flat(),approved[1].flat()]
	var time=.0
	var error=.0
	var checkin=0
	var saved=false
	for frame in fps*30:
		time+=dt
		if frame==fps*5:
			b.pos=Vector2(4.,-2.44)
			away=true
		s.waiting_room(dt)
		l.reception(s,dt)
		spaced=minf(spaced,approved[0].flat().distance_to(approved[1].flat()))
		if not away:margin=minf(margin,approved[0].flat().distance_to(b.pos))
		if l.stage.has(l.REGISTER):registering+=1
		if l.stage.count(l.REGISTER)>1:checkin+=1
		for i in 2:
			var m=approved[i]
			samples+=1
			if occupied(m) and hits.size()<5:hits.append(m.flat())
			speed=maxf(speed,m.flat().distance_to(last[i])*fps)
			last[i]=m.flat()
			seen[l.stage[m.nr-1]]=true
		if fps==60:
			var phase=l.stage[approved[0].nr-1]
			if not stored.has(phase) and (phase!=l.BEND or approved[0].sitting>=.486):
				stored[phase]=true
				var prev=s.snapshot().duplicate(true)
				var pose=approved[0].sitting
				var pos=b.pos
				check(s.resume(prev),"Laden bei "+str(phase))
				var after=s.snapshot()
				for a in approved:
					if a.flat().distance_to(pos)<2.78:check(not b.space(a.flat(),.21),"Gast belegt Platz")
				check(after.empfang.size()==2 and b.pos==pos and is_equal_approx(approved[0].sitting,pose),"Fortsetzen "+str(phase))
				for i in 2:
					error=maxf(error,approved[i].flat().distance_to(last[i]))
					check(approved[i].visible and approved[i].outfit.badge.visible,"Ausweis nach Laden")
				if phase==l.BEND:saved=true
		if approved[0].sitting==1. and approved[1].sitting==1.:break
	print(fps," Hz · Dauer %.2f s · Mindestabstand %.1f / %.1f cm · Spitze %.3f m/s · Wiederaufnahme %.3f mm"%[time,100.*spaced,100.*margin,speed,1000.*error])
	check(hits.is_empty(),"Weg frei "+str(hits))
	check(spaced>=.655 and margin>=.558,"Abstand "+str([spaced,margin]))
	check(error<.0004 and (fps!=60 or saved),"exakt geladen")
	check(speed<1.53 and time<26.2,"keine Sprünge")
	check(registering>fps*4.8 and checkin==0,"nacheinander anmelden")
	for i in 2:
		var actor=approved[i]
		check(actor.sitting==1. and actor.flat()==Vector2(HALL.AT_SEAT,HALL.ROWS[i]),"Platz "+str(i))
		check(absf(wrapf(actor.rotation.y+PI*.5,-PI,PI))<.002,"Blickrichtung")
	s.sync_models()

func old_files():
	var original=s.snapshot().duplicate(true)
	for point in [Vector2(7.,-3.666),Vector2(5.52,-.72),Vector2(8.463,-.803),Vector2(13.517,-2.89),Vector2(11.,-4.833),Vector2(7.561,-4.839),Vector2(7.117,-2.175),Vector2(7.029,.428)]:
		var old=original.duplicate(true)
		old.erase("empfang")
		old.erase("grundriss")
		old.pos=point
		var clear=b.space(point,.282)
		check(s.resume(old) and b.space(b.pos,.282),"älterer Stand "+str(point)+" => "+str(b.pos))
		check((point==b.pos)==clear and point.distance_to(b.pos)<1.342,"kleinste Korrektur "+str(point))
	var safe=original.duplicate(true)
	safe.empfang[0][3]=Vector2(NAN,NAN)
	safe.empfang[1][1]=9324
	check(s.resume(safe) and s.visitors.all(func(m):return m.flat().is_finite()),"ungültige Zusatzdaten")

func measure(actor):
	actor.visible=true
	actor.set_flat(Vector2(HALL.AT_SEAT,HALL.ROWS[1]))
	actor.restore()
	l.seat(actor,1)
	actor.lod(Vector2(12.,-4.))
	var rig=actor.outfit
	var shoe=rig.actor.mesh.surface_get_arrays(2)
	var pts:PackedVector3Array=shoe[Mesh.ARRAY_VERTEX]
	var joints:PackedInt32Array=shoe[Mesh.ARRAY_BONES]
	var weights:PackedFloat32Array=shoe[Mesh.ARRAY_WEIGHTS]
	var bottom=[]
	for i in pts.size():
		if pts[i].y<.059:bottom.append(i)
	var movement=.0
	var landing=.0
	var seated=.0
	var first={}
	for frame in 41:
		actor.sitting=smoothstep(.0,1.,frame/40.)
		actor.last_pose=-1.
		actor.update(1./60.)
		var bones:Array[Transform3D]=[]
		for j in 17:
			bones.append(rig.global_transform*rig.get_bone_global_pose(j)*rig.get_bone_global_rest(j).affine_inverse())
		var low=[INF,INF]
		for idx in bottom:
			var p=Vector3.ZERO
			for c in 4:
				var at=idx*4+c
				if weights[at]>.0:p+=(bones[joints[at]]*pts[idx])*weights[at]
			if frame==0:first[idx]=p
			movement=maxf(movement,p.distance_to(first[idx]))
			var side=int(pts[idx].x>.0)
			low[side]=minf(low[side],p.y-ROAD.level(Vector2(p.x,p.z)))
		landing=maxf(landing,maxf(absf(low[0]),absf(low[1])))
		seated=(rig.global_transform*rig.get_bone_global_pose(0).origin).y
	var body:Vector3=rig.global_transform*rig.get_bone_global_pose(4).origin
	print("Figur ",actor.nr," · Sohle %.3f mm · Versatz %.2f mm · Hüfte %.2f cm"%[1000.*landing,1000.*movement,seated*100.])
	check(landing<.001 and movement<.003,"beide Schuhe am Boden")
	check(absf(seated-.614)<.004 and body.y>1.17 and body.y<1.456,"Sitzhaltung")
	check(actor.impact(body+Vector3.LEFT*3.,body+Vector3.RIGHT,.0)!=null,"Sitzhöhe")
	var high=body+Vector3.UP*.39
	check(actor.impact(high+Vector3.LEFT*3.,high+Vector3.RIGHT,.0)==null,"freier Raum")

func register_arrivals():
	b.pos=Vector2(7.23,-2.14)
	b.grounded=true
	var prior=s.snapshot().duplicate(true)
	var start=s.book.size()
	var accepted=[]
	var index=0
	for i in 3:
		if l.admitted(s,i):accepted.append(i)
		else:index=i
	check(accepted.size()==2 and l.status(s,index)=="Abgewiesen","Zutritte am Tor")
	check(l.ready(s)==2 and l.nearby(s),"am Tresen")
	for i in accepted:l.stage[i]=l.REGISTER
	check(not l.confirm(s) and l.ready(s)==0 and s.book.size()==start,"niemand zu früh eintragen")
	l.stage[accepted[1]]=l.ACROSS
	check(l.status(s,accepted[1])=="Angekommen" and l.ready(s)==1,"während der Anmeldung")
	check(s.prompt()[0]=="empfang","Interaktion")
	g.key_press(KEY_E)
	check(g.display_mode=="empfang","Besuchsliste")
	g.key_press(KEY_E)
	check(g.display_mode=="spiel" and l.ready(s)==0 and s.book.size()==start+1,"Ankunft dokumentiert")
	var v=s.visits[accepted[1]]
	check(s.book[-1][1].contains(v.name) and s.book[-1][1].contains(v.pass),"Name und Nummer")
	check(not l.confirm(s) and l.status(s,accepted[1])=="Protokolliert","keine Doppelung")
	l.stage[accepted[0]]=l.REST
	check(s.resume(s.snapshot().duplicate(true)) and l.ready(s)==1 and l.confirmed[accepted[1]],"Liste laden")
	g.key_press(KEY_E)
	g.command("close")
	check(g.display_mode=="spiel" and l.ready(s)==1,"ohne Bestätigung schließen")
	g.key_press(KEY_E)
	g.key_press(KEY_ENTER)
	check(g.display_mode=="spiel" and l.ready(s)==0 and s.book.size()==start+2,"zweite Ankunft")
	for i in 3:check(l.confirmed[i]==(i!=index),"Richtiger Status")
	check(s.resume(prior) and l.ready(s)==2,"vorheriges Wachbuch")
	b.pos=Vector2(7.,.38)
	check(not l.nearby(s) and not l.confirm(s),"außerhalb")
	b.pos=Vector2(7.23,-2.14)
	s.free_mode=true
	check(not l.confirm(s) and start==s.book.size(),"keine Änderung im freien Spiel")
	s.free_mode=false
