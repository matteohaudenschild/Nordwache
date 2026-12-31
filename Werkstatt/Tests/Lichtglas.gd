extends SceneTree
# Jede Optik direkt aus dem Spielbild lesen. Der Shader bekommt den
# Ausfall für jede Fahrzeugseite getrennt als Farbe der Lichtgeometrie.
var g
var b
var k
var fail:=0
var passed:=0
var frames:=0
var worst:=.0
const LIGHT=preload("res://code/Fahrlicht.gd")
func _initialize():call_deferred("go")
func check(v:bool,msg:String):
	if v:passed+=1
	else:
		print("FEHLER ",msg)
		fail+=1

func go():
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_VIEWPORT
	root.content_scale_size=Vector2i(1056,594)
	root.content_scale_aspect=Window.CONTENT_SCALE_ASPECT_KEEP
	g=load("res://code/Spiel.gd").new()
	g.test_only=true
	root.add_child(g)
	seed(90)
	b=g.b
	k=g.k
	g.quality=1
	g.apply_quality()
	g.day=1
	g.start(true)
	g._physics_process(1./60.)
	g.set_process(false)
	g.set_physics_process(false)
	g.ui.visible=false
	g.handset.visible=false
	g.kit.visible=false
	k.set_time(1.)
	for key in ["dienst","0","1","2","3","4"]:await sample(key)
	print("Abweichung Leuchtmitten %.3f mm · %d Aufnahmen"%[worst*1000.,frames])
	print("Lichtglas ",passed," bestanden · ",fail," Fehler")
	g.queue_free()
	await process_frame
	await process_frame
	quit(1 if fail>0 else 0)

func capture(halos,on:bool)->Image:
	halos.visible=on
	await process_frame
	await RenderingServer.frame_post_draw
	frames+=1
	return root.get_texture().get_image()

func level(pic:Image,p:Vector2i,r:=4)->float:
	var sum=.0
	for x in range(p.x-r,p.x+r+1):
		for y in range(p.y-r,p.y+r+1):
			sum+=pic.get_pixel(x,y).get_luminance()
	return sum/float((2*r+1)*(2*r+1))

func sample(key:String):
	var i=0 if key=="dienst" else int(key)
	var car=k.put("wagen" if key=="dienst" else "verkehr"+key)
	car.position=Vector3(-21.26,47.,37.)
	var p=k.flotte.paint(18,key)
	car.set_surface_override_material(0,p.body)
	k.flotte.windshield(p,car)
	p.views.append(car)
	var frame=k.flotte.lamps(car,key)
	var road=LIGHT.new()
	road.build(k,car,key)
	var lens=k.flotte.PROJECTORS[i]
	var mesh=car.mesh.surface_get_arrays(0)
	var glass=car.mesh.surface_get_arrays(1)
	var kept=0
	var dome=0
	var tops=[]
	for j in mesh[Mesh.ARRAY_VERTEX].size():
		if mesh[Mesh.ARRAY_TEX_UV2][j].x==28.:
			tops.append(mesh[Mesh.ARRAY_VERTEX][j])
	for v in glass[Mesh.ARRAY_TEX_UV2]:
		if v.y==-4. and v.x==32.:
			dome+=1
			continue
		if v.y==-3. and v.x==31.:continue
		if v.y==-2. and v.x==30.:kept+=1
		elif v.y< -1.5 or v.x==30.:check(false,"Klarglas außerhalb der Scheinwerfer")
	check(dome>600,key+" Streuscheiben "+str(dome))
	check(kept>0 if i!=2 else kept==0,key+" Klarglas")
	var colors=frame.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	check(colors!=null and colors.size()==lens.size()*12,key+" Geometrie für beide Seiten")
	if colors==null:return
	for j in colors.size():
		var marker=float(j>=lens.size()*6)
		var strength=1. if lens.size()==1 else .511
		check(absf(colors[j].r-marker)<.001 and absf(colors[j].g-strength)<.005,key+" Seitenzuordnung der Leuchten")
	var low=1.
	var glint=1.
	var dark=.0
	for side in [-1.,1.]:
		var centers=[]
		for tip in lens:
			var q:Vector3=tip*Vector3(side,1.,1.)
			var offset=INF
			for v in tops:offset=minf(offset,q.distance_to(v))
			worst=maxf(worst,offset)
			check(offset<.0004,key+" Glanz auf der Linsenmitte "+str([q,offset]))
			centers.append(q+car.position)
		for slant in [.0,.54]:
			var aim=(centers.front()+centers.back())*.5
			b.camera.fov=26.
			b.camera.look_at_from_position(aim+Vector3(slant*side,.088+slant*.22,-1.265),aim)
			p.reset()
			road.condition(k,frame,p.condition)
			p.state(true,false,false,0,false)
			var off=await capture(frame,false)
			var halo=await capture(frame,true)
			p.state(true,true,false,0,false)
			var on=await capture(frame,true)
			p.impact(Vector2(-side*p.front.x,p.front.y),Vector2.DOWN,12.,.0)
			road.condition(k,frame,p.condition)
			var other=await capture(frame,true)
			p.impact(Vector2(side*p.front.x,p.front.y),Vector2.DOWN,12.,.0)
			road.condition(k,frame,p.condition)
			check(p.window.get_shader_parameter("anzahl")==2 and road.power==Vector4(0.,0.,1.,1.),key+" Beulen und Lichtausfall")
			var broken=await capture(frame,true)
			var no_glare=await capture(frame,false)
			p.reset()
			road.condition(k,frame,p.condition)
			p.state(true,true,false,0,false)
			var repaired=await capture(frame,true)
			for center in centers:
				var pos=Vector2i(b.camera.unproject_position(center))
				var lamp=level(on,pos)
				var glass_gain=level(halo,pos)-level(off,pos)
				var intact=level(other,pos)
				var damaged=level(broken,pos)
				var residual=absf(damaged-level(no_glare,pos))
				var back=level(repaired,pos)
				var note=key+" "+str(pos)+" · "+str([side,slant,lamp,glass_gain,intact,damaged,residual,back])
				check(lamp>.683,note+" Leuchtstärke")
				check(glass_gain>.063,note+" eigener Lichtschein")
				check(intact>.657,note+" andere Seite unberührt")
				check(damaged<lamp-.21,note+" defekte Seite dunkel")
				check(residual<.005,note+" ohne Restlicht")
				check(absf(back-lamp)<.036,note+" Licht nach Rücksetzen")
				low=minf(low,lamp)
				glint=minf(glint,glass_gain)
				dark=maxf(dark,damaged)
	print("%s · Linsen %.3f · Lichtschein +%.3f · ausgeschaltet ≤ %.3f"%[key,low,glint,dark])
	p.reset()
	car.queue_free()
