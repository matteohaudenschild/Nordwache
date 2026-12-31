extends RefCounted
# Frontal ausgeleuchtete Draufsicht auf eine Kopie des tatsächlichen
# Fahrzeugs. Die Weltbeleuchtung im Einsatz bleibt unverändert.
const CENTER=Vector2(512.,447.)
const RECT=Rect2(390.,256.,244.,382.)
const METRES=5.28
const PPM=382./METRES
var screen:SubViewport
var body:MeshInstance3D
var tyres:Array=[]
var confirm:=false

func release():
	confirm=false
	if not screen:return
	screen.queue_free()
	screen=null
	body=null
	tyres.clear()

func create(ui):
	screen=SubViewport.new()
	screen.size=Vector2i(732,1146)
	screen.render_target_update_mode=SubViewport.UPDATE_DISABLED
	screen.transparent_bg=true
	screen.own_world_3d=true
	ui.add_child(screen)
	var lens=Camera3D.new()
	lens.projection=Camera3D.PROJECTION_ORTHOGONAL
	lens.size=METRES
	lens.position=Vector3(.0,7.,.0)
	lens.rotation.x=-PI*.5
	lens.far=12.
	var studio=Environment.new()
	studio.background_mode=Environment.BG_COLOR
	studio.background_color=Color("102532")
	studio.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	studio.ambient_light_color=Color("dae9fc")
	studio.ambient_light_energy=.517
	lens.environment=studio
	screen.add_child(lens)
	lens.current=true
	for i in 2:
		var lamp=DirectionalLight3D.new()
		lamp.rotation=Vector3(-.698 if i==0 else -.613,-.77 if i==0 else 2.338,0.)
		lamp.light_energy=.961 if i==0 else .414
		lamp.light_color=Color("fff1df") if i==0 else Color("acd8ff")
		screen.add_child(lamp)
	body=MeshInstance3D.new()
	screen.add_child(body)
	for i in 4:
		var tyre=MeshInstance3D.new()
		screen.add_child(tyre)
		tyres.append(tyre)

func picture(ui):
	if not screen:create(ui)
	var b=ui.b
	body.mesh=b.body.mesh
	var paint=b.traffic.active.finish
	var mat=paint.body.duplicate()
	mat.set_shader_parameter("spaet",.03)
	mat.set_shader_parameter("regen",.0)
	mat.set_shader_parameter("blinker",.0)
	mat.set_shader_parameter("bremsen",.0)
	body.set_surface_override_material(0,mat)
	if paint.window:body.set_surface_override_material(1,paint.window)
	for i in 4:
		tyres[i].mesh=b.wheels[i].mesh
		tyres[i].transform=b.wheels[i].transform
		tyres[i].set_instance_shader_parameter("achse",b.wheels[i].get_instance_shader_parameter("achse"))
	screen.render_target_update_mode=SubViewport.UPDATE_ONCE

func number(value:float)->String:
	return ("%.2f"%value).replace(".",",")

func draw_tyre(u,i:int,p):
	var h:Vector3=p.anchors[i]
	var pos=CENTER+Vector2(h.x,h.z)*PPM
	var right=i>=2
	var x=645. if right else 232.
	var y=pos.y-48.
	var loss=p.damage[i]>.0
	var color=u.CORAL if loss else u.TURQ
	u.card(x,y,147,97,Color("242733") if loss else Color("0d202d"),7,Color("91454c") if loss else Color("35505f"))
	u.txt(p.POSITION[i],x+13,y+9,17,u.LIGHT,u.SEMI)
	u.txt(number(p.bar(i)),x+12,y+27,35,color,u.TITLE)
	u.txt("bar",x+85,y+39,17,u.LIGHT,u.MONO)
	u.txt("Soll "+number(p.nominal[i%2]),x+13,y+68,15,u.DIM,u.MONO)
	var tab=Vector2(x if right else x+147,pos.y)
	u.line(tab,pos,u.ink(color,.70),1.6)
	u.draw_circle(pos,9.,u.INK,true,-1,true)
	u.draw_circle(pos,6.,color,true,-1,true)
	u.draw_circle(tab,3.,color,true,-1,true)

func draw_vehicle(u,c):
	u.card(209,256,606,382,Color("102735"),9,u.EDGE)
	for j in 17:
		var x=CENTER.x+(j-8)*34.
		u.line(Vector2(x,265),Vector2(x,629),Color("8babbe12"),1.)
	for j in 11:
		var y=CENTER.y+(j-5)*34.
		u.line(Vector2(218,y),Vector2(806,y),Color("8babbe12"),1.)
	u.card(446,302,132,305,Color("02132168"),39)
	if screen:u.draw_texture_rect(screen.get_texture(),RECT,false)
	for i in 4:
		var a:Vector2=c.finish.front if i<2 else c.finish.rear
		var loc=CENTER+Vector2(-a.x if i%2==0 else a.x,a.y)*PPM
		var color=u.TURQ if c.finish.condition[i]>=.999 else u.CORAL
		var mark=loc+Vector2(0.,-13 if i<2 else 13)
		u.card(mark.x-12,mark.y-4,24,8,u.INK,3)
		u.card(mark.x-10,mark.y-2,20,4,color,2)
	for i in 4:draw_tyre(u,i,c.tyres)

func draw(u):
	var s=u.s
	var b=u.b
	var c=s.traffic.active
	var file=s.inspection
	var reason=file.block(b)
	var noted=file.report==file.entry(c)
	var damaged=file.needs(c)
	var pressure=c.tyres.broken()
	var count=file.defects(c)
	var repair=file.duration(c)
	u.txt("Fahrzeugkontrolle",210,175,45,u.WHITE,u.TITLE)
	u.endtxt(c.finish.registration,1225,188,28,u.TURQ,u.MONO)
	draw_vehicle(u,c)
	var x=844.
	u.txt(s.traffic.LABEL[b.car_key],x,255,36,u.WHITE,u.TITLE)
	var status="FAHRBEREIT"
	var color=u.TURQ
	if pressure>0 or count>0:
		status="REPARATUR NÖTIG"
		color=u.CORAL
	elif damaged:
		status="LACKSCHADEN"
		color=u.YELLOW
	u.status_dot(x+6,317,color)
	u.txt(status,x+23,305,17,color,u.MONO)
	u.rule(x,347,380)
	var short=["VL","VR","HL","HR"]
	var lamps=[]
	for i in 4:
		if c.finish.condition[i]<.999:lamps.append(short[i])
	var lamp_label="In Ordnung"
	if count==1:lamp_label=["Vorn links","Vorn rechts","Hinten links","Hinten rechts"][short.find(lamps[0])]
	elif count>=2:lamp_label=" / ".join(lamps)
	var text=[
		["Reifen","In Ordnung" if pressure==0 else str(pressure)+" undicht",pressure>0],
		["Licht",lamp_label,count>0],
		["Karosserie","Intakt" if c.finish.dents.is_empty() else "Beschädigt",not c.finish.dents.is_empty()]]
	for i in 3:
		var y=363+53*i
		var row=text[i]
		u.txt(row[0],x,y,21,u.LIGHT,u.SEMI)
		u.endtxt(row[1],1222,y,20,(u.YELLOW if i==2 else u.CORAL) if row[2] else u.WHITE,u.SEMI)
		u.rule(x,y+38,380)
	var hint=reason
	if hint=="":
		if confirm:hint="Wagen instand setzen? Der Befund kommt ins Wachbuch. Es vergehen %d Spielminuten."%repair
		elif file.message!="":hint=file.message
		elif pressure>0:hint="Druckverlust "+(c.tyres.POSITION[c.tyres.worst()].to_lower() if pressure==1 else "an mehreren Rädern")+". Ruf vor der Weiterfahrt die Pannenhilfe."
		elif count>0:hint="Die roten Striche an Front und Heck markieren beschädigte Leuchten."
		elif damaged:hint="Die Beleuchtung und der Reifendruck sind in Ordnung. Halte den Schaden im Wachbuch fest."
		elif noted:hint="Die letzte Prüfung ist im Wachbuch vermerkt."
		else:hint="Vergleiche die Drücke mit den Sollwerten und vermerke die Prüfung im Wachbuch."
	u.para(hint,x,529,381,20,u.YELLOW if confirm or reason!="" else u.LIGHT,u.NORMAL,1.24)
	u.rule(209,654,1016)
	u.icon("clock",222,699,11,u.DIM)
	u.txt(s.clock_text(),246,685,19,u.LIGHT,u.MONO)
	if confirm:
		u.btn("cancel_repair","Zurück",633,673,211,52,"plain","back",20)
		u.btn("do_repair","Reparieren · %d min"%repair,858,673,367,52,"solid","check",20)
	elif reason!="":
		u.btn("back_vehicle","Zurück",961,673,264,52,"plain","back",20)
	else:
		if noted:u.btn("show_report","Wachbuch lesen",644,673,270,52,"plain","book",20)
		else:u.btn("check_vehicle","Prüfung eintragen",644,673,270,52,"plain" if damaged else "solid","book",20)
		if damaged:u.btn("repair","Pannenhilfe",929,673,296,52,"solid","settings",20)
		else:u.btn("back_vehicle","Zurück",929,673,296,52,"plain","back",20)
