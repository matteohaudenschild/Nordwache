extends RefCounted
# Vollständige Instrumente aus dem Cockpit auch beim Einsteigen. Für
# sämtliche Türen genügt ein einziger, wiederverwendeter Satz Bauteile.
const COLUMN=preload("res://code/Lenksaeule.gd").COLUMN
# Mittelpunkt der Skalen und Ausdehnung bis zum jeweiligen Scheibenfuß.
const AT=[
	Vector3(.0,.889,-.347),Vector3(.0,.864,-.343),
	Vector3(.0,.822,-.223),Vector3(.0,.950,-.385),Vector3(.0,1.144,-1.384)]
const DIM=[
	Vector3(.862,.917,.454),Vector3(.84,.855,.405),
	Vector3(.835,.871,.645),Vector3(.842,.932,.405),Vector3(1.026,.766,.244)]
var anchor=Node3D.new()
var wheel:MeshInstance3D
var hub:MeshInstance3D
var tunnel:MeshInstance3D
var fascia:MeshInstance3D
var needles:Array=[]
var last
var live:=false
var quiet={}
var badge

func build(b):
	b.add_child(anchor)
	anchor.visible=false
	tunnel=b.k.put("konsole",Vector3.ZERO,0.,anchor)
	fascia=b.k.put("armaturen",Vector3.ZERO,0.,anchor)
	for x in [-.48258594,-.27141406]:
		var needle=b.k.put("nadel",Vector3(x,.845,-.393),.0,fascia)
		needle.scale=Vector3.ONE*.92
		needles.append(needle)
	hub=b.k.put("nabe",Vector3.ZERO,0.,anchor)
	wheel=b.k.put("lenkrad",Vector3.ZERO,0.,hub)
	for key in ["instrumente","bordfunk"]:
		var glass=b.k.materials[key]
		quiet[glass]=glass.duplicate()
		quiet[glass].set_shader_parameter("ruhezustand",true)
	badge=b.k.materials.lenker.duplicate()
	badge.albedo_texture=preload("res://art/neutral.png")
	b.k.cabin_shadows(anchor)

func clear():
	if not last:return
	last.finish.body.set_shader_parameter("einblick",false)
	last=null
	anchor.visible=false

func fit(b,c,awake:bool):
	clear()
	last=c
	live=awake
	c.finish.body.set_shader_parameter("einblick",true)
	var key:String=c.key
	var id=0 if key=="dienst" else int(key)
	var suffix="" if key=="dienst" else key
	var column=COLUMN[key]
	fascia.mesh=b.k.meshes["armaturen"+suffix]
	fascia.scale=DIM[id]
	fascia.position=AT[id]-Vector3(.0,.845,-.403)*DIM[id]
	var hip:Vector3=preload("res://code/Insasse.gd").SEATS[key]
	var back=hip.z+.238
	var front=AT[id].z-.078
	var mat:float=preload("res://code/Fussraum.gd").MAT[id]
	var height=(hip.y-mat+.133)/.376
	tunnel.scale=Vector3(1.38 if id==4 else 1.,height,(back-front)/.947)
	tunnel.position=Vector3(.0,hip.y+.133-.626*height,back-.506*tunnel.scale.z)
	for j in fascia.mesh.get_surface_count():
		var glass=fascia.mesh.surface_get_material(j)
		if glass in quiet:
			quiet[glass].set_shader_parameter("modell",0 if key=="dienst" else id+1)
			fascia.set_surface_override_material(j,null if live else quiet[glass])
		else:fascia.set_surface_override_material(j,null)
	for needle in needles:needle.visible=key!="2"
	wheel.mesh=b.k.meshes["lenkrad"+suffix]
	hub.position=column[0]
	hub.rotation.x=-asin(column[2])
	wheel.scale=Vector3.ONE*(column[1]/.187)
	for j in wheel.mesh.get_surface_count():
		var signet=wheel.mesh.surface_get_material(j)==b.k.materials.lenker
		if signet:
			badge.albedo_texture=preload("res://art/lenker.png") if key=="dienst" else preload("res://art/neutral.png")
			wheel.set_surface_override_material(j,badge)
		else:wheel.set_surface_override_material(j,null)
	anchor.visible=true

func render(b):
	var c=null
	if b.entry.held:c=b.entry.door.car
	elif b.boarding.active and b.body.visible:c=b.boarding.door.car
	if not c:
		clear()
		return
	var awake:bool=b.driving or b.boarding.active
	if c!=last or awake!=live:fit(b,c,awake)
	var parent=b.body if c==b.traffic.active else c.model
	anchor.global_transform=parent.global_transform
	wheel.rotation.z=-c.finish.lock*c.finish.steering_ratio
	for j in 2:needles[j].rotation.z=b.needles[j].rotation.z if live else 2.095
