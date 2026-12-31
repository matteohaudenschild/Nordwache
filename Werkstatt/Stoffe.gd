extends SceneTree
# Originale Normalen- und Schattenkarten der MakeHuman-Garderobe.
# Je Schnitt liegen beide Richtungskanäle und die Verschattung im
# selben Texturlesezugriff. Das Originalarchiv bleibt unverändert.
const TYPES=["female_elegantsuit01","female_casualsuit01","male_casualsuit05","male_casualsuit01","male_casualsuit03","male_worksuit01"]
const SIZE=1024
var pack=ZIPReader.new()
func source(prefix:String,suffix:String)->Image:
	var key=prefix+suffix+".png"
	var im=Image.new()
	if not pack.file_exists(key):return null
	if im.load_png_from_buffer(pack.read_file(key))!=OK:return null
	if im.get_width()!=im.get_height() or im.get_width() not in [2048,4096]:return null
	im.convert(Image.FORMAT_RGB8 if suffix=="normal" else Image.FORMAT_L8)
	im.resize(SIZE,SIZE,Image.INTERPOLATE_TRILINEAR)
	return im

func _initialize():call_deferred("go")
func go():
	var argv=OS.get_cmdline_user_args()
	if argv.size()!=2 or not DirAccess.dir_exists_absolute(argv[1]) or pack.open(argv[0])!=OK:
		print("system.zip und einen vorhandenen Zielordner angeben")
		quit(1)
		return
	var blocks=[]
	for key in TYPES:
		var prefix="clothes/"+key+"/"+key+"_"
		var check="res://personen/clothes_"+key+".png"
		var file=FileAccess.open(check,FileAccess.READ)
		if not file or file.get_buffer(file.get_length())!=pack.read_file(prefix+"diffuse.png"):
			print("Abweichende Grundtextur ",key)
			quit(1)
			return
		var normal=source(prefix,"normal")
		var occlusion=source(prefix,"ao")
		if not normal or not occlusion:
			print("Faltendaten fehlen ",key)
			quit(1)
			return
		var data=normal.get_data()
		var ao=occlusion.get_data()
		for i in ao.size():data[3*i+2]=ao[i]
		var block=data.compress(FileAccess.COMPRESSION_ZSTD)
		blocks.append(block)
		print(key," ",normal.get_size()," ",block.size())
	pack.close()
	var dest=argv[1].path_join("stoffe.nord")
	var stream=FileAccess.open(dest,FileAccess.WRITE)
	if not stream:
		quit(1)
		return
	stream.store_32(0x4e575431)
	stream.store_32(SIZE)
	stream.store_32(TYPES.size())
	for i in TYPES.size():
		stream.store_pascal_string("clothes_"+TYPES[i])
		stream.store_32(blocks[i].size())
		stream.store_buffer(blocks[i])
	stream.close()
	print("Stoffe ",FileAccess.get_sha256(dest))
	quit(0)
