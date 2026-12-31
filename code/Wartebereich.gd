extends RefCounted

# Die Freigabe am Tor bleibt Teil der Schicht. Danach gehen die Gäste
# selbständig zur Anmeldung und erst durch den Windfang, bevor sie abbiegen.
enum {WAY,ARRIVE,REGISTER,ACROSS,AISLE,TURN,STEP,BEND,REST}
const DESK=Vector2(7.02,-2.36)
const STAFF=Vector2(7.558,-4.818)
const AT_SEAT=13.036
const ROWS=[-2.031,-3.915]
const MODEL=preload("res://code/Figur.gd")
const LIGHT=4096
var clerk
var stage=[WAY,WAY,WAY]
var clock=[.0,.0,.0]
var lights=[]
var confirmed=[false,false,false]

func setup(s):
	clerk=MODEL.new()
	s.add_child(clerk)
	clerk.style=10
	clerk.build(s.k,5,STAFF,-.203)
	clerk.prepare_outfit()
	for x in [6.92,11.882]:
		var lamp=OmniLight3D.new()
		s.k.add_child(lamp)
		lamp.position=Vector3(x,2.875,-2.68 if x<8. else -2.943)
		lamp.light_cull_mask=LIGHT
		lamp.omni_range=5.283
		lamp.light_color=Color("ffead0")
		lamp.omni_attenuation=1.36
		lamp.light_energy=2.27
		lamp.light_specular=.49
		lights.append(lamp)
	for actor in [clerk]+s.visitors:
		actor.outfit.actor.layers|=LIGHT
		if actor.outfit.badge:actor.outfit.badge.get_child(0).layers|=LIGHT

func clear():
	stage.fill(WAY)
	clock.fill(.0)
	confirmed.fill(false)
	clerk.rotation.y=-.203

# Keine künstlichen Querverbindungen durch das Glas oder durch den Tresen.
# Ist der Weg belegt, hält der Gast an. Wer schon zu dicht steht, darf sich
# entfernen, ohne mit dem Gegenüber in einer Warteschleife hängen zu bleiben.
func blocked(s,model,point:Vector2)->bool:
	var p:Vector2=model.flat()
	if not s.b.driving:
		var d=point.distance_squared_to(s.b.pos)
		if d<.319 and d<p.distance_squared_to(s.b.pos):return true
	for actor in s.visitors:
		if actor==model or not actor.visible or actor.dead:continue
		var d=point.distance_squared_to(actor.flat())
		if d<.433 and d<p.distance_squared_to(actor.flat()):return true
	return false

func move(s,actor,target:Vector2,v:float,dt:float)->bool:
	var p:Vector2=actor.flat()
	var step=p.move_toward(target,dt*absf(v))
	if blocked(s,actor,step):
		actor.update(dt)
		return false
	if v>0.:
		actor.face(target,dt)
	else:
		actor.face(p+Vector2.LEFT,dt)
	actor.set_flat(step)
	actor.update(dt,p.distance_to(step)*signf(v))
	return step==target

func turn(i:int,phase:int):
	stage[i]=phase
	clock[i]=.0

func guide(s,i:int,actor,n:int,dt:float):
	var pos:Vector2=actor.flat()
	var row:float=ROWS[mini(n,1)]
	actor.visible=true
	if pos.x< -100.:
		seat(actor,n)
		turn(i,REST)
	clock[i]+=dt
	match stage[i]:
		WAY:
			if actor.flat().y<1.918 or move(s,actor,Vector2(7.03,1.82),1.52,dt):turn(i,ARRIVE)
		ARRIVE:
			if move(s,actor,DESK,1.37,dt):turn(i,REGISTER)
		REGISTER:
			actor.face(STAFF,dt)
			actor.update(dt,.0,.42*smoothstep(.15,.55,clock[i])*(1.-smoothstep(.97,1.38,clock[i])))
			if clock[i]>=2.48:turn(i,ACROSS)
		ACROSS:
			if n>=ROWS.size():
				if move(s,actor,Vector2(4.175,-2.397),1.09,dt):turn(i,REST)
			elif move(s,actor,Vector2(10.49,-2.337),1.203,dt):turn(i,AISLE)
		AISLE:
			if move(s,actor,Vector2(12.365,row),1.18,dt):turn(i,TURN)
		TURN:
			var yaw=lerp_angle(PI*.5,-PI*.5,smoothstep(.0,.795,clock[i]))
			actor.rotation.y=lerp_angle(actor.rotation.y,yaw,1.-exp(-dt*17.))
			actor.update(dt)
			if clock[i]>=.923:turn(i,STEP)
		STEP:
			if move(s,actor,Vector2(AT_SEAT,row),-.719,dt):turn(i,BEND)
		BEND:
			actor.sitting=smoothstep(.197,1.293,clock[i])
			actor.update(dt)
			if clock[i]>=1.293:
				seat(actor,n)
				turn(i,REST)
		REST:
			if n>=ROWS.size():actor.face(STAFF,dt)
			actor.update(dt)

func seat(actor,n:int):
	if n>=ROWS.size():actor.set_flat(Vector2(4.175,-2.397))
	else:
		actor.set_flat(Vector2(AT_SEAT,ROWS[n]))
		actor.rotation.y=-PI*.5
		actor.sitting=1.
	actor.visible=true
	actor.stride=.0
	actor.last_pose=-1.

func reception(s,dt:float):
	var proximity:Vector2=s.b.where()
	var d=proximity.distance_squared_to(STAFF)
	for lamp in lights:
		if lamp.visible!=(d<441.):lamp.visible=d<441.
	if clerk.dead or d>841.:return
	var focus=proximity if d<14.44 and proximity.y>STAFF.y else DESK
	var salute=.0
	for i in 3:
		if stage[i]==REGISTER and not s.free_mode:
			focus=DESK
			salute=.34*smoothstep(.0,.43,clock[i])*(1.-smoothstep(.878,1.38,clock[i]))
	clerk.face(focus,dt)
	clerk.update(dt,.0,salute)

func positions(s):
	if s.b.driving or s.free_mode:return
	if not clerk.dead:s.b.dynamic_boxes.append(Rect2(STAFF-Vector2(.192,.156),Vector2(.384,.312)))
	for i in mini(s.guest_index,s.visits.size()):
		var visitor=s.visitors[s.visits[i].typ-1]
		if not visitor.visible or visitor.dead:continue
		var pos:Vector2=visitor.flat()
		if pos.distance_squared_to(s.b.pos)<8.:
			s.b.dynamic_boxes.append(Rect2(pos-Vector2(.164,.16),Vector2(.328,.32)))

func snapshot(s)->Array:
	var result=[]
	for i in mini(s.guest_index,s.visits.size()):
		var v=s.visits[i]
		if not s.discrepancy(v).is_empty():continue
		var model=s.visitors[v.typ-1]
		var point:Vector2=model.flat()
		if point.x< -100.:continue
		result.append([i,stage[i],clock[i],point,model.rotation.y,model.gait,model.stride,confirmed[i]])
	return result

func valid(entry:Variant,i:int)->bool:
	if not entry is Array or entry.size()!=8 or entry[0]!=i:return false
	if not entry[1] is int or entry[1]<WAY or entry[1]>REST:return false
	for j in [2,4,5,6]:
		if not entry[j] is float or not is_finite(entry[j]):return false
	if not entry[3] is Vector2 or not entry[3].is_finite() or not entry[7] is bool:return false
	if entry[2]<.0 or entry[6]<.0 or entry[6]>1. or absf(entry[4])>TAU*2. or absf(entry[5])>1.e6:return false
	if not Rect2(3.9,-4.2,9.3,9.87).has_point(entry[3]):return false
	return true

func resume(s,data):
	var count=0
	for i in mini(s.guest_index,s.visits.size()):
		var v=s.visits[i]
		if not s.discrepancy(v).is_empty():continue
		var actor=s.visitors[v.typ-1]
		var list=data.get("empfang")
		var entry=list[count] if list is Array and list.size()>count else null
		if valid(entry,i):
			stage[i]=entry[1]
			clock[i]=entry[2]
			confirmed[i]=entry[7]
			actor.set_flat(entry[3])
			actor.rotation.y=entry[4]
			actor.gait=entry[5]
			actor.stride=entry[6]
			if stage[i]==BEND:actor.sitting=smoothstep(.197,1.293,clock[i])
			actor.visible=true
		else:turn(i,REST)
		if stage[i]==REST:seat(actor,count)
		actor.lod(s.b.where())
		actor.last_pose=-1.
		actor.rig()
		count+=1

# Bei Ständen vor dem Ausbau war der Empfang teilweise leer. Den kürzesten
# freien Weg auf derselben Seite der Glasfassade suchen. Bestehende freie
# Standpunkte bleiben exakt erhalten.
func legacy(b):
	var p:Vector2=b.pos
	if not Rect2(1.11,-6.27,13.87,6.83).has_point(p) or b.space(p,.282):return
	for step in range(1,43):
		for i in 48:
			var pt=p+Vector2.from_angle(i*TAU/48.)*(step*.057)
			if p.y<-.01 and pt.y>.0 or p.y>.0 and pt.y<-.01:continue
			if pt.y<=.0 and not Rect2(1.934,-5.641,12.41,5.641).has_point(pt):continue
			if b.space(pt,.291):
				b.pos=pt
				return

# An der Anmeldung dürfen nur Ankünfte bestätigt werden, die tatsächlich
# sowohl am Tor als auch am Tresen erfasst wurden.
func nearby(s)->bool:
	return not s.b.driving and not clerk.dead and Rect2(4.385,-3.067,5.232,1.635).has_point(s.b.pos)

func admitted(s,i:int)->bool:
	return i<s.guest_index and s.discrepancy(s.visits[i]).is_empty()

func arrived(s,i:int)->bool:
	return admitted(s,i) and stage[i]>=ACROSS

func ready(s)->int:
	var count=0
	for i in s.visits.size():
		if arrived(s,i) and not confirmed[i]:count+=1
	return count

func status(s,i:int)->String:
	if i>s.guest_index:return "Erwartet"
	if i==s.guest_index:
		if s.duty==1:
			if s.phase=="reject":return "Abgewiesen"
			if s.phase in ["approved","enter","close"]:return "Einlass"
			return "Am Tor"
		return "Erwartet"
	if not admitted(s,i):return "Abgewiesen"
	if confirmed[i]:return "Protokolliert"
	if stage[i]<REGISTER:return "Unterwegs"
	if stage[i]==REGISTER:return "Am Tresen"
	return "Angekommen"

func confirm(s)->bool:
	if not nearby(s) or s.free_mode:return false
	var count=0
	for i in s.visits.size():
		if not arrived(s,i) or confirmed[i]:continue
		confirmed[i]=true
		s.record("Empfang · "+s.visits[i].name+" mit "+s.visits[i].pass+" übernommen")
		count+=1
	if count==0:return false
	s.notice.emit("Eine Ankunft im Wachbuch vermerkt" if count==1 else "%d Ankünfte im Wachbuch vermerkt"%count,"ok")
	s.tone.emit("ok")
	s.checkpoint.emit()
	return true
