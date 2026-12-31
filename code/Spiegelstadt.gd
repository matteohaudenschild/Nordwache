extends RefCounted

var streets:Texture2DArray
func load_probe()->bool:
	var file=FileAccess.open("res://art/umwelt.nord",FileAccess.READ)
	if not file or file.get_32()!=0x534e5532 or file.get_32()!=250:return false
	var w=file.get_32()
	var h=file.get_32()
	if w!=576 or h!=384:return false
	# BC7 mit fertigen Mip-Ebenen auf die Grafikkarte laden. Die
	# einzelne Ebene hat inklusive Ränder knapp 290 KiB.
	var size=Image.create_empty(w,h,true,Image.FORMAT_BPTC_RGBA).get_data_size()
	var layers:Array[Image]=[]
	for j in 250:
		var len_bytes=file.get_32()
		if len_bytes<=0 or len_bytes>size+2048 or len_bytes>file.get_length()-file.get_position():return false
		var bytes=file.get_buffer(len_bytes).decompress(size,FileAccess.COMPRESSION_ZSTD)
		if bytes.size()!=size:return false
		var img=Image.create_from_data(w,h,true,Image.FORMAT_BPTC_RGBA,bytes)
		if not img or img.is_empty():return false
		layers.append(img)
	if file.get_position()!=file.get_length():return false
	streets=Texture2DArray.new()
	return streets.create_from_images(layers)==OK
func set_probe(m:ShaderMaterial):
	if streets:
		m.set_shader_parameter("strassenzug",streets)
		m.set_shader_parameter("lokallicht",true)
