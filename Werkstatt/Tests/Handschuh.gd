extends SceneTree
# Jeder Eckpunkt des Handschuhs wird mit demselben Shader wie im Spiel
# verformt. Ein Punkt pro Pixel misst die Auflage am realen Kranzprofil.
const RIM=preload("res://code/Lenksaeule.gd")
const TEST="""shader_type spatial;
render_mode unshaded,cull_disabled,fog_disabled;
#include "res://code/Lenkgriff.gdshaderinc"
instance uniform vec4 umgriff=vec4(0.);
instance uniform vec4 griff_x=vec4(0.);
instance uniform vec4 griff_y=vec4(0.);
instance uniform vec2 beginn=vec2(0.);
varying vec3 ergebnis;
void vertex(){
 vec3 p=VERTEX,n=NORMAL,t=TANGENT;
 float k=anlegen(p,n,t,UV2.y,umgriff,griff_x,griff_y);
 vec3 q=radpunkt(p,griff_x,griff_y,umgriff.x);
 // Abflachung auf dem unteren Abschnitt einschließlich Querschnitt
 float falte=max(.0,-.11781-q.y);
 float y=q.y-falte*umgriff.z/(1.-umgriff.z);
 float r=length(vec2(q.x,y));
 float dicke=umgriff.w*(1.+.18*pow(abs(q.x/r),11.));
 float d=1000.*(length(vec2(r-.187,q.z))-dicke);
 ergebnis=vec3((d< -1.53 || !(d<155.) || k<=.0)?1.:.0,d>=-1.53 && d<.24?1.:.0,1.);
 vec2 pos=beginn+vec2(float(VERTEX_ID%128),float(VERTEX_ID/128));
 POSITION=vec4((pos+.5)/512.-1.,.51,1.);
 POINT_SIZE=1.;
}
void fragment(){ALBEDO=ergebnis;}
"""
var stage:=SubViewport.new()
var lens:=Camera3D.new()
var g
var b
var checks=0
var failed=0
var count=0
var misses=0
var worst=.0
var most=0
var least=999
var points=[]
var sizes=[]
func _initialize():call_deferred("go")
func check(v:bool,msg:String):
	checks+=1
	if not v:
		failed+=1
		if failed<9:print("FEHLER ",msg)
func setup():
	stage.size=Vector2i(1024,1024)
	stage.own_world_3d=true
	stage.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(stage)
	stage.add_child(lens)
	lens.current=true
	lens.environment=Environment.new()
	lens.environment.background_mode=Environment.BG_COLOR
	lens.environment.background_color=Color.BLACK
	var material=ShaderMaterial.new()
	material.shader=Shader.new()
	material.shader.code=TEST
	var hands=[]
	for obj in b.gloves:
		var mesh=ArrayMesh.new()
		var a=obj.mesh.surface_get_arrays(0)
		var total=a[Mesh.ARRAY_VERTEX].size()
		check(total>=4000 and total<8192 and a[Mesh.ARRAY_TEX_UV2].size()==total,"Handschuhnetz")
		sizes.append(total)
		a[Mesh.ARRAY_INDEX]=null
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_POINTS,a)
		mesh.surface_set_material(0,material)
		hands.append(mesh)
	for i in 128:
		var v=MeshInstance3D.new()
		stage.add_child(v)
		v.mesh=hands[i%2]
		v.position=Vector3(0.,0.,-2.)
		v.set_instance_shader_parameter("beginn",Vector2(128*(i%8),64*(i>>3)))
		v.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		points.append(v)
func pass_frame(key:String,moving:bool):
	var tag=key+(" in Fahrt" if moving else " im Stand")
	var span=b.motor.max_lock*b.motor.steering_ratio
	var bend=.0
	var motion=0
	var shift=0.
	for i in 64:
		var angle=lerpf(-span,span,i/63.)
		b.hold(angle,1. if moving else .0)
		var gap=.0
		for j in 2:
			var side=float(j*2-1)
			var pose:Transform3D=b.hands[j].transform*b.gloves[j].transform
			var axis=pose.basis*Vector3(side*.022,-.029,.069)
			var line=b.sleeves[j].basis.z
			bend=maxf(bend,rad_to_deg(axis.angle_to(line)))
			gap=maxf(gap,b.sleeves[j].position.distance_to(pose.origin+axis))
			var target=points[2*i+j]
			for p in ["umgriff","griff_x","griff_y"]:
				target.set_instance_shader_parameter(p,b.gloves[j].get_instance_shader_parameter(p))
			if b.gloves[j].get_instance_shader_parameter("umgriff").x>.14:motion+=1
		shift=maxf(shift,gap)
	worst=maxf(bend,worst)
	check(bend<44. and shift<.00001,tag+" Bündchen und Handgelenk "+str([bend,shift]))
	check(motion>34 if moving else motion==0,tag+" Bewegung")
	for i in 3:await process_frame
	await RenderingServer.frame_post_draw
	var pic=stage.get_texture().get_image()
	pic.convert(Image.FORMAT_RGBA8)
	var data=pic.get_data()
	var missed=0
	var errors=0
	var drawn=0
	var minimum=999
	for j in 64:
		var touches=Vector2i.ZERO
		for h in 2:
			var id=j*2+h
			var x=128*(id%8)
			var y=64*(id>>3)
			for r in 64:
				var p=((y+r)*1024+x)*4
				for z in range(p,p+512,4):
					if data[z+2]<95:continue
					drawn+=1
					if data[z]>89:errors+=1
					if data[z+1]>89:touches[h]+=1
		var amount=maxi(touches.x,touches.y) if moving else mini(touches.x,touches.y)
		most=maxi(most,maxi(touches.x,touches.y))
		minimum=mini(minimum,amount)
		if amount<21:missed+=1
	count+=drawn
	least=mini(least,minimum)
	misses+=missed
	check(drawn==(sizes[0]+sizes[1])*64,tag+" Anzahl "+str(drawn))
	check(errors==0,tag+" Überschneidungen "+str(errors))
	check(missed==0,tag+" ohne Kontakt "+str(missed))
	print(tag," ",drawn," Mindestkontakt ",minimum," Fehler ",errors," Beugung ",bend)
func go():
	g=load("res://code/Spiel.gd").new()
	g.test_only=true
	root.add_child(g)
	seed(78)
	g.start(true)
	b=g.b
	b.test_commands=true
	b.commands=Vector2.ZERO
	b.cockpit=true
	g.set_process(false)
	g.set_physics_process(false)
	g.visible=false
	setup()
	for key in RIM.RATIOS:
		b.select_car(key)
		b.enter()
		for moving in [false,true]:await pass_frame(key,moving)
	print(count," Punkte · ",least,"…",most," Kontakte · Aussetzer ",misses," · Handgelenk bis %.1f°"%worst)
	stage.queue_free()
	g.queue_free()
	await process_frame
	await process_frame
	print("Handschuh ",checks-failed," bestanden · ",failed," Fehler")
	quit(0 if failed==0 and checks==62 else 1)
