extends RefCounted
# In Blender berechnete Raumansichten. Zwei Ebenen pro Motiv erlauben
# eine bewegte Auslage vor dem tieferen Zimmer in einer einzigen Zeichenoperation.
const COUNT=24
var atlas:Texture2DArray
func prepare()->bool:
	var file=FileAccess.open("res://art/zimmer.nord",FileAccess.READ)
	if not file or file.get_32()!=0x534e5731 or file.get_32()!=COUNT:return false
	var side=file.get_32()
	if side<128 or side>1024:return false
	var layers:Array[Image]=[]
	for i in 2*COUNT:
		var length=file.get_32()
		if length<24 or length>file.get_length()-file.get_position():return false
		var page=Image.new()
		if page.load_png_from_buffer(file.get_buffer(length))!=OK:return false
		if page.get_size()!=Vector2i(side,side):return false
		if page.get_format()!=Image.FORMAT_RGBA8:page.convert(Image.FORMAT_RGBA8)
		if i>=COUNT:page.fix_alpha_edges()
		if page.generate_mipmaps()!=OK:return false
		layers.append(page)
	if file.get_position()!=file.get_length():return false
	atlas=Texture2DArray.new()
	return atlas.create_from_images(layers)==OK
