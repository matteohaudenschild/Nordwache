extends SceneTree

var g
var b
var k
var t
var tests:=0
var errors:=0
var samples:=0

func _initialize():
	call_deferred("go")

func check(result:bool,label:String):
	tests+=1
	if not result:
		errors+=1
		print("FEHLER ",label)

func go():
	g=load("res://code/Spiel.gd").new()
	g.test_only=true
	root.add_child(g)
	seed(32)
	b=g.b
	t=g.s.traffic
	k=g.k
	b.test_commands=true
	b.commands=Vector2.ZERO
	g.start(true)
	k.wetter.regen=true
	k.detail_level=1
	for n in 5:
		if n==0:geometry("wagen",0)
		for family in ["verkehr","kolonne","parknah"]:
			geometry(family+str(n),n)
	for hz in [30,60,144]:
		cycles(hz)
	print("Heckwischer ",tests-errors," bestanden · ",samples," Glasabstände · ",errors," Fehler")
	g.queue_free()
	await process_frame
	await process_frame
	quit(0 if errors==0 else 1)

func cycles(hz:int):
	g.start(true)
	k.wetter.regen=true
	b.enter()
	b.cockpit=false
	var dt=1./hz
	var p=t.active.finish
	var before=.0
	var shift=.0
	var jump=.0
	var strokes=0
	var highest=.0
	var moving=false
	var maximum=.0
	for tick in hz*10:
		b.step(dt,false)
		var stage=fposmod(float(tick+1)*dt*.596,3.)
		var expected=2.754*(.5-.5*cos(stage*TAU)) if stage<1. else .0
		var real:float=p.body.get_shader_parameter("heckhub")
		maximum=maxf(maximum,absf(real-expected))
		maximum=maxf(maximum,absf(wrapf(p.window.get_shader_parameter("heckzeit")-stage,-1.5,1.5)))
		if real>2. or moving:highest=maxf(highest,real)
		if real>2. and not moving:
			strokes+=1
			moving=true
		if real<.01:moving=false
		jump=maxf(jump,absf(real-before))
		before=real
		b.update_view(dt*.5,.5)
		var halfway=fposmod((tick+.5)*dt*.596,3.)
		shift=maxf(shift,absf(wrapf(p.window.get_shader_parameter("heckzeit")-halfway,-1.5,1.5)))
	check(strokes==2 and highest>2.742 and maximum<.00005,"Intervall "+str([hz,strokes,highest,maximum]))
	check(jump<5.24*dt and shift<.0001,"Zwischenbilder "+str([hz,jump,shift]))
	b.sweep_index=0
	b.sweep=.313
	b.update_visuals()
	var was=p.body.get_shader_parameter("heckhub")
	var left=b.leave()
	check(not b.driving and absf(p.body.get_shader_parameter("heckhub")-was)<.00001,"Aussteigen "+str([hz,left]))
	for i in 2*hz:b.step(dt,false)
	check(p.last_hub<.0 and b.sweep==.0 and p.body.get_shader_parameter("heckhub")==.0,"Endlage "+str(hz))
	b.enter()
	for n in hz:b.step(dt,false)
	k.wetter.regen=false
	for n in 2*hz:b.step(dt,false)
	check(b.sweep==0. and p.last_hub==-1. and p.last_tail==-1.,"Regenende "+str(hz))

func geometry(name:String,model:int):
	var mesh:ArrayMesh=k.meshes[name]
	var coat=mesh.surface_get_arrays(0)
	var pos:PackedVector3Array=coat[Mesh.ARRAY_VERTEX]
	var ids:PackedVector2Array=coat[Mesh.ARRAY_TEX_UV2]
	var colors:PackedColorArray=coat[Mesh.ARRAY_COLOR]
	var sweep:PackedVector2Array=coat[Mesh.ARRAY_TEX_UV]
	var glass=mesh.surface_get_arrays(1)
	var screen:PackedVector3Array=glass[Mesh.ARRAY_VERTEX]
	var field:PackedVector2Array=glass[Mesh.ARRAY_TEX_UV2]
	var indices:PackedInt32Array=glass[Mesh.ARRAY_INDEX]
	var tri=PackedVector3Array()
	var anchor=Vector2.ZERO
	for j in indices:
		if absf(field[j].y+1.414)<.005:
			tri.append(screen[j])
			anchor=glass[Mesh.ARRAY_TEX_UV][j]
	if model in [2,4]:
		check(tri.is_empty(),name+" ohne Wischer")
		return
	var surface=TriangleMesh.new()
	check(not tri.is_empty() and surface.create_from_faces(tri),name+" Heckglas")
	if tri.is_empty():return
	var low=INF
	var high=.0
	var bottom={}
	var distance=.0
	var off=0
	var edge=.0
	var count=0
	var legs=0
	for i in pos.size():
		if ids[i].x!=25. or pos[i].z<1.4:continue
		if colors[i].r>.105:
			legs+=1
			continue
		var start=sweep[i]
		var fit=curved(model,start,anchor)
		var lift=pos[i]-fit
		# Der höchste Punkt des Gummiprofils liegt im Rücken des
		# Blatts. Das tatsächliche Ende jeder Lippe gesondert messen.
		if not bottom.has(start.x) or bottom[start.x].z>lift.z:
			bottom[start.x]=Vector3(start.x,start.y,lift.z)
		for j in 121:
			var a=j*2.754/120.
			var xy=start.rotated(a)
			var p=curved(model,xy,anchor)+lift
			var hit=surface.intersect_ray(p+.09*Vector3.BACK,Vector3.FORWARD)
			count+=1
			if hit.is_empty():
				off+=1
				continue
			var gap=p.z-hit.position.z
			low=minf(low,gap)
			high=maxf(high,gap)
			var h=p.y-anchor.x
			var t=h*(1.40019+h*(.549254+h*3.799009))
			if model==1:t=h*(1.009192+h*(.002032+h*.015782))
			if model==3:t=h*(1.082588+h*(.13483-h*.270794))
			var angle=atan2(t,-p.x)-.026993-asin(.010996/Vector2(p.x,t).length())
			edge=maxf(edge,absf(angle-a)*xy.length())
	var keys=bottom.keys()
	keys.sort()
	var contact=0
	for j in 121:
		var prev=Vector3.ZERO
		for key in keys:
			var blade=bottom[key]
			var next=curved(model,Vector2(key,blade.y).rotated(j*2.754/120.),anchor)+Vector3.BACK*blade.z
			if prev!=Vector3.ZERO:
				for f in 7:
					var v=prev.lerp(next,f/6.)
					var contact_hit=surface.intersect_ray(v+.05*Vector3.BACK,Vector3.FORWARD)
					contact+=1
					if contact_hit.is_empty():
						off+=1
						continue
					var air=v.z-contact_hit.position.z
					low=minf(low,air)
					distance=maxf(distance,air)
			prev=next
	samples+=count+contact
	check(legs>=60 and count>=3000 and off==0,name+" Blatt und Träger "+str([legs,count,off]))
	check(low>.00021 and distance<.0033 and high<.0092,name+" Lippe "+str([low,distance,high]))
	check(edge<.0026,name+" Wischfeld "+str(edge))
	print(name," · ",count+contact," · Lippe %.3f…%.3f mm · Feld %.3f mm"%[1000.*low,1000.*distance,1000.*edge])

static func curved(model:int,q:Vector2,anchor:Vector2)->Vector3:
	var t=q.y
	var r=q.x*q.x
	var h=t*(.721173+t*(-.337501-.069851*t))
	var z=1.8775687+h*(-.9650789+h*(-1.0457532-h*3.5664079))+r*(-.1236769+h*(.1728767-h*1.6849593)+r*.0183581)
	if model==1:
		h=t*(.990892+t*(-.001997-.015067*t))
		z=2.1072089+h*(-.1360053+h*(-.0168278-h*.1004509))+r*(-.0900370+h*(.0214679+h*.2148795)+r*.1692111)
	elif model==3:
		h=t*(.92361+t*(-.10311+.190642*t))
		z=2.0562762+h*(-.4183987+h*(-.3033848+h*.5888768))+r*(-.0880777+h*(.1035310+h*.0543149)+r*.1095256)
	return Vector3(-q.x,anchor.x+h,z)
