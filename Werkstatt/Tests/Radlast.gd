extends SceneTree
# Originale Radgeometrie und Vertexshader. Für die optische Vermessung
# nur das Licht durch Farbmarken ersetzen. Die Kamera blickt entlang
# der gelenkten Achse. Keine der Sollpositionen hängt vom Licht ab.
const ROAD=preload("res://code/Fahrgrund.gd")
const FOOT=preload("res://code/Bodenschatten.gd")
const SIZE=512
const SCALE=.808/SIZE
const CENTER=Vector2(256.,256.)
const KEYS=["dienst","0","1","2","3","4"]
var g
var k
var stage:=SubViewport.new()
var lens:=Camera3D.new()
var wheel:=MeshInstance3D.new()
var material:=ShaderMaterial.new()
var passes:=0
var fails:=0
var frames:=0
var carrier:=0.
var valve:=0.
var rotor:=0.
var pressure_error:=0.

func check(ok:bool,msg:String):
	if ok:passes+=1
	else:
		fails+=1
		if fails<19:print("FEHLER ",msg)

func _initialize():call_deferred("go")

func go():
	g=load("res://code/Spiel.gd").new()
	g.test_only=true
	root.add_child(g)
	g.set_process(false)
	g.set_physics_process(false)
	k=g.k
	k.visible=false
	stage.size=Vector2i(SIZE,SIZE)
	stage.own_world_3d=true
	stage.transparent_bg=true
	stage.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(stage)
	stage.add_child(lens)
	lens.projection=Camera3D.PROJECTION_ORTHOGONAL
	lens.size=SCALE*SIZE
	lens.near=.04
	lens.far=9.
	lens.current=true
	stage.add_child(wheel)
	wheel.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wheel.position=Vector3(1.,.98,1.)
	var original=preload("res://code/Rad.gdshader").code
	var ids=original.get_slice("void fragment()",0)
	var mask="""
uniform bool kontakt=false;
void fragment(){
 vec3 c=vec3(0.);
 if(kontakt){
  if(kind==3. || kind==21.)c=vec3(1.);
  else discard;
 }else if(kind==40. || kind==41.)c.r=1.;
 else if(kind==35. && length(local.yz)>.126)c.g=1.;
 else if(kind==37. && UV.y<.634 && UV.y>.549 && UV.x>.29 && UV.x<.375)c.b=1.;
 else discard;
 ALBEDO=c;
}
"""
	material.shader=Shader.new()
	material.shader.code=ids.replace("render_mode cull_back, specular_schlick_ggx;","render_mode unshaded, cull_back;")+mask
	wheel.material_override=material
	for key in KEYS:await series(key)
	await details()
	wheel.visible=false
	await shadows()
	print("Maxima in mm · Sattel %.3f · Ventil %.3f · Scheibe %.3f · Kontakt %.3f · %d Bilder"%[carrier*1000.,valve*1000.,rotor*1000.,pressure_error*1000.,frames])
	print("Radlast ",passes," bestanden · ",fails," Fehler")
	stage.queue_free()
	g.queue_free()
	await process_frame
	await process_frame
	quit(1 if fails else 0)

func capture()->Image:
	await process_frame
	await RenderingServer.frame_post_draw
	frames+=1
	var image=stage.get_texture().get_image()
	image.convert(Image.FORMAT_RGBA8)
	return image

func centroid(image:Image)->Array:
	var pts=[Vector2.ZERO,Vector2.ZERO,Vector2.ZERO]
	var count=Vector3i.ZERO
	var data=image.get_data()
	var rect=image.get_used_rect()
	for y in range(rect.position.y,rect.end.y):
		var idx=(y*SIZE+rect.position.x)*4
		for x in range(rect.position.x,rect.end.x):
			if data[idx+3]>127:
				var slot=0 if data[idx]>127 else 1 if data[idx+1]>127 else 2
				pts[slot]+=Vector2(x+.5,y+.5)
				count[slot]+=1
			idx+=4
	for i in 3:
		check(count[i]>=18,"Farbmarke "+str([i,count]))
		pts[i]=(pts[i]/float(maxi(1,count[i]))-CENTER)*SCALE
	return pts

func series(key:String):
	var label="rad"+("" if key=="dienst" else key)
	wheel.mesh=k.meshes[label]
	var r=k.flotte.hubs[key][0].y-ROAD.MOUNT
	var half=wheel.mesh.get_aabb().end.x
	check(absf(half*2.-ROAD.width(key))<.00003,"Profilbreite "+key+" "+str(half))
	for i in [0,2]:
		var signum=-1. if i==0 else 1.
		var reference=[]
		var nominal=Vector2.ZERO
		for state in [[.0,.0,.0082],[-2.8,.56,.0032],[.754,-.48,.0132],[PI,.24,.017],[3.26,-.16,.007]]:
			var spin=signum*state[0]
			var steer=state[1]+(PI if i==0 else .0)
			var basis=Basis(Vector3.UP,steer)
			wheel.basis=basis*Basis(Vector3.RIGHT,spin)
			wheel.set_instance_shader_parameter("achse",ROAD.axis(i,state[2]-ROAD.STATIC))
			lens.look_at_from_position(wheel.position+basis.x*1.7,wheel.position)
			material.set_shader_parameter("kontakt",false)
			var marks=centroid(await capture())
			var desc=key+" "+str([i,state])
			if reference.is_empty():
				reference=marks
				nominal=marks[0]
				check(-signum*nominal.x>.092 and nominal.y<-.036,"Einbau hinten oben "+desc+" "+str(nominal))
			var c=marks[0].distance_to(nominal)
			var v=marks[1].distance_to(reference[1].rotated(-spin))
			var rot=marks[2].distance_to(reference[2].rotated(-spin))
			carrier=maxf(carrier,c)
			valve=maxf(valve,v)
			rotor=maxf(rotor,rot)
			check(c<.00067,"Sattel fest "+desc+" "+str(c))
			check(v<.00137,"Ventil bewegt sich "+desc+" "+str(v))
			check(rot<.00146,"Scheibe bewegt sich "+desc+" "+str(rot))
			material.set_shader_parameter("kontakt",true)
			var outside=(await capture()).get_used_rect()
			var bottom=(outside.end.y-CENTER.y)*SCALE
			var err=absf(r-state[2]-bottom)
			pressure_error=maxf(pressure_error,err)
			check(err<.0014,"Eindrückung "+desc+" "+str([bottom,r,state[2]]))
			check(absf((CENTER.y-outside.position.y)*SCALE-r)<.0014,"Reifenoberkante "+desc)
			check(absf(outside.size.x*SCALE-2.*r)<.002,"Rundlauf "+desc)

# Auf demselben Stellplatz muss Heranzoomen die Profilrillen wieder
# einblenden. Die Messung zählt die tatsächlich gezeichneten Dreiecke.
func details():
	lens.projection=Camera3D.PROJECTION_PERSPECTIVE
	lens.far=31.
	wheel.basis=Basis.IDENTITY
	var plain=StandardMaterial3D.new()
	plain.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	wheel.material_override=plain
	for key in KEYS:
		wheel.mesh=k.meshes["rad"+("" if key=="dienst" else key)]
		var counts=[]
		for state in [[.98,72.],[4.92,72.],[4.92,31.],[12.,45.]]:
			lens.fov=state[1]
			lens.look_at_from_position(wheel.position+Vector3.RIGHT*state[0],wheel.position)
			await process_frame
			await RenderingServer.frame_post_draw
			counts.append(stage.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME))
		check(counts[0]>13000 and counts[1]>2800 and counts[1]<counts[0]*.37,key+" Abstand "+str(counts))
		check(counts[2]==counts[0] and counts[3]==counts[1],key+" Zoom "+str(counts))

func measure(image:Image,point:Vector3)->float:
	var p=Vector2i(lens.unproject_position(point))
	var sum=.0
	for i in range(-2,3):
		for j in range(-2,3):sum+=image.get_pixel(p.x+i,p.y+j).get_luminance()
	return sum/25.

func shadows():
	lens.projection=Camera3D.PROJECTION_PERSPECTIVE
	lens.fov=52.
	var pad=MeshInstance3D.new()
	pad.mesh=BoxMesh.new()
	pad.mesh.size=Vector3(8.,.06,8.)
	var plain=StandardMaterial3D.new()
	plain.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	pad.material_override=plain
	stage.add_child(pad)
	var holder=Node3D.new()
	stage.add_child(holder)
	var shade=FOOT.new()
	shade.install(k,holder,"dienst")
	for key in KEYS:
		shade.select(k,key)
		for ground in [-.021,.021]:
			var h:Vector3=k.flotte.hubs[key][2]
			h.y=ground
			pad.position.y=ground-.03
			holder.rotation=Vector3(.037,0.,-.052)
			shade.write(Vector4.ONE*ground,Vector2(-.482,-.57))
			lens.look_at_from_position(h+Vector3(.372,.881,.123),h,Vector3.BACK)
			var photo=await capture()
			var min_lum=measure(photo,h)
			var edge=measure(photo,h+Vector3.RIGHT*.362)
			var near=measure(photo,h+Vector3.RIGHT*.124)
			check(min_lum<.534 and edge>min_lum+.325 and near>min_lum+.093,"Boden "+str([key,ground,min_lum,edge,near]))
			pad.position.y+=.057
			var high=measure(await capture(),h+Vector3.UP*.057)
			check(high>.957,"Kein Abschneiden der Flanke "+str([key,high]))
