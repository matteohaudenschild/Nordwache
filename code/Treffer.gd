extends Node3D
# Treffer werden mit der tatsächlich sichtbaren Dreiecksgeometrie verglichen.
# Unbewegliche Modelle teilen die vorberechnete Suchstruktur untereinander.
var k
var b
var s
var tree_by_mesh={}
var often=[]
var movable=[]
var point=Vector3.ZERO
var finish=Vector3.ZERO
var direction=Vector3.ZERO
var hit:Dictionary={}
var distance:=0.
var marks=[]
var particles=[]
var stamp:StandardMaterial3D
var stamp_quad:QuadMesh
var candidates=[]
const IGNORE=["schatten","laternen","funklampe","warnlampe","bremslicht","nadel","sensor","geschlossen","geoeffnet"]
func prepare(world,player,service):
	k=world
	b=player
	s=service
	for key in k.world_nodes:
		var obj=k.world_nodes[key]
		often.append([key,obj,obj.get_aabb()])
	for obj in [k.small_gate,k.big_gate,b.body,s.package,s.warning,s.shards,s.barrier,s.van]:movable.append(obj)
	for obj in b.wheels+b.parked_list:movable.append(obj)
	for car in s.traffic.cars:movable.append(car.model)
	for obj in b.parked_list:
		for wheel in obj.get_children():movable.append(wheel)
	stamp=StandardMaterial3D.new()
	stamp.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	stamp.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	stamp.albedo_texture=preload("res://art/einschlag.png")
	stamp.cull_mode=BaseMaterial3D.CULL_DISABLED
	stamp.render_priority=3
	stamp_quad=QuadMesh.new()
	stamp_quad.size=Vector2.ONE
	stamp_quad.material=stamp
func reset():
	for n in marks:
		if is_instance_valid(n):n.queue_free()
	for n in particles:n[0].queue_free()
	marks.clear()
	particles.clear()

func closest(p:Vector3,n:Vector3,key:String,node,actor=null):
	var d=point.distance_to(p)
	if d>=distance:return
	distance=d
	finish=p
	hit={"position":p,"normal":n if direction.dot(n)<0. else -n,"name":key,"node":node,"person":actor,"distance":d}

func mesh_probe(mesh:Mesh,key:String,transform:Transform3D,owner3d):
	if not mesh in tree_by_mesh:
		tree_by_mesh[mesh]=mesh.generate_triangle_mesh()
	var tree:TriangleMesh=tree_by_mesh[mesh]
	if tree==null:return
	var inv=transform.affine_inverse()
	var query=tree.intersect_segment(inv*point,inv*finish)
	if query.is_empty():return
	closest(transform*query.position,(transform.basis*query.normal).normalized(),key,owner3d)

func cast(origin:Vector3,aim:Vector3,reach:float,sweep:=0.) -> Dictionary:
	point=origin
	direction=aim.normalized()
	distance=reach
	finish=point+direction*reach
	hit={}
	for actor in s.population:
		if not actor.visible:continue
		if actor.position.distance_squared_to(point)>(reach+2.)*(reach+2.):continue
		if Geometry3D.get_closest_point_to_segment(actor.position+Vector3.UP*.827,point,finish).distance_squared_to(actor.position+Vector3.UP*.827)>4.4:continue
		var p=actor.impact(point,finish,sweep)
		if p!=null:closest(p,-direction,"figur",actor,actor)
	for obj in movable:
		if not obj.visible:continue
		if (obj.global_transform*obj.get_aabb()).intersects_segment(point,finish)==null:continue
		mesh_probe(obj.mesh,obj.name,obj.global_transform,obj)
	for x in often:
		if x[2].intersects_segment(point,finish)==null:continue
		mesh_probe(x[1].mesh,x[0],Transform3D.IDENTITY,x[1])
	for x in k.elements:
		if x[2].intersects_segment(point,finish)==null:continue
		if x[0] in ["baum","linde"]:
			# Die Zweige bleiben durchlässig. Der Stamm fängt Treffer ab.
			var p=x[1].origin
			var h=x[1].basis.y
			var pts=Geometry3D.get_closest_points_between_segments(point,finish,p,p+h*6.4)
			var r=(.288-clampf((pts[1].y-p.y)/h.length()*.031,0.,.162))*x[1].basis.x.length()
			var d2=pts[0].distance_squared_to(pts[1])
			if d2<r*r:
				var pos=pts[0]-direction*sqrt(r*r-d2)
				closest(pos,(pos-pts[1]).normalized(),"baum",self)
		else:mesh_probe(k.meshes[x[0]],x[0],x[1],self)
	return hit

func chip(parent:Node3D,p:Vector3,n:Vector3,wide:bool):
	if marks.size()>=52:
		var old=marks.pop_front()
		if is_instance_valid(old):old.queue_free()
	var m=MeshInstance3D.new()
	m.mesh=stamp_quad
	m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	var up=Vector3.RIGHT if abs(n.y)>.94 else Vector3.UP
	var sz=randf_range(.119,.162) if not wide else .095
	m.global_transform=Transform3D(Basis.looking_at(-n,up).rotated(n,randf()*TAU).scaled(Vector3.ONE*sz),p+n*.008)
	marks.append(m)

func particle(key:String,p:Vector3,v:Vector3,duration:float):
	if particles.size()>72:return
	var m=k.put(key,p,0.,self)
	m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.layers=2
	if v.length()>.02:m.look_at(p+v,Vector3.UP if abs(v.normalized().y)<.98 else Vector3.RIGHT)
	particles.append([m,v,duration,key])
func tick(dt:float):
	for j in range(particles.size()-1,-1,-1):
		var p=particles[j]
		p[2]-=dt
		if p[2]<=0.:
			p[0].queue_free()
			particles.remove_at(j)
			continue
		p[1].y-=dt*9.81
		var node=p[0]
		node.position+=p[1]*dt
		if p[3]=="kapsel":
			node.rotate_z(19.*dt)
			node.rotate_x(7.*dt)
			if node.position.y<.021:
				node.position.y=.024
				p[1].y*= -.31
				p[1].x*=.53
				p[1].z*=.53
		else:node.scale=Vector3.ONE*minf(1.,p[2]*11.)
func execute(impact:Dictionary,is_baton:bool,eye:Vector3) -> String:
	if impact.is_empty():return ""
	var at:Vector3=impact.position
	var n:Vector3=impact.normal
	if impact.person!=null:
		if not impact.person.dead:s.alarm(impact.person,26 if is_baton else 43,eye)
		return "treffer"
	var label:String=impact.name
	var metal=label in ["wagen","zivil","dienst","fuss","zufahrt","laterne","rad","papierkorb"] or label.begins_with("parkauto") or label.begins_with("Stadtverkehr")
	if label=="wasser":
		for j in 7:particle("staub",at,Vector3(randf_range(-.71,.71),randf_range(.731,2.14),randf_range(-.64,.64)),randf_range(.14,.41))
		return "stein"
	if not is_baton and label!="baum" and impact.distance<85.:
		chip(impact.node,at,n,false)
	if impact.distance<58.:
		for j in (2 if is_baton else 6):
			var spread=Vector3(randf_range(-1.,1.),randf_range(-1.,1.),randf_range(-.91,.91))
			var bounce=n*randf_range(.61,1.96)+spread+Vector3.UP*.724
			particle("funke" if metal else "staub",at+n*.031,bounce*1.416,randf_range(.078,.223))
	return "metall" if metal else "stein"
