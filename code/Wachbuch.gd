extends Node2D
# Die Einträge stammen aus dem Spielstand. Die letzten zwölf werden auf
# zwei geheftete Seiten gedruckt. TAB enthält weiterhin das ganze Protokoll.
const CENTER=Vector3(9.14,.953,10.587)
const SIZE=Vector2(.472,.335)
const LOGO=preload("res://art/logo.png")
const BODY=preload("res://fonts/Barlow-Regular.ttf")
const HEAD=preload("res://fonts/BarlowCondensed-Bold.ttf")
const DIGITS=preload("res://fonts/IBMPlexMono-Medium.ttf")
const BLACK=Color("202e33")
const BLUE=Color("09586a")
const PAPER=Color("fffff1")
const RULE=Color("b1c2bd")
var ink=SubViewport.new()
var pages=MeshInstance3D.new()
var stamp=[]
var wait:=0.
var last=[]
var start:=0
var day:=0
var shots:=0

static func aimed(cam:Camera3D)->bool:
	var eye=cam.global_position
	var ray=-cam.global_basis.z
	if eye.y<=CENTER.y or ray.y>-.11:return false
	var hit=eye+ray*((CENTER.y-eye.y)/ray.y)
	return absf(hit.x-CENTER.x)<.264 and absf(hit.z-CENTER.z)<.183

func page(x:float,z:float)->Vector3:
	var t=absf(2.*x-1.)
	return Vector3((.5-x)*SIZE.x,.0086*sin(pow(t,.57)*PI),(.5-z)*SIZE.y)

func spread()->ArrayMesh:
	var surface=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 48:
		for corner in [Vector2(0,1),Vector2(1,0),Vector2(1,1),Vector2(0,1),Vector2(0,0),Vector2(1,0)]:
			var u=(float(i)+corner.x)/48.
			var tangent=page(minf(1.,u+.013),0.)-page(maxf(0.,u-.013),0.)
			surface.set_normal(tangent.cross(Vector3.BACK).normalized())
			surface.set_uv(Vector2(u,corner.y))
			surface.add_vertex(page(u,corner.y))
	surface.index()
	return surface.commit()

func setup(g,layer:int):
	ink.size=Vector2i(1280,910)
	ink.disable_3d=true
	ink.render_target_update_mode=SubViewport.UPDATE_DISABLED
	g.add_child(ink)
	ink.add_child(self)
	var m=StandardMaterial3D.new()
	m.albedo_texture=ink.get_texture()
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR
	m.roughness=.92
	pages.mesh=spread()
	pages.layers=layer
	pages.material_override=m
	pages.position=CENTER
	pages.visibility_range_end=9.
	pages.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.k.add_child(pages)

func refresh(s,dt:float):
	wait-=dt
	if wait>.0:return
	wait=.25
	var now=[s.day,s.book.size(),s.book.hash()]
	if stamp==now:return
	stamp=now
	day=s.day
	start=maxi(0,s.book.size()-12)
	last=s.book.slice(start)
	queue_redraw()
	ink.render_target_update_mode=SubViewport.UPDATE_ONCE
	shots+=1

func show_text(f:Font,txt:String,x:float,y:float,w:float,pt:int,c:Color):
	var width=f.get_string_size(txt,HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x
	var size=mini(pt,maxi(12,floori(w*pt/maxf(1.,width))))
	draw_string(f,Vector2(x,y),txt,HORIZONTAL_ALIGNMENT_LEFT,w,size,c)

func row_line(id:int,x:float,y:float):
	draw_line(Vector2(x,y),Vector2(x+536,y),RULE,2.)
	draw_line(Vector2(x+101,y),Vector2(x+101,y+93),RULE,1.)
	if id>=last.size():return
	var line=last[id]
	var c=BLUE if line[2]!="fehler" else Color("ad402e")
	show_text(DIGITS,line[0],x+4,y+40,91,28,c)
	var first=""
	var second=""
	for word in line[1].split(" "):
		if second=="" and BODY.get_string_size(first+" "+word,HORIZONTAL_ALIGNMENT_LEFT,-1,26).x<399:
			first+=(" " if first else "")+word
		else:second+=(" " if second else "")+word
	show_text(BODY,first,x+116,y+37,420,26,BLACK)
	show_text(BODY,second,x+116,y+69,420,26,BLACK)

func _draw():
	if stamp.is_empty():return
	draw_rect(Rect2(0,0,1280,910),PAPER)
	for sheet in 2:
		var x=640*sheet+(51 if sheet==0 else 64)
		draw_rect(Rect2(x,39,535,106),BLUE)
		show_text(HEAD,"WACHBUCH" if sheet==0 else "DIENSTVERLAUF",x+19,112,321,58,Color.WHITE)
		draw_texture_rect(LOGO,Rect2(x+367,58,151,66),false)
		show_text(DIGITS,"NORD 21",x,193,166,28,BLACK)
		show_text(DIGITS,"FRÜHSCHICHT" if day==0 else "SPÄTSCHICHT",x+230,193,291,28,BLUE)
		show_text(HEAD,"ZEIT",x+5,255,86,25,BLUE)
		show_text(HEAD,"EINTRAG",x+116,255,336,25,BLUE)
		for j in 6:row_line(sheet*6+j,x,266+j*93)
		draw_line(Vector2(x,824),Vector2(x+536,824),RULE,2.)
		show_text(DIGITS,"SICHERHEIT NORD",x+2,871,359,21,BLUE)
		show_text(DIGITS,"SN / %02d"%(1+start/6+sheet),x+419,871,115,21,BLUE)
	for i in 33:
		var alpha=float(i)/33.
		draw_rect(Rect2(606+i,0,68-i*2,910),Color(.14,.08,.04,.019*alpha))
	draw_line(Vector2(640,0),Vector2(640,910),Color(.21,.17,.12,.43),2.)
