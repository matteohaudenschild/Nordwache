extends RefCounted

# Jede Reihe aus fünf Punkten trägt an der Wurzel die drei Gewichte
# ihres Hautdreiecks. Auf diese Weise folgen beide Lidränder samt den
# Augenwinkeln auch einem halben Lidschlag ohne Sprung.
const LOOK=preload("res://code/Blick.gd")
const LINES=50
const ROWS=5
const N=LINES*ROWS
const TRIANGLES=368

static func layer(file:FileAccess)->Texture2D:
	var w=file.get_32()
	var h=file.get_32()
	var length=file.get_32()
	if w!=512 or h!=512 or length>file.get_length()-file.get_position():return null
	var bytes=file.get_buffer(length).decompress(w*h,FileAccess.COMPRESSION_DEFLATE)
	if bytes.size()!=w*h:return null
	var im=Image.create_from_data(w,h,false,Image.FORMAT_R8,bytes)
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)

static func bind(file:FileAccess,mesh:ArrayMesh,id:int,maps:Array)->bool:
	if file.get_32()!=id:return false
	var image=file.get_32()-1
	if image<0 or image>=maps.size():return false
	var skin=mesh.surface_get_arrays(0)
	var pos:PackedVector3Array=skin[Mesh.ARRAY_VERTEX]
	if file.get_32()!=pos.size():return false
	var joints:PackedInt32Array=skin[Mesh.ARRAY_BONES]
	var weights:PackedFloat32Array=skin[Mesh.ARRAY_WEIGHTS]
	var base=file.get_buffer(12*LINES).to_int32_array()
	var bary=file.get_buffer(12*LINES).to_float32_array()
	var points=file.get_buffer(12*N).to_vector3_array()
	var uv=file.get_buffer(8*N).to_vector2_array()
	var index=file.get_buffer(12*TRIANGLES).to_int32_array()
	if index.size()!=3*TRIANGLES:return false
	var bones=PackedInt32Array()
	var strength=PackedFloat32Array()
	var tint=PackedColorArray()
	tint.resize(N)
	bones.resize(4*N)
	strength.resize(4*N)
	for i in LINES:
		var factor=Vector3.ZERO
		var point=Vector3.ZERO
		for j in 3:
			var u=base[i*3+j]
			if u<0 or u>=pos.size():return false
			var w=bary[i*3+j]
			point+=pos[u]*w
			for c in 4:
				var joint=joints[u*4+c]
				var value=w*weights[u*4+c]
				if joint==LOOK.UPPER:factor.y+=value
				elif joint==LOOK.LOWER:factor.z+=value
				else:factor.x+=value
		if point.distance_to(points[i*ROWS])>.000116:return false
		factor/=maxf(.001,factor.x+factor.y+factor.z)
		var lower=i%25>=13
		var length=.654 if lower else (.848 if image==0 else .927)
		for j in ROWS:
			var n=i*ROWS+j
			points[n]=points[i*ROWS].lerp(points[n],length)
			tint[n]=Color(float(lower),float(j)/4.,float(image))
			var u=(i*ROWS+j)*4
			bones[u]=4
			bones[u+1]=LOOK.UPPER
			bones[u+2]=LOOK.LOWER
			strength[u]=factor.x
			strength[u+1]=factor.y
			strength[u+2]=factor.z
	var a=[]
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX]=points
	a[Mesh.ARRAY_COLOR]=tint
	a[Mesh.ARRAY_TEX_UV]=uv
	a[Mesh.ARRAY_BONES]=bones
	a[Mesh.ARRAY_WEIGHTS]=strength
	a[Mesh.ARRAY_INDEX]=index
	var m=ShaderMaterial.new()
	m.shader=preload("res://code/Wimpern.gdshader")
	m.set_shader_parameter("maske",maps[image])
	m.set_shader_parameter("pigment",Color(["372823","492d22","2a2022","211d1e","402e28","241d20"][id]))
	# Erst danach die transparente Scheibe des Wagens zeichnen.
	m.render_priority=-51
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	mesh.surface_set_material(mesh.get_surface_count()-1,m)
	return true

static func attach(costumes:Array)->bool:
	var file=FileAccess.open("res://personen/wimpern.nord",FileAccess.READ)
	if not file or file.get_32()!=0x4e575731 or file.get_32()!=6 or file.get_32()!=2:return false
	var maps=[layer(file),layer(file)]
	if not maps[0] or not maps[1]:return false
	for i in 6:
		if not bind(file,costumes[i][1],i,maps):return false
	return file.get_position()==file.get_length()
