extends Skeleton3D
# Bindepose und Gewichte der sechs vollständig bekleideten Figuren.
# Alle Instanzen einer Variante verwenden dasselbe Netz und dieselben Texturen.
static var costumes=[]
static var outfits={}
static func outfit_material(key:String,id:int)->Material:
	var cache=key+str(id) if key.begins_with("clothes_") else key
	if cache in outfits:return outfits[cache]
	var m=StandardMaterial3D.new()
	m.albedo_texture=load("res://personen/"+key+".png")
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	m.roughness=.827
	m.metallic_specular=.215
	if key.begins_with("haar") or key.begins_with("hair") or key.begins_with("eyebrow"):
		m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.cull_mode=BaseMaterial3D.CULL_DISABLED
		m.alpha_scissor_threshold=.326
		m.roughness=.694
	if key.begins_with("eyes"):
		m.roughness=.32
		m.metallic_specular=.49
	if key.begins_with("clothes") and not "shoes" in key:
		m.albedo_color=[Color(.545,.76,1.08),Color(1.11,.98,.89),Color(1.07,1.03,1.),Color(.72,.94,.98),Color(1.08,1.03,.96),Color(.96,1.035,.887)][id]
		m.cull_mode=BaseMaterial3D.CULL_DISABLED
	if key.begins_with("haut"):
		m.albedo_color=Color(1.023,.967,.931)
		m.roughness=.693
		m.metallic_specular=.174
	outfits[cache]=m
	return m

static func load_models(world):
	if not costumes.is_empty():return
	for suffix in ["","1","2"]:load_level(world,suffix)
	print("Nahansicht • ",costumes.size()," Figurenmodelle mit je ",costumes[0].size()-1," Detailstufen bereit")

static func load_level(world,suffix):
	var f=FileAccess.open("res://personen/figuren"+suffix+".nord",FileAccess.READ)
	if not f:return
	if f.get_32()!=0x4e505632:return
	for i in f.get_32():
		var bones=[]
		var mesh=ArrayMesh.new()
		for j in f.get_32():
			bones.append([world.read_name(f),f.get_32()-1,Vector3(f.get_float(),f.get_float(),f.get_float())])
		for j in f.get_32():
			var key=world.read_name(f)
			var n=f.get_32()
			var count=f.get_32()
			var a=[]
			a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX]=f.get_buffer(n*12).to_vector3_array()
			a[Mesh.ARRAY_NORMAL]=f.get_buffer(n*12).to_vector3_array()
			a[Mesh.ARRAY_TEX_UV]=f.get_buffer(n*8).to_vector2_array()
			a[Mesh.ARRAY_BONES]=f.get_buffer(n*16).to_int32_array()
			a[Mesh.ARRAY_WEIGHTS]=f.get_buffer(n*16).to_float32_array()
			a[Mesh.ARRAY_INDEX]=f.get_buffer(count*4).to_int32_array()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
			mesh.surface_set_material(j,outfit_material(key,i))
		if suffix=="":costumes.append([bones,mesh])
		else:costumes[i].append(mesh)
	f.close()

var actor=MeshInstance3D.new()
var badge
var id:=0
var heights=[]
var tier:=0
func set_tier(level:int):
	if tier==level or id>=costumes.size():return
	tier=level
	actor.mesh=costumes[id][mini(1+tier,costumes[id].size()-1)]
func create(world,no:int):
	id=no
	load_models(world)
	if id>=costumes.size():return
	var data=costumes[id]
	var joints=data[0]
	for b in joints:
		var j=add_bone(b[0])
		var pivot=b[2]
		heights.append(pivot)
		if b[1]>=0:
			set_bone_parent(j,b[1])
			pivot-=joints[b[1]][2]
		set_bone_rest(j,Transform3D(Basis.IDENTITY,pivot))
	reset_bone_poses()
	actor.mesh=data[1]
	actor.skin=create_skin_from_rest_transforms()
	actor.skeleton=NodePath("..")
	add_child(actor)
	actor.layers=2|128
	actor.custom_aabb=AABB(Vector3(-.72,-.1,-.66),Vector3(1.44,2.1,1.4))
	if id<4:
		badge=BoneAttachment3D.new()
		add_child(badge)
		badge.bone_idx=2
		var m=MeshInstance3D.new()
		var quad=QuadMesh.new()
		quad.size=Vector2(.106,.044) if id==0 else Vector2(.091,.059)
		quad.material=world.materials["logo" if id==0 else "pass"]
		m.mesh=quad
		badge.add_child(m)
		m.position=Vector3(.111 if id==0 else -.094,.151,.194 if id in [0,2] else .176)
		m.rotation.y=.26 if id==0 else -.272
		m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
func rotate_joint(i:int,x:float,y:float,z:float):
	set_bone_pose_rotation(i,Quaternion.from_euler(Vector3(x,y,z)))
func animate(gait:float,weight:float,idle:float,wave:float,panic:float,hit:float,down:float):
	if id>=costumes.size():return
	var run=minf(1.,panic)*(1.-down)
	var stride=weight*(1.-down)
	var bend=sin(down*PI)
	var lift=(absf(sin(gait))*.026-.009)*stride
	var side=sin(gait+.693)*stride
	var stress=sin(gait)*stride*(1.+run*.327)
	set_bone_pose_position(0,heights[0]+Vector3(.017*side,lift,0.))
	rotate_joint(0,.026*(1.-down)+run*.082,-.071*stress,.016*side)
	rotate_joint(1,.039*run-.075*hit,.091*stress,.065*hit)
	rotate_joint(2,.012*cos(idle)+run*.116-.063*hit,.075*stress,.025*side-.087*bend)
	rotate_joint(3,.017*sin(idle),.041*sin(idle*.375),.027*cos(idle*.589))
	rotate_joint(4,-.038+.013*sin(idle)-.121*run-.23*hit,.108*sin(idle*.38)+down*1.07,.041*hit)
	for i in 2:
		var signum=float(i*2-1)
		var j=5+i*6
		var walking=stress*signum
		var knee=pow(maxf(0.,cos(gait)*signum),1.68)*stride
		var greet=wave if i==0 else 0.
		rotate_joint(j,.381*walking-.759*greet+down*(.03+i*.076)+bend*.43,0.,signum*(-.532+.033*stride+.172*run+down*(.381+.17*i)+.239*hit))
		rotate_joint(j+1,.75-.13*stride-.91*run-.69*greet+down*.033,.036*signum,signum*.082)
		rotate_joint(j+2,.047,.193*signum,.138*signum)
		rotate_joint(j+3,-.372*walking-.156*knee-.065*bend,.0,signum*(-.103+down*.188))
		rotate_joint(j+4,knee*(.53+.217*run)+.061*bend,.0,.0)
		rotate_joint(j+5,.085*knee-.069*walking,.049*signum,.082*signum)
