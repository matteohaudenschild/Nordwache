extends RefCounted
# Vorbereitete Blender-Geometrie. Die Spielwelt und die Kollisionen sind in Metern.
const TYRES=preload("res://code/Rad.gdshader")
const MODEL=preload("res://code/Fahrzeug.gdshader")
const GLASS=preload("res://code/Scheiben.gdshader")
const RIM=preload("res://code/Lenksaeule.gd")
const PLATE=preload("res://code/Kennzeichen.gd")
const FAR=preload("res://code/Fernwagen.gdshader")
var materials={}
var hubs={}
var footprints={}
var doors={}
var mounts={}
var curves=[]
var individual: Array[ShaderMaterial]=[]
var lighting:=Vector3(-1.,-1.,-1.)
var distance_paints={}
var smooth_shells={}
var split_shells={}
# Mittelpunkte, Abstand, Aperturhöhe und Neigung der Projektoren
# je Bauform. Hinten bezeichnen x/y/w/h den Ausschnitt der Streuscheibe.
const HINGE=[
	Vector2(.879,-.735),Vector2(.856,-.658),Vector2(.854,-.821),
	Vector2(.862,-.689),Vector2(.949,-1.424)]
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
	var wing=preload("res://code/Spiegelgelenk.gd").new()
	var registration:=""
	var body:ShaderMaterial
	var far:ShaderMaterial
	var prev:=-1
	var dents:=[]
	var marks:=[]
	var condition:=Vector4.ONE
	var front:=Vector2(.58,-2.047)
	var rear:=Vector2(.699,2.025)
	var private_far:=false
	var palette:Array[ShaderMaterial]
	var views:Array[MeshInstance3D]=[]
	const POINTS=["falte","knick","delle3","delle4","delle5","delle6"]
	const WEAR=["spur1","spur2","spur3","spur4","spur5","spur6"]
	var dense:Dictionary
	var simple:Dictionary
	var damaged:=false
	var shared_window:ShaderMaterial
	var window:ShaderMaterial
	var last_hub:=-1.
	var last_tail:=-1.
	var rear_wiper:=false
	var lock:=.0
	var steering_ratio:float=RIM.RATIOS.dienst
	var open:=Vector2.ZERO
	var joint:=Vector2.ZERO
	var swing:=Vector2.ZERO
	# Nur geöffnete oder eingeklappte Fahrzeuge brauchen eine getrennte
	# Schatteninstanz. In Parkreihen bleibt die Vorlage gemeinsam.
	func shade():
		var own=wing.display!=Vector2.ZERO or swing!=Vector2.ZERO
		for view in views:
			if not is_instance_valid(view) or not view.has_meta("wurfschatten"):continue
			var caster=view.get_meta("wurfschatten")
			var shared=caster.get_meta("basis")
			if not own:
				caster.material_override=shared
				continue
			if caster.material_override==shared:caster.material_override=shared.duplicate()
			var mat=caster.material_override
			mat.set_shader_parameter("offen",swing)
			mat.set_shader_parameter("gelenke",body.get_shader_parameter("gelenke"))
			mat.set_shader_parameter("nachgeben",body.get_shader_parameter("nachgeben"))

	func wing_pose(t:float):
		var last=wing.display
		wing.render(body,t)
		if last!=wing.display:shade()

	func doors(angles:Vector2):
		if swing==angles:return
		swing=angles
		shade()
		var turns=Vector4(cos(angles.x)-1.,-sin(angles.x),cos(angles.y)-1.,sin(angles.y))
		for mat in [body,window]:
			if not mat:continue
			mat.set_shader_parameter("angel",joint)
			mat.set_shader_parameter("tueren",turns)

	func wheel(steer:float):
		if absf(steer-lock)<.00001:return
		lock=steer
		body.set_shader_parameter("drehwinkel",-steer*steering_ratio)
	func lower(value:Vector2):
		if open==value:return
		open=value
		if window:window.set_shader_parameter("oeffnung",open)
	func wipe(phase:float):
		# Auf drei Frontzyklen kommt ein Wischvorgang am Heck.
		# Nach dem Rücklauf bleibt die trockene Bahn noch sichtbar.
		var front_time:=fposmod(phase,1.) if phase>=1. else phase
		if front_time!=last_hub:
			last_hub=front_time
			if window:window.set_shader_parameter("wischzeit",front_time)
			var angle:=1.515*(.5-.5*cos(front_time*TAU)) if front_time>.0 else .0
			body.set_shader_parameter("hub",angle)
		if not rear_wiper or phase==last_tail:return
		var active:=phase>.0 and phase<1.
		if active or (last_tail>.0 and last_tail<1.):
			body.set_shader_parameter("heckhub",2.754*(.5-.5*cos(phase*TAU)) if active else .0)
		if window:window.set_shader_parameter("heckzeit",phase)
		last_tail=phase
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
		wing.reset()
		wing_pose(1.)
		state(false,false,false,0,false)
		wipe(-1.)
		wheel(.0)
		lower(Vector2.ZERO)
		doors(Vector2.ZERO)
		if dents.is_empty():return
		dents.clear()
		marks.clear()
		apply_damage()

	func separate():
		if private_far or not far:return
		# Nur nach einem Kontakt braucht der ferne Wagen eine eigene
		# Lackinstanz. Sonst teilen sich gleichfarbige Fahrzeuge eine einzige.
		var shared=far
		far=shared.duplicate()
		private_far=true
		palette.append(far)
		for mesh in views:
			if is_instance_valid(mesh) and mesh.get_surface_override_material(0)==shared:
				mesh.set_surface_override_material(0,far)

	func shell(mesh:Mesh)->Mesh:
		return dense.get(mesh,mesh) if damaged else simple.get(mesh,mesh)

	func geometry():
		var requested:=false
		for point in dents:
			if Vector2(point.z,point.w).length_squared()>.00004:
				requested=true
				break
		if requested==damaged:return
		damaged=requested
		for view in views:
			if not is_instance_valid(view):continue
			var target=shell(view.mesh)
			if target!=view.mesh:view.mesh=target

	# Bruchpunkt auf der Streuscheibe, vor der Verformung. Die jeweils
	# stärkste örtliche Belastung zählt auch bei einem zweiten Zusammenstoß.
	func cracks_at(k:int,energy:Vector4,idx:Vector4i,section:Vector4)->Vector4:
		var pair=Vector4.ZERO
		for j in 2:
			var i=k+j
			if energy[i]<.039:continue
			var point:Vector4=dents[idx[i]]
			var hit:Vector4=marks[idx[i]]
			var lateral=absf(point.x)+.224*point.z*signf(point.x)
			if k==0:
				pair[2*j]=clampf(lateral,section.x+.018,section.y-.018)
				pair[2*j+1]=section.z+clampf((hit.x-.611)*.145,-.31*section.w,.24*section.w)
			else:
				pair[2*j]=section.x+section.z*clampf((lateral-section.x)/section.z,.183,.856)
				pair[2*j+1]=section.y+section.w*clampf(.27+hit.x-.551+.215*point.w,.159,.71)
		return pair

	# Die unbewegten Parkreihen teilen die Verglasung. Erst ein Treffer,
	# ein Türgriff oder ein Fahrer benötigt eine eigene Scheibe. Auch der
	# geparkte Zwilling des Spielerfahrzeugs bekommt dann dasselbe Glas.
	func split_glass():
		if window or not shared_window:return
		window=shared_window.duplicate()
		window.set_shader_parameter("wischzeit",last_hub)
		window.set_shader_parameter("heckzeit",last_tail)
		window.set_shader_parameter("oeffnung",open)
		if swing!=Vector2.ZERO:
			window.set_shader_parameter("angel",joint)
			window.set_shader_parameter("tueren",body.get_shader_parameter("tueren"))
		palette.append(window)
		for view in views:
			if not is_instance_valid(view) or not view.mesh or view.mesh.get_surface_count()<2:continue
			if view.mesh.surface_get_material(1)==shared_window:view.set_surface_override_material(1,window)

	func apply_damage():
		geometry()
		condition=Vector4.ONE
		var hardest=Vector4.ZERO
		var origin=Vector4i.ZERO
		if not dents.is_empty():
			separate()
			split_glass()
		for j in dents.size():
			var v:Vector4=dents[j]
			var hit=Vector2(v.x,v.y)
			var crush=Vector2(v.z,v.w).length()
			for i in 4:
				var lamp=front if i<2 else rear
				var x=lamp.x*(-1. if i%2==0 else 1.)
				var distance=hit.distance_to(Vector2(x,lamp.y))
				var factor=1.-smoothstep(.097,.578,distance)
				var energy=crush*factor
				if energy>hardest[i]:
					hardest[i]=energy
					origin[i]=j
					condition[i]=1.-smoothstep(.039,.116,energy)
		if window:
			window.set_shader_parameter("sprung_vorn",cracks_at(0,hardest,origin,body.get_shader_parameter("linse")))
			window.set_shader_parameter("sprung_hinten",cracks_at(2,hardest,origin,body.get_shader_parameter("heck")))
		for mat in [body,far if private_far else null,window]:
			if not mat:continue
			mat.set_shader_parameter("anzahl",dents.size())
			mat.set_shader_parameter("zustand",condition)
			for i in 6:
				mat.set_shader_parameter(POINTS[i],dents[i] if i<dents.size() else Vector4.ZERO)
				mat.set_shader_parameter(WEAR[i],marks[i] if i<marks.size() else Vector4.ZERO)

	func weight(point:Vector4,mark:Vector4)->float:
		return Vector2(point.z,point.w).length()+.018*mark.z+.016*absf(mark.y)

	func place(point:Vector4,mark:Vector4):
		var p=Vector2(point.x,point.y)
		var write_index=dents.size()
		var value=weight(point,mark)
		var minimum=INF
		var weakest=-1
		for j in dents.size():
			var old:Vector4=dents[j]
			var strength=weight(old,marks[j])
			if p.distance_to(Vector2(old.x,old.y))<.46:
				if strength>=value:return
				write_index=j
				break
			if strength<minimum:
				minimum=strength
				weakest=j
		if write_index==6:
			if minimum>=value:return
			write_index=weakest
		if write_index==dents.size():
			dents.append(point)
			marks.append(mark)
		else:
			dents[write_index]=point
			marks[write_index]=mark
		apply_damage()

	func impact(p:Vector2,inward:Vector2,intensity:float,skid:=.0):
		var amount=clampf((intensity-2.25)*.017,0.,.176)
		var graze=smoothstep(.71,7.86,absf(skid))*smoothstep(.035,.814,intensity)
		if (amount<.008 and graze<.095) or inward.is_zero_approx():return
		var delta=inward.normalized()*maxf(amount,.0022)
		var offset=Vector4(p.x,p.y,delta.x,delta.y)
		var height=.551+.047*sin(p.x*11.+p.y*3.47)+.023*minf(1.,amount/.107)
		var scrape=-signf(skid)*graze*.715
		var abrasion=clampf(.23+amount*3.87+.37*graze,.0,1.)
		place(offset,Vector4(height,scrape,abrasion,clampf(amount/.176,.0,1.)))

	func restore(points,wear):
		if not points is Array:return
		for i in mini(6,points.size()):
			var point=points[i]
			if not point is Vector4 or not point.is_finite():continue
			var kick=Vector2(point.z,point.w)
			if absf(point.x)>2. or absf(point.y)>3. or kick.length()>.177 or kick.length()<.001:continue
			if wear is Array and i<wear.size():
				var mark=wear[i]
				if mark is Vector4 and mark.is_finite() and mark.x>=.45 and mark.x<=.7 and absf(mark.y)<=.756 and mark.z>=.0 and mark.z<=1. and mark.w>=.0 and mark.w<=1.:
					place(point,mark)
					continue
			# Ältere Spielstände speichern nur die zwei Verschiebungen.
			impact(Vector2(point.x,point.y),kick.normalized(),2.25+kick.length()/.017)

func windshield(p:Paint,model:MeshInstance3D):
	p.split_glass()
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
	p.palette=individual
	p.shared_window=materials.getoent
	p.rear_wiper=key in ["dienst","0","1","3"]
	p.dense=split_shells
	p.simple=smooth_shells
	p.steering_ratio=RIM.RATIOS[key]
	p.wing.profile=mounts[key]
	p.joint=HINGE[0 if key=="dienst" else int(key)]
	p.front=Vector2(OPTIK[key].x,OPTIK[key].z)
	var rear_pos=preload("res://code/Fahrlicht.gd").REAR[key]
	p.rear=Vector2(rear_pos.x,rear_pos.z)
	if key=="dienst":
		p.registration=PLATE.SERVICE
		p.body=materials.dienstlack
		return p
	var index=(serial*53+int(key)*13+int(serial/7.))%COLORS.size()
	if key=="4" and serial%3!=1:index=4
	var color=Color(COLORS[index])
	p.body=materials.zivillack.duplicate()
	setup_glass(p.body,int(key))
	p.body.set_shader_parameter("lackfarbe",color)
	var glyphs=PLATE.digits(serial)
	p.registration=PLATE.label(glyphs)
	p.body.set_shader_parameter("kennung",glyphs)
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
	if not f:return false
	var format=f.get_32()
	if format!=0x534e4631 and format!=0x534e4632:return false
	var count=f.get_32()
	if count<1 or count>256:return false
	for i in count:
		var key=k.read_name(f)
		var mesh=ArrayMesh.new()
		var reinforced:ArrayMesh
		var surfaces=f.get_32()
		if surfaces<1 or surfaces>16:return false
		for j in surfaces:
			var label=k.read_name(f)
			var n=f.get_32()
			var c=f.get_32()
			var base=f.get_32() if format==0x534e4632 else n
			var extra=f.get_32() if format==0x534e4632 else 0
			if base<=0 or base>n or c<=0 or c%3 or extra%3:return false
			if n*56+(c+extra)*4>f.get_length()-f.get_position():return false
			var wheel_lod=extra>0 and label=="radnah" and base==n
			if extra>0 and (j!=0 or (base==n and not wheel_lod)):return false
			if wheel_lod and (extra>=c or c<=0):return false
			var a=[]
			a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX]=f.get_buffer(n*12).to_vector3_array()
			a[Mesh.ARRAY_NORMAL]=f.get_buffer(n*12).to_vector3_array()
			a[Mesh.ARRAY_COLOR]=f.get_buffer(n*16).to_color_array()
			a[Mesh.ARRAY_TEX_UV]=f.get_buffer(n*8).to_vector2_array()
			a[Mesh.ARRAY_TEX_UV2]=f.get_buffer(n*8).to_vector2_array()
			a[Mesh.ARRAY_INDEX]=f.get_buffer(c*4).to_int32_array()
			# Beim Rad bleibt der Vertexpuffer gleich. Godot wählt anhand der
			# projizierten Größe, ob die schmalen Rillen aufgelöst werden.
			var lods={}
			if wheel_lod:
				lods[.0086]=f.get_buffer(extra*4).to_int32_array()
			# Bei der Karosserie braucht der erste Anstoß nur einen
			# Mesh-Wechsel. Glas und Lack bleiben gleich.
			elif extra>0:
				reinforced=ArrayMesh.new()
				var dense=a.duplicate()
				dense[Mesh.ARRAY_INDEX]=f.get_buffer(extra*4).to_int32_array()
				reinforced.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,dense)
				for attr in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_COLOR,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2]:
					a[attr]=a[attr].slice(0,base)
			elif reinforced:
				reinforced.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
			if j==0 and key.begins_with("verkehr") and key.length()==8:
				doors[int(key.right(1))]=preload("res://code/Tuerschatten.gd").extract(a)
				mounts[key.right(1)]=preload("res://code/Spiegelgelenk.gd").extract(a)
				if not mounts[key.right(1)]:return false
			if j==0 and key=="wagen":
				mounts["dienst"]=preload("res://code/Spiegelgelenk.gd").extract(a)
				if not mounts["dienst"]:return false
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,[],lods)
			if not label in materials:
				var m=ShaderMaterial.new()
				m.shader=TYRES if label in ["radnah","reifen"] else GLASS if label=="getoent" else FAR if label=="fernlack" else MODEL
				if m.shader!=FAR:
					k.set_probe(m)
					if m.shader!=TYRES:m.set_shader_parameter("taufilm",load("res://art/tau.png"))
					m.set_shader_parameter("stadt",load("res://pbr/"+k.SPIEGEL[0]+".hdr"))
					m.set_shader_parameter("abend",load("res://pbr/"+k.SPIEGEL[1]+".hdr"))
				if m.shader==TYRES:
					m.set_shader_parameter("lauf",preload("res://art/laufflaeche.png"))
					m.set_shader_parameter("praegung",preload("res://art/flanke.png"))
					m.set_shader_parameter("einsaetze",preload("res://art/einsaetze.png"))
				if m.shader==MODEL or m.shader==GLASS:
					m.set_shader_parameter("lackspuren",preload("res://art/lackspuren.png"))
				if m.shader==MODEL:
					setup_glass(m,0)
					m.set_shader_parameter("einsaetze",load("res://art/einsaetze.png"))
					m.set_shader_parameter("optik",load("res://art/optik.png"))
					m.set_shader_parameter("schilder",load("res://art/kenn.png") if label=="dienstlack" else load("res://art/schilder.png"))
					m.set_shader_parameter("stern",load("res://art/lenker.png"))
					m.set_shader_parameter("folie",load("res://art/folierung.png"))
					m.set_shader_parameter("praegeform",load("res://art/flanke.png"))
					m.set_shader_parameter("profil",load("res://art/reifen_normal.png"))
					m.set_shader_parameter("polster",load("res://pbr/cotton_jersey_nor_gl.jpg"))
					m.set_shader_parameter("dienst",label=="dienstlack")
				materials[label]=m
			mesh.surface_set_material(j,materials[label])
			if reinforced:reinforced.surface_set_material(j,materials[label])
		if reinforced:
			split_shells[mesh]=reinforced
			smooth_shells[reinforced]=mesh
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
# Zentren der in Blender erzeugten Linsen. Die erste Seite wird gespiegelt.
# Der Lichtschein sitzt vor jedem einzelnen Projektor, auch in Nahaufnahme.
const PROJECTORS=[
	[Vector3(.50496,.70003,-2.00255),Vector3(.67501,.70891,-1.98066)],
	[Vector3(.51411,.66196,-2.12174),Vector3(.66638,.66977,-2.10493)],
	[Vector3(.51055,.69363,-2.08415),Vector3(.62479,.69312,-2.07011)],
	[Vector3(.52642,.83315,-2.10861),Vector3(.67679,.84160,-2.09244)],
	[Vector3(.705,.748,-2.20267)]]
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
	var side=PackedColorArray()
	var lights=PROJECTORS[int(key) if key!="dienst" else 0]
	for s in [-1.,1.]:
		for origin in lights:
			var anchor:Vector3=origin
			anchor.x*=s
			for p in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.ONE,Vector2.DOWN,Vector2.ZERO]:
				vert.append(anchor+Vector3((p.x-.5)*1.537,(.5-p.y)*1.219,.0))
				tex.append(p)
				side.append(Color(float(s>0.),1. if lights.size()==1 else .511,0.,1.))
	a[Mesh.ARRAY_VERTEX]=vert
	a[Mesh.ARRAY_TEX_UV]=tex
	a[Mesh.ARRAY_COLOR]=side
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
