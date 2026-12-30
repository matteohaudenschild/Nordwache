extends Node3D
# Treffer werden mit der tatsächlich sichtbaren Dreiecksgeometrie verglichen.
# Unbewegliche Modelle teilen die vorberechnete Suchstruktur untereinander.
var k
var b
var s
var tree_by_mesh={}
var bodies={}
var often=[]
var movable=[]
var point=Vector3.ZERO
var finish=Vector3.ZERO
var direction=Vector3.ZERO
var hit:Dictionary={}
var distance:=0.
var marks=[]
var movable_glass={}
var particles=[]
var stamp:StandardMaterial3D
var stamp_quad:QuadMesh
var fracture:QuadMesh
var candidates=[]
const IGNORE=["schatten","laternen","funklampe","warnlampe","bremslicht","nadel","sensor","geschlossen","geoeffnet"]
func prepare(world,player,service):
	k=world
	b=player
	s=service
	for key in k.world_nodes:
		var obj=k.world_nodes[key]
		often.append([key,obj,obj.get_aabb()])
	for obj in [k.small_gate,k.big_gate,b.body,s.package,s.warning,s.shards,s.barrier]:movable.append(obj)
	for wheel in b.wheels:movable.append(wheel)
	for car in s.traffic.lots:
		movable.append(car.model)
		if car.key=="dienst":
			for wheel in car.model.get_children():
				if String(wheel.name).begins_with("rad"):movable.append(wheel)
	stamp=StandardMaterial3D.new()
	stamp.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	stamp.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	stamp.albedo_texture=preload("res://art/einschlag.png")
	stamp.cull_mode=BaseMaterial3D.CULL_DISABLED
	stamp.render_priority=3
	stamp_quad=QuadMesh.new()
	stamp_quad.size=Vector2.ONE
	stamp_quad.material=stamp
	fracture=stamp_quad.duplicate()
	fracture.material=stamp.duplicate()
	fracture.material.albedo_texture=preload("res://art/glasbruch.png")
	s.traffic.swapped.connect(move_marks)

# Der von der Kamera benutzte Wagen ist eine geteilte Instanz. Beim Umstieg
# werden die Spuren mit ihren lokalen Koordinaten zum passenden Auto verschoben.
func move_marks(old_vehicle,new_vehicle):
	for m in marks:
		if not is_instance_valid(m) or m.is_queued_for_deletion():continue
		var owner3d=m.get_parent()
		if owner3d==b.body:m.reparent(old_vehicle.model,false)
		elif owner3d==new_vehicle.model:m.reparent(b.body,false)
		elif owner3d in b.wheels:m.reparent(old_vehicle.model,true)
		elif owner3d in new_vehicle.wheels:
			var idx=new_vehicle.wheels.find(owner3d)
			m.reparent(b.wheels[idx],false)

func reset():
	for n in marks:
		if is_instance_valid(n):n.queue_free()
	for n in particles:n[0].queue_free()
	movable_glass.clear()
	marks.clear()
	particles.clear()

func closest(p:Vector3,n:Vector3,key:String,node,actor=null):
	var d=point.distance_to(p)
	if d>=distance:return
	distance=d
	finish=p
	hit={"position":p,"normal":n if direction.dot(n)<0. else -n,"name":key,"node":node,"person":actor,"distance":d}

func ray_triangles(mesh:Mesh,tf:Transform3D)->Dictionary:
	if not mesh in tree_by_mesh:tree_by_mesh[mesh]=mesh.generate_triangle_mesh()
	var tri:TriangleMesh=tree_by_mesh[mesh]
	if tri==null:return {}
	var inv=tf.affine_inverse()
	var q=tri.intersect_segment(inv*point,inv*finish)
	if q.is_empty():return {}
	return {"position":tf*q.position,"normal":(inv.basis.transposed()*q.normal).normalized()}

func mesh_probe(mesh:Mesh,key:String,tf:Transform3D,owner3d):
	var q=ray_triangles(mesh,tf)
	if not q.is_empty():closest(q.position,q.normal,key,owner3d)

func vehicle_probe(obj:MeshInstance3D,actor=null,sweep:=0.,rider=null,paint=null):
	var mesh=obj.mesh
	var tf=obj.global_transform
	if mesh.get_surface_count()<2 or mesh.surface_get_material(1)!=k.flotte.materials.getoent:
		mesh_probe(mesh,obj.name,tf,obj)
		return
	if mesh not in bodies:
		var shell=ArrayMesh.new()
		var pane=preload("res://code/Scheibenkontakt.gd").new(mesh.surface_get_arrays(1))
		shell.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,mesh.surface_get_arrays(0))
		bodies[mesh]=[shell,pane]
	mesh_probe(bodies[mesh][0],obj.name,tf,obj)
	var window=bodies[mesh][1].probe(tf,point,finish,paint)
	if not window.is_empty() and direction.dot(window.normal)>0.:window.normal=-window.normal
	if sweep==0. and (actor or rider):
		# Die Sitzreihenfolge darf den Treffer nicht entscheiden. Auch die
		# Karosserie, ein Holm oder eine Kopfstütze können davor liegen.
		var nearest=null
		var reach=distance
		for person in [actor,rider]:
			if not person or not person.visible:continue
			var contact=person.impact(point,finish,0.)
			if contact==null:continue
			var d=point.distance_to(contact)
			if d<reach:
				reach=d
				nearest=person
		if nearest:
			closest(point+direction*reach,-direction,"insasse",nearest,nearest)
			if not window.is_empty() and hit.get("person")==nearest and point.distance_to(window.position)<distance:
				hit["fenster"]=[obj,window.position,window.normal,window.get("heber")]
			return
	if not window.is_empty():
		closest(window.position,window.normal,"glas",obj)
		if window.has("heber") and hit.get("node")==obj and hit.name=="glas":hit["heber"]=window.heber

func moving_vehicle(car,sweep:float):
	var obj=car.model
	if not obj.is_visible_in_tree() or car==s.traffic.active:return
	var tf=obj.global_transform
	if (tf*obj.get_aabb()).intersects_segment(point,finish)==null:return
	vehicle_probe(obj,car.driver,sweep,car.passenger,car.finish)
	if car.detail:
		for wheel in car.wheels:
			if (wheel.global_transform*wheel.get_aabb()).intersects_segment(point,finish)!=null:
				mesh_probe(wheel.mesh,"rad",wheel.global_transform,wheel)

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
	if s.traffic.delivery:moving_vehicle(s.traffic.delivery,sweep)
	if s.traffic.enabled:
		for car in s.traffic.cars:moving_vehicle(car,sweep)
	for obj in movable:
		if not obj.is_visible_in_tree():continue
		if (obj.global_transform*obj.get_aabb()).intersects_segment(point,finish)==null:continue
		if obj.mesh.get_surface_count()>=2:vehicle_probe(obj,null,sweep,null,s.traffic.active.finish if obj==b.body else null)
		else:mesh_probe(obj.mesh,obj.name,obj.global_transform,obj)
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

func chip(parent:Node3D,p:Vector3,n:Vector3,wide:bool,window=null):
	if marks.size()>=52:
		var old=marks.pop_front()
		movable_glass.erase(old)
		if is_instance_valid(old):old.queue_free()
	var m=MeshInstance3D.new()
	m.mesh=fracture if wide else stamp_quad
	m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	var up=Vector3.RIGHT if abs(n.y)>.94 else Vector3.UP
	var sz=randf_range(.083,.122) if not wide else randf_range(.148,.215)
	m.global_transform=Transform3D(Basis.looking_at(-n,up).rotated(n,randf()*TAU).scaled(Vector3.ONE*sz),p+n*.008)
	marks.append(m)
	if wide and window:
		window.append(m.position)
		window.append(sz)
		window.append(m.basis)
		window.append(window[3])
		movable_glass[m]=window

func move_glass():
	for m in movable_glass:
		var v=movable_glass[m]
		var drop:float=v[0].open[v[1]]*v[2]
		if drop==v[8]:continue
		v[8]=drop
		var rest:Vector3=v[5]
		var delta:float=drop-v[3]
		# Seitenscheiben wandern beim Senken leicht nach außen.
		var slope:float=.118 if v[2]>.5 else (.342 if v[2]>.35 and v[2]<.37 else .19)
		m.position=rest+Vector3(signf(rest.x)*slope,-1.,.0)*delta
		var edge=clampf((m.position.y-v[4])/(v[6]*.54),.0,1.)
		m.visible=edge>.01
		if m.visible:m.basis=v[7].scaled(Vector3.ONE*edge)

func particle(key:String,p:Vector3,v:Vector3,duration:float):
	if particles.size()>72:return
	var m=k.put(key,p,0.,self)
	m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.layers=2
	if v.length()>.02:m.look_at(p+v,Vector3.UP if abs(v.normalized().y)<.98 else Vector3.RIGHT)
	particles.append([m,v,duration,key])
func tick(dt:float):
	if not movable_glass.is_empty():move_glass()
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
	if impact.has("fenster") and not is_baton:
		var pane=impact.fenster
		chip(pane[0],pane[1],pane[2],true,pane[3] if pane.size()>3 else null)
	if impact.person!=null:
		if not impact.person.dead:s.alarm(impact.person,26 if is_baton else 43,eye)
		return "treffer"
	var label:String=impact.name
	var metal=label in ["wagen","zivil","dienst","Lieferwagen","fuss","zufahrt","laterne","rad","papierkorb"] or label.begins_with("parkauto") or label.begins_with("Stadtverkehr")
	if label=="wasser":
		for j in 7:particle("staub",at,Vector3(randf_range(-.71,.71),randf_range(.731,2.14),randf_range(-.64,.64)),randf_range(.14,.41))
		return "stein"
	if not is_baton and label!="baum" and impact.distance<85.:
		chip(impact.node,at,n,label=="glas",impact.get("heber"))
	if impact.distance<58.:
		for j in (2 if is_baton else 6):
			var spread=Vector3(randf_range(-1.,1.),randf_range(-1.,1.),randf_range(-.91,.91))
			var bounce=n*randf_range(.61,1.96)+spread+Vector3.UP*.724
			particle("funke" if metal else "staub",at+n*.031,bounce*1.416,randf_range(.078,.223))
	return "metall" if metal else "stein"
