extends RefCounted
# Gleiche Bilddaten und Modelle werden für alle Straßenzüge gemeinsam benutzt.
const TILES=preload("res://code/Krone.gdshader")
const LEAVES=preload("res://code/Baumlaub.gdshader")
const CANOPY=preload("res://code/Blaetter.gdshader")
const FURNITURE=preload("res://code/Mobiliar.gdshader")
const LIMITS={
	"bankholz":62.,"stand":41.,"fahrrad":27.,"rennrad":24.,"roller":31.,"kuebel":47.,
	"wacholder":48.,"busch":27.,"grashorst":22.,"gitter":17.,"eimer":37.,"leitkegel":46.,"pfahl":49.,
	"fontaene":74.,"parkteich":65.,"baumrost":27.6,"streu":16.,"unterholz":21.}
var materials: Array[ShaderMaterial]=[]
var crowns: Array=[]
var long_rows: Dictionary={}
var furniture: Array=[]
# Silhouetten aus den Alpha-Masken aller zwölf Blickrichtungen pro Art.
# Jede Zeile enthält die maximale halbe Breite beider Nachbarstreifen in
# Hundertsteln des Bildes. Zwei Prozent Rand schützen die Mipmaps.
const WIDTHS={
	"buche":[2,13,19,24,30,33,33,33,32,31,25,19,3,3,4,6,6],
	"platane":[2,25,32,36,40,43,43,43,41,41,41,37,33,16,4,6,6],
	"ginkgo":[2,8,13,14,18,21,21,22,26,26,25,25,23,16,4,4,4]}
func canopy(kind:String,mat:Material)->ArrayMesh:
	var width=WIDTHS[kind]
	var shape=ArrayMesh.new()
	var pts=PackedVector3Array()
	var tex=PackedVector2Array()
	var idx=PackedInt32Array()
	for i in width.size():
		var v=float(i)/(width.size()-1)
		for edge in [-1.,1.]:
			var x=width[i]*.01*edge
			pts.append(Vector3(x*13.,12.65-13.*v,0.))
			tex.append(Vector2(.5+x,v))
		if i>0:
			var j=2*i
			idx.append_array(PackedInt32Array([j-2,j-1,j,j,j-1,j+1]))
	var channels=[]
	channels.resize(Mesh.ARRAY_MAX)
	channels[Mesh.ARRAY_VERTEX]=pts
	channels[Mesh.ARRAY_TEX_UV]=tex
	channels[Mesh.ARRAY_INDEX]=idx
	shape.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,channels)
	shape.surface_set_material(0,mat)
	return shape

func setup(k)->bool:
	var f=FileAccess.open("res://art/kiez.nord",FileAccess.READ)
	if not f or f.get_32()!=0x53544D31:return false
	var maps={}
	var texture_count=f.get_32()
	if texture_count<1 or texture_count>256:return false
	for j in texture_count:
		var label=k.read_name(f)
		var picture=Image.new()
		var data_size=f.get_32()
		if data_size<1 or data_size>f.get_length()-f.get_position():return false
		if picture.load_png_from_buffer(f.get_buffer(data_size))!=OK:return false
		picture.generate_mipmaps()
		maps[label]=ImageTexture.create_from_image(picture)
	for j in f.get_32():
		var base=k.read_name(f)
		var normal=k.read_name(f)
		var arm=k.read_name(f)
		var leaf=f.get_32()!=0
		var plant=f.get_32()!=0
		var mat=ShaderMaterial.new()
		var avenue_tree=(base.begins_with("ginkgo-tree") or base.begins_with("plane-tree") or base.begins_with("european-beech"))
		mat.shader=LEAVES if leaf and avenue_tree else (CANOPY if leaf else FURNITURE)
		if leaf and avenue_tree:
			mat.set_shader_parameter("gold",base.begins_with("ginkgo-tree"))
			if normal in maps:mat.set_shader_parameter("relief",maps[normal])
		if base in maps:mat.set_shader_parameter("farbe",maps[base])
		if not leaf:
			if normal in maps:
				mat.set_shader_parameter("relief",maps[normal])
				mat.set_shader_parameter("struktur",true)
			if arm in maps:mat.set_shader_parameter("kombi",maps[arm])
			mat.set_shader_parameter("rinde",plant)
			mat.set_shader_parameter("stamm",avenue_tree)
		materials.append(mat)
	var count=f.get_32()
	for j in count:
		var label=k.read_name(f)
		var mesh=ArrayMesh.new()
		for i in f.get_32():
			var material=f.get_32()
			var n=f.get_32()
			var indices=f.get_32()
			if material>=materials.size() or n<1 or indices<1 or n*72+indices*4>f.get_length()-f.get_position():return false
			var a=[]
			a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX]=f.get_buffer(n*12).to_vector3_array()
			a[Mesh.ARRAY_NORMAL]=f.get_buffer(n*12).to_vector3_array()
			a[Mesh.ARRAY_TANGENT]=f.get_buffer(n*16).to_float32_array()
			a[Mesh.ARRAY_TEX_UV]=f.get_buffer(n*8).to_vector2_array()
			a[Mesh.ARRAY_COLOR]=f.get_buffer(n*16).to_color_array()
			a[Mesh.ARRAY_TEX_UV2]=f.get_buffer(n*8).to_vector2_array()
			a[Mesh.ARRAY_INDEX]=f.get_buffer(indices*4).to_int32_array()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
			mesh.surface_set_material(i,materials[material])
		k.meshes[label]=mesh
	f.close()
	for kind in ["platane","buche","ginkgo"]:
		var mat=ShaderMaterial.new()
		mat.shader=TILES
		mat.set_shader_parameter("amber",float(kind=="ginkgo"))
		mat.set_shader_parameter("farbe",load("res://art/krone_"+kind+".png"))
		k.meshes[kind+"_silhouette"]=canopy(kind,mat)
		materials.append(mat)
	print("Straßenraum • ",count," neue Modelle, ",maps.size()," Texturen")
	return true

func avenue(k,rows:Array,kind:String):
	for tf in rows:
		var p=tf.origin
		var variant=abs(int(round(p.x*23.+p.z*6.)))
		var id="ginkgo" if variant%12==2 else ("buche" if kind=="linde" or variant%4==1 else "platane")
		var tree=k.put(id)
		tree.layers=2
		tree.transform=tf
		tree.custom_aabb=AABB(Vector3(-5.41,-.35,-5.41),Vector3(10.82,11.98,10.82))
		tree.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		crowns.append(tree)
		var sector=Vector2i(floori((p.x+50.)/100.),floori((p.z+30.)/100.))
		if sector not in long_rows:long_rows[sector]={}
		var species=long_rows[sector]
		if id not in species:species[id]=[]
		species[id].append(tf)

func finish_avenues(k):
	# Der Kronenshader blendet pro Baum aus. Große Gruppen sparen Aufrufe,
	# ohne einen ganzen Straßenzug an der Gruppengrenze verschwinden zu lassen.
	for sector in long_rows:
		var species=long_rows[sector]
		for id in species:
			k.batch(id+"_silhouette",species[id],0.,0.,false)
			k.groups.back().layers=2
			k.groups.back().extra_cull_margin=6.
	long_rows.clear()

func scatter(k,key:String,rows:Array):
	if key in ["fahrrad","rennrad","roller","eimer","wacholder","kuebel","bankholz","fontaene","parkteich"]:
		for tf in rows:
			var shape=k.put(key)
			shape.transform=tf
			var cast=not (key in ["wacholder","fahrrad","rennrad","fontaene","parkteich"])
			if not cast:shape.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			furniture.append([shape,LIMITS[key]])
	else:
		k.batch(key,rows,.0,LIMITS[key],key=="stand" or key=="pfahl" or key=="leitkegel")
		var group=k.groups.back()
		group.layers=2
		furniture.append([group,LIMITS[key]])

func detail(level:int):
	var edge=[10.26,14.73,24.85][level]
	for tree in crowns:tree.visibility_range_end=edge
	for mat in materials:
		if mat.shader in [TILES,LEAVES,FURNITURE]:
			mat.set_shader_parameter("abstand",edge)
			mat.set_shader_parameter("uebergang",[2.829,4.158,6.123][level])
		if mat.shader==TILES:
			mat.set_shader_parameter("limit",[126.,152.,175.][level])
	for p in furniture:p[0].visibility_range_end=p[1]*[.73,1.,1.395][level]

func weather(night:float,rain:bool):
	for mat in materials:
		mat.set_shader_parameter("spaet",night)
		mat.set_shader_parameter("regen",float(rain))
		if mat.shader==CANOPY or mat.shader==LEAVES:mat.set_shader_parameter("wind",.027 if rain else .014)
