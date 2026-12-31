extends RefCounted

# Die Oberflächen der Nahansicht stehen bei der Lichtberechnung auch
# für die beiden kleinen Stufen Modell. Keine Texturen oder Strahlen
# zur Laufzeit. Das vierte Farbfeld bleibt für die Verdeckung frei.
static var entries={}
static func load_all()->bool:
	var f=FileAccess.open("res://personen/eigenlicht.nord",FileAccess.READ)
	if not f or f.get_32()!=0x4e574f31 or f.get_32()!=102:return false
	var packed={}
	for j in 102:
		var id=f.get_32()
		var variant=f.get_32()
		var lod=f.get_32()
		var slot=f.get_32()
		if id>=6 or variant>=2 or (id==0 and variant!=0) or lod>=3 or slot>=(2 if variant else 4):return false
		var ix=Vector4i(id,variant,lod,slot)
		var key=f.get_pascal_string()
		var length=f.get_32()
		if packed.has(ix) or key.is_empty() or length<3 or length>f.get_length()-f.get_position():return false
		packed[ix]=[key,f.get_buffer(length)]
	if f.get_position()!=f.get_length():return false
	entries=packed
	return true

static func bind(ix:Vector4i,key:String,arrays:Array)->bool:
	if ix.w>=4:return true
	if not ix in entries:return false
	var data=entries[ix]
	var values:PackedByteArray=data[1]
	if data[0]!=key or values.size()!=arrays[Mesh.ARRAY_VERTEX].size():return false
	var colors=PackedColorArray()
	if ix.w==0:colors=arrays[Mesh.ARRAY_COLOR]
	else:
		colors.resize(values.size())
		colors.fill(Color.WHITE)
	if ix.w==1 and ix.x==0:
		# Auflage des Mikrofons und des Abzeichens am Brustbein.
		# Die Koordinaten bleiben beim Verformen am Stoff.
		var pts:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		for i in values.size():
			var p=pts[i]-Vector3(.0,1.23764,-.034084)
			colors[i]=Color(clampf(.5+p.x/.54,.0,1.),clampf(.5+(p.y-.126)/.58,.0,1.),clampf(.534+2.*p.z,.0,1.),values[i]/255.)
	elif ix.w==2:
		for i in values.size():
			var c=.398+.602*values[i]/255.
			colors[i]=Color(c,c,c)
	else:
		for i in values.size():colors[i].a=values[i]/255.
	arrays[Mesh.ARRAY_COLOR]=colors
	entries.erase(ix)
	return true
