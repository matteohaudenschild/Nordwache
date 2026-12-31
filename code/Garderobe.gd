extends RefCounted

# Derselbe Fahrer behält Haar und Kleidung beim Anhalten, Aussteigen
# und über die drei Detailstufen hinweg. Alle Farben verwenden dieselben
# Grundtexturen, damit das Stadtviertel keine weiteren Atlanten belegt.
const JACKET=["405061","614835","893e36","405747","43527a","594d60","366868","745e4c","976f55"]
const HAIR=["423229","291f1d","483126","3d302a","282322","44332f","272023","554237","534032"]
const CLOTH=[Vector3(.326,.571,1.15),Vector3(1.124,.98,.872),Vector3(1.109,1.034,1.),
	Vector3(.61,.86,.92),Vector3(1.094,1.06,.955),Vector3(.928,1.06,.801)]
static var catalog={}
static func choose(serial:int,rider:=false)->int:
	return 1+posmod(serial*7+floori(serial/9.)+(4 if rider else 1),JACKET.size())

static func variation(id:int,no:int)->bool:
	if id==4:return no in [3,8]
	if id==2:return no in [1,3,7,9]
	if id==5:return no in [2,3,6,10]
	return id in [1,3] and no in [1,4,6,8]

static func material(base:Material,id:int,no:int,index:int)->Material:
	if no==0 or id==0:return base
	var key=Vector3i(id,no,index)
	if key in catalog:return catalog[key]
	var m=base.duplicate()
	if index==1:
		m.set_shader_parameter("variante",no)
		var color=Color(JACKET[(no+id*2-1)%JACKET.size()])
		if variation(id,no):
			m.set_shader_parameter("schnitt",[0,5,1,5,6,3][id])
			if no==10:color=Color("246469")
		m.set_shader_parameter("ziel",color)
	elif index==3:
		m.set_shader_parameter("pigment",Color(HAIR[(no+id*4-1)%HAIR.size()]))
		m.set_shader_parameter("staerke",.234 if id in [2,3,5] else .471)
	catalog[key]=m
	return m

# Tangentennormalen der Falten in RG, Eigenverschattung in B. Die
# Schnittnamen bleiben auch bei umgefärbten Jacken an ihre UVs gebunden.
static var folds={}
static func load_folds()->bool:
	var f=FileAccess.open("res://personen/stoffe.nord",FileAccess.READ)
	if not f or f.get_32()!=0x4e575431:return false
	var n=f.get_32()
	if n!=1024 or f.get_32()!=6:return false
	var sets={}
	for i in 6:
		var key=f.get_pascal_string()
		var size=f.get_32()
		if not key.begins_with("clothes_") or key in sets or size<1 or size>f.get_length()-f.get_position():return false
		var bytes=f.get_buffer(size).decompress(3*n*n,FileAccess.COMPRESSION_ZSTD)
		if bytes.size()!=3*n*n:return false
		var im=Image.create_from_data(n,n,false,Image.FORMAT_RGB8,bytes)
		im.generate_mipmaps()
		sets[key]=ImageTexture.create_from_image(im)
	if f.get_position()!=f.get_length():return false
	folds=sets
	return true

static func clothing(tex:Texture2D,id:int,key:String)->ShaderMaterial:
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://code/Kleidung.gdshader")
	mat.set_shader_parameter("farbe",tex)
	mat.set_shader_parameter("basis",CLOTH[id])
	mat.set_shader_parameter("schnitt",id)
	if folds.is_empty() and not load_folds():push_error("Stoffkarten fehlen")
	if key in folds:
		mat.set_shader_parameter("falten",folds[key])
		mat.set_shader_parameter("naehte",true)
	mat.set_shader_parameter("gewebe",preload("res://pbr/cotton_jersey_Diffuse.jpg"))
	mat.set_shader_parameter("relief",preload("res://pbr/cotton_jersey_nor_gl.jpg"))
	return mat

static func hair(tex:Texture2D,id:int)->ShaderMaterial:
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://code/Haar.gdshader")
	mat.render_priority=-49
	mat.set_shader_parameter("farbe",tex)
	mat.set_shader_parameter("schwelle",[.261,.302,.385,.276,.284,.391][id])
	return mat

# Hosen, Röcke und Oberteile haben getrennte UV-Inseln im selben Netz.
# Segmente anhand ihrer Kanten zusammenfassen. Dadurch verläuft der
# Farbwechsel an der Naht, selbst wenn der Saum die Hüfte überdeckt.
static func component(ids:PackedInt32Array,node:int)->int:
	while ids[node]!=node:
		ids[node]=ids[ids[node]]
		node=ids[node]
	return node

# Beim Parka liegen Kragen, Steg und die beiden Hemdhälften auf vier
# eigenen Inseln. Die Zwischenräume sind auf allen Stufen unbenutzt.
static func shirt_uv(uv:Vector2)->bool:
	return ((uv.x<.21 and uv.y>.181 and uv.y<.223)
		or (uv.x>.608 and uv.x<.804 and uv.y>.55 and uv.y<.64)
		or (uv.x>.575 and uv.x<.699 and uv.y<.307)
		or (uv.x>.834 and uv.y>.243 and uv.y<.551))

static func sections(mesh:Array,key:String):
	var pos:PackedVector3Array=mesh[Mesh.ARRAY_VERTEX]
	var index:PackedInt32Array=mesh[Mesh.ARRAY_INDEX]
	var group=PackedInt32Array()
	group.resize(pos.size())
	for i in pos.size():group[i]=i
	for i in range(0,index.size(),3):
		var a=component(group,index[i])
		group[component(group,index[i+1])]=a
		group[component(group,index[i+2])]=a
	var base=PackedFloat32Array()
	base.resize(pos.size())
	base.fill(INF)
	for i in pos.size():
		var at=component(group,i)
		group[i]=at
		base[at]=minf(base[at],pos[i].y)
	var garment=PackedVector2Array()
	garment.resize(pos.size())
	var parka=key=="clothes_male_casualsuit05"
	var uv:PackedVector2Array=mesh[Mesh.ARRAY_TEX_UV]
	for i in pos.size():
		var root=group[i]
		var shirt=parka and shirt_uv(uv[root])
		garment[i]=Vector2(float(base[root]>.853),float(shirt))
	mesh[Mesh.ARRAY_TEX_UV2]=garment

# Am unteren Saum des Bleistiftrocks lagen einzelne Stützpunkte an der
# Hüfte. Bei gebeugtem Bein blieben sie zwischen den Knien hängen. Die
# Naht verteilt die Bewegung nun stetig auf beide Oberschenkel.
static func seam(mesh:Array):
	var pts:PackedVector3Array=mesh[Mesh.ARRAY_VERTEX]
	var weights:PackedFloat32Array=mesh[Mesh.ARRAY_WEIGHTS]
	var bones:PackedInt32Array=mesh[Mesh.ARRAY_BONES]
	for i in pts.size():
		var p=pts[i]
		var y=p.y
		var amount=1.-smoothstep(.774,.961,y)
		if amount<=.0:continue
		var side=smoothstep(-.059,.059,p.x)
		var pelvis=.0
		for j in 4:
			var joint=bones[i*4+j]
			if joint==0 or joint==1:pelvis+=weights[i*4+j]
		pelvis=lerpf(pelvis,.0,amount)
		bones[i*4]=0
		bones[i*4+1]=8
		bones[i*4+2]=14
		weights[i*4]=pelvis
		weights[i*4+1]=(1.-pelvis)*(1.-side)
		weights[i*4+2]=(1.-pelvis)*side
		weights[i*4+3]=.0
		var front=smoothstep(.0,.113,p.z)
		pts[i].z+=amount*(.0072*front+.002)
