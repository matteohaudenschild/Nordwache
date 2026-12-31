extends Skeleton3D
# Bindepose und Gewichte der sechs vollständig bekleideten Figuren.
# Alle Instanzen einer Variante verwenden dasselbe Netz und dieselben Texturen.
const MOUTH=preload("res://code/Mimik.gd")
const GRIP=preload("res://code/Greifen.gd")
const GAIT=preload("res://code/Schritt.gd")
const BAKE=preload("res://code/Eigenlicht.gd")
const LOOK=preload("res://code/Blick.gd")
const WARDROBE=preload("res://code/Garderobe.gd")
var style:=0
var mood:=.0
var grounding:=false
static var costumes=[]
static var count:=0
static var alternatives={}
static var outfits={}
static func outfit_material(key:String,id:int)->Material:
	var cache=key+str(id) if key.begins_with("clothes_") or key.begins_with("haut") or key.begins_with("eyes") else key
	if cache in outfits:return outfits[cache]
	if key.begins_with("haut") or key.begins_with("eyes"):
		var area=ShaderMaterial.new()
		area.shader=preload("res://code/Teint.gdshader")
		if key.begins_with("eyes"):
			area.set_shader_parameter("auge",true)
			area.set_shader_parameter("lid",LOOK.orbit(id))
			area.set_shader_parameter("iris",Color(["495e6c","72533e","5d412b","543627","627063","674637"][id]))
		else:
			var thin=id%2==1
			var name="eyebrows_eyebrow007" if thin else "eyebrows_eyebrow001"
			area.set_shader_parameter("bogen",load("res://personen/"+name+".png"))
			area.set_shader_parameter("ton",Color(["412f25","593830","251c1b","221616","563a2e","2e211d"][id]))
			# Ansatz, Scheitelhöhe, Dichte und Anstieg der Brauen in der Bindepose.
			area.set_shader_parameter("profil",[
				Vector4(11.9,3.8,.93,.8),Vector4(14.2,5.6,.89,2.4),
				Vector4(12.1,3.5,.949,.23),Vector4(14.8,5.17,.943,1.42),
				Vector4(11.42,3.21,.91,1.6),Vector4(11.1,4.59,.967,2.24)][id])
			area.set_shader_parameter("schmal",thin)
		area.set_shader_parameter("farbe",load("res://personen/"+key+".png"))
		outfits[cache]=area
		return area
	var m=StandardMaterial3D.new()
	m.albedo_texture=load("res://personen/"+key+".png")
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	m.roughness=.827
	m.metallic_specular=.215
	if "shoes" in key:m.vertex_color_use_as_albedo=true
	if key.begins_with("haar") or key.begins_with("hair"):
		outfits[cache]=WARDROBE.hair(m.albedo_texture,id)
		return outfits[cache]
	if key.begins_with("clothes") and not "shoes" in key:
		outfits[cache]=WARDROBE.clothing(m.albedo_texture,id,key)
		return outfits[cache]
	outfits[cache]=m
	return m

static func load_models(world):
	if not costumes.is_empty():return
	if not BAKE.load_all():push_error("Lichtdaten der Figuren fehlen")
	for suffix in ["","1","2"]:load_level(world,suffix)
	if not preload("res://code/Wimpern.gd").attach(costumes):push_error("Wimpern passen nicht zur Nahansicht")
	load_uniforms(world)
	if not BAKE.entries.is_empty():push_error("Unvollständige Garderobe")
	print("Nahansicht • ",costumes.size()," Figurenmodelle mit je ",costumes[0].size()-1," Detailstufen bereit")

static func part(world,f,mesh,bones,i:int,level:int,variant:=0):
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
	if key.begins_with("eyebrow"):return
	if "shoes" in key:GAIT.prepare(a,bones,i)
	if key.begins_with("haut"):GRIP.fit(i,a)
	if key=="clothes_female_elegantsuit01":WARDROBE.seam(a)
	LOOK.bind(key,i,a,level==0)
	if level==0 and key.begins_with("haut"):MOUTH.fit(i,a)
	if not BAKE.bind(Vector4i(i,variant,level,mesh.get_surface_count()),key,a):push_error("Fehlende Eigenverschattung "+key)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	mesh.surface_set_material(mesh.get_surface_count()-1,outfit_material(key,i))

# Die Garderobe teilt die Gelenke und ausdrucksrelevanten Oberflächen mit
# den Grundfiguren. Nur Kleidung und der dazugehörige Zuschnitt der Haut
# unterscheiden sich. Beim Wechsel der Detailstufe bleibt die Variante gleich.
static func load_uniforms(world):
	var f=FileAccess.open("res://personen/garderobe.nord",FileAccess.READ)
	if not f:return
	if f.get_32()!=0x4e575631 or f.get_32()!=5 or f.get_32()!=3:return
	for i in range(1,6):
		for j in 17:
			var p=Vector3(f.get_float(),f.get_float(),f.get_float())
			if not p.is_equal_approx(costumes[i][0][j][2]):return
	for level in 3:
		for i in range(1,6):
			var mesh=ArrayMesh.new()
			for j in 2:part(world,f,mesh,costumes[i][0],i,level,1)
			var original:Mesh=costumes[i][level+1]
			for j in range(2,original.get_surface_count()):
				mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,original.surface_get_arrays(j))
				mesh.surface_set_material(j,original.surface_get_material(j))
			alternatives[Vector2i(i,level)]=mesh
	f.close()

static func load_level(world,suffix):
	var f=FileAccess.open("res://personen/figuren"+suffix+".nord",FileAccess.READ)
	if not f:return
	if f.get_32()!=0x4e505632:return
	for i in f.get_32():
		var bones=[]
		var mesh=ArrayMesh.new()
		for j in f.get_32():
			bones.append([world.read_name(f),f.get_32()-1,Vector3(f.get_float(),f.get_float(),f.get_float())])
		LOOK.joints(bones,i)
		GRIP.joints(bones,i)
		MOUTH.joints(bones,i)
		for j in f.get_32():
			part(world,f,mesh,bones,i,int(suffix))
		if suffix=="":costumes.append([bones,mesh])
		else:costumes[i].append(mesh)
	f.close()

var actor=MeshInstance3D.new()
var badge
var mic:ShaderMaterial
var id:=0
var heights=[]
var tier:=0
func dressed(level:int)->Mesh:
	var base=costumes[id][mini(1+level,costumes[id].size()-1)]
	if WARDROBE.variation(id,style):return alternatives.get(Vector2i(id,level),base)
	return base

func set_tier(level:int):
	if tier==level or id>=costumes.size():return
	tier=level
	actor.mesh=dressed(tier)
func look_material(index:int)->Material:
	var base=actor.mesh.surface_get_material(index)
	if index==1 or index==3:return WARDROBE.material(base,id,style,index)
	return base

func create(world,no:int,variation:=0):
	id=no
	style=variation
	count+=1
	offset=fposmod(count*4.771+id*1.832,17.713)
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
	actor.mesh=dressed(0)
	if style>0:
		for index in [1,3]:actor.set_surface_override_material(index,look_material(index))
	actor.skin=create_skin_from_rest_transforms()
	actor.skeleton=NodePath("..")
	add_child(actor)
	actor.layers=2|128
	actor.custom_aabb=AABB(Vector3(-.72,-.1,-.66),Vector3(1.44,2.1,1.4))
	if id<4:badge=preload("res://code/Abzeichen.gd").mount(self)
func expression(strength:float,direction:Vector2):
	if tier==0:
		LOOK.pose(self,strength,direction)
		MOUTH.pose(self,mood)
var offset:=.0
var attention:=Vector2.ZERO
var contact:=.0
var close_up:=.0
var eye_time:=-1.

func facing(distance_m:float,allow_side:=false)->Vector2:
	close_up=.0
	if not is_inside_tree() or not is_visible_in_tree():return Vector2.ZERO
	var camera=get_viewport().get_camera_3d()
	if not camera:return Vector2.ZERO
	var diff=to_local(camera.global_position)-Vector3(.0,LOOK.SOCKET[id].y,LOOK.SOCKET[id].z)
	var distance=diff.length()
	if distance<.28 or distance>distance_m:return Vector2.ZERO
	var bearing=atan2(diff.x,diff.z)
	var opening=1.896 if allow_side else .74
	var far=1.-smoothstep(distance_m*.76,distance_m,distance)
	var width=1.-smoothstep(opening,opening+.48,absf(bearing))
	close_up=far*width*(1.-smoothstep(.451,1.15,absf(bearing)))
	return Vector2(clampf(bearing,-1.34,1.34),clampf(atan2(diff.y,Vector2(diff.x,diff.z).length()),-.52,.46))*width*far

func glance(t:float,focus_dir:Vector2,hit:float,fall:float,concentration:=.0):
	if tier!=0:return
	var elapsed=t+offset
	var s=LOOK.saccade(elapsed)*(1.-.577*concentration)
	var gaze:Vector2=focus_dir+s
	gaze.x=clampf(gaze.x,-.245,.245)
	gaze.y=clampf(gaze.y,-.178,.127)
	var lid:float=[.0,.049,.0,.077,.0,.004][id]+maxf(.0,-gaze.y)*.651
	var closed=maxf(maxf(fall,hit),LOOK.blink(elapsed))
	expression(lerpf(lid,1.,closed),gaze*(1.-.741*closed))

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
	if down<.0001:
		GAIT.plant(self,gait,stride,run,.026+run*.082)
	else:
		set_bone_pose_position(0,heights[0]+Vector3(.017*side,lift,0.))
		rotate_joint(0,.026*(1.-down)+run*.082,-.071*stress,.016*side)
	rotate_joint(1,.039*run-.075*hit,.091*stress,.065*hit)
	rotate_joint(2,.012*cos(idle)+run*.116-.063*hit,.075*stress,.025*side-.087*bend)
	rotate_joint(3,.017*sin(idle),.041*sin(idle*.375),.027*cos(idle*.589))
	var aim:=Vector2.ZERO
	close_up=.0
	if tier==0 and stride<.19 and run<.33 and down<.15:aim=facing(3.43)
	var dt=.0333 if eye_time<.0 or idle<eye_time else clampf((idle-eye_time)/2.39,.0,.096)
	eye_time=idle
	attention=attention.lerp(aim,1.-exp(-dt*6.79))
	contact=lerpf(contact,close_up,1.-exp(-dt*(4.32 if close_up>contact else 2.71)))
	mood=MOUTH.expression(idle/2.39+offset,id,contact,wave,panic,hit,down)
	var y=.083*sin(idle*.38)+down*1.07+attention.x*.71
	var x=-.018+.013*sin(idle)-.121*run-.23*hit-attention.y*.645
	rotate_joint(4,x,y,.041*hit)
	glance(idle/2.39,attention*.316+Vector2(-.037*sin(idle*.38),-.023),hit,down,1.-stride)
	for i in 2:
		var signum=float(i*2-1)
		var j=5+i*6
		var walking=(stress+.096*cos(gait)*stride)*signum
		var knee=pow(maxf(0.,cos(gait)*signum),1.68)*stride
		var greet=wave if i==0 else 0.
		var curl=.277+.046*signum+.017*sin(idle*.671)+.469*run+.226*hit-.145*greet
		GRIP.set_curl(self,i,curl,.286+.482*run)
		rotate_joint(j,(.408+.122*run)*walking+.128*run-.759*greet+down*(.03+i*.076)+bend*.43,0.,signum*(-.527+.037*stride+.119*run+down*(.381+.17*i)+.239*hit))
		rotate_joint(j+1,.716-.164*stride-.943*run-.598*greet+.128*walking+down*.033,.023*signum,signum*.073)
		rotate_joint(j+2,.047,.193*signum,.138*signum)
		if down<.0001:continue
		rotate_joint(j+3,-.372*walking-.156*knee-.065*bend,.0,signum*(-.103+down*.188))
		rotate_joint(j+4,knee*(.53+.217*run)+.061*bend,.0,.0)
		rotate_joint(j+5,.085*knee-.069*walking,.049*signum,.082*signum)
