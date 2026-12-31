extends SceneTree
# Für jede Besetzung und jede Detailstufe müssen Naht, Stoff und
# Falten zusammenpassen. Die Falte sitzt immer im selben UV-Raum.
const ACTOR=preload("res://code/Darsteller.gd")
const FABRIC=preload("res://code/Garderobe.gd")
const SUITS=["male_elegantsuit01","female_elegantsuit01","male_casualsuit05","female_elegantsuit01","male_casualsuit01","female_casualsuit01"]
const EXTRA=["-","female_casualsuit01","male_casualsuit03","female_casualsuit01","male_worksuit01","female_elegantsuit01"]
var checks:=0
var errors:=0
var vertices:=0
var seams:=0

func read_name(f:FileAccess)->String:
	return f.get_buffer(f.get_32()).get_string_from_utf8()

func _initialize():call_deferred("go")
func check(ok:bool,what:String):
	checks+=1
	if not ok:
		if errors<16:print("FEHLER ",what)
		errors+=1

func validate(a:Array,parka:bool,level:int,tag:String):
	var uv:PackedVector2Array=a[Mesh.ARRAY_TEX_UV]
	var pieces:PackedVector2Array=a[Mesh.ARRAY_TEX_UV2]
	var tri:PackedInt32Array=a[Mesh.ARRAY_INDEX]
	var shirts=0
	var errors_here=0
	var upper=0
	for i in pieces.size():
		var pair=pieces[i]
		var inside=parka and FABRIC.shirt_uv(uv[i])
		if float(inside)!=pair.y or (pair.y>.5 and pair.x<.5):errors_here+=1
		if pair.y>.5:shirts+=1
		if pair.x>.5:upper+=1
	for i in range(0,tri.size(),3):
		var p=pieces[tri[i]]
		for j in 2:
			if p!=pieces[tri[i+j+1]]:errors_here+=1
	vertices+=pieces.size()
	seams+=tri.size()
	check(errors_here==0,tag+" Mischflächen "+str(errors_here))
	check(upper>12 and pieces.size()-upper>10,tag+" Hosen und Oberteil "+str([upper,pieces.size()]))
	check(shirts==([410,146,71][level] if parka else 0),tag+" Hemd "+str(shirts))

func go():
	ACTOR.load_models(self)
	check(FABRIC.folds.size()==6,"Anzahl der Stoffkarten")
	var used={}
	for no in 11:
		for id in 6:
			if id==0 and no!=0:continue
			var actor=ACTOR.new()
			root.add_child(actor)
			actor.create(self,id,no)
			var special=FABRIC.variation(id,no)
			var name="clothes_"+(EXTRA if special else SUITS)[id]
			for level in 3:
				actor.set_tier(level)
				var msg=str([id,no,level])+" "+name
				var m:ShaderMaterial=actor.actor.get_active_material(1)
				check(m.get_shader_parameter("farbe").resource_path=="res://personen/"+name+".png",msg+" Textur")
				if id!=0:
					check(m.get_shader_parameter("naehte")==true and m.get_shader_parameter("falten")==FABRIC.folds[name],msg+" Nähte")
				else:check(m.get_shader_parameter("naehte")!=true,msg+" Uniform")
				if no>0:check(m.get_shader_parameter("variante")==no,msg+" Variante")
				var mesh=actor.actor.mesh
				if mesh.get_instance_id() in used:continue
				used[mesh.get_instance_id()]=true
				validate(mesh.surface_get_arrays(1),not special and id==2,level,msg)
			actor.queue_free()
	check(used.size()==33,"Netze "+str(used.size()))
	for key in FABRIC.folds:
		var texture:Texture2D=FABRIC.folds[key]
		var img:Image=texture.get_image()
		check(texture.get_size()==Vector2(1024,1024),key+" Auflösung")
		# Bei Dummy-Rendering laufen die Material- und Formtests ohne Bild.
		if img==null or img.is_empty():continue
		check(img.has_mipmaps() and img.get_mipmap_count()==10,key+" Filter")
		var low=Color.WHITE
		var high=Color.BLACK
		for i in 4096:
			var c=img.get_pixel(8+16*(i%64),8+16*(i/64))
			for j in 3:
				low[j]=minf(low[j],c[j])
				high[j]=maxf(high[j],c[j])
		var d=high-low
		check(d.r>.084 and d.g>.08 and d.b>.5,key+" Relief "+str(d))
	print(used.size()," Netze · ",vertices," Punkte · ",seams," Kanten · ",FABRIC.folds.size()," Stoffe")
	print("Stoffe ",checks-errors," bestanden · ",errors," Fehler")
	await process_frame
	await process_frame
	quit(0 if errors==0 else 1)
