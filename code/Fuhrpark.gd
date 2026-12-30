extends RefCounted
# Vorbereitete Blender-Geometrie. Die Spielwelt und die Kollisionen sind in Metern.
const MODEL=preload("res://code/Fahrzeug.gdshader")
const GLASS=preload("res://code/Scheiben.gdshader")
const RIM=preload("res://code/Lenksaeule.gd")
const FAR=preload("res://code/Fernwagen.gdshader")
var materials={}
var hubs={}
var curves=[]
var individual: Array[ShaderMaterial]=[]
var lighting:=Vector3(-1.,-1.,-1.)
var distance_paints={}
# Mittelpunkte, Abstand, Aperturhöhe und Neigung der Projektoren
# je Bauform. Hinten bezeichnen x/y/w/h den Ausschnitt der Streuscheibe.
const LENS=[
	Vector4(.440,.740,.704,.041),Vector4(.457,.723,.666,.032),
	Vector4(.453,.682,.694,.051),Vector4(.470,.733,.837,.037),
	Vector4(.582,.869,.745,.163)]
const REAR=[
	Vector4(.470,.882,.398,.142),Vector4(.504,.831,.348,.146),
	Vector4(.504,.856,.352,.141),Vector4(.470,.944,.394,.179),
	Vector4(.826,.652,.118,.709)]
const COLORS=["a01d28","355068","c3c6c6","2d333b","e7e8e4","3d4c48","c5b9a2","484552","b9c9d8","172a43","81868c","72232d","413f3c","ced3d7","485f69","a9a69b"]
class Paint:
	var body:ShaderMaterial
	var far:ShaderMaterial
	var prev:=-1
	var dents:=[]
	var window:ShaderMaterial
	var last_hub:=-1.
	var lock:=.0
	var open:=Vector2.ZERO
	func wheel(steer:float):
		if absf(steer-lock)<.00001:return
		lock=steer
		body.set_shader_parameter("drehwinkel",-steer*RIM.GEAR)
	func lower(value:Vector2):
		if open==value:return
		open=value
		if window:window.set_shader_parameter("oeffnung",open)
	func wipe(phase:float):
		if phase==last_hub:return
		last_hub=phase
		if window:window.set_shader_parameter("wischzeit",phase)
		var angle:=1.515*(.5-.5*cos(phase*TAU)) if phase>.0 else .0
		body.set_shader_parameter("hub",angle)
	func state(engine:bool,lamps:bool,braking:bool,indicator:int,reverse:bool):
		var value=int(engine)+int(lamps)*2+int(braking)*4+int(reverse)*8+(indicator+1)*16
		if prev==value:return
		prev=value
		body.set_shader_parameter("bewegt",engine)
		body.set_shader_parameter("an",float(lamps))
		body.set_shader_parameter("bremsen",float(braking))
		body.set_shader_parameter("blinker",float(indicator))
		body.set_shader_parameter("rueckwaerts",reverse)
	func reset():
		state(false,false,false,0,false)
		wipe(-1.)
		wheel(.0)
		lower(Vector2.ZERO)
		if dents.is_empty():return
		dents.clear()
		body.set_shader_parameter("falte",Vector4.ZERO)
		body.set_shader_parameter("knick",Vector4.ZERO)
	func impact(p:Vector2,inward:Vector2,intensity:float):
		var amount:=clampf((intensity-2.25)*.017,0.,.176)
		if amount<.008:return
		var point:=Vector4(p.x,p.y,inward.x*amount,inward.y*amount)
		var write_index:=dents.size()
		for j in dents.size():
			var v:Vector4=dents[j]
			if p.distance_to(Vector2(v.x,v.y))<.53:
				var previous=Vector2(v.z,v.w).length()
				if previous>amount:return
				write_index=j
				break
		if write_index==2:
			var a=Vector2(dents[0].z,dents[0].w).length()
			var b=Vector2(dents[1].z,dents[1].w).length()
			if minf(a,b)>amount:return
			write_index=0 if a<b else 1
		if write_index==dents.size():dents.append(point)
		else:dents[write_index]=point
		body.set_shader_parameter("falte" if write_index==0 else "knick",point)

func windshield(p:Paint,model:MeshInstance3D):
	# Geparkte Autos können sich eine Scheibe teilen. Jedes benutzte
	# Fahrzeug behält die Phase beider Blätter in seiner eigenen Kopie.
	if not p.window:
		p.window=materials.getoent.duplicate()
		p.window.set_shader_parameter("wischzeit",p.last_hub)
		p.window.set_shader_parameter("oeffnung",p.open)
		individual.append(p.window)
	model.set_surface_override_material(1,p.window)

func setup_glass(m:ShaderMaterial,i:int):
	m.set_shader_parameter("linse",LENS[i])
	m.set_shader_parameter("heck",REAR[i])
	m.set_shader_parameter("bauform",i)
	var wheel=RIM.COLUMN[str(i)]
	var center:Vector3=wheel[0]
	m.set_shader_parameter("saeule",Vector4(center.x,center.y,center.z,wheel[2]))
	if not curves.is_empty():
		var shape=curves[i]
		m.set_shader_parameter("scheibe",Vector4(shape[0],shape[1],shape[2],shape[3]))
		m.set_shader_parameter("quer",Vector4(shape[4],shape[5],shape[6],shape[7]))
func paint(serial:int,key:String)->Paint:
	var p=Paint.new()
	if key=="dienst":
		p.body=materials.dienstlack
		return p
	var index=(serial*53+int(key)*13+int(serial/7.))%COLORS.size()
	if key=="4" and serial%3!=1:index=4
	var color=Color(COLORS[index])
	p.body=materials.zivillack.duplicate()
	setup_glass(p.body,int(key))
	p.body.set_shader_parameter("lackfarbe",color)
	p.body.set_shader_parameter("nummer",float((serial*29+int(key)*7)%64))
	individual.append(p.body)
	if not index in distance_paints:
		var distant=materials.fernlack.duplicate()
		distant.set_shader_parameter("lackfarbe",color)
		individual.append(distant)
		distance_paints[index]=distant
	p.far=distance_paints[index]
	return p

func load_cars(k)->bool:
	var f=FileAccess.open("res://art/fuhrpark.nord",FileAccess.READ)
	# Überspringbare Debug-Prüfungen dürfen nie den Dateizeiger bewegen.
	if not f or f.get_32()!=0x534e4631:return false
	var count=f.get_32()
	if count<1 or count>256:return false
	for i in count:
		var key=k.read_name(f)
		var mesh=ArrayMesh.new()
		for j in f.get_32():
			var label=k.read_name(f)
			var n=f.get_32()
			var c=f.get_32()
			if n<=0 or c<=0 or n*56+c*4>f.get_length()-f.get_position():return false
			var a=[]
			a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX]=f.get_buffer(n*12).to_vector3_array()
			a[Mesh.ARRAY_NORMAL]=f.get_buffer(n*12).to_vector3_array()
			a[Mesh.ARRAY_COLOR]=f.get_buffer(n*16).to_color_array()
			a[Mesh.ARRAY_TEX_UV]=f.get_buffer(n*8).to_vector2_array()
			a[Mesh.ARRAY_TEX_UV2]=f.get_buffer(n*8).to_vector2_array()
			a[Mesh.ARRAY_INDEX]=f.get_buffer(c*4).to_int32_array()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
			if not label in materials:
				var m=ShaderMaterial.new()
				m.shader=GLASS if label=="getoent" else FAR if label=="fernlack" else MODEL
				if m.shader!=FAR:
					k.set_probe(m)
					m.set_shader_parameter("taufilm",load("res://art/tau.png"))
					m.set_shader_parameter("stadt",load("res://pbr/"+k.SPIEGEL[0]+".hdr"))
					m.set_shader_parameter("abend",load("res://pbr/"+k.SPIEGEL[1]+".hdr"))
				if m.shader==MODEL:
					setup_glass(m,0)
					m.set_shader_parameter("einsaetze",load("res://art/einsaetze.png"))
					m.set_shader_parameter("optik",load("res://art/optik.png"))
					m.set_shader_parameter("schilder",load("res://art/kenn.png") if label=="dienstlack" else load("res://art/schilder.png"))
					m.set_shader_parameter("stern",load("res://art/lenker.png"))
					m.set_shader_parameter("folie",load("res://art/folierung.png"))
					m.set_shader_parameter("praegeform",load("res://art/flanke.png"))
					m.set_shader_parameter("profil",load("res://art/reifen_normal.png"))
					m.set_shader_parameter("dienst",label=="dienstlack")
				materials[label]=m
			mesh.surface_set_material(j,materials[label])
		k.meshes[key]=mesh
	var anchors=JSON.parse_string(k.read_name(f))
	if not anchors is Dictionary or anchors.size()<6:return false
	curves=anchors.get("_wischer",[])
	if curves.size()!=5:return false
	for curve in curves:
		if not curve is Array or curve.size()!=8 or curve[7]<=.0 or curve[7]>=1.:return false
	anchors.erase("_wischer")
	setup_glass(materials.dienstlack,0)
	setup_glass(materials.zivillack,0)
	for name in anchors:
		hubs[name]=[]
		for side in ["FL","RL","FR","RR"]:
			var v=anchors[name][side]
			hubs[name].append(Vector3(v[0],v[1]+.006,v[2]))
	f.close()
	print("Fuhrpark • ",hubs.size()," Radsätze, Lack und Verglasung bereit")
	return true

func weather(t:float,rain:bool):
	# Der Übergang vom Menü in die Schicht behält meistens das Wetter.
	# In diesem Fall auch die einzelnen Lackfarben unverändert lassen.
	var current=Vector3(t,float(rain),individual.size())
	if lighting==current:return
	lighting=current
	lens.set_shader_parameter("spaet",t)
	lens.set_shader_parameter("regen",float(rain))
	for m in materials.values()+individual:
		m.set_shader_parameter("spaet",t)
		if m.shader!=FAR:m.set_shader_parameter("regen",float(rain))

# Die Abmessungen stammen aus den jeweiligen Scheinwerferöffnungen des Modells.
const OPTIK={
	"dienst":Vector3(.581,.704,-2.047),"0":Vector3(.581,.704,-2.047),
	"1":Vector3(.594,.649,-2.156),"2":Vector3(.671,.692,-2.112),
	"3":Vector3(.566,.817,-2.152),"4":Vector3(.674,.823,-2.234)}
var glow_mesh={}
var lens=ShaderMaterial.new()
func glare(key:String):
	if key in glow_mesh:return glow_mesh[key]
	if not lens.shader:lens.shader=preload("res://code/Scheinwerfer.gdshader")
	var mesh=ArrayMesh.new()
	var a=[]
	a.resize(Mesh.ARRAY_MAX)
	var vert=PackedVector3Array()
	var tex=PackedVector2Array()
	for s in [-1.,1.]:
		var anchor:Vector3=OPTIK[key]
		anchor.x*=s
		for p in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.ONE,Vector2.DOWN,Vector2.ZERO]:
			vert.append(anchor+Vector3((p.x-.5)*1.537,(.5-p.y)*1.219,-.015))
			tex.append(p)
	a[Mesh.ARRAY_VERTEX]=vert
	a[Mesh.ARRAY_TEX_UV]=tex
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	mesh.surface_set_material(0,lens)
	glow_mesh[key]=mesh
	return mesh
func lamps(parent,key:String):
	var frame=MeshInstance3D.new()
	frame.mesh=glare(key)
	frame.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	frame.visibility_range_end=57.
	frame.visible=false
	parent.add_child(frame)
	return frame
