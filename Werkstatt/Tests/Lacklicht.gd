extends SceneTree
# Positionen aus dem realen Straßennetz im Shader auswerten. Paarweise
# mit der Aufnahme am Standort oder mit der Nebenseite der Naht vergleichen.
const ROAD=preload("res://code/Bewegung.gd")
const N=113
const SIZE=Vector2i(384,N)
var stage:=SubViewport.new()
var probe:=ShaderMaterial.new()
var failures:=0
var checks:=0
var pairs:=0
var lit:=0
var largest:=0
var seen:=0

func _initialize():call_deferred("go")
func check(v:bool,msg:String):
	checks+=1
	if not v:
		failures+=1
		if failures<=9:print("FEHLER ",msg)

func go():
	var scene=preload("res://code/Spiegelstadt.gd").new()
	var timer=Time.get_ticks_msec()
	if not scene.load_probe():
		print("FEHLER Umweltdaten")
		scene=null
		quit(1)
		return
	print("Umfeld eingelesen ",Time.get_ticks_msec()-timer," ms, ",scene.streets.get_layers()," Ebenen")
	check(scene.streets.get_layers()==250 and scene.streets.get_width()==576 and scene.streets.get_height()==384,"Quadranten")
	stage.size=SIZE
	stage.transparent_bg=false
	stage.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(stage)
	var plate=ColorRect.new()
	stage.add_child(plate)
	plate.size=stage.size
	var s=Shader.new()
	s.code="""shader_type canvas_item;
render_mode unshaded;
#include "res://code/Stadtlicht.gdshaderinc"
uniform float abend;
uniform int fall;
uniform float spur;
uniform sampler2D punkte: repeat_disable, filter_nearest;
void fragment(){
 vec2 uv=floor(UV*vec2(384.,113.));
 float side=mod(uv.x,2.)<.5?-1.:1.;
 vec2 center=texelFetch(punkte,ivec2(int(uv.y),0),0).xy;
 float i=floor(uv.x*.5);
 float a=(i+.6741)*TAU/192.;
 vec3 dir=normalize(vec3(cos(a),.325+.486*sin(a*7.),sin(a)));
 vec2 pos=center;
 float h=1.58;
 float lod=.64;
 if(fall==1 || fall==2){
  pos+=fall==1?vec2(.00033*side,spur):vec2(spur,.00033*side);
  h=.925;
 }else if(fall==3 || fall==4){
  dir=normalize(fall==3?vec3(.000041*side,.833*cos(a),sin(a)):vec3(cos(a),.000041*side,sin(a)));
 }
 vec4 got=strassenlicht(vec3(pos.x,h,pos.y),dir,abend,lod+.16);
 if(fall==0 && side>.0){
  got.rgb=textureLod(strassenzug,aim_uv(dir,uv.y,abend*125.),lod).rgb;
  got.a=1.;
 }
 if(fall==5){
  vec2 d=vec2(3.43*cos(a),2.527*sin(a));
  got.rgb=vec3(strassenlicht(vec3(pos.x+d.x,h,pos.y+d.y),dir,abend,.88).a);
  got.a=1.;
 }
 COLOR=vec4(got.rgb*got.a,1.);
}
"""
	probe.shader=s
	plate.material=probe
	scene.set_probe(probe)
	var points=PackedVector2Array()
	for z in ROAD.ZS:
		for x in ROAD.XS:points.append(Vector2(x,z))
	for z in ROAD.ZS:
		for i in 5:points.append(Vector2(.5*(ROAD.XS[i]+ROAD.XS[i+1]),z))
	for j in 6:
		for x in ROAD.XS:points.append(Vector2(x,.5*(ROAD.ZS[j]+ROAD.ZS[j+1])))
	check(points.size()==N,"Anzahl der Straßenpositionen")
	var image=Image.create_from_data(N,1,false,Image.FORMAT_RGF,points.to_byte_array())
	probe.set_shader_parameter("punkte",ImageTexture.create_from_image(image))
	for time in 2:
		probe.set_shader_parameter("abend",float(time))
		for id in 6:
			probe.set_shader_parameter("fall",id)
			for offset in ([-6.055,-1.7,.0,1.92,5.22] if id in [1,2] else [.0]):
				probe.set_shader_parameter("spur",offset)
				var picture=await frame()
				compare(picture,id,str([time,id,offset]))
	check(lit>217000,"Licht in Messpunkten")
	print(pairs," Paare · ",lit," im Licht · Maximum ",largest," Stufen, ",seen," abweichend")
	print("Lacklicht ",checks-failures," bestanden · ",failures," Fehler")
	scene=null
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

func compare(im:Image,id:int,label:String):
	var data=im.get_data()
	var worst:=0
	var sum:=0
	var many:=0
	var low:=255
	var place:=0
	for i in range(0,data.size(),8):
		pairs+=1
		if data[i]>1:lit+=1
		var gap=maxi(absi(data[i]-data[i+4]),maxi(absi(data[i+1]-data[i+5]),absi(data[i+2]-data[i+6])))
		sum+=gap
		if gap>2:many+=1
		if gap>worst:
			worst=gap
			place=i/(4*SIZE.x)
		low=mini(low,data[i])
	largest=maxi(largest,worst)
	seen+=many
	var mean=sum/(N*192.)
	if id==5:check(low>=253,label+" Abdeckung "+str(low))
	elif id==0:check(worst<=1,label+" Zuordnung "+str([place,worst,mean,many]))
	elif id in [3,4]:check(worst<=4,label+" Quadranten "+str([place,worst,mean,many]))
	else:check(worst<=3,label+" Übergang "+str([place,worst,mean,many]))
