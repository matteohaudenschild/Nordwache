extends Control
# Oberfläche auf einem Gestaltungsraster von 1440 × 810. Alle Eingaben werden
# in dieselben Koordinaten umgerechnet, auch in Ultrawide- und 4:3-Fenstern.
const NORMAL=preload("res://fonts/Barlow-Regular.ttf")
const SEMI=preload("res://fonts/Barlow-SemiBold.ttf")
const BOLD=preload("res://fonts/Barlow-ExtraBold.ttf")
const TITLE=preload("res://fonts/BarlowCondensed-Bold.ttf")
const MONO=preload("res://fonts/IBMPlexMono-Medium.ttf")
const LOGO=preload("res://art/logo.png")
const PORTRAIT=preload("res://code/Abzeichen.gd").VISITORS
const ARRIVAL=[preload("res://art/eingang1.png"),preload("res://art/eingang2.png"),preload("res://art/eingang3.png")]
const WHITE=Color("f4f6f1")
const LIGHT=Color("cedddf")
const DIM=Color("99afb8")
const TURQ=Color("62e4cd")
const PETROL=Color("005b68")
const YELLOW=Color("ffcb73")
const CORAL=Color("ff7771")
const INK=Color("081722")
const SURFACE=Color("102633")
const EDGE=Color("29414e")
const SCRIM=Color("04111daf")
const SOFT=Color("0a1c29ed")
const TRANSPARENT=Color(0,0,0,0)
const MID=Vector2(720,405)
signal chosen(id:String)
var g
var b
var s
var fleet=preload("res://code/Pruefbild.gd").new()
var ui:="menu"
var buttons: Array=[]
var focus:=-1
var pad_help:=false
var hovered:=""
var cursor:=Vector2(-1,-1)
var ratio:=1.
var shift:=Vector2.ZERO
var area:=Rect2(0,0,1440,810)
var gradient:GradientTexture2D
var edge_gradient:GradientTexture2D
var map_visible:=true
var msec:=0.
var btn_t:=0.
var book_scroll:=0
var state_start:=0.
var intro:=0.
var note_kind:=""
var note:=""
var note_until:=0.
var note_start:=0.
var note_time:=0.
var hint_state:=[]
var boxes:Dictionary={}
var graphics:Dictionary={}
var generated_pin:=""
var pinned:Vector2
var minimap=preload("res://code/Stadtplan.gd").new()
var all_city:=true
const MAP_BOX=Rect2(230,185,534,534)
const CITY_SCALE=534./512.
var marker=preload("res://code/Zeiger.gd").new()
var own=preload("res://code/Zeiger.gd").new()
var previous=[]
var timer_tick:=0.
var active_toast:=false

func build(game):
	g=game
	add_child(minimap)
	minimap.build(game)
	minimap.visible=false
	add_child(marker)
	add_child(own)
	marker.visible=false
	own.player=true
	own.visible=false
	b=g.b
	s=g.s
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	gradient=GradientTexture2D.new()
	gradient.gradient=Gradient.new()
	gradient.width=512
	gradient.height=8
	gradient.fill_from=Vector2.ZERO
	gradient.fill_to=Vector2.RIGHT
	gradient.gradient.offsets=PackedFloat32Array([0.,.20,.315,.442,.60,.83,1.])
	gradient.gradient.colors=PackedColorArray([Color("05141dfc"),Color("061826f6"),Color("071726e6"),Color("06192bb1"),Color("06192b32"),Color("06182a05"),Color("0615230b")])
	edge_gradient=GradientTexture2D.new()
	edge_gradient.gradient=Gradient.new()
	edge_gradient.width=8
	edge_gradient.height=256
	edge_gradient.fill_from=Vector2.ZERO
	edge_gradient.fill_to=Vector2.DOWN
	edge_gradient.gradient.offsets=PackedFloat32Array([0.,.16,.68,.85,1.])
	edge_gradient.gradient.colors=PackedColorArray([Color("0414234c"),TRANSPARENT,TRANSPARENT,Color("06192927"),Color("031323bd")])

func change(key:String):
	if key=="wagen":
		fleet.confirm=false
		s.inspection.message=""
		fleet.picture(self)
	elif ui=="wagen":fleet.release()
	if key=="karte" and ui!="karte":all_city=s.free_mode or not detail_possible()
	ui=key
	minimap.visible=false
	previous.clear()
	marker.visible=false
	own.visible=false
	buttons.clear()
	focus=-1
	hovered=""
	state_start=msec
	book_scroll=0
	queue_redraw()

func current_action() -> Array:
	return [s.duty,s.phase,s.guest_index,b.driving,s.small_open,s.big_open,s.drive_i]

func notify(message:String,kind:String):
	if kind=="info":hint_state=current_action()
	note=message
	note_kind=kind
	note_time=7.1 if kind=="funk" else 4.65
	note_start=msec
	note_until=msec+note_time
	queue_redraw()

func update(dt:float):
	msec+=dt
	if ui!="spiel" and ui!="cctv" and ui!="report":
		note_until+=dt
	if note_kind=="info" and note_until>msec and hint_state!=current_action():
		note_until=0.
	var shown:=note_until>msec and note!=""
	if shown!=active_toast:
		active_toast=shown
		queue_redraw()
	if ui=="spiel":
		var target:Vector2=s.destination()
		target_marker(b.camera,target)
		minimap.visible=map_visible and not (b.driving and b.cockpit and (g.navigator.show_map or b.car_key!="dienst") and b.motor.gear>=0)
		if minimap.visible:
			minimap.position=shift+Vector2(35.,541.)*ratio
			minimap.scale=Vector2.ONE*ratio
			minimap.pan(target)
			own.visible=true
			own.position=shift+Vector2(144.,541.+218*.935*.5)*ratio
			own.rotation=-b.car_angle if b.driving else -b.yaw
			own.scale=Vector2.ONE*ratio
		else:own.visible=false
		var token=[s.duty,s.phase,s.guest_index,s.scans.count(true),s.clock_text(),s.day,s.score,s.small_open,s.big_open,s.drive_i,s.prompt(),target,b.driving,b.cockpit,b.pad.preferred,b.stopped(),b.boarding.waiting(b) if b.driving else false,g.navigator.show_map,b.indicators.active,b.indicators.blind,minimap.visible,b.torch_on,b.lights,b.handbrake,b.motor.gear,b.car_key,b.motor.tyres.alarm,roundi(b.speed*3.6),b.auto_stop>0.,s.outside(),s.in_booth(),s.van_blocked,s.ort() if s.free_mode else "",s.objective() if s.free_mode else "",g.kit.tool,g.kit.bullets,g.kit.loading>0.,b.zoom,Engine.get_frames_per_second() if g.show_fps else 0,g.performance.step if g.show_fps else 0]
		if token!=previous or s.scanning or g.kit.loading>0.:
			previous=token
			queue_redraw()

func mouse_move(p:Vector2):
	cursor=(p-shift)/ratio
	focus=-1
	hovered=target_at(cursor)
	queue_redraw()

func target_at(p:Vector2) -> String:
	for a in buttons:
		if a[1].has_point(p):return a[0]
	return ""

func click(p:Vector2):
	mouse_move(p)
	if hovered!="":chosen.emit(hovered)
	elif ui=="karte" and s.free_mode and all_city and MAP_BOX.has_point(cursor):
		var spot=(cursor-MAP_BOX.position)/CITY_SCALE-minimap.ORIGIN
		var point=s.reachable_pin(spot)
		if point!=s.HIDE:
			s.navigate(point)
			g.effect("klick")
			queue_redraw()

func nav(direction:int):
	if buttons.is_empty():return
	focus=posmod(focus+direction,buttons.size()) if focus>=0 else (0 if direction>0 else buttons.size()-1)
	hovered=buttons[focus][0]
	queue_redraw()

func accept():
	if focus>=0 and focus<buttons.size():chosen.emit(buttons[focus][0])

func ink(c:Color,a:float) -> Color:
	return Color(c.r,c.g,c.b,a)

func card(x:float,y:float,w:float,h:float,col:Color,r:=0,outline:=TRANSPARENT):
	var rect:=Rect2(x,y,w,h)
	if w<=0. or h<=0.:return
	if r<=0:
		draw_rect(rect,col)
		if outline.a>0:draw_rect(rect,outline,false,1.)
		return
	var key:=col.to_html()+str(r)+outline.to_html()
	if key not in boxes:
		var style:=StyleBoxFlat.new()
		style.bg_color=col
		style.set_corner_radius_all(r)
		style.corner_detail=5
		if outline.a>0:
			style.border_color=outline
			style.set_border_width_all(1)
		boxes[key]=style
	draw_style_box(boxes[key],rect)

func rule(x:float,y:float,w:float,c:=EDGE):
	draw_line(Vector2(x,y),Vector2(x+w,y),c,1.,true)

func line(a:Vector2,z:Vector2,c:Color,width:=2.):
	draw_line(a,z,c,width,true)

func txt(value:String,x:float,y:float,sz:=22,color:=WHITE,font:Font=SEMI,width:=-1.,align:=HORIZONTAL_ALIGNMENT_LEFT):
	var baseline:float=y+float(font.get_ascent(sz))
	draw_string(font,Vector2(roundf(x),roundf(baseline)),value,align,width,sz,color)

func middle(value:String,x:float,y:float,sz:=22,color:=WHITE,font:Font=SEMI):
	var width=font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x
	txt(value,x-width*.5,y,sz,color,font)

func endtxt(value:String,x:float,y:float,sz:=22,color:=WHITE,font:Font=SEMI):
	txt(value,x-font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x,y,sz,color,font)

func lines_for(value:String,w:float,sz:int,font:Font) -> PackedStringArray:
	var rows:=PackedStringArray()
	var current:=""
	for word in value.split(" "):
		var future:String=current+" "+word if current!="" else word
		if font.get_string_size(future,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x>w and current!="":
			rows.append(current)
			current=word
		else:current=future
	rows.append(current)
	return rows

func para(value:String,x:float,y:float,w:float,sz:=22,color:=LIGHT,font:Font=NORMAL,spacing:=1.26) -> float:
	for row in lines_for(value,w,sz,font):
		txt(row,x,y,sz,color,font)
		y+=float(sz)*spacing
	return y

func emblem(x:float,y:float,w:float):
	draw_texture_rect(LOGO,Rect2(x,y,w,w*.421875),false)

func shape(p:Vector2,pts:Array,r:float,c:Color,width:float):
	var verts:=PackedVector2Array()
	for i in range(0,pts.size(),2):
		verts.append(p+Vector2(pts[i],pts[i+1])*r)
	draw_polyline(verts,c,width,true)

func icon(name:String,x:float,y:float,r:=12.,col:=WHITE,weight:=2.1):
	var p=Vector2(x,y)
	match name:
		"arrow":
			shape(p,[-.93,0,.92,0],r,col,weight)
			shape(p,[.22,-.68,.92,0,.22,.68],r,col,weight)
		"back":
			shape(p,[.94,0,-.8,0],r,col,weight)
			shape(p,[-.1,-.68,-.83,0,-.1,.68],r,col,weight)
		"close":
			shape(p,[-.71,-.71,.71,.71],r,col,weight)
			shape(p,[-.71,.71,.71,-.71],r,col,weight)
		"flag":
			shape(p,[-.6,.95,-.6,-.9,.86,-.9,.5,-.35,.86,.24,-.6,.24],r,col,weight)
		"pin":
			draw_arc(p-Vector2(0,.27*r),.67*r,2.50,6.91,24,col,weight,true)
			shape(p,[-.542,.112,0,.963,.544,.112],r,col,weight)
			draw_circle(p-Vector2(0,.27*r),.209*r,col,true,-1,true)
		"check":
			shape(p,[-.83,-.06,-.27,.52,.86,-.62],r,col,weight)
		"clock":
			draw_arc(p,r*.827,0,TAU,32,col,weight,true)
			shape(p,[0,-.49,0,0,.388,.253],r,col,weight)
		"shield":
			shape(p,[0,-.94,.76,-.68,.76,-.07,.62,.334,0,.945,-.62,.334,-.76,-.07,-.76,-.68,0,-.94],r,col,weight)
			shape(p,[-.362,-.06,-.126,.196,.359,-.292],r,col,weight)
		"sun":
			draw_arc(p,.45*r,0,TAU,18,col,weight,true)
			for i in 8:line(p+Vector2.RIGHT.rotated(i*TAU/8)*r*.69,p+Vector2.RIGHT.rotated(i*TAU/8)*r,col,weight)
		"moon":
			draw_arc(p,r*.819,.289,4.617,30,col,weight,true)
			shape(p,[-.08,-.816,-.34,-.463,-.307,-.041,-.056,.301,.468,.378,.783,.234],r,col,weight)
		"walk":
			draw_circle(p+Vector2(.23,-.76)*r,.193*r,col,true,-1,true)
			shape(p,[-.761,-.08,-.54,-.411,.038,-.415,-.143,.161,-.6,.895],r,col,weight)
			shape(p,[-.143,.16,.368,.439,.54,.928],r,col,weight)
			shape(p,[.017,-.417,.383,-.075,.73,-.081],r,col,weight)
		"settings":
			for j in 3:
				var sy=y+(j-1)*r*.63
				line(Vector2(x-r*.89,sy),Vector2(x+r*.89,sy),col,weight)
				draw_circle(Vector2(x+r*(.384 if j==1 else -.4),sy),.197*r,col,true,-1,true)
		"download":
			shape(p,[0,-.95,0,.26],r,col,weight)
			shape(p,[-.49,-.16,0,.34,.49,-.16],r,col,weight)
			shape(p,[-.86,.34,-.86,.88,.86,.88,.86,.34],r,col,weight)
		"power":
			draw_arc(p,.81*r,-.99,4.1,26,col,weight,true)
			line(Vector2(x,y-r*.945),Vector2(x,y+.13*r),col,weight)
		"map":
			shape(p,[-.922,-.65,-.328,-.857,.32,-.624,.908,-.857,.908,.674,.32,.852,-.328,.662,-.922,.878,-.922,-.65],r,col,weight)
			shape(p,[-.328,-.853,-.328,.66],r,col,weight)
			shape(p,[.32,-.624,.32,.852],r,col,weight)
		"radio":
			for j in [-1,1]:
				for d in [.55,.94]:
					draw_arc(p,r*d,(PI if j==-1 else 0.)-.84,(PI if j==-1 else 0.)+.84,14,col,weight,true)
			draw_circle(p,r*.166,col,true,-1,true)
		"car":
			shape(p,[-.89,.51,-.89,-.11,-.68,-.29,-.47,-.74,.47,-.74,.68,-.29,.89,-.11,.89,.51,-.89,.51],r,col,weight)
			shape(p,[-.67,-.29,.67,-.29],r,col,weight)
			for j in [-1,1]:
				draw_circle(p+Vector2(j*.56,.11)*r,r*.14,col,true,-1,true)
				shape(p,[.67*j,.5,.67*j,.79],r,col,weight*1.7)
		"book":
			shape(p,[-.735,-.893,.682,-.893,.682,.859,-.735,.859,-.735,-.893],r,col,weight)
			shape(p,[-.428,-.345,.327,-.345],r,col,weight)
			shape(p,[-.428,.039,.327,.039],r,col,weight)
		"info":
			draw_arc(p,r*.857,0,TAU,28,col,weight,true)
			draw_circle(p+Vector2(0,-.396*r),.103*r,col,true,-1,true)
			shape(p,[0,-.12,0,.474],r,col,weight)
		"plus":
			shape(p,[-.67,0,.67,0],r,col,weight)
			shape(p,[0,-.67,0,.67],r,col,weight)
		"minus":shape(p,[-.67,0,.67,0],r,col,weight)
		"camera":
			shape(p,[-.931,-.535,.35,-.535,.35,.535,-.931,.535,-.931,-.535],r,col,weight)
			shape(p,[.35,-.128,.924,-.496,.924,.496,.35,.128],r,col,weight)
		"help":
			draw_arc(p,r*.864,0,TAU,26,col,weight,true)
			draw_arc(p-Vector2(0,.239*r),r*.249,3.54,7.88,16,col,weight,true)
			shape(p,[0,0,0,.171],r,col,weight)
			draw_circle(p+Vector2(0,.437*r),r*.094,col)

func register(id:String,x:float,y:float,w:float,h:float) -> bool:
	buttons.append([id,Rect2(x,y,w,h)])
	return hovered==id

func btn(id:String,label:String,x:float,y:float,w:float,h:=56.,style:="plain",sym:="",font_size:=22):
	var hot:=register(id,x,y,w,h)
	var fill=Color("20404e") if hot else Color("162e3c")
	var border=Color("628291") if hot else Color("3c5664")
	var color=WHITE
	if style=="solid":
		fill=Color("a1f5e1") if hot else TURQ
		color=INK
		border=TRANSPARENT
	elif style=="alert":
		fill=Color("7c3337") if hot else Color("40262e")
		border=Color("bc5f65")
		color=Color("ffbbaf")
	elif style=="ghost":
		fill=Color("192f3dbf") if hot else TRANSPARENT
		border=TRANSPARENT
		color=TURQ if hot else LIGHT
	elif style=="select":
		fill=Color("143f46")
		color=TURQ
		border=TURQ
	elif style=="glass":
		fill=Color("214550e6") if hot else Color("0d2634ce")
		border=Color("668694") if hot else Color("48636d")
	if focus>=0 and hot:border=WHITE
	card(x,y,w,h,fill,7,border)
	var center_x:=x+w*.5
	var center_y:=y+h*.5
	if label=="":
		icon(sym,center_x,center_y,12,color)
	elif style=="solid" and sym=="arrow":
		txt(label,x+23,center_y-font_size*.622,font_size,color,BOLD)
		icon(sym,x+w-31,center_y,12.,color,2.5)
	else:
		var add=17 if sym!="" else 0
		if sym!="":
			var tw=SEMI.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x
			icon(sym,center_x-.5*tw-13.,center_y,11.5,color)
		middle(label,center_x+add,center_y-font_size*.636,font_size,color,SEMI if style!="solid" else BOLD)

func key(label:String,x:float,y:float,w:=32.,h:=30.,accent:=false):
	card(x,y,w,h,TURQ if accent else Color("1d3443"),5,TRANSPARENT if accent else Color("64808b"))
	middle(label,x+w*.5,y+(h-18)*.5-2,16,INK if accent else WHITE,MONO)

func _draw():
	if not is_instance_valid(g):return
	var room:=get_viewport_rect().size
	ratio=minf(room.x/1440.,room.y/810.)
	shift=.5*(room-Vector2(1440,810)*ratio)
	area=Rect2(-shift/ratio,room/ratio)
	draw_set_transform(shift,0.,Vector2(ratio,ratio))
	buttons.clear()
	if ui=="menu":
		menu()
		return
	if ui=="spiel":
		hud()
		return
	if ui=="cctv":
		cctv()
		return
	draw_rect(area,Color("02111cbf"))
	if ui in ["karte","buch","hilfe","wagen"]:tablet()
	elif ui in ["pause","optionen","neu"]:pause_panel()
	elif ui=="visitor":inspection()
	elif ui=="cargo":loading_bay()
	elif ui=="empfang":reception()
	elif ui=="incident":incident()
	elif ui=="report":report()
	elif ui=="end":result()
	elif ui=="updates":updates_panel()

func menu():
	draw_texture_rect(edge_gradient,area,false)
	draw_texture_rect(gradient,area,false)
	var x:=82.
	var saved:bool=g.can_resume
	var offset:=0. if saved else 32.
	emblem(x-1,46.,142.)
	draw_line(Vector2(x+169.,54.),Vector2(x+169.,96.),Color("ffffff4d"),1.4,true)
	txt("OBJEKTSCHUTZ",x+195.,54.,16,TURQ,MONO)
	txt("BERLIN",x+195.,77.,16,Color("d4dedf"),MONO)
	txt("SICHERHEIT NORD",x-3,115.+offset*.72,77,WHITE,TITLE)
	txt("SIMULATOR",x-4,186.+offset*.72,103,TURQ,TITLE)
	icon("pin",x+12,336.+offset*.67,12,TURQ)
	txt("Botschaft des Königreichs Saudi-Arabien",x+35,319.+offset*.67,23,LIGHT,SEMI)
	if saved:
		btn("resume","Dienst fortsetzen",x,384,445,62,"solid","arrow",24)
	var base:=473. if saved else 413.
	txt("SCHICHT WÄHLEN",x+1,base,15,DIM,MONO)
	for j in 2:
		var bx:float=x+j*227.
		var by:=base+29
		var active:bool=g.day==j
		var hot=register("tag"+str(j),bx,by,218,58)
		card(bx,by,218,58,Color("12414aee") if active else Color("203746df") if hot else Color("0d2230c4"),7,TURQ if active else Color("546976"))
		icon("sun" if j==0 else "moon",bx+25,by+29,12,TURQ if active else DIM)
		txt("Früh" if j==0 else "Spät",bx+49,by+15,21,WHITE,SEMI)
		endtxt("07:00" if j==0 else "18:00",bx+199,by+17,18,TURQ if active else DIM,MONO)
	btn("start","Neue Schicht" if saved else "Dienst antreten",x,base+102,445,63,"glass" if saved else "solid","arrow",24)
	btn("free","Freies Spiel",x,base+177,218,51,"glass","walk",20)
	btn("settings","Einstellungen",x+227,base+177,218,51,"glass","settings",20)
	var h:=749.
	var c:Color=WHITE if register("quit",x-5,h-10,153,43) else LIGHT
	icon("power",x+11,h+9,10,c)
	txt("Beenden",x+34,h-3,18,c)
	if register("help",x+153,h-10,176,43):c=TURQ
	else:c=LIGHT
	icon("help",x+182,h+9,10,c)
	txt("Steuerung",x+203,h-3,18,c)
	c=TURQ if register("updates",x+329,h-10,208,43) else LIGHT
	icon("download",x+351,h+8,10,c)
	txt("Teilen & Updates",x+374,h-3,18,c)
	endtxt("SPIELVERSION   "+g.version,1365,749,15,Color("dae3e1"),MONO)

func updates_panel():
	var ok:bool=g.can_update()
	card(368,159,704,492,INK,14,Color("3c5664"))
	heading(368,159,704,"Teilen & Updates","SICHERHEIT NORD SIMULATOR   /   VERSION   "+g.version)
	icon("download",418,313,13,TURQ)
	txt("Spiel aktualisieren",450,298,23,WHITE,BOLD)
	var description="Das Spiel schließt sich und das Update-Programm öffnet sich. Dort kannst du GitHub prüfen oder eine ZIP auswählen." if ok else "Du brauchst die vollständige Windows-Version mit Nordwache-Update.exe im selben Ordner wie das Spiel."
	para(description,450,339,576,19,LIGHT,NORMAL)
	icon("check",418,427,12,TURQ)
	txt("Mit Freunden teilen",450,411,23,WHITE,BOLD)
	para("Erstelle eine ZIP für deine Freunde. Deine Spielstände und Einstellungen bleiben auf deinem PC." if ok else "Gib die komplette ZIP weiter. Deine Spielstände und Einstellungen bleiben auf deinem PC.",450,451,578,19,LIGHT,NORMAL)
	if g.release_hint!="":middle(g.release_hint,720,517,17,Color("ffd19e"),NORMAL)
	if ok:
		btn("share","ZIP erstellen",404,558,238,55,"plain","download",20)
		btn("updater","Update-Programm öffnen",658,558,378,55,"solid","arrow",20)
	else:
		btn("folder","Ordner öffnen",404,558,238,55,"plain","",20)
		btn("close","Zum Hauptmenü",658,558,378,55,"solid","arrow",20)

func heading(x:float,y:float,w:float,title:String,sub:String,btn_id:="close"):
	txt(sub,x+36,y+27,15,TURQ,MONO)
	txt(title,x+34,y+48,44,WHITE,TITLE)
	btn(btn_id,"",x+w-76,y+33,44,44,"plain","close")
	rule(x+34,y+119,w-68)

func pause_panel():
	if ui=="pause":
		card(467,72,506,666,INK,12,EDGE)
		heading(467,72,506,"Dienst pausiert","SICHERHEIT NORD SIMULATOR  /  "+s.clock_text())
		btn("play","Weiterspielen",502,224,436,62,"solid","arrow",23)
		btn("book","Wachbuch",502,302,436,54,"plain","book")
		btn("map","Lageplan",502,368,436,54,"plain","map")
		btn("help","Steuerung",502,434,436,54,"plain","help")
		btn("settings","Einstellungen",502,500,436,54,"plain","settings")
		btn("home","Zum Hauptmenü",502,579,436,55,"plain","back")
		var info:String="Das freie Spiel wird nicht gespeichert." if s.free_mode else ("Schicht automatisch gespeichert" if not g.save_failed else "Speichern fehlgeschlagen")
		middle(info,720,665,18,DIM,NORMAL)
	elif ui=="neu":
		card(418,213,604,384,INK,12,EDGE)
		heading(418,213,604,"Neue Schicht beginnen?","GESPEICHERTER DIENST")
		para("Deine bisherige Schicht ist noch offen. Beim Start einer neuen Schicht wird dieser Spielstand ersetzt.",453,362,524,22,WHITE)
		btn("close","Zurück",453,494,208,60,"plain","back")
		btn("force","Neu beginnen",676,494,306,60,"solid","arrow")
	else:
		card(379,74,682,662,INK,12,EDGE)
		heading(379,74,682,"Einstellungen","KAMERA UND LEISTUNG" if g.advanced_settings else "SPIEL UND ANZEIGE")
		var data=[
			["Mausgeschwindigkeit","sens","%d %%"%int(round(b.sens*100))],
			["Lautstärke","vol","%d %%"%int(round(g.sound.volume*100))],
			["Grafik","quality",["Schnell","Ausgewogen","Fein"][g.quality]],
			["3D-Auflösung","scale",g.performance.label()],
			["Vollbild","full","An" if g.fullscreen else "Aus"],
			["Minikarte","mini","An" if map_visible else "Aus"],
			["Funkgerät im Bild","hand","An" if g.view_hand else "Aus"],
			["Wetter","wet","Regen" if g.k.wetter.regen else "Trocken"]
		]
		if g.advanced_settings:
			var cap=g.LIMITS[g.fps_slot]
			data=[
				["Sichtfeld (Basis)","view","%.1f°"%(72.5+b.fov_offset)],
				["Kamerabewegung","motion",["Aus","Reduziert","Normal"][b.shake]],
				["Blick vertikal umkehren","invert","An" if b.invert else "Aus"],
				["Lenkgeschwindigkeit","steering","%d %%"%b.steer_speed],
				["Controller-Vibration","rumble",["Aus","Dezent","Normal"][b.pad.rumble]],
				["Bilder pro Sekunde","limit",str(cap) if cap>0 else "Unbegrenzt"],
				["VSync","vsync","An" if g.vsync else "Aus"],
				["Bildrate anzeigen","fps","An" if g.show_fps else "Aus"],
				["Grafikautomatik","auto","An" if g.performance.enabled else "Aus"]
			]
		for i in data.size():
			var y:=201.+i*(46. if g.advanced_settings else 51.)
			txt(data[i][0],414,y+8,22,WHITE)
			btn(data[i][1]+"-","",768,y,42,42,"plain","minus")
			middle(data[i][2],895,y+8,20,TURQ,SEMI)
			btn(data[i][1]+"+","",980,y,42,42,"plain","plus")
		btn("advanced","Spiel und Anzeige" if g.advanced_settings else "Kamera und Leistung",414,628,324,61,"plain","settings",19)
		btn("close","Übernehmen",751,628,271,61,"solid","check",20)

func map_draw(x:float,y:float,w:float,large:bool):
	var z:=w*.935
	var origin=Vector2(x+w*.5,y+z*.5)
	var factor:=w/97.
	var center=origin+Vector2(0,5.72)*factor
	card(x,y,w,z,Color("071823ea"),9,Color("35525e"))
	if large:
		for i in range(-4,5):
			line(origin+Vector2(i*factor*10,-z*.47),origin+Vector2(i*factor*10,z*.47),Color("18303c"),1.)
			line(origin+Vector2(-w*.47,i*factor*10),origin+Vector2(w*.47,i*factor*10),Color("18303c"),1.)
	var road=Color("314955")
	var blockcol=Color("496675")
	card(center.x-39*factor,center.y-39*factor,78*factor,65.6*factor,road,6)
	card(center.x-27*factor,center.y-27.46*factor,54*factor,42.7*factor,Color("132d35"),4)
	card(center.x-25*factor,center.y-25*factor,50*factor,37*factor,Color("19353a"),3,Color("73929a"))
	card(center.x-3.54*factor,center.y-17.35*factor,21.1*factor,17.35*factor,blockcol)
	draw_circle(center+Vector2(-9,-7.5)*factor,9.74*factor,blockcol,true,-1,true)
	card(center.x+7.5*factor,center.y+7.53*factor,5.914*factor,3.98*factor,Color("74949a"))
	for i in 2:
		var col=TURQ if [s.small_open,s.big_open][i] else CORAL
		var mark:Vector2=center+[s.ADDRESS,s.TRUCK_GATE][i]*factor
		line(mark-Vector2((i+1.5)*factor,0),mark+Vector2((i+1.5)*factor,0),col,3.)
	if large:
		middle("BOTSCHAFT",center.x+4*factor,center.y-10*factor,15,WHITE,MONO)
		middle("NORDALLEE",center.x,center.y-34.4*factor,16,DIM,MONO)
		middle("TORWACHE",center.x+10*factor,center.y+3.4*factor,13,LIGHT,MONO)
		middle("VORPLATZ",center.x-4*factor,center.y+20*factor,15,DIM,MONO)
	if s.duty==4 or large or s.free_mode:
		for i in 4:
			var v:Vector2=center+s.PATROL[i]*factor
			var passed:bool=s.scans[i]
			draw_circle(v,9. if large else 4.,TURQ if passed else Color("98abb3"),true,-1,true)
			if large:
				if passed:icon("check",v.x,v.y,6.,INK,2.)
				else: middle(str(i+1),v.x,v.y-8.,12,INK,MONO)
	if s.duty==6:
		for i in 4:
			var v:Vector2=center+s.DRIVE[i]*factor
			draw_circle(v,7. if large else 3.4,TURQ if i<s.drive_i else DIM)
	var target:Vector2=s.destination()
	if target!=s.HIDE:
		var dest:Vector2=center+target*factor
		var rad=11. if large else 6.
		draw_circle(dest,rad+3.*sin(msec*3.55)+4.,ink(YELLOW,.32),true,-1,true)
		draw_circle(dest,rad,YELLOW,true,-1,true)
		draw_circle(dest,rad*.48,INK,true,-1,true)
	if not b.driving:
		var carpos:Vector2=center+b.car_pos*factor
		if large:
			draw_circle(carpos,12.,Color("b1d6f1"))
			icon("car",carpos.x,carpos.y,8.5,INK,1.6)
		else:draw_circle(carpos,4.,Color("a7cff2"))
	if not large:return
	var unit:float=1.22
	var player:Vector2=center+b.where()*factor
	var heading:float=b.car_angle if b.driving else b.yaw
	var dir:Vector2=b.forward(heading)
	var right:Vector2=b.right(heading)
	draw_circle(player,12*unit,Color("082532bc"),true,-1,true)
	draw_colored_polygon(PackedVector2Array([player+dir*11*unit,player-dir*8*unit+right*8*unit,player-dir*4*unit,player-dir*8*unit-right*8*unit]),TURQ)
	var north:=Vector2(x+w-18,y+17)
	middle("N",north.x,north.y-8,14,WHITE,MONO)

func toast():
	if msec>=note_until or note=="":return
	var text_color:Color={"funk":TURQ,"ok":TURQ,"fehler":CORAL,"info":YELLOW}.get(note_kind,WHITE)
	var sym={"funk":"radio","ok":"check","fehler":"info","info":"info"}.get(note_kind,"info")
	var label={"funk":"LEITSTELLE","ok":"WACHBUCH","fehler":"KORREKTUR","info":"HINWEIS"}.get(note_kind,"MELDUNG")
	var rows:=lines_for(controls(note),351,20,SEMI)
	var h:=61.+24.*rows.size()
	var x:=997.
	var y:=103.
	if b.driving and b.cockpit and ui=="spiel":
		x=35.
		y=(518. if minimap.visible else 715.)-h
	card(x,y,406,h,SOFT,8,EDGE)
	icon(sym,x+26,y+24,10.5,text_color,1.8)
	txt(label,x+47,y+12,16,text_color,MONO)
	for i in rows.size():txt(rows[i],x+23,y+39+i*24,20,WHITE)
	card(x+17,y+h-2,85.,2.,text_color)

func target_marker(cam:Camera3D,target:Vector2):
	if target==s.HIDE:
		marker.visible=false
		return
	var dist:float=b.where().distance_to(target)
	if dist<2.1 or (b.driving and dist<3.96) or (s.duty==1 and dist<2.65):
		marker.visible=false
		return
	var location:Vector3=b.xyz(target,1.68 if not b.driving else 2.4)
	var raw:Vector2=cam.unproject_position(location)
	var behind:=cam.is_position_behind(location)
	var p:Vector2=(raw-shift)/ratio
	if behind:
		var fwd:=cam.global_transform.basis.x
		p=Vector2(1740 if (location-cam.position).dot(fwd)>0 else -320,405)
	var off:=behind or p.x<45 or p.x>1395
	p=p.clamp(Vector2(51,171),Vector2(1389,643))
	if p.x<474 and p.y<245:p.y=245
	if p.x>995 and p.y<289 and note_until>msec:p.y=289
	var side:=0
	if off:
		p.y=392
		side=1 if p.x>1360 else -1
	else:p.y-=39.+sin(msec*3.)*2.
	marker.scale=Vector2.ONE*ratio
	marker.point(shift+p*ratio,roundi(dist),side)

func hud():
	draw_texture_rect(edge_gradient,area,false,Color(1,1,1,.46))
	var task=instruction()
	var rows=lines_for(task,384,21,SEMI)
	var h=83.+rows.size()*26.
	card(35,32,430,h,SOFT,9,Color("38505e"))
	icon("shield",66,62,15,TURQ)
	txt(s.demand().replace("ß","ss").to_upper(),95,48,20,WHITE,BOLD)
	for i in rows.size():txt(rows[i],58,87+26*i,21,LIGHT,SEMI)
	if not s.free_mode:
		for j in 8:
			card(58+48*j,32+h-13,42,3,TURQ if j<s.duty else YELLOW if j==s.duty else Color("3b515b"))
	if g.show_fps:
		card(949,32,131,55,SOFT,8,Color("38505e"))
		middle("%d FPS"%Engine.get_frames_per_second(),1014,37,18,TURQ,MONO)
		middle("3D  %d %%"%roundi(100.*g.performance.scale()),1014,59,15,LIGHT,MONO)
	card(1092,32,311,55,SOFT,8,Color("38505e"))
	icon("sun" if s.day==0 else "moon",1120,59,12,YELLOW,1.8)
	txt(s.clock_text(),1143,44,22,WHITE,MONO)
	card(1230,46,1,27,EDGE)
	icon("shield",1262,60,11.8,TURQ,1.9)
	txt("FREI" if s.free_mode else str(s.score)+" / 100",1286,46,18,TURQ,MONO)
	# Ziel und eigene Kartenposition sind separat bewegliche Zeichen.
	if not b.driving:
		draw_circle(MID,3.96,Color("081a29bf"),true,-1,true)
		draw_circle(MID,2.42,WHITE,true,-1,true)
		if g.kit.tool>0 and not b.zoom:
			for v in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
				line(MID+v*8.,MID+v*13.,Color("081a29bf"),3.)
				line(MID+v*8.,MID+v*13.,Color("ffffffeb"),1.53)
		if s.scanning:
			draw_arc(MID,21.,-PI/2,-PI/2+TAU*s.hold,48,TURQ,4.,true)
			draw_arc(MID,21.,-PI/2+TAU*s.hold,PI*1.5,48,Color("071726cc"),4.,true)
	var p=s.prompt()
	if not p.is_empty() and p[0]!="wait" and not (b.driving and p[0]=="car" and s.phase!="finish"):
		var label:String=p[2]
		var tw=SEMI.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x
		var py:float=599 if not b.driving else (688 if b.cockpit else 572)
		var release=p.size()>3 and p[3]=="release"
		var manual=p.size()>3 and p[3] in ["door","close"] and not (b.pad.preferred and g.kit.tool==1)
		var control=release or manual
		var extra="Weiterfahren lassen" if release else ("Tür schließen" if manual and p[3]=="close" else "Tür öffnen")
		var w=tw+87.+(74.+SEMI.get_string_size(extra,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x if control else .0)
		var x=720.-w*.5
		card(x,py,w,55,Color("081824ef"),8,Color("51717e"))
		var shortcut="T" if p[1]=="R" and g.kit.tool==1 and not b.driving else p[1]
		if b.pad.preferred:shortcut={"E":"Y","T":"B","G":">","R":"LS" if b.driving else "B"}.get(p[1],p[1])
		key(shortcut,x+12,py+10,35,35,true)
		txt(label,x+60,py+13,22,WHITE,SEMI)
		if control:
			card(x+tw+82,py+10,1,35,EDGE)
			key(("B" if b.pad.preferred else "T") if release else ("X" if b.pad.preferred else "C"),x+tw+98,py+10,35,35)
			txt(extra,x+tw+143,py+15,19,LIGHT,SEMI)
	if minimap.visible:
		card(35,541,218,203.83,Color("071823ea"),9,Color("35525e"))
	if b.driving:
		driver_hud()
	else:
		if g.kit.tool>0:tool_hud()
		if b.torch_on:
			card(1184,541,219,40,SOFT,7,EDGE)
			icon("sun",1209,561,10,YELLOW)
			txt("Taschenlampe an",1230,548,18)
		if s.duty==0 and not s.free_mode:
			card(525,705,407,58,SOFT,8,EDGE)
			key("LS" if b.pad.preferred else "WASD",542,719,64)
			txt("Gehen",618,720,20)
			card(700,720,1,27,EDGE)
			icon("settings",727,733,10.,TURQ)
			txt("RS zum Umsehen" if b.pad.preferred else "Maus zum Umsehen",749,720,19)
	var items=[["M","Karte"],["TAB","Wachbuch"],["F1","Hilfe"]]
	if b.driving:items=car_keys()
	elif b.pad.preferred:items=[["View","Karte"],["Y","Benutzen"],["A","Springen"]]
	var xx=35.
	for a in items:
		var kw=57. if a[0].length()>2 else 34.
		key(a[0],xx,757,kw,28)
		txt(a[1],xx+kw+9,759,18,WHITE,SEMI)
		xx+=kw+SEMI.get_string_size(a[1],HORIZONTAL_ALIGNMENT_LEFT,-1,18).x+31
	toast()

func driver_hud():
	var v:int=roundi(absf(b.speed)*3.6)
	var above:bool=v>21 and not s.free_mode
	var gear="P" if b.handbrake and v==0 else ("R" if b.motor.gear<0 else "D"+str(b.motor.gear))
	if b.cockpit:
		card(1191,711,212,61,SOFT,8,Color("3c5664"))
		endtxt(str(v),1268,715,41,CORAL if above else WHITE,TITLE)
		txt("km/h",1278,736,15,LIGHT,MONO)
		card(1344,720,47,43,Color("20414b"),6)
		middle(gear,1367,727,22,TURQ,BOLD)
		if b.lights:icon("sun",1298,726,8,YELLOW)
	else:
		card(1123,623,280,149,SOFT,10,Color("3c5664"))
		icon("car",1154,654,14,TURQ,2.)
		txt("NORD 21" if b.car_key=="dienst" else s.traffic.LABEL[b.car_key].to_upper(),1180,642,17,TURQ,MONO)
		if b.lights:icon("sun",1371,653,12,YELLOW)
		txt("%02d"%v,1145,665,66,CORAL if above else WHITE,TITLE)
		txt("km/h",1246,709,18,DIM,MONO)
		card(1326,686,50,48,Color("20414b"),6)
		middle(gear,1351,693,24,TURQ,BOLD)
		for i in 20:
			card(1146+i*11.7,750,9,5,(CORAL if i>11 and not s.free_mode else TURQ) if v>=i*(4.17 if s.free_mode else 1.8) else EDGE)
	var direction=b.indicators.active
	if direction!=0:
		for side in [-1,1]:
			if side!=direction and direction!=2:continue
			var blind=b.indicators.blind & (1 if side<0 else 2)
			var col=CORAL if blind>0 else TURQ
			var center=Vector2(1297+side*35,688) if b.cockpit else Vector2(1297+side*35,600)
			var axis=Vector2(side,0.)
			draw_circle(center,17.,INK,true,-1,true)
			line(center-axis*9.,center+axis*8.,col,3.)
			line(center+axis*8.,center+Vector2.UP*8.,col,3.)
			line(center+axis*8.,center+Vector2.DOWN*8.,col,3.)
	if b.motor.tyres.alarm:
		var warn_y=728 if b.cockpit else 638
		var warn_x=974 if b.cockpit else 907
		card(warn_x,warn_y,204,39,Color("3c2829"),6,Color("98594d"))
		middle("Reifendruck · "+("Menü" if b.pad.preferred else "F3"),warn_x+102,warn_y+7,19,YELLOW,SEMI)
	if b.auto_stop>0:
		card(534,502,372,45,SOFT,6)
		middle(b.stop_cause,720,511,21,YELLOW)
	if s.drive_i==1 and s.duty==6 and b.car_pos.distance_to(s.DRIVE[1])<6.2 and (not b.stopped() or absf(b.speed)>.44):
		card(535,653,370,52,SOFT,8)
		middle("Mit A anhalten" if b.pad.preferred else "Mit der Leertaste anhalten",720,665,21,YELLOW)

func field(title:String,value:String,x:float,y:float,w:float,emph:=false):
	txt(title,x,y,15,DIM,MONO)
	txt(value,x,y+21,23,TURQ if emph else WHITE,SEMI,w)

func status_dot(x:float,y:float,color:Color):
	draw_circle(Vector2(x,y),6,ink(color,.19),true,-1,true)
	draw_circle(Vector2(x,y),3.7,color,true,-1,true)

func tablet():
	card(168,55,1104,700,INK,14,Color("3c5664"))
	emblem(205,80,130)
	var heads=["Lageplan","Wachbuch","Fahrzeug","Steuerung"]
	var names=["karte","buch","wagen","hilfe"]
	var syms=["map","book","car","help"]
	var slot=0
	for i in heads.size():
		if i==2 and not s.active:continue
		var x=369+slot*197 if s.active else 424+slot*208
		btn(["map","book","vehicle","help"][i],heads[i],x,82,183 if s.active else 195,49,"select" if names[i]==ui else "ghost",syms[i],20)
		slot+=1
	btn("close","",1186,84,47,47,"plain","close")
	rule(204,155,1030)
	if ui=="wagen":
		fleet.draw(self)
		return
	if ui=="karte":
		if all_city:city_draw()
		else:map_draw(211,185,572,true)
		if s.free_mode:
			nav_panel()
			return
		var xx:=820.
		txt("AKTUELLER AUFTRAG",xx,193,16,TURQ,MONO)
		txt(s.demand(),xx,222,39,WHITE,TITLE)
		para(instruction(),xx,286,391,21,LIGHT,SEMI)
		rule(xx,393,403)
		var labels=["Eigener Standort","Auftragsziel","Fahrzeug","Kontrollpunkte"]
		for i in 4:
			var y=428+i*36
			match i:
				0:draw_colored_polygon(PackedVector2Array([Vector2(xx+12,y-8),Vector2(xx+6,y+7),Vector2(xx+12,y+4),Vector2(xx+18,y+7)]),TURQ)
				1:icon("pin",xx+12,y,10,YELLOW)
				2:icon("car",xx+12,y,10,Color("a7cff2"))
				3:draw_circle(Vector2(xx+12,y),6,DIM)
			txt(labels[i],xx+38,y-13,20,LIGHT,SEMI)
		rule(xx,570,403)
		for j in 2:
			var opened:bool=s.small_open if j==0 else s.big_open
			txt("Personentor" if j==0 else "Fahrzeugzufahrt",xx,590+35*j,19,WHITE)
			endtxt("OFFEN" if opened else "ZU",1218,593+35*j,16,TURQ if opened else CORAL,MONO)
		if detail_possible():btn("plan","Objekt vergrößern" if all_city else "Ganze Stadt anzeigen",xx,664,404,53,"plain","map",20)
		else:txt("Fiktives Spielgelände",xx,680,17,DIM,NORMAL)
	elif ui=="buch":
		txt("Wachbuch",211,183,45,WHITE,TITLE)
		endtxt("NORD 21     /     "+s.clock_text(),1222,201,18,TURQ,MONO)
		card(208,255,1016,76,SURFACE,8,EDGE)
		txt("AUFTRAG",230,281,17,TURQ,MONO)
		para(instruction(),367,270,827,19,WHITE,SEMI)
		var n=s.book.size()
		book_scroll=clampi(book_scroll,0,maxi(0,n-7))
		for j in mini(n,7):
			var item=s.book[n-1-book_scroll-j]
			var y=352+j*43
			txt(item[0],228,y,18,DIM,MONO)
			status_dot(326,y+13,TURQ if item[2]=="ok" else CORAL)
			txt(item[1],356,y-1,20,WHITE,SEMI,847)
			rule(223,y+35,985,Color("1a313e"))
		txt(str(n)+" Einträge   ·   jüngste zuerst",225,682,18,DIM,SEMI)
		if book_scroll>0:btn("newer","Neuer",897,664,151,53,"plain","back",19)
		if n>7+book_scroll:btn("older","Älter",1063,664,151,53,"plain","arrow",19)
	else:
		var col1=[["W A S D","Gehen"],["MAUS","Umsehen"],["UMSCHALT","Sprinten"],["STRG halten","Ducken"],["LEER","Springen"],["E","Interagieren / Auto anhalten, einsteigen"],["E halten","Kontrollpunkt lesen"],["T","Funken / Weiterfahrt erlauben"],["F","Taschenlampe"],["1 / 2 / 3","Pistole / Schlagstock / Funkgerät"],["Linksklick","Schießen oder zuschlagen"],["Rechtsklick","Zielen / genauer hinsehen"]]
		var col2=[["W / S","Gas / bremsen / rückwärts"],["A / D","Lenken"],["LEER","Handbremse"],["C","Kamera im Auto / Tür zu Fuß"],["F","Scheinwerfer"],["G","Zufahrt fernbedienen"],["H / K","Hupe / Spiegel anklappen"],["E","Im Stand aussteigen"],["Rechtsklick","Blick nach vorn"],["R","Funken oder Pistole nachladen"],["Q halten","Funkdisplay zu Fuß ablesen"],["1 / 2 / 3","Links / rechts / Warnblinker"]]
		if pad_help:
			col1=[["LS","Gehen · drücken zum Sprinten"],["RS","Umsehen · drücken zum Ducken"],["A","Springen"],["Y","Interagieren / einsteigen"],["Y halten","Kontrollpunkt lesen"],["B","Funken / Weiterfahrt erlauben"],["Oben","Taschenlampe"],["LB / RB","Ausrüstung wechseln"],["LT / RT","Zielen / benutzen"],["X","Pistole nachladen / Tür bedienen"],["Unten","Wachbuch"],["Links","Halten, um das Funkdisplay zu lesen"]]
			col2=[["RT / LT","Gas / bremsen / rückwärts"],["LS","Lenken · drücken zum Funken"],["A halten","Handbremse"],["X","Kamera wechseln"],["Oben","Scheinwerfer"],["Rechts","Zufahrt fernbedienen"],["B","Hupen"],["Y","Im Stand aussteigen"],["RS drücken","Blick nach vorn"],["LB / RB","Links oder rechts blinken"],["Unten","Warnblinker"],["Links halten","Außenspiegel anklappen"]]

		for j in 2:
			var xx=209+j*524
			var data=col1 if j==0 else col2
			txt("Zu Fuß" if j==0 else "Fahrzeug und weitere Tasten",xx,183,39,WHITE,TITLE)
			for i in data.size():
				var yy=237+i*(32.91 if data.size()>11 else 35.6)
				key(data[i][0],xx,yy,119,30)
				txt(data[i][1],xx+141,yy+2,20,LIGHT,SEMI)
		rule(209,641,1003)
		btn("padhelp","Tastatur" if pad_help else "Gamepad",1044,664,167,47,"plain","",18)
		if pad_help:
			txt("View  Karte     Menü  Pause     A  Auswählen     B  Zurück     Links  Borddisplay     Rechts zu Fuß  Hilfe",211,678,17,TURQ,SEMI)
		else:
			txt("M Karte    N Borddisplay    TAB Wachbuch    F2 Anzeigen    F3 Fahrzeug    F4 Wetter    F11 Vollbild    ESC Zurück",211,678,17,TURQ,SEMI)

func reception():
	var x=198.
	var top=82.
	var width=1044.
	var l=s.lobby
	var show=s.free_mode
	var ready:int=0 if show else l.ready(s)
	card(x,top,width,646,INK,14,Color("3b5560"))
	heading(x,top,width,"Besuchsliste","EMPFANG    /    "+s.clock_text())
	for pair in [["TERMIN",258],["BESUCH",423],["ANLASS",663],["AUSWEIS",878],["STATUS",1033]]:
		txt(pair[0],pair[1],223,16,DIM,MONO)
	for i in s.visits.size():
		var v=s.visits[i]
		var y=257+i*108
		var issued:bool=l.admitted(s,i)
		var arrived:bool=l.arrived(s,i)
		var status:String=l.status(s,i)
		var alert:bool=status=="Abgewiesen"
		var fg=CORAL if alert else (TURQ if arrived else (YELLOW if status!="Erwartet" else LIGHT))
		card(232,y,976,97,SURFACE,7,Color("2d4d58"))
		txt(v.start,258,y+33,22,WHITE,MONO)
		if issued:
			card(329,y+8,69,81,INK,3,EDGE)
			draw_texture_rect(PORTRAIT[v.typ-1],Rect2(331,y+10,65,77),false)
		else:
			card(329,y+8,69,81,INK,3)
			icon("close" if alert else "clock",363,y+48,12,fg)
		txt(v.get("booking",v.name),423,y+19,23,WHITE,SEMI,238)
		txt(v.reg,424,y+52,17,DIM,MONO)
		txt(v.job,663,y+34,21,LIGHT,SEMI,206)
		txt(v.pass if issued else "–",879,y+33,21,WHITE if issued else DIM,MONO)
		draw_circle(Vector2(1020,y+48),3.7,fg,true,-1.,true)
		txt(status,1033,y+35,19,fg,SEMI,171)
	rule(232,599,976)
	var line="Keine neue Anmeldung am Empfang."
	if show:line="Diese Liste dient im freien Spiel zur Ansicht."
	elif s.guest_index==0:line="Am Tor freigegebene Gäste melden sich hier an."
	elif ready==1:line="Ein Gast ist angekommen. Übernimm die Ausweisnummer ins Wachbuch."
	elif ready>1:line="%d Gäste sind angekommen. Übernimm die Ausweisnummern ins Wachbuch."%ready
	elif l.confirmed.has(true) and not l.stage.has(l.REGISTER) and not l.stage.has(l.ARRIVE):line="Alle bisherigen Ankünfte stehen im Wachbuch."
	para(line,235,626,604,20,LIGHT,SEMI)
	if ready>0:btn("confirm","Ins Wachbuch eintragen",857,632,350,56,"solid","check",21)
	else:btn("play","Zurück zum Dienst" if not show else "Zurück",857,632,350,56,"plain","back",21)

func inspection():
	var data=s.visit()
	card(194,74,1052,662,INK,14,Color("3b5560"))
	heading(194,74,1052,"Besucherkontrolle","TORWACHE     /     "+s.clock_text())
	for i in 2:
		var x:=233.+i*497.
		card(x,222,475,266,SURFACE,9,Color("385464"))
		var caption=("VORGELEGTER AUSWEIS" if i==0 else "TERMINLISTE")
		txt(caption,x+24,244,17,TURQ if i==0 else YELLOW,MONO)
		rule(x+21,286,431,Color("304b58"))
		var photo=PORTRAIT[data.get("photo",data.typ)-1] if i==0 else ARRIVAL[data.typ-1]
		var label="FOTO" if i==0 else "AM TOR"
		card(x+22,302,112,159,INK,5,EDGE)
		draw_texture_rect(photo,Rect2(x+24,304,108,126),false)
		txt(label,x+24,435,15,LIGHT,MONO,108,HORIZONTAL_ALIGNMENT_CENTER)
		field("NAME",data.name if i==0 else data.get("booking",data.name),x+153,300,297)
		field("AUSWEISNR.",data.code if i==0 else data.reg,x+153,364,151,true)
		field("STATUS" if i==0 else "TERMIN",("Gültig" if data.valid else "Abgelaufen") if i==0 else data.start+" Uhr",x+314,364,143)
		txt(("Beantragt     "+data.pass) if i==0 else ("Anlass     "+data.job),x+153,437,18,LIGHT,SEMI,304)
	var info="Vergleiche Foto, Name und Nummer. Prüfe, ob der Ausweis gültig ist."
	if s.offer_hint:
		var why="Foto, Name und Nummer stimmen. Der Ausweis ist gültig." if s.valid_visit() else s.discrepancy(data)
		info="Philipp meldet sich. "+why
	if s.instant_feedback!="":info=s.instant_feedback
	var color=(TURQ if s.offer_hint else CORAL) if s.instant_feedback!="" or s.offer_hint else LIGHT
	icon("radio" if s.offer_hint else "info",252,543,13,color)
	para(info,281,525,897,21,color,SEMI)
	btn("verify","Rückfrage",233,618,253,67,"plain","radio")
	btn("reject","Abweisen",501,618,280,67,"alert","close")
	btn("accept","Zutritt freigeben",797,618,406,67,"solid","check")

func loading_bay():
	var field_data=s.cargo_data()
	var shot=g.monitors.loading_views
	card(146,54,1148,702,INK,14,Color("3b5560"))
	heading(146,54,1148,"Warenannahme","FAHRZEUGZUFAHRT     /     "+s.clock_text())
	card(182,195,512,363,SURFACE,9,Color("385464"))
	icon("camera",214,222,10,TURQ)
	txt("FAHRZEUG AM TOR",238,211,16,TURQ,MONO)
	endtxt("AUFNAHME  "+s.clock_text(),674,212,15,DIM,MONO)
	if shot.size()==2:
		draw_texture_rect(shot[0].get_texture(),Rect2(190,248,496,203),false)
		draw_texture_rect(shot[1].get_texture(),Rect2(202,471,304,72),false)
	else:
		middle("Fahrzeugkontrolle",437,333,22,LIGHT)
	field("KENNZEICHEN",field_data.vehicle,529,480,156,true)

	card(716,195,542,363,SURFACE,9,Color("385464"))
	txt("KONTOR KURIERDIENST",740,210,16,WHITE,MONO)
	endtxt("2 Pakete  ·  Büromaterial",1238,210,17,DIM)
	rule(736,247,502)
	txt("LIEFERSCHEIN",740,269,17,TURQ,MONO)
	txt("BESTELLLISTE",1003,269,17,YELLOW,MONO)
	var labels=["AUFTRAG","LIEFERZEIT","KENNZEICHEN"]
	for i in 3:
		var y=311.+78*i
		field(labels[i],field_data.paper[i],740,y,212)
		field(labels[i],field_data.order[i],1003,y,223)
		if i<2:rule(736,y+62.,502,Color("304b58"))
	var info="Vergleiche Kennzeichen, Auftrag und Zeit. Kläre Abweichungen vor der Freigabe mit der Disposition."
	var tone=LIGHT
	if s.instant_feedback!="":
		info=s.instant_feedback
		tone=TURQ if s.offer_hint else CORAL
	elif s.cargo_error and s.cargo_verified:
		info="Die Disposition hat die Änderung bestätigt. Du kannst den Auftrag freigeben."
		tone=TURQ
	icon("radio" if s.offer_hint else "info",200,599,13,tone)
	para(info,229,582,1018,21,tone,SEMI)
	btn("cargohelp","Disposition anrufen",182,656,512,65,"plain","radio")
	btn("accept","Auftrag bestätigen",716,656,542,65,"solid","check")

func cctv():
	draw_texture_rect(edge_gradient,area,false)
	card(area.position.x,area.position.y,area.size.x,90-shift.y/ratio*-1,Color("061520ed"))
	card(area.position.x,672,area.size.x,138+shift.y/ratio,Color("071823f2"))
	icon("camera",61,46,16,TURQ)
	txt("VIDEOAUFSICHT",94,30,25,WHITE,BOLD)
	status_dot(364,46,CORAL)
	txt("LIVE",383,32,20,WHITE,MONO)
	txt("KAMERA  0"+str(s.camera_i+1)+"    /    "+s.FEEDS[s.camera_i].to_upper(),532,33,19,LIGHT,MONO)
	btn("close","",1361,23,48,45,"plain","close")
	for j in [-1,1]:
		for i in [-1,1]:
			var q=Vector2(720+662*j,380+246*i)
			line(q,q-Vector2(24*j,0),Color("e1fbefba"))
			line(q,q-Vector2(0,24*i),Color("e1fbefba"))
	txt("NORD 21   /   "+s.clock_text(),85,576,16,WHITE,MONO)
	for j in 3:
		btn("feed"+str(j),str(j+1)+"   "+s.FEEDS[j],47+j*226,710,213,58,"select" if s.camera_i==j else "plain","",20)
	if s.duty==2:
		btn("identify","Gepäck hier entdeckt",975,709,411,61,"solid","arrow",22)
		card(465,118,510,48,SOFT,8,EDGE)
		middle("Wo wurde ein Koffer zurückgelassen?",720,128,22,WHITE)
	else:
		btn("close","Monitor verlassen",1002,709,384,61,"plain","back",22)
	toast()

func incident():
	card(270,112,900,586,INK,12,EDGE)
	heading(270,112,900,"Fund an die Leitstelle melden","FUNK     /     "+s.FEEDS[s.hazard_id].to_upper())
	para("Ein Koffer steht unbeaufsichtigt im Bereich „"+s.FEEDS[s.hazard_id]+"“. Welche Meldung gibst du durch?",307,264,808,25,WHITE,SEMI)
	if s.instant_feedback!="":
		para(s.instant_feedback,307,347,811,20,YELLOW,SEMI)
	btn("incident0","„Der Bereich ist frei, keine besonderen Vorkommnisse.“",307,412,825,64,"plain","",21)
	btn("incident1","„Unbeaufsichtigter Koffer bei "+s.FEEDS[s.hazard_id]+". Ich halte Abstand.“",307,490,825,64,"plain","",21)
	btn("incident2","„Vermutlich nur vergessen. Ich gehe weiter.“",307,568,825,64,"plain","",21)

func report():
	card(270,87,900,636,INK,12,EDGE)
	heading(270,87,900,"Schichtübergabe","WACHBUCH    /    "+s.clock_text())
	for i in 3:
		var x:float=307.+i*285
		card(x,238,257,100,SURFACE,7,EDGE)
		field(["ANMELDUNGEN","KONTROLLPUNKTE","STREIFENFAHRT"][i],["3 geprüft","4 erfasst",str(roundi(b.odometer))+" m"][i],x+20,262,220)
	txt("Wo wurde der Koffer gemeldet?",307,375,29,WHITE,SEMI)
	para("Wähle den richtigen Eintrag für den Bericht an die nächste Schicht.",307,429,816,22,LIGHT)
	for j in 3:
		btn("report"+str(j),s.FEEDS[j],307+j*278,496,263,65,"plain","pin",21)
	btn("book","Wachbuch lesen",307,616,292,55,"ghost","book",20)
	if note_until>msec and note_kind=="info":
		para(note,643,616,483,18,YELLOW,SEMI)

func result():
	card(282,81,876,648,INK,12,EDGE)
	emblem(327,123,136)
	endtxt("DIENSTBERICHT    /    "+s.clock_text(),1110,134,17,TURQ,MONO)
	txt("Schicht beendet",325,227,66,WHITE,TITLE)
	txt("Botschaft des Königreichs Saudi-Arabien",327,318,23,LIGHT,SEMI)
	draw_arc(Vector2(1005,290),88,0,TAU,92,EDGE,8.,true)
	draw_arc(Vector2(1005,290),88,-PI*.5,-PI*.5+TAU*s.score/100.,92,TURQ,8.,true)
	middle(str(s.score),1005,225,73,WHITE,TITLE)
	middle("VON 100",1005,328,16,TURQ,MONO)
	rule(327,417,783)
	var fields=[["KONTROLLPUNKTE","4 / 4"],["STRECKE",str(roundi(b.odometer))+" m"],["KORREKTUREN",str(s.issues)],["BESTWERT",str(g.best)]]
	for i in fields.size():field(fields[i][0],fields[i][1],327+i*205,452,199,true)
	txt("Die Folgeschicht hat dein Wachbuch übernommen.",326,548,22,WHITE)
	btn("home","Hauptmenü",327,612,232,64,"plain","back")
	btn("after","Freies Spiel",577,612,251,64,"plain","walk")
	btn("again","Neue Schicht",845,612,266,64,"solid","arrow")

func car_keys()->Array:
	var pad=b.pad.preferred
	var out=[["View" if pad else "M","Karte"],["X" if pad else "C","Kamera"]]
	if b.stopped():
		out.append(["Y" if pad else "E","Abbrechen" if b.boarding.waiting(b) else "Aussteigen"])
	elif absf(b.speed)>.52:
		out.append([b.brake_key(),"Bremsen"])
	else:
		out.append(["Oben" if pad else "F","Licht"])
	if b.cockpit and b.car_key=="dienst":
		out.append(["Links" if pad else "N","Funk" if g.navigator.show_map else "Navi"])
	return out

# Hinweise und Aufträge bleiben beim Gerätewechsel lesbar. Nur einzelne
# Tastennamen übersetzen, damit zum Beispiel Ausweis G-14 unverändert bleibt.
func controls(line:String)->String:
	var pad=b.pad.preferred
	var radio="LS" if b.driving else "B"
	if not pad and (b.driving or g.kit.tool!=1):return line
	var keys={"R":"T"}
	if pad:
		if line.begins_with("1 Pistole"):return "LB / RB    Ausrüstung wechseln"
		keys={"E":"Y","T":radio,"W":"RT","S":"LT","G":"Steuerkreuz rechts","C":"X","M":"View","R":radio}
		line=line.replace("Mit F2 die Anzeigen ausblenden.","Mit RS den Blick zentrieren.")
	var words=line.split(" ")
	for i in words.size():
		var word=words[i]
		var code=word.rstrip(".,!?")
		if code in keys:words[i]=keys[code]+word.substr(code.length())
	return " ".join(words)

func instruction()->String:
	return controls(s.objective())

func tool_hud():
	var kit=g.kit
	var pistol=kit.tool==1
	var reloading=kit.loading>0.
	var c=YELLOW if reloading or kit.bullets==0 else TURQ
	card(1138,677,265,95,SOFT,8,Color("3c5664"))
	if b.pad.preferred:key("LB/RB",1157,694,59,29,true)
	else:key("1" if pistol else "2",1157,694,31,29,true)
	txt("Pistole" if pistol else "Schlagstock",1226 if b.pad.preferred else 1200,693,20 if b.pad.preferred else 22,WHITE,SEMI)
	if pistol:
		endtxt("%02d / %02d"%[kit.bullets,kit.MAGAZIN],1384,696,18,c,MONO)
		if reloading:
			txt("Wird nachgeladen …",1157,734,18,LIGHT,SEMI)
			card(1157,763,226.*(1.-kit.loading/kit.WECHSEL),2,c)
		else:
			txt("X    Nachladen" if b.pad.preferred else "R    Nachladen",1159,733,18,YELLOW if kit.bullets==0 else LIGHT,SEMI)
			for i in 15:card(1298.+i*5.69,738,3.8,14,TURQ if i<kit.bullets else EDGE,1)
	else:txt("RT    Zuschlagen" if b.pad.preferred else "Linksklick    Zuschlagen",1159,733,18,LIGHT,SEMI)

func detail_possible() -> bool:
	var r=Rect2(-44.4,-46.7,88.8,82.)
	return r.has_point(b.where()) and (b.driving or r.has_point(b.car_pos)) and (s.destination()==s.HIDE or r.has_point(s.destination()))

func city_pt(v:Vector2) -> Vector2:
	return MAP_BOX.position+(v+minimap.ORIGIN)*CITY_SCALE

func city_draw():
	var r=MAP_BOX
	card(r.position.x-6.,r.position.y-6.,r.size.x+12.,r.size.y+12.,Color("0a1a25"),8,EDGE)
	draw_texture_rect(minimap.atlas,r,false)
	var labels=[["STADTPARK",0.,-156.],["WESTEND",-172.,-76.],["OSTVIERTEL",171.,-76.],["BOTSCHAFT",0.,-52.],["GALERIE",0.,59.],["KANAL",-47.,136.],["SÜDUFER",0.,211.]]
	for a in labels:
		var p=city_pt(Vector2(a[1],a[2]))
		var c=Color("caf0e3") if a[0]=="STADTPARK" else Color("c2dfe8")
		var w=MONO.get_string_size(a[0],HORIZONTAL_ALIGNMENT_LEFT,-1,15).x+18.
		card(p.x-w/2.,p.y-12.,w,24.,Color("0e202bc4"),4)
		middle(a[0],p.x,p.y-10.,15,c,MONO)
	middle("N",r.end.x-17,r.position.y+7,16,WHITE,MONO)
	line(Vector2(257,703),Vector2(309,703),WHITE,2.)
	line(Vector2(257,699),Vector2(257,706),WHITE,2.)
	line(Vector2(309,699),Vector2(309,706),WHITE,2.)
	txt("50 m",319,693,14,WHITE,MONO)
	var d=s.destination()
	var me=city_pt(b.where())
	if d!=s.HIDE:
		var dst=city_pt(d)
		var dist=me.distance_to(dst)
		var route=minimap.navigation(b.where(),d)
		if route.size()>1:
			var pts=PackedVector2Array([me])
			for waypoint in route:pts.append(city_pt(waypoint))
			draw_polyline(pts,Color("082532b0"),6.,true)
			draw_polyline(pts,YELLOW,3.2,true)
			if pts[-1].distance_to(dst)>8.:draw_dashed_line(pts[-1],dst,ink(YELLOW,.84),2.,5.,true,true)
		elif dist>19.:draw_dashed_line(me,dst,ink(YELLOW,.84),2.,6.,true,true)
		draw_circle(dst,13.,ink(YELLOW,.28),true,-1,true)
		draw_circle(dst,8.,YELLOW,true,-1,true)
		draw_circle(dst,4.,INK,true,-1,true)
	if not b.driving:
		var c=city_pt(b.car_pos)
		if c.distance_to(me)<18.:c=me+(c-me).normalized()*19.
		draw_circle(c,11.,Color("9fcce8"),true,-1,true)
		icon("car",c.x,c.y,8.,INK,1.65)
	var a=b.car_angle if b.driving else b.yaw
	var f:Vector2=b.forward(a)
	var e:Vector2=b.right(a)
	draw_circle(me,12.,Color("08181fe7"),true,-1,true)
	draw_colored_polygon(PackedVector2Array([me+f*10.,me-f*7.+e*7.,me-f*3.,me-f*7.-e*7.]),TURQ)

func nav_panel():
	var x=808.
	txt("FREIES SPIEL   /   STANDORT",x,188,16,TURQ,MONO)
	txt(s.ort(),x,211,41,WHITE,TITLE)
	rule(x,273,413)
	if s.pin!=s.HIDE:
		icon("pin",x+13,308,12,YELLOW)
		txt(s.pin_name,x+39,290,24,WHITE,SEMI)
		endtxt(str(roundi(s.pin.distance_to(b.where())))+" m",1219,293,20,YELLOW,MONO)
	else:txt("Kein Ziel gewählt",x,289,23,LIGHT,SEMI)
	para(("Gelb zeigt die Fahrstrecke. Die Entfernung ist als Luftlinie angegeben." if b.driving and s.pin!=s.HIDE else ("Wähle unten ein Ziel und bestätige mit A." if b.pad.preferred else "Klicke auf die Stadtkarte oder wähle unten ein Ziel.")) if all_city else "Wechsle zur Stadtkarte, um ein Ziel zu setzen.",x,333,410,19,LIGHT,NORMAL)
	var choices=[["snav","Botschaft"],["parkNav","Stadtpark"],["uferNav","Kanal"],["galNav","Galerie"],["suedNav","Südufer"],["carNav",s.traffic.LABEL[b.car_key]]]
	for i in choices.size():
		if i==5 and b.driving:
			btn("westNav","Westend",x+211,517,199,50,"plain","pin",19)
			continue
		btn(choices[i][0],choices[i][1],x+i%2*211,399+floori(i/2.)*59,199,50,"plain","car" if i==5 else "pin",19)
	if s.pin!=s.HIDE:btn("clearNav","Ziel entfernen",x,583,410,47,"ghost","close",19)
	if detail_possible():btn("plan","Objekt vergrößern" if all_city else "Ganze Stadt anzeigen",x,658,410,56,"plain","map",20)
	else:
		rule(x,646,411)
		txt("View    Zurück zum Spiel" if b.pad.preferred else "M    Zurück zum Spiel",x,670,20,TURQ,SEMI)
