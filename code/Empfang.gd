extends RefCounted
# In der Halle haben große Flächen eigene Lichtkoordinaten, die übrigen
# Teile nutzen die Werte an den Ecken. Beide Gruppen teilen dieses Material.
const TONES=["leather_white_Diffuse","wood_table_001_Diffuse","Marble001_Color","Marble006_Color","white_plaster_02_Diffuse"]
const RELIEF=["leather_white_nor_gl","wood_table_001_nor_gl","Marble001_NormalGL","Marble006_NormalGL"]
const GLOSS=["leather_white_arm","wood_table_001_arm","Marble001_Roughness","Marble006_Roughness"]

static func stack(files:Array)->Texture2DArray:
	# BC1 und BC5 bleiben komprimiert. Auf dem Kompatibilitätsrenderer
	# belegen die dreizehn 1K-Karten zusammen drei Texturplätze.
	var list:Array[Image]=[]
	for name in files:
		var texture=load("res://pbr/"+name+".jpg")
		if not texture:return null
		var page=texture.get_image()
		if not page or page.get_size()!=Vector2i(1024,1024):return null
		list.append(page)
	var result=Texture2DArray.new()
	if result.create_from_images(list)!=OK:return null
	return result

static func material()->ShaderMaterial:
	var data=FileAccess.get_file_as_bytes("res://art/foyer.nord")
	if data.size()!=1024*1024*4:return null
	var chart=Image.create_from_data(1024,1024,false,Image.FORMAT_RGBA8,data)
	if chart.generate_mipmaps()!=OK:return null
	var lamp=ShaderMaterial.new()
	lamp.shader=preload("res://code/Empfang.gdshader")
	lamp.set_shader_parameter("leuchten",ImageTexture.create_from_image(chart))
	lamp.set_shader_parameter("aufdruck",preload("res://art/empfangstisch.png"))
	lamp.set_shader_parameter("marmor",preload("res://pbr/marble_01_Diffuse.jpg"))
	lamp.set_shader_parameter("marmor_normal",preload("res://pbr/marble_01_nor_gl.jpg"))
	lamp.set_shader_parameter("marmor_arm",preload("res://pbr/marble_01_arm.jpg"))
	if DisplayServer.get_name()!="headless":
		var scans=stack(TONES)
		var relief=stack(RELIEF)
		var gloss=stack(GLOSS)
		if not scans or not relief or not gloss:return null
		lamp.set_shader_parameter("farbe",scans)
		lamp.set_shader_parameter("profil",relief)
		lamp.set_shader_parameter("glanz",gloss)
	return lamp
