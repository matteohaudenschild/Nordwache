extends RefCounted

# Die Stützpunkte und Neigungen stammen aus Schnitten durch die Jacken
# und Blusen in allen drei Detailstufen. Maße relativ zum Brustbein in mm.
const MID=[Vector3(106.5,142.,0.),Vector3(-75.,145.,154.8),
	Vector3(-72.6,145.,203.25),Vector3(-75.,145.,157.9)]
const SLOPE=[Vector2.ZERO,Vector2(.031,-.464),Vector2(.203,-.166),Vector2(.021,-.45)]
const TOP=[186.4,184.1,178.1,177.1,177.4,177.5,176.8,175.3,172.8,168.4,164.,157.4]
const FOOT=[187.,180.8,179.1,177.9,177.2,176.2,174.8,172.1,168.9,164.4,158.7,153.]
const VISITORS=[preload("res://art/gast1.png"),preload("res://art/gast2.png"),preload("res://art/gast3.png")]
const CARDS=[preload("res://art/besuch14.png"),preload("res://art/besuch15.png"),preload("res://art/besuch16.png")]
static var patches={}
static var prints={}
var surface=SurfaceTool.new()

static func mount(rig):
	var id=rig.id
	if not patches.has(id):
		var maker=load("res://code/Abzeichen.gd").new()
		patches[id]=maker.make(id==0)
	var joint=BoneAttachment3D.new()
	rig.add_child(joint)
	joint.bone_idx=2
	var item=MeshInstance3D.new()
	item.mesh=patches[id]
	var slope:Vector2=SLOPE[id]
	var n=Vector3(-slope.x,-slope.y,1.).normalized()
	var x=Vector3(1.,.0,slope.x).normalized()
	item.transform=Transform3D(Basis(x,n.cross(x),n),MID[id]*.001)
	if id==2:item.scale=Vector3(.899,.899,1.)
	item.layers=2|128
	item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	item.visibility_range_end=14.
	joint.add_child(item)
	if id==0:rig.mic=preload("res://code/Sprechgarnitur.gd").add(joint)
	joint.visible=id==0
	return joint

static func issue(rig,slot:int):
	if rig.id<1 or rig.id>3:return
	if slot<0 or slot>=CARDS.size():
		rig.badge.visible=false
		return
	var item=rig.badge.get_child(0)
	var code=Vector2i(rig.id,slot)
	if not prints.has(code):
		var mat=item.mesh.surface_get_material(0).duplicate()
		mat.set_shader_parameter("aufdruck",CARDS[slot])
		mat.set_shader_parameter("bild",VISITORS[rig.id-1])
		prints[code]=mat
	item.material_override=prints[code]
	rig.badge.visible=true

func point(p:Vector3,n:Vector3,uv:Vector2,kind:float):
	surface.set_normal(n)
	surface.set_uv(uv)
	surface.set_uv2(Vector2(kind,.0))
	surface.add_vertex(p*.001)

func panel(a:Vector3,b:Vector3,c:Vector3,d:Vector3,kind:float,ua:=Vector2.ZERO,uc:=Vector2.ONE):
	var n=(d-a).cross(b-a).normalized()
	point(a,n,ua,kind)
	point(b,n,Vector2(uc.x,ua.y),kind)
	point(c,n,uc,kind)
	point(c,n,uc,kind)
	point(d,n,Vector2(ua.x,uc.y),kind)
	point(a,n,ua,kind)

func cut(x:int,top:bool):
	var z=TOP[x] if top else FOOT[x]
	return Vector3(92.*(x/11.-.5),19.6 if top else -19.6,z+3.87)

func sew():
	for j in 11:
		var a=cut(j,true)
		var b=cut(j+1,true)
		var c=cut(j+1,false)
		var d=cut(j,false)
		panel(a,b,c,d,.0,Vector2(j/11.,.0),Vector2((j+1)/11.,1.))
		var t=Vector3.FORWARD*5.
		panel(a+t,b+t,b,a,1.)
		panel(d,c,c+t,d+t,1.)
		if j==0:panel(a+t,a,d,d+t,1.)
		if j==10:panel(b,b+t,c+t,c,1.)

func pin(mid:Vector3,size:Vector3,kind:float):
	var half_size=size*.5
	var x=Vector3.RIGHT*half_size.x
	var y=Vector3.UP*half_size.y
	var z=Vector3.BACK*half_size.z
	var a=mid-x+y+z
	var b=mid+x+y+z
	var c=mid+x-y+z
	var d=mid-x-y+z
	panel(a,b,c,d,kind)
	var t=-z*2.
	panel(a+t,b+t,b,a,kind)
	panel(d,c,c+t,d+t,kind)
	panel(a+t,a,d,d+t,kind)
	panel(b,b+t,c+t,c,kind)
	panel(b+t,a+t,d+t,c+t,kind)

func card():
	# Rundungen, schmale Schweißnaht und die gefalzte Klammer am Hemd.
	var edge=[]
	for i in 4:
		var center=[Vector2(39.,27.),Vector2(39.,-27.),Vector2(-39.,-27.),Vector2(-39.,27.)][i]
		for j in 6:
			var v=Vector2.DOWN.rotated(-(i+j*.2)*PI*.5)
			var p=center+v*3.
			edge.append(Vector3(p.x,p.y,.0))
	for i in edge.size():
		var a=edge[i]
		var b=edge[(i+1)%edge.size()]
		for p in [Vector3.ZERO,a,b]:
			point(p,Vector3.BACK,Vector2(.5+p.x/84.,.5-p.y/60.),.0)
		var t=Vector3.FORWARD*1.63
		panel(a+t,b+t,b,a,1.)
		for p in [Vector3.ZERO,b,a]:point(p+t,Vector3.FORWARD,Vector2(.5,.5),1.)
	pin(Vector3(0.,30.,-4.9),Vector3(12.7,4.2,12.3),2.)
	pin(Vector3(0.,28.46,.86),Vector3(12.7,6.83,1.81),2.)
	pin(Vector3(0.,28.8,1.874),Vector3(8.06,2.4,.31),1.)
	pin(Vector3(0.,34.5,-5.7),Vector3(7.5,7.53,3.8),1.)
	pin(Vector3(0.,38.1,-7.2),Vector3(9.4,2.9,10.2),2.)

func make(is_patch:bool)->ArrayMesh:
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://code/Anstecker.gdshader")
	mat.set_shader_parameter("stoff",is_patch)
	mat.set_shader_parameter("aufdruck",preload("res://art/logo.png") if is_patch else preload("res://art/pass.png"))
	surface.set_material(mat)
	if is_patch:sew()
	else:card()
	surface.index()
	return surface.commit()
