extends SceneTree
# Ein langer Abdruck und dieselbe Bewegung über neun Streifen müssen
# im Bild dasselbe Profil liefern. Die Aufnahme erfolgt über das
# unveränderte Material des Spiels einschließlich der Tiefenprüfung.
const ROAD=preload("res://code/Fahrgrund.gd")
const TRACES=preload("res://code/Radrillen.gd")
const AT=Vector2(-12.2,20.69)
const ROWS=418
const COLS=914
var stage:=SubViewport.new()
var lens:=Camera3D.new()
var ink=TRACES.new()
var pad=MeshInstance3D.new()
var checks=0
var fails=0
var frames=0
var depth=.0

func _initialize():call_deferred("go")
func check(v:bool,msg:String):
	checks+=1
	if not v:
		fails+=1
		print("FEHLER ",msg)

func go():
	ROAD.prepare()
	stage.size=Vector2i(COLS,ROWS)
	stage.own_world_3d=true
	stage.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(stage)
	stage.add_child(lens)
	lens.near=.04
	lens.far=5.1
	lens.fov=rad_to_deg(2.*atan(.001*ROWS*.5))
	lens.current=true
	stage.add_child(ink)
	ink.create()
	pad.mesh=BoxMesh.new()
	pad.mesh.size=Vector3(1.19,.065,.66)
	var plain=StandardMaterial3D.new()
	plain.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	pad.material_override=plain
	depth=ROAD.level(AT)
	var at=Vector3(AT.x,depth,AT.y)
	pad.position=at-Vector3.UP*.0325
	stage.add_child(pad)
	lens.look_at_from_position(at+Vector3.UP,at,Vector3.FORWARD)
	var clear=await frame(0.)
	for wet in [false,true]:
		for side in [-1.,1.]:
			await trial(wet,side,clear)
	print("Abdruck ",checks-fails," bestanden · ",fails," Fehler · ",frames," Bilder")
	stage.queue_free()
	await process_frame
	await process_frame
	quit(1 if fails else 0)

func frame(clock:float)->Image:
	ink.paint.set_shader_parameter("sekunden",clock)
	await process_frame
	await RenderingServer.frame_post_draw
	frames+=1
	var im=stage.get_texture().get_image()
	im.convert(Image.FORMAT_RGBA8)
	return im

func stamp(wet:bool,side:float,n:int,offset:=.0):
	ink.reset()
	ink.elapsed=offset
	var width=ROAD.width("dienst")
	var edge=Vector2(0.,width)
	var a=AT-Vector2(.428,0.)
	var rate=side*8./(.316*TAU) if wet else .0
	for j in n:
		var low=.856*j/n
		var hi=.856*(j+1)/n
		ink.last[2]=a+Vector2(low,0.)
		ink.tip[2]=-1
		ink.height[2]=depth
		ink.edge[2]=edge
		ink.strength[2]=.88
		ink.smudge[2]=float(not wet)
		var pattern=Vector2(side*(1.+fposmod(.73+rate*low,1.)),rate*(hi-low))
		ink.segment(2,a+Vector2(hi,0.),edge,pattern,.88,float(not wet),wet)
	check(ink.length==n,"Länge")

func diff(a:Image,b:Image)->Vector2:
	var x=a.get_data()
	var y=b.get_data()
	var count=0
	var sum=0.
	var gaps=0.
	for row in range(129,289,2):
		for col in range(43,871):
			var i=(row*COLS+col)*4+1
			var d=absi(x[i]-y[i])
			count+=1
			sum+=d
			if d>31:gaps+=1.
	return Vector2(sum/(255.*count),gaps/count)

func stripe(pic:Image,pos:float)->float:
	var sum=.0
	var y=roundi(ROWS*.5+pos*ROAD.width("dienst")*500.-.5)
	for x in range(42,872,2):sum+=pic.get_pixel(x,y).g
	return sum/415.

func trial(wet:bool,side:float,clear:Image):
	var name=("Nass " if wet else "Trocken ")+str(side)+" "
	stamp(wet,side,1)
	var one=await frame(.1)
	stamp(wet,side,9)
	var chain=await frame(.1)
	var error=diff(one,chain)
	var visible=diff(chain,clear)
	print(name,"Stärke ",visible," · Abweichung ",error)
	check(visible.x>.079 and visible.y>.133,name+" Aufstand "+str(visible))
	check(error.x<.012 and error.y<.036,name+" Übergänge "+str(error))
	for x in [-.558,-.204,.204,.558]:
		var peak=stripe(chain,x)
		var low=.5*(stripe(chain,x-.076)+stripe(chain,x+.076))
		check(peak-low>.061,name+" Rille %.3f "%x+str([peak,low]))
	var faded=diff(await frame(7.11),clear)
	check((faded.x<.001 if wet else faded.x>.079),name+" Nach 7 Sekunden")
	check(diff(await frame(67.1),clear).x<.001,name+" Nach 67 Sekunden")
	pad.position.y+=.043
	var raised=await frame(.2)
	check(diff(raised,clear).x<.001,name+" Reifen und Schuhe")
	pad.position.y-=.043
	var sample=5.5 if wet else 50.33
	var after=await frame(sample)
	stamp(wet,side,9,3619.3)
	var later=await frame(3619.3+sample)
	check(diff(after,later).x<.0002,name+" Stunde")
