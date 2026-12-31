extends RefCounted
# Von der Blender-Geometrie der beweglichen Tür bleiben für das
# Schattenbild Positionen, Normalen und die Klappachsen. Das Fensterglas ist durchsichtig.
const LEAF=preload("res://code/Tuerraum.gd")
const FOOT=preload("res://code/Tuerboden.gdshader")
var lights=[]
var contacts=[]
var slot=0

static func extract(a:Array)->Array:
	var xyz:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
	var norm:PackedVector3Array=a[Mesh.ARRAY_NORMAL]
	var uv:PackedVector2Array=a[Mesh.ARRAY_TEX_UV]
	var code:PackedVector2Array=a[Mesh.ARRAY_TEX_UV2]
	var index:PackedInt32Array=a[Mesh.ARRAY_INDEX]
	var sides=[PackedInt32Array(),PackedInt32Array()]
	for n in range(0,index.size(),3):
		var first=index[n]
		if code[first].y<2.5:continue
		var id=int(xyz[first].x>.0)
		var dest:PackedInt32Array=sides[id]
		dest.push_back(first)
		dest.push_back(index[n+1])
		dest.push_back(index[n+2])
	var both=[]
	for part in sides:
		var pts=PackedVector3Array()
		var normals=PackedVector3Array()
		var hinges=PackedVector2Array()
		var indices=PackedInt32Array()
		var mapped=PackedInt32Array()
		mapped.resize(xyz.size())
		mapped.fill(-1)
		for p in part:
			if mapped[p]<0:
				mapped[p]=pts.size()
				pts.push_back(xyz[p])
				normals.push_back(norm[p])
				hinges.push_back(uv[p] if code[p].y>7. else Vector2.ZERO)
			indices.push_back(mapped[p])
		var shape=ArrayMesh.new()
		var arrays=[]
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX]=pts
		arrays[Mesh.ARRAY_NORMAL]=normals
		arrays[Mesh.ARRAY_TEX_UV]=hinges
		arrays[Mesh.ARRAY_INDEX]=indices
		if not pts.is_empty():shape.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		both.append(shape)
	return both

func build(b):
	# Der letzte Mitfahrer kann noch aussteigen, während die nächste
	# Tür bereits manuell geöffnet wird.
	var volume=BoxMesh.new()
	volume.size=Vector3(1.906,.271,3.124)
	for i in 4:
		var shape=MeshInstance3D.new()
		shape.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		shape.material_override=ShaderMaterial.new()
		shape.material_override.shader=preload("res://code/Tuerschatten.gdshader")
		shape.extra_cull_margin=.26
		shape.visible=false
		b.add_child(shape)
		lights.append(shape)
		var shadow=MeshInstance3D.new()
		shadow.mesh=volume
		shadow.material_override=ShaderMaterial.new()
		shadow.material_override.shader=FOOT
		shadow.material_override.render_priority=-118
		shadow.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shadow.extra_cull_margin=.41
		shadow.visible=false
		b.add_child(shadow)
		contacts.append(shadow)

func clear():
	for i in slot:
		lights[i].visible=false
		contacts[i].visible=false
	slot=0

func paint(b,c):
	if not c:return
	var swing:Vector2=c.finish.swing
	if swing==Vector2.ZERO:return
	var parent=b.body if c==b.traffic.active else c.model
	var binding:Transform3D=parent.global_transform
	var hinge:Vector2=c.finish.joint
	var id=0 if c.key=="dienst" else int(c.key)
	for j in 2:
		var a=swing[j]
		if a<.006:continue
		var side=float(j*2-1)
		var at=Vector3(side*hinge.x,.0,hinge.y)
		var turn=Basis(Vector3.UP,side*a)
		var pose=binding*Transform3D(turn,at-turn*at)
		var shape=lights[slot]
		var shadow=contacts[slot]
		if b.k.sun.shadow_enabled:
			shape.mesh=b.k.flotte.doors[id][j]
			shape.global_transform=pose
			var mat=shape.material_override
			mat.set_shader_parameter("sonnenseite",b.k.shadow_mat.get_shader_parameter("sonnenseite"))
			mat.set_shader_parameter("gelenke",c.finish.body.get_shader_parameter("gelenke"))
			mat.set_shader_parameter("nachgeben",c.finish.body.get_shader_parameter("nachgeben"))
			shape.visible=true
		else:shape.visible=false
		var depth=LEAF.LENGTH[id]*.5
		var target=pose*(at+Vector3(-side*LEAF.INSET[id],.0,depth))
		var yaw=atan2(pose.basis.z.x,pose.basis.z.z)
		shadow.global_transform=Transform3D(Basis(Vector3.UP,yaw),Vector3(target.x,.0,target.z))
		shadow.material_override.set_shader_parameter("tuer",Vector3(depth,LEAF.LOWER[id],smoothstep(.006,.45,a)))
		shadow.visible=true
		slot+=1

func render(b):
	var last=slot
	slot=0
	var c=null
	if b.entry.held:c=b.entry.door.car
	elif b.boarding.active:c=b.boarding.door.car
	paint(b,c)
	if b.traffic and b.traffic.handover.car!=c:paint(b,b.traffic.handover.car)
	for i in range(slot,last):
		lights[i].visible=false
		contacts[i].visible=false
