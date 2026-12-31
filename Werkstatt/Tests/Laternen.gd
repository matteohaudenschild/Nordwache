extends SceneTree
# Die echte Tabelle bleibt an jeder Kachelgrenze stetig. Eine einzelne
# Leuchte über einer waagerechten Testfläche prüft zusätzlich die Bewegung
# des Reflexes im Verhältnis zu Betrachter und Montagehöhe.
const SIDE=128
const DATA=SIDE*SIDE
const DIST=13.625
var stage:=SubViewport.new()
var probe:=ShaderMaterial.new()
var failures:=0
var checks:=0
var pairs:=0
var lamps:={}
var worst:=0
var area:=0
var actual:PackedFloat32Array

func _initialize():call_deferred("go")
func check(v:bool,msg:String):
	checks+=1
	if not v:
		failures+=1
		if failures<=9:print("FEHLER ",msg)

func inspect():
	var bytes=FileAccess.get_file_as_bytes("res://art/laternen.nord")
	check(bytes.size()%2048==0 and bytes.size()>=DATA*16,"Abmessungen")
	actual=bytes.to_float32_array()
	var next=DATA
	var ok=true
	var highest=0
	for i in DATA:
		var first=int(actual[4*i])
		var n=int(actual[4*i+1])
		if first!=next or n<0 or n>32 or (first+n)*4>actual.size():
			check(false,"Tabelle "+str(i))
			return
		next=first+n
		highest=maxi(highest,n)
		for j in range(first,next):
			var p=Vector3(actual[4*j],actual[4*j+1],actual[4*j+2])
			if p.y<5.8 or p.y>6.44 or actual[4*j+3]>1. or actual[4*j+3]<.91:ok=false
			if not lamps.has(p):lamps[p]={}
			if lamps[p].has(i):ok=false
			lamps[p][i]=true
	check(ok and lamps.size()>=270,"Leuchten sind eindeutig")
	var missed=0
	var extra=0
	for p in lamps:
		var spot=Vector2(p.x+256.,p.z+231.)
		var tile=Vector2i((spot/4.).floor())
		for y in range(maxi(0,tile.y-5),mini(SIDE,tile.y+6)):
			for x in range(maxi(0,tile.x-5),mini(SIDE,tile.x+6)):
				var gap=((spot-Vector2(4*x+2,4*y+2)).abs()-Vector2.ONE*2.).max(Vector2.ZERO).length()
				var present=lamps[p].has(y*SIDE+x)
				if gap<DIST-.0002 and not present:missed+=1
				if gap>DIST+.0002 and present:extra+=1
	check(missed==0 and extra==0,"Vollständigkeit "+str([missed,extra]))
	print(lamps.size()," Leuchten · ",next-DATA," Zuordnungen · maximal ",highest," je Feld")
	var im=Image.create_from_data(SIDE,bytes.size()/2048,false,Image.FORMAT_RGBAF,bytes)
	probe.set_shader_parameter("laternen",ImageTexture.create_from_image(im))

func go():
	stage.size=Vector2i(256,128)
	stage.transparent_bg=false
	stage.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(stage)
	var plate=ColorRect.new()
	stage.add_child(plate)
	plate.size=stage.size
	var s=Shader.new()
	s.code="""shader_type canvas_item;
render_mode unshaded;
#include "res://code/Laternen.gdshaderinc"
uniform float wet;
uniform float edge;
uniform int angle;
uniform float sensor_x;
void fragment(){
 vec2 sample_at=floor(UV*vec2(256.,128.));
 float side=mod(sample_at.x,2.)<.5?-.00049:.00049;
 vec2 p=floor(sample_at*vec2(.5,1.))*4.-vec2(256.,231.);
 p+=angle==0?vec2(side,edge):vec2(edge,side);
 vec3 dir=vec3(3.,1.45,-1.23);
 if(angle==2){
  p=vec2((UV.x-.5)*12.,0.);
  dir=vec3(sensor_x-p.x,1.365,0.);
 }
 vec3 rgb=strassenlampe(vec3(p.x,0.,p.y),dir,vec3(.11),vec2(.5),vec4(.5),wet,1.);
 COLOR=vec4(rgb*(angle==2?.3125:1.),1.);
}
"""
	probe.shader=s
	plate.material=probe
	inspect()
	for wet in [.0,.47,1.]:
		probe.set_shader_parameter("wet",wet)
		for angle in 2:
			probe.set_shader_parameter("angle",angle)
			for offset in [.13,1.34,2.382,3.83]:
				probe.set_shader_parameter("edge",offset)
				var picture=await frame()
				compare(picture)
	check(area>75000 and area<pairs*.68,"Ausreichend belichtete Proben "+str(area))
	check(worst<=3,"Naht zwischen Zellen "+str(worst))
	print(pairs," Kantenpaare · ",area," im Licht · maximal ",worst," von 255 Stufen")
	await reflection()
	print("Laternen ",checks-failures," bestanden · ",failures," Fehler")
	stage.queue_free()
	await process_frame
	await process_frame
	quit(1 if failures>0 else 0)

func frame()->Image:
	await process_frame
	await RenderingServer.frame_post_draw
	var im=stage.get_texture().get_image()
	im.convert(Image.FORMAT_RGBA8)
	return im

func compare(im:Image):
	var data=im.get_data()
	for i in range(0,data.size(),8):
		pairs+=1
		if data[i]>1:area+=1
		worst=maxi(worst,absi(data[i]-data[i+4]))

func reflection():
	var data=PackedFloat32Array()
	data.resize((DATA+SIDE)*4)
	for i in DATA:
		data[4*i]=float(DATA)
		data[4*i+1]=1.
	data[4*DATA+1]=6.13
	data[4*DATA+3]=1.
	var map=Image.create_from_data(SIDE,SIDE+1,false,Image.FORMAT_RGBAF,data.to_byte_array())
	probe.set_shader_parameter("laternen",ImageTexture.create_from_image(map))
	probe.set_shader_parameter("angle",2)
	probe.set_shader_parameter("wet",1.)
	for sensor in [-4.54,-2.36,.0,2.36,4.54]:
		probe.set_shader_parameter("sensor_x",sensor)
		var im=await frame()
		var top=0
		var point=.0
		for i in 256:
			var red=im.get_pixel(i,64).r8
			if red>top:
				point=(float(i)-127.5)*12./256.
				top=red
		var target=sensor*6.13/(6.13+1.365)
		print("Blick ",sensor," · Maximum ",point," · ideal ",target," · ",top)
		check(top>=38 and absf(point-target)<.15,"Reflex "+str(sensor))
