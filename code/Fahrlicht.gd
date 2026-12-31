extends MeshInstance3D
const CONTACT=preload("res://code/Kontakt.gd")

# Zwei getrennte Lichtflächen, deren Höhe nicht mit der Federung schwankt.
# Glanz und Streulicht werden nur in den beiden Lichtkegeln berechnet.
static var patch:ArrayMesh
const SURFACE=preload("res://code/Fahrlicht.gdshader")
const REAR={
	"dienst":Vector3(.699,.856,2.025),"0":Vector3(.699,.856,2.025),
	"1":Vector3(.663,.838,2.148),"2":Vector3(.643,.831,2.181),
	"3":Vector3(.698,.906,2.143),"4":Vector3(.808,.932,2.254)}
var mat=ShaderMaterial.new()
var last:=Vector4(-1.,0.,0.,0.)
var key:=""
var own:=false

static func cones()->ArrayMesh:
	if patch:return patch
	# Zwei geschlossene, sich nach außen verbreiternde Körper. Die
	# Unterseite darf bei sehr flachem Blickwinkel nie doppelt aufhellen.
	var mesh_data=[]
	mesh_data.resize(Mesh.ARRAY_MAX)
	var vertices=PackedVector3Array()
	var q=BoxMesh.new().surface_get_arrays(0)
	var corners:PackedVector3Array=q[Mesh.ARRAY_VERTEX]
	var indices:PackedInt32Array=q[Mesh.ARRAY_INDEX]
	for side in [-1.,1.]:
		var extent=19. if side<.0 else 12.
		var width=5.56 if side<.0 else 3.92
		for i in indices:
			var p=corners[i]
			var a=.5+p.z*side
			vertices.push_back(Vector3(p.x*2.*lerpf(1.75,width,a),p.y*.243,side*lerpf(1.72,extent,a)))
	mesh_data[Mesh.ARRAY_VERTEX]=vertices
	patch=ArrayMesh.new()
	patch.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,mesh_data)
	return patch

func build(k,parent,id:String,driver:=false):
	own=driver
	name="Fahrlicht"
	visible=false
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	layers=1025 if own else 1
	extra_cull_margin=.935
	mesh=cones()
	mat.shader=SURFACE
	mat.render_priority=-120
	mat.set_shader_parameter("patina",k.patina)
	mat.set_shader_parameter("eigen",own)
	material_override=mat
	fit(k,id)
	parent.add_child(self)

func fit(k,id:String):
	if id==key:return
	key=id
	var lens:Vector3=k.flotte.OPTIK[key]
	mat.set_shader_parameter("vorne",Vector3(lens.x,lens.y,-lens.z))
	mat.set_shader_parameter("hinten",REAR[key])

var power:=Vector4.ONE
func condition(k,halos:MeshInstance3D,value:Vector4):
	if power==value:return
	power=value
	mat.set_shader_parameter("zustand",value)
	if not halos.material_override:
		halos.material_override=k.flotte.lens.duplicate()
		k.flotte.individual.append(halos.material_override)
	halos.material_override.set_shader_parameter("intakt",Vector2(value.x,value.y))

func shine(k,light:bool,braking:bool,reverse:bool):
	var wet=1. if k.wetter.regen else 0.
	var night=maxf(k.night,.163*wet)
	var enabled=(light or braking or reverse) and night>.02
	if visible!=enabled:visible=enabled
	if not enabled:return
	var value=Vector4(night,wet,float(light),float(braking)+float(reverse)*2.)
	if value==last:return
	mat.set_shader_parameter("licht",value)
	last=value

var reach:=Vector3(19.,19.,19.)
var wait:=0
var last_point:=Vector2(INF,INF)
var last_axis:=Vector2.UP

# Die Fahrbahn darf hinter einer geschlossenen Schranke oder dem
# vorausfahrenden Wagen nicht weiter leuchten. Drei Strahlen begrenzen
# Mitte und Flanken des Lichtkegels im selben Raster wie die Kollision.
static func ray(o:Vector2,v:Vector2,half:Vector2,maximum:float)->float:
	var x1=1.62
	var x2=maximum
	if absf(v.x)<.00001:
		if absf(o.x)>half.x:return maximum
	else:
		var s=-o.x/v.x
		var r=half.x/absf(v.x)
		x1=maxf(x1,s-r)
		x2=minf(x2,s+r)
	if x1>x2:return maximum
	if absf(v.y)<.00001:
		if absf(o.y)>half.y:return maximum
	else:
		var s=-o.y/v.y
		var r=half.y/absf(v.y)
		x1=maxf(x1,s-r)
		x2=minf(x2,s+r)
	return x1 if x1<=x2 else maximum

static func round_cut(space:Vector3,o:Vector2,v:Vector2,radius:float)->Vector3:
	var d=Vector2(-v.y,v.x)
	for i in 3:
		var s=float(i-1)
		var dist=CONTACT.circle_range(o+d*(s*.438),v+d*(s*.1),radius,1.62,space[i])
		space[i]=minf(space[i],dist)
	return space

static func cut(space:Vector3,o:Vector2,v:Vector2,size:Vector2)->Vector3:
	var d=Vector2(-v.y,v.x)
	return Vector3(ray(o-d*.438,v-d*.1,size,space.x),
		ray(o,v,size,space.y),ray(o+d*.438,v+d*.1,size,space.z))

func limit(t,c,p:Vector2,axis:Vector2):
	if not visible or last.z<.5:return
	wait-=1
	if wait>0 and p.distance_squared_to(last_point)<.46 and axis.dot(last_axis)>.998:return
	wait=2 if own else 4
	last_point=p
	last_axis=axis
	var b=t.b
	var space=Vector3(19.,19.,19.)
	if c!=t.active and p.distance_squared_to(b.car_pos)<550.:
		space=cut(space,(p-b.car_pos).rotated(b.car_angle),axis.rotated(b.car_angle),Vector2(b.motor.half_width,b.motor.half_length))
	var candidates=t.cars
	for list in [candidates,t.nearby]:
		for v in list:
			if v==c or v==t.active or p.distance_squared_to(v.pos)>510.:continue
			var delta:Vector2=p-v.pos
			if delta.dot(axis)>1. or absf(delta.cross(axis))>5.3:continue
			space=cut(space,delta.rotated(v.yaw),axis.rotated(v.yaw),Vector2(v.width,v.extent))
	if t.delivery and t.delivery!=c and t.delivery!=t.active and t.delivery.model.visible:
		var truck=t.delivery
		space=cut(space,(p-truck.pos).rotated(truck.yaw),axis.rotated(truck.yaw),Vector2(truck.width,truck.extent))
	for rect in b.dynamic_boxes:
		space=cut(space,p-rect.get_center(),axis,rect.size*.5)
	var lo=p.min(p+axis*19.)-Vector2(2.61,2.61)
	var hi=p.max(p+axis*19.)+Vector2(2.61,2.61)
	var low=Vector2i((lo/b.CELL).floor())
	var high=Vector2i((hi/b.CELL).floor())
	for x in range(low.x,high.x+1):
		for y in range(low.y,high.y+1):
			for id in b.grid.get(Vector2i(x,y),[]):
				if id>=t.k.heights.size() or t.k.heights[id]<.58:continue
				var box:Rect2=b.obstacles[id]
				if box.size.length_squared()<.468:continue
				if box.end.x<lo.x or box.end.y<lo.y or box.position.x>hi.x or box.position.y>hi.y:continue
				var radius:float=t.k.circles.get(box,.0)
				if radius>.0:space=round_cut(space,p-box.get_center(),axis,radius)
				else:space=cut(space,p-box.get_center(),axis,box.size*.5)
	if reach.distance_squared_to(space)<.0004:return
	reach=space
	mat.set_shader_parameter("frei",reach)
