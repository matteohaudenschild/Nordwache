extends MultiMeshInstance3D
# Kurze Strahlen aus Wasser, jeweils ein feiner Nebel und einzelne Tropfen.
# Nach dem Ablösen bleibt der Ursprung in Weltkoordinaten. Die Physik legt
# den Start nach zurückgelegter Strecke fest, der Shader die Flugbahnen.
const ROAD=preload("res://code/Fahrgrund.gd")
# ANGLE reduziert INSTANCE_CUSTOM auf 16 Bit. Für den Ablösezeitpunkt
# nutzen wir deshalb die freie X-Komponente der vertikalen Modellachse.
# Die beiden tatsächlichen Richtungen bleiben Einheitsvektoren.
const TIMESCALE=65536.
const SLOTS=672
const CAR=.087
const OTHER=.176
const FLIGHT=.594
var ink=ShaderMaterial.new()
var clock:=.0
var frame:=.0
var last:=-1.
var count:=0
var cursor:=0
var serial:=0
var offsets={}
var size=Vector2.ZERO
var own=Vector2i.ZERO
var others:=0
var rain:=false
var active:=false

static func bunch()->ArrayMesh:
	var a=[]
	a.resize(Mesh.ARRAY_MAX)
	var points=PackedVector3Array()
	var uv=PackedVector2Array()
	var slot=PackedVector2Array()
	var ids=PackedInt32Array()
	for i in 9:
		var j=points.size()
		for q in [Vector2(-1.,1.),Vector2(1.,1.),Vector2(1.,-1.),Vector2(-1.,-1.)]:
			points.push_back(Vector3(q.x,q.y,.0))
			uv.push_back(q*.5+Vector2.ONE*.5)
			slot.push_back(Vector2(float(i),fposmod((i+1)*.61803398875,1.)))
		ids.append_array([j,j+1,j+2,j,j+2,j+3])
	a[Mesh.ARRAY_VERTEX]=points
	a[Mesh.ARRAY_TEX_UV]=uv
	a[Mesh.ARRAY_TEX_UV2]=slot
	a[Mesh.ARRAY_INDEX]=ids
	var cloud=ArrayMesh.new()
	cloud.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	return cloud

func build(parent):
	name="Spritzwasser"
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	layers=2
	multimesh=MultiMesh.new()
	multimesh.transform_format=MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data=true
	multimesh.mesh=bunch()
	multimesh.instance_count=SLOTS
	multimesh.visible_instance_count=0
	ink.shader=preload("res://code/Gischt.gdshader")
	ink.set_shader_parameter("tropfen",preload("res://art/tau.png"))
	material_override=ink
	custom_aabb=AABB(Vector3(-240.,-.3,-216.),Vector3(480.,2.8,486.))
	visible=false
	parent.add_child(self)

func end():
	visible=false
	multimesh.visible_instance_count=0
	cursor=0
	count=0
	active=false
	last=-1.

func reset():
	end()
	clock=.0
	serial=0
	others=0
	own=Vector2i.ZERO
	size=Vector2.ZERO
	offsets.clear()

func begin(b,dt:float):
	frame=dt
	clock+=dt
	rain=b.k.wetter.regen and b.cabin_quality>0
	size=Vector2.ZERO
	if active and (not rain or clock-last>FLIGHT+dt):end()
	if not rain:
		if not offsets.is_empty():offsets.clear()
		return
	ink.set_shader_parameter("spaet",b.k.night)
	if clock>4096. and not active:clock=.0

func render(t:float):
	if active:ink.set_shader_parameter("zeit",clock-frame*(1.-t))

func send(id:int,start:Vector2,point:Vector2,width:float,water:float,velocity:float):
	var diff=point-start
	var d=diff.length()
	if d<.0005 or d>1.46 or velocity<=3.35:return
	var high=id<2
	var spacing=CAR if high else OTHER
	var slip=offsets.get(id,.0)
	var run=slip+d
	var intensity=smoothstep(3.35,15.8,velocity)
	var film=smoothstep(.031,.878,water)
	var force=(.233+.767*film)*(.19+.81*intensity)
	if high:size[id]=force
	if run<spacing:
		offsets[id]=run
		return
	var fwd=diff/d
	var side=Vector2(-fwd.y,fwd.x)*(-1. if id%2==0 else 1.)*signf(width)
	var axis=Basis(Vector3(side.x,.0,side.y),Vector3.UP,Vector3(fwd.x,.0,fwd.y))
	var n=floori(run/spacing)
	offsets[id]=run-n*spacing
	var stride=absf(width)
	for j in n:
		var u=clampf((spacing*(j+1)-slip)/d,.0,1.)
		var p=start.lerp(point,u)
		var born=clock-frame*(1.-u)
		last=maxf(last,born)
		var sample=fposmod(float(serial%7919)*.61803398875+.05217*id,1.)
		var source=p+side*stride*(.64*sample-.232)-fwd*(.108+.045*sample)
		var y=ROAD.level(p)+.026
		var tf=Transform3D(axis,Vector3(source.x,y,source.y))
		tf.basis.y.x=born/TIMESCALE
		var data=Color(water,force,sample,intensity)
		multimesh.set_instance_transform(cursor,tf)
		multimesh.set_instance_custom_data(cursor,data)
		cursor=(cursor+1)%SLOTS
		serial+=1
	if high:own[id]+=n
	else:others+=n
	if count<SLOTS:
		count=mini(SLOTS,count+n)
		multimesh.visible_instance_count=count
	active=true
	visible=true

func traffic(b,car,distance2:float):
	if not rain or car.serial<0 or distance2>529. or car.stationary or car.interrupted or absf(car.speed)<3.35:return
	var id=2+2*car.serial
	var old=b.forward(car.last_yaw)
	var vec=b.forward(car.yaw)
	var hubs=b.k.flotte.hubs[car.key]
	for i in 2:
		var h:Vector3=hubs[2*i+(0 if car.reverse else 1)]
		var p=car.pos-h.z*vec+Vector2(-vec.y,vec.x)*h.x
		var previous=car.last_pos-h.z*old+Vector2(-old.y,old.x)*h.x
		send(id+i,previous,p,ROAD.width(car.key)*(-1. if car.reverse else 1.),ROAD.pool(p),absf(car.speed))
